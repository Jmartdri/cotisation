import '../../errors.dart';
import '../../models/ajustement_obligation.dart';
import '../../models/decaissement.dart';
import '../../models/journal_audit.dart';
import '../../repositories/ajustement_repository.dart';
import '../../repositories/decaissement_repository.dart';
import '../../repositories/encaissement_repository.dart';
import '../../repositories/journal_audit_ecriture.dart';
import '../../values/date_effects.dart';
import '../../values/horloge.dart';
import '../../values/motifs.dart';
import '../../values/montant.dart';
import '../../values/statuts.dart';
import '../auth/authorisateur.dart';
import '../auth/garde_role.dart';

/// Politique provisoire pour le conflit **C2 non tranché** (rembourser quand
/// la famille a des arriérés ailleurs). Option (b) par défaut : autorisé,
/// l'arriéré reste dû — injectable pour basculer sans refactoriser.
enum RemboursementAvecArriere { interdit, autoriseArriereDu }

/// Simulation en trois lignes de S18/S07 : crédit avant → après libération
/// → après remboursement (règle 26).
class SimulationRemboursementCotisation {
  const SimulationRemboursementCotisation({
    required this.creditAvant,
    required this.excedentLibere,
    required this.montant,
  });

  final int creditAvant;
  final int excedentLibere;
  final int montant;

  int get creditApresLiberation => creditAvant + excedentLibere;
  int get creditApresRemboursement => creditApresLiberation - montant;
  bool get estPossible => creditApresLiberation >= montant;
}

/// Lettre à recréer quand l'annulation la scinde (règle 25 : annulation puis
/// recréation du solde restant).
class LettreRecreee {
  const LettreRecreee({
    required this.versementId,
    required this.montant,
    required this.seqFifo,
    required this.date,
  });

  final int versementId;
  final int montant;
  final int seqFifo;
  final DateTime date;
}

class PlanLiberation {
  const PlanLiberation({
    required this.aAnnuler,
    required this.recree,
    required this.excedent,
  });

  static const aucune = PlanLiberation(aAnnuler: [], recree: null, excedent: 0);

  /// Lettres à passer `annulee`, les plus récentes d'abord.
  final List<LettreObligation> aAnnuler;
  final LettreRecreee? recree;

  /// Montant effectivement libéré vers le crédit (= demandé si lettres).
  final int excedent;
}

/// Reprise des lettres de l'obligation **les plus récentes d'abord**, jusqu'à
/// libérer `aLiberer` ; la lettre qui dépasse est annulée puis recréée au
/// solde (règle 25). [lettres] doit être dans l'ordre de reprise.
PlanLiberation planifierLiberation({
  required List<LettreObligation> lettres,
  required int aLiberer,
}) {
  if (aLiberer <= 0) return PlanLiberation.aucune;
  final aAnnuler = <LettreObligation>[];
  var libere = 0;
  for (final l in lettres) {
    if (libere >= aLiberer) break;
    aAnnuler.add(l);
    libere += l.montant;
  }
  LettreRecreee? recree;
  if (libere > aLiberer && aAnnuler.isNotEmpty) {
    // La dernière annulation déborde : on recrée le trop-annulé.
    final derniere = aAnnuler.last;
    final solde = libere - aLiberer;
    recree = LettreRecreee(
      versementId: derniere.versementId,
      montant: solde,
      seqFifo: derniere.seqFifo,
      date: derniere.date,
    );
  }
  return PlanLiberation(aAnnuler: aAnnuler, recree: recree, excedent: aLiberer);
}

/// Résultat de `corrigerMois` (S07) : la baisse est toujours tracée ; le
/// décaissement n'existe que si l'argent a été remboursé (règle 26).
class ResultatCorrection {
  const ResultatCorrection({required this.ajustement, this.decaissement});

  final AjustementObligation ajustement;
  final Decaissement? decaissement;
}

/// Ajustement d'obligation (tâche 4.3, D34, règles 25–26) : seule exception
/// au dû figé, **uniquement à la baisse**. Un seul mécanisme couvre la
/// régularisation (règle 7) et le remboursement de cotisation (règle 26).
class AdjustmentService {
  AdjustmentService({
    required AjustementRepository ajustements,
    required EncaissementRepository caisse,
    required DecaissementRepository decaissements,
    required Horloge horloge,
    required JournalAuditWriter journal,
    Authorisateur? auteurs,
    RemboursementAvecArriere avecArriere =
        RemboursementAvecArriere.autoriseArriereDu,
  }) : _ajustements = ajustements,
       _caisse = caisse,
       _decaissements = decaissements,
       _horloge = horloge,
       _journal = journal,
       _auteurs = auteurs,
       _avecArriere = avecArriere;

  final AjustementRepository _ajustements;
  final EncaissementRepository _caisse;
  final DecaissementRepository _decaissements;
  final Horloge _horloge;

  /// Trace de chaque écriture (règle 31, 6.4).
  final JournalAuditWriter _journal;

  /// Garde de rôle (5.2) : absente = non gardé (tests du moteur pur).
  final Authorisateur? _auteurs;
  final RemboursementAvecArriere _avecArriere;

  /// Régularisation (règle 7) : ajustement simple, sans décaissement ; le
  /// crédit libéré est conservé.
  Future<AjustementObligation> regulariser({
    required int obligationId,
    required Montant montant,
    required String motif,
    required int auteur,
    DateTime? date,
  }) async {
    final obligation = await _require(obligationId);
    final ajustement = _nouvelAjustement(
      obligation,
      montant,
      motif,
      auteur,
      date ?? _horloge(),
    );
    return _ajustements.transaction(() async {
      final id = await _poserAjustement(obligation, ajustement);
      // Règle 31 : la régularisation se trace dans la transaction même, en
      // objet inconnu du filtre (« Ajustement » retombe sur « autre ») car
      // elle touche l'obligation, pas une écriture de caisse.
      await _journaliserAjustement(obligation, ajustement);
      return AjustementObligation(
        id: id,
        obligationId: ajustement.obligationId,
        montant: ajustement.montant,
        motif: ajustement.motif,
        date: ajustement.date,
        auteur: ajustement.auteur,
        statut: ajustement.statut,
      );
    });
  }

  /// S07 (6.5) — « Corriger ce mois » : **baisse seule** (O6), le trop-payé
  /// libéré repart en crédit, ou ressort en décaissement
  /// `rembourseCotisation` si `rembourser` — dans la **même transaction**
  /// que l'ajustement (règle 26). Comme `regulariser`, la libération reprend
  /// les lettres de la seule obligation : **aucun rejeu FIFO** de la famille
  /// n'a lieu (O7) ; l'excédent va au crédit, jamais sur une autre obligation.
  Future<ResultatCorrection> corrigerMois({
    required int obligationId,
    required Montant montantRetire,
    required String motif,
    required bool rembourser,
    required int auteur,
    required DateTime date,
  }) async {
    final obligation = await _require(obligationId);
    // Valide avant toute écriture : 0 < montant ≤ dû net courant (O6), motif
    // obligatoire — les montants en cause sont dans le message de refus.
    final ajustement = _nouvelAjustement(
      obligation,
      montantRetire,
      motif,
      auteur,
      date,
    );
    if (!rembourser) {
      return ResultatCorrection(
        ajustement: await regulariser(
          obligationId: obligationId,
          montant: montantRetire,
          motif: motif,
          auteur: auteur,
          date: date,
        ),
      );
    }
    // Une sortie d'argent touche au crédit famille : gestionnaire seul (5.2).
    final auteurs = _auteurs;
    if (auteurs != null) {
      GardeRole.exigerGestionnaire(await auteurs.courant);
    }
    final credit = await _caisse.soldeFamille(obligation.familleId);
    final simulation = _simuler(obligation, montantRetire.value, credit);
    if (!simulation.estPossible) {
      throw InsufficientCreditError(
        'Crédit insuffisant après libération : '
        '${simulation.creditApresLiberation} Ar disponibles pour un '
        'remboursement de ${montantRetire.value} Ar (règle 26).',
        plafond: simulation.creditApresLiberation,
      );
    }
    await _guarderArrieres(obligation);
    late int ajustementId;
    final decaissement = await _ajustements.transaction(() async {
      // Ordre interne imposé : l'ajustement d'abord (il libère l'excédent
      // vers le crédit), le décaissement ensuite puise dans ce crédit —
      // le tout avant commit, donc insécable (rollback = rien en base).
      ajustementId = await _ajustements.insererAjustement(ajustement);
      await _libererExcedent(obligation, montantRetire.value);
      await _journaliserAjustement(obligation, ajustement);
      final sortie = await _decaissements.inserer(
        Decaissement.payer(
          sessionId: obligation.sessionId,
          familleId: obligation.familleId,
          montant: montantRetire,
          motif: MotifDecaissement.rembourseCotisation,
          date: date,
          traitePar: auteur,
        ),
      );
      await _ajustements.lierDecaissement(
        ajustementId: ajustementId,
        decaissementId: sortie.id!,
      );
      await _journal.journaliser(
        JournalAudit.tracer(
          objet: 'Decaissement',
          objetId: sortie.id!,
          operation: OperationAudit.creation,
          auteur: auteur,
          date: dateOnly(date),
          motif:
              'Remboursement de cotisation (correction S07) : '
              '${montantRetire.value} Ar (obligation ${obligation.id})',
        ),
      );
      return sortie;
    });
    return ResultatCorrection(
      ajustement: AjustementObligation(
        id: ajustementId,
        obligationId: ajustement.obligationId,
        montant: ajustement.montant,
        motif: ajustement.motif,
        date: ajustement.date,
        auteur: ajustement.auteur,
        statut: ajustement.statut,
        decaissementId: decaissement.id,
      ),
      decaissement: decaissement,
    );
  }

  /// Simulation S18/S07 avant validation (ne fait aucune écriture).
  Future<SimulationRemboursementCotisation> simulerRemboursementCotisation({
    required int obligationId,
    required Montant montant,
  }) async {
    final obligation = await _require(obligationId);
    _valider(montant, obligation);
    final credit = await _caisse.soldeFamille(obligation.familleId);
    return _simuler(obligation, montant.value, credit);
  }

  /// Règle 26 : **une seule transaction** — ajustement de `X` (avec
  /// libération de l'excédent), puis décaissement `rembourseCotisation` de
  /// `X` rattaché à la session de l'obligation. Aucun repassage FIFO entre
  /// les deux (O7) : le crédit libéré part en caisse, pas sur une autre
  /// obligation.
  Future<Decaissement> rembourserCotisation({
    required int obligationId,
    required Montant montant,
    required int traitePar,
    String? motif,
    DateTime? date,
  }) async {
    // Un remboursement touche au crédit famille : gestionnaire seul (5.2).
    final auteurs = _auteurs;
    if (auteurs != null) {
      GardeRole.exigerGestionnaire(await auteurs.courant);
    }
    final obligation = await _require(obligationId);
    final moment = date ?? _horloge();
    final ajustement = _nouvelAjustement(
      obligation,
      montant,
      motif?.trim().isNotEmpty == true
          ? motif!.trim()
          : 'remboursement de cotisation',
      traitePar,
      moment,
    );
    final credit = await _caisse.soldeFamille(obligation.familleId);
    final simulation = _simuler(obligation, montant.value, credit);
    if (!simulation.estPossible) {
      throw InsufficientCreditError(
        'Le remboursement de ${montant.value} Ar dépasse ce que la '
        'libération laisse en caisse (plafond : '
        '${simulation.creditApresLiberation} Ar). Traitez d’abord les '
        'arriérés ou réduisez le montant (règle 26).',
        plafond: simulation.creditApresLiberation,
      );
    }
    await _guarderArrieres(obligation);
    return _ajustements.transaction(() async {
      final ajustementId = await _ajustements.insererAjustement(ajustement);
      await _libererExcedent(obligation, montant.value);
      final decaissement = await _decaissements.inserer(
        Decaissement.payer(
          sessionId: obligation.sessionId,
          familleId: obligation.familleId,
          montant: montant,
          motif: MotifDecaissement.rembourseCotisation,
          date: moment,
          traitePar: traitePar,
        ),
      );
      await _ajustements.lierDecaissement(
        ajustementId: ajustementId,
        decaissementId: decaissement.id!,
      );
      // Règle 31 : le remboursement (A12) est une sortie de caisse — tracé
      // comme tel, auteur = celui qui traite (traite_par).
      await _journal.journaliser(
        JournalAudit.tracer(
          objet: 'Decaissement',
          objetId: decaissement.id!,
          operation: OperationAudit.creation,
          auteur: traitePar,
          date: dateOnly(moment),
          motif:
              'Remboursement de cotisation : ${montant.value} Ar '
              '(obligation ${obligation.id})',
        ),
      );
      return decaissement;
    });
  }

  /// Règle 31 : l'ajustement se trace dans la transaction même, en objet
  /// inconnu du filtre (« Ajustement » retombe sur « autre ») car il touche
  /// l'obligation, pas une écriture de caisse.
  Future<void> _journaliserAjustement(
    ObligationAjustable obligation,
    AjustementObligation ajustement,
  ) => _journal.journaliser(
    JournalAudit.tracer(
      objet: 'Ajustement',
      objetId: obligation.id,
      operation: OperationAudit.modification,
      auteur: ajustement.auteur,
      date: dateOnly(ajustement.date),
      champ: 'du net',
      valeurAvant: '${obligation.duNet} Ar',
      valeurApres: '${obligation.duNet - ajustement.montant.value} Ar',
      motif: ajustement.motif,
    ),
  );

  Future<ObligationAjustable> _require(int obligationId) async {
    final obligation = await _ajustements.obligationAjustable(obligationId);
    if (obligation == null) {
      throw ValidationError('Obligation $obligationId inconnue.');
    }
    if (obligation.statut == StatutObligation.annulee) {
      throw IllegalTransitionError('Obligation déjà annulée.');
    }
    return obligation;
  }

  AjustementObligation _nouvelAjustement(
    ObligationAjustable obligation,
    Montant montant,
    String motif,
    int auteur,
    DateTime date,
  ) {
    _valider(montant, obligation);
    return AjustementObligation.regulariser(
      obligationId: obligation.id,
      montant: montant,
      motif: motif,
      date: date,
      auteur: auteur,
    );
  }

  /// Uniquement à la baisse : `0 < montant ≤ dû net` (hausse refusée, O6).
  /// Le message de refus porte les deux montants en cause (S07).
  void _valider(Montant montant, ObligationAjustable obligation) {
    if (!montant.isPositive) {
      throw ValidationError(
        'Un ajustement est strictement positif (règle 25, reçu: '
        '${montant.value}).',
      );
    }
    if (montant.value > obligation.duNet) {
      throw ValidationError(
        'Le montant demandé (${montant.value} Ar) dépasse le dû net '
        '(${obligation.duNet} Ar) — jamais à la hausse (O6).',
      );
    }
  }

  SimulationRemboursementCotisation _simuler(
    ObligationAjustable obligation,
    int montant,
    int credit,
  ) {
    final excedent = obligation.montantPaye - (obligation.duNet - montant);
    return SimulationRemboursementCotisation(
      creditAvant: credit,
      excedentLibere: excedent > 0 ? excedent : 0,
      montant: montant,
    );
  }

  Future<void> _guarderArrieres(ObligationAjustable obligation) async {
    if (_avecArriere != RemboursementAvecArriere.interdit) return;
    final cibles = await _caisse.ciblesDeFamille(obligation.familleId);
    final arriere = cibles
        .where((c) => c.obligationId != obligation.id && c.resteDu.isPositive)
        .fold(0, (somme, c) => somme + c.resteDu.value);
    if (arriere > 0) {
      throw ValidationError(
        'La famille a $arriere Ar d’arriérés : le remboursement de '
        'cotisation est bloqué tant que les arriérés ne sont pas traités.',
      );
    }
  }

  /// Écrit l'ajustement, libère l'excédent payé, recalcule l'obligation.
  Future<int> _poserAjustement(
    ObligationAjustable obligation,
    AjustementObligation ajustement,
  ) async {
    final id = await _ajustements.insererAjustement(ajustement);
    await _libererExcedent(obligation, ajustement.montant.value);
    return id;
  }

  Future<void> _libererExcedent(
    ObligationAjustable obligation,
    int montantAjuste,
  ) async {
    final nouveauDuNet = obligation.duNet - montantAjuste;
    final excedent = obligation.montantPaye - nouveauDuNet;
    var nouveauPaye = obligation.montantPaye;
    if (excedent > 0) {
      final plan = planifierLiberation(
        lettres: await _ajustements.lettresValidesDeObligation(obligation.id),
        aLiberer: excedent,
      );
      if (plan.aAnnuler.isNotEmpty) {
        await _ajustements.annulerLettres([
          for (final l in plan.aAnnuler) l.id,
        ]);
        final recree = plan.recree;
        if (recree != null) {
          await _ajustements.insererLettre(
            versementId: recree.versementId,
            obligationId: obligation.id,
            montant: recree.montant,
            seqFifo: recree.seqFifo,
            date: recree.date,
          );
        }
      }
      nouveauPaye = obligation.montantPaye - plan.excedent;
    }
    await _ajustements.majObligation(
      obligationId: obligation.id,
      montantPaye: nouveauPaye,
      statut: _statutApresAjustement(nouveauDuNet, nouveauPaye),
    );
  }

  StatutObligation _statutApresAjustement(int duNet, int paye) {
    if (duNet <= 0) return StatutObligation.annulee;
    if (paye <= 0) return StatutObligation.enAttente;
    return paye >= duNet ? StatutObligation.solde : StatutObligation.partiel;
  }
}
