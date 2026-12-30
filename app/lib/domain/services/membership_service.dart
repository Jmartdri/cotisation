import '../../data/datasources/database.dart' show AppDatabase;
import '../errors.dart';
import '../models/adhesion_famille.dart';
import '../models/famille.dart';
import '../models/journal_audit.dart';
import '../models/personne.dart';
import '../models/session_mois.dart';
import '../repositories/famille_repository.dart';
import '../repositories/session_repository.dart';
import '../values/date_effects.dart';
import '../values/horloge.dart';
import '../values/motifs.dart';
import '../values/periode_effet.dart';
import '../values/statuts.dart';
import 'facturation_famille_service.dart';

/// Résultat d'une sortie : la famille est-elle partie, et avec quel crédit à
/// liquider (§4.6, D20). Le montant exact vient de la 3.x (crédit famille) ;
/// [creditEnAttente] est le signal exposé à l'opérateur.
class ResultatSortie {
  const ResultatSortie({
    required this.familleSortie,
    required this.creditEnAttente,
  });

  final bool familleSortie;

  /// Crédit > 0 au départ → « crédit X en attente » (plus tard :
  /// `rembourse_credit`, jamais perdu — D20).
  final bool creditEnAttente;
}

/// Résultat d'un transfert F→G : les deux adhésions créées/déracinées, à la
/// même date d'effet. Aucune écriture financière (règle 8, D15).
class ResultatTransfert {
  const ResultatTransfert({required this.finChezF, required this.debutChezG});

  final AdhesionFamille finChezF;
  final AdhesionFamille debutChezG;
}

/// Tâche 2.2 — Mouvements de membres : qui compte, quand.
///
/// Règle d'or 6.7 : tout changement prend effet **dès le 1ᵉʳ du mois de la
/// date saisie** (entrée comme sortie, inclusif) ; un mois ouvert n'est
/// jamais réécrit (règle 7 : effet glissé au premier mois non ouvert,
/// régularisation par ajustement).
class MembershipService {
  MembershipService(
    this._familles,
    this._sessions, {
    required this.horloge,
    AppDatabase? db,
  }) : _db = db;

  final FamilleRepository _familles;
  final SessionRepository _sessions;

  /// Réconciliation des lignes (6.7 T3) : présente dans la composition
  /// réelle, absente des tests purs du domaine (alors no-op).
  final AppDatabase? _db;

  /// Horloge injectée (le domaine ne lit jamais l'heure seul).
  final Horloge horloge;

  /// Réconciliation nue (6.7 T3), dans la transaction du geste. La session
  /// est nommée quand l'appelant la connaît déjà (son adhésion peut être
  /// clôturée plus bas dans la même transaction).
  Future<void> _reconcilier(
    int familleId,
    DateTime depuis, {
    int? sessionId,
  }) async {
    final db = _db;
    if (db == null) return;
    final sid =
        sessionId ?? (await _familles.adhesionActive(familleId))?.sessionId;
    if (sid == null) return;
    await reconcilierLignesFamille(db, sid, familleId, depuis, horloge());
  }

  /// `AddMember` — le membre compte à partir du **mois de [dateRejoindre]**
  /// (règle 5 neuve, 6.7), glissé au premier mois non ouvert si ce mois est
  /// déjà facturé (règle 7).
  ///
  /// Règle 31 (engagement M1) : le geste se trace dans la **transaction même**
  /// — un crash après l'écriture roule et la ligne avec (ni adhésion, ni
  /// ligne). [auteur]/[date] = auteur de commande et horloge de l'appelant.
  Future<AdhesionFamille> ajouterMembre({
    required int familleId,
    required int personneId,
    DateTime? dateRejoindre,
    required int auteur,
    required DateTime date,
  }) async {
    final reelle = dateOnly(dateRejoindre ?? horloge());
    final famille = await _familleOuErreur(familleId);
    _familleActive(famille);
    final personne = await _personneOuErreur(personneId);

    return _familles.transaction(() async {
      await _verifierAucuneAdhesionEnCours(personneId);
      final adhesion = AdhesionFamille.entree(
        personneId: personneId,
        familleId: familleId,
        debut: reelle,
      );
      // T10 (arbitrage utilisateur 29/12) : date explicite = saisie
      // d'histoire, effet au 1ᵉʳ du mois saisi, comme à la création ; la
      // glissade règle 7 ne vaut que pour le défaut sans date.
      final effet = dateRejoindre == null
          ? await _moisEffet(familleId, adhesion.periode.debutEffet)
          : adhesion.periode.debutEffet;
      final gardee = adhesion.periode.debutEffet == effet
          ? adhesion
          : adhesion.copyWithPeriode(PeriodeEffet(debutEffet: effet));
      await _verifierReentree(familleId, personne, effet);
      final id = await _familles.insererAdhesionFamille(gardee);
      await _familles.journaliser(
        JournalAudit.tracer(
          objet: 'Adhesion',
          objetId: id,
          operation: OperationAudit.creation,
          auteur: auteur,
          date: dateOnly(date),
          champ: 'famille',
          valeurApres: famille.nom,
          motif:
              '${personne.nomComplet} rejoint ${famille.nom} '
              '(effet ${libelleMoisFr(effet)})',
        ),
      );
      // 6.7 T3 : l'ajout daté réconcilie les mois ouverts, dans la
      // transaction du geste (règle 31).
      await _reconcilier(familleId, premierDuMois(reelle));
      return gardee.copyWith(id: id);
    });
  }

  /// T10 (arbitrage utilisateur 29/12) : la date d'inclusion d'un membre en
  /// cours se **ressaisit** — une date choisie est une saisie d'histoire,
  /// l'effet est le 1ᵉʳ du mois saisi (jamais la glissade règle 7). Une
  /// période clôturée est du passé intouchable ; le chevauchement avec une
  /// autre période de la même personne dans la même famille est refusé.
  Future<AdhesionFamille> changerDateMembre({
    required int adhesionId,
    required DateTime dateRejoindre,
    required int auteur,
    required DateTime date,
  }) async {
    final reelle = dateOnly(dateRejoindre);
    if (reelle.isAfter(dateOnly(horloge()))) {
      throw ValidationError('La date d’inclusion ne peut pas être future.');
    }
    final courante = await _familles.adhesionFamilleParId(adhesionId);
    if (courante == null) {
      throw ValidationError('Adhésion $adhesionId introuvable.');
    }
    if (!courante.estEnCours) {
      throw IllegalTransitionError(
        'Période clôturée : le passé d’un membre ne se réécrit pas.',
      );
    }
    final personne = await _personneOuErreur(courante.personneId);
    final effet = premierDuMois(reelle);

    return _familles.transaction(() async {
      await _verifierReentree(
        courante.familleId,
        personne,
        effet,
        exclureId: adhesionId,
      );
      final maj = AdhesionFamille(
        id: courante.id,
        personneId: courante.personneId,
        familleId: courante.familleId,
        debut: reelle,
        periode: PeriodeEffet(debutEffet: effet),
      );
      await _familles.majAdhesionFamille(maj);
      await _familles.journaliser(
        JournalAudit.tracer(
          objet: 'Adhesion',
          objetId: adhesionId,
          operation: OperationAudit.modification,
          auteur: auteur,
          date: dateOnly(date),
          champ: 'debutEffet',
          valeurAvant: libelleMoisFr(courante.periode.debutEffet),
          valeurApres: libelleMoisFr(effet),
          motif: '${personne.nomComplet} : date d’inclusion ressaisie',
        ),
      );
      // Les deux fenêtres (avant et après) sont rouvertes à la réconciliation.
      final depuis = effet.isBefore(courante.periode.debutEffet)
          ? effet
          : courante.periode.debutEffet;
      await _reconcilier(courante.familleId, depuis);
      return maj;
    });
  }

  /// Sortie simple : le membre compte encore tout le mois du départ, plus
  /// aucun à partir du 1er suivant (règle 6). Si c'était le dernier :
  /// famille sortie + crédit en attente (§4.6, règle 10).
  /// Après un transfert, si la famille quittante se vide, transfererMembre
  /// applique §4.6 lui-même — jamais en passant par cette méthode, dont la
  /// date d'effet (mois suivant) ne serait pas celle du transfert.
  /// Règle 39 (D44) : [dateReelle] peut être passée (plancher : l'entrée du
  /// membre) ; [note] libre enrichit la ligne d'audit (règle 31).
  Future<ResultatSortie> retirerMembre({
    required int adhesionId,
    required MotifFinAdhesion motifFin,
    DateTime? dateReelle,
    String? note,
    required int auteur,
    required DateTime date,
  }) async {
    final reelle = dateOnly(dateReelle ?? horloge());
    final adhesion = await _adhesionOuErreur(adhesionId);
    // Règle 39 : la sortie datée ne descend jamais sous l'entrée du membre.
    if (reelle.isBefore(dateOnly(adhesion.debut))) {
      throw ValidationError(
        'La date de sortie ${libelleJourFr(reelle)} est antérieure à '
        'l\'entrée du membre (${libelleJourFr(dateOnly(adhesion.debut))}).',
      );
    }
    final familleId = adhesion.familleId;
    final famille = await _familleOuErreur(familleId);
    final personne = await _personneOuErreur(adhesion.personneId);
    // Lu avant la transaction : `_sortieDeLaFamille` clôture cette adhésion
    // plus bas, la réconciliation a encore besoin de la session.
    final cotisation = await _familles.adhesionActive(familleId);

    return _familles.transaction(() async {
      final cloturee = adhesion.cloturer(finReelle: reelle, motif: motifFin);
      await _familles.majAdhesionFamille(cloturee);
      // Règle 31 (M1) : ligne adhésion dans la transaction même. Quand
      // c'était le dernier membre, la ligne Famille de `_sortieDeLaFamille`
      // s'y AJOUTE : deux objets différents, pas un double traçage.
      await _familles.journaliser(
        JournalAudit.tracer(
          objet: 'Adhesion',
          objetId: adhesionId,
          operation: OperationAudit.modification,
          auteur: auteur,
          date: dateOnly(date),
          champ: 'famille',
          valeurAvant: famille.nom,
          motif:
              '${personne.nomComplet} quitte ${famille.nom} '
              '(motif ${motifFin.name}, '
              'effet ${libelleMoisFr(cloturee.periode.finEffet!)})'
              '${_suffixeNote(note)}',
        ),
      );

      // 6.7 T3 : la sortie datée annule les lignes des mois où la personne
      // ne compte plus — réconciliation nue, avant le solde du geste.
      await _reconcilier(
        familleId,
        premierDuMois(reelle),
        sessionId: cotisation?.sessionId,
      );

      final restants = (await _familles.membresDeFamille(
        familleId,
      )).where((a) => a.estEnCours && a.id != adhesionId).length;
      if (restants > 0) {
        return const ResultatSortie(
          familleSortie: false,
          creditEnAttente: false,
        );
      }
      await _sortieDeLaFamille(familleId, reelle, auteur);
      // Le crédit exact (qui dépend des obligations 3.x) arrive plus tard ;
      // le signal « en attente » est posé ici.
      return const ResultatSortie(familleSortie: true, creditEnAttente: true);
    });
  }

  /// `TransferMember` F→G — **une seule opération** (règle 8 neuve, 6.7) :
  /// le mois du transfert est payé par G, F compte jusqu'au mois précédent —
  /// ni trou ni double cotisation, aucune écriture financière (D4, D15).
  /// Le crédit de F reste chez F.
  /// Règle 39 (D44, remplace l'arbitrage 28/12) : [dateReelle] passée
  /// acceptée, planchers = entrée du membre chez F et existence de G ;
  /// [note] libre enrichit la ligne d'audit (règle 31).
  Future<ResultatTransfert> transfererMembre({
    required int personneId,
    required int familleDeId,
    required int familleVersId,
    DateTime? dateReelle,
    String? note,
    required int auteur,
    required DateTime date,
  }) async {
    final reelle = dateOnly(dateReelle ?? horloge());
    if (familleDeId == familleVersId) {
      throw ValidationError('Transfert vers la même famille.');
    }
    final familleVers = await _familleOuErreur(familleVersId);
    _familleActive(familleVers);
    final familleDe = await _familleOuErreur(familleDeId);
    final personne = await _personneOuErreur(personneId);
    // Règle 39 : la famille d'accueil doit exister à la date du geste.
    if (reelle.isBefore(dateOnly(familleVers.dateCreation))) {
      throw ValidationError(
        'La famille ${familleVers.nom} n\'existe pas encore le '
        '${libelleJourFr(reelle)} (née le '
        '${libelleJourFr(dateOnly(familleVers.dateCreation))}).',
      );
    }
    // Lu avant la transaction : F peut se vider et clôturer son adhésion
    // plus bas ; la réconciliation de F a encore besoin de la session.
    final cotisationF = await _familles.adhesionActive(familleDeId);

    return _familles.transaction(() async {
      final courante = await _familles.adhesionFamilleEnCours(personneId);
      if (courante == null) {
        throw ValidationError(
          'La personne $personneId n est membre d aucune famille.',
        );
      }
      if (courante.familleId != familleDeId) {
        throw ValidationError(
          'La personne est membre de la famille ${courante.familleId}, '
          'pas de $familleDeId.',
        );
      }
      // Règle 39 : le transfert ne descend jamais sous l'entrée du membre.
      if (reelle.isBefore(dateOnly(courante.debut))) {
        throw ValidationError(
          'Le transfert du ${libelleJourFr(reelle)} est antérieur à '
          'l\'entrée du membre (${libelleJourFr(dateOnly(courante.debut))}).',
        );
      }

      // Règle 7 : ni F ni G ne réécrivent un mois ouvert → l'effet glisse au
      // premier mois non ouvert à partir du mois du transfert. Règle 8 neuve
      // (6.7) : le mois du transfert se facture chez G ; F compte jusqu'au
      // mois d'avant, sans trou ni double tête.
      // Règle 39 (D44) : date PASSÉE ⇒ effet au mois de la date elle-même —
      // la réconciliation de fin de geste redresse les lignes déjà émises
      // (écart en crédit/dette, jamais d'écriture d'argent nouvelle).
      final effet = reelle.isBefore(dateOnly(horloge()))
          ? premierDuMois(reelle)
          : await _moisEffet(familleDeId, premierDuMois(reelle));
      final cloturee = courante.cloturerParTransfert(
        finReelle: reelle,
        effetChezG: effet,
      );
      // Règle 8 : G ouvre à cette même date. La protection règle 7 de G ne
      // peut pas la décaler : l'adhésion active de G date d'avant le transfert.
      final versG = AdhesionFamille(
        id: null,
        personneId: personneId,
        familleId: familleVersId,
        debut: reelle,
        periode: PeriodeEffet(debutEffet: effet),
      );

      await _familles.majAdhesionFamille(cloturee);
      final idG = await _familles.insererAdhesionFamille(versG);
      // Règle 31 (M1) : l'événement est UNIQUE → une seule ligne, rattachée à
      // l'adhésion créée chez G (la double écriture F/G d'un même mouvement ne
      // trace pas deux fois ; deux transferts tracent deux lignes).
      await _familles.journaliser(
        JournalAudit.tracer(
          objet: 'Adhesion',
          objetId: idG,
          operation: OperationAudit.modification,
          auteur: auteur,
          date: dateOnly(date),
          champ: 'famille',
          valeurAvant: familleDe.nom,
          valeurApres: familleVers.nom,
          motif:
              '${personne.nomComplet} transféré de ${familleDe.nom} '
              'vers ${familleVers.nom} (effet ${libelleMoisFr(effet)})'
              '${_suffixeNote(note)}',
        ),
      );

      // Le départ de F peut vider F : règle 10, « quand le dernier membre
      // sort → Sortie de la famille », y compris par transfert. F cotise
      // jusqu'au mois de l'événement inclus ; l'adhésion F se clôture à son
      // tour au 1er du mois suivant (fin_effet = effet du transfert).
      final restants = (await _familles.membresDeFamille(
        familleDeId,
      )).where((a) => a.estEnCours).length;
      if (restants == 0) {
        await _sortieDeLaFamille(familleDeId, reelle, auteur);
      }

      // 6.7 T3 : règle 8 neuve aux écrans — le mois du transfert se reprend
      // chez G (il le paie) et se retire chez F (jamais deux têtes), par la
      // réconciliation nue des deux familles dans la transaction du geste.
      await _reconcilier(
        familleDeId,
        premierDuMois(reelle),
        sessionId: cotisationF?.sessionId,
      );
      await _reconcilier(familleVersId, premierDuMois(reelle));

      return ResultatTransfert(
        finChezF: cloturee,
        debutChezG: versG.copyWith(id: idG),
      );
    });
  }

  /// Query D2 : qui compte pour le mois dont le 1er est [premierDuMois].
  /// Alimente l'ouverture de mois (3.1).
  Future<int> effectifAu(int familleId, DateTime premierDuMois) async {
    final membres = await _familles.membresDeFamille(familleId);
    return membres.where((a) => a.compteAu(premierDuMois)).length;
  }

  /// Flux des adhésions (passées et en cours) d'une famille ; l'UI filtre sur
  /// [AdhesionFamille.estEnCours] pour n'afficher que les actifs.
  Stream<List<AdhesionFamille>> watchMembresActifs(int familleId) =>
      _familles.watchMembresDeFamille(familleId);

  // -------------------------------------------------------------------------

  /// Règle 39 : la note libre du geste enrichit la ligne d'audit (règle 31).
  static String _suffixeNote(String? note) =>
      note == null || note.trim().isEmpty ? '' : ' — note : ${note.trim()}';

  /// Règle 7 : un mois ouvert n'est jamais réécrit → l'effet glisse au premier
  /// mois non ouvert de la session de la famille, si ce mois est déjà passé.
  /// La borne basse ([plancher] = mois de l'événement, 6.7) reste l'autorité :
  /// l'effet ne remonte jamais en arrière (jamais facturé d'avance — règle 16).
  Future<DateTime> _moisEffet(int familleId, DateTime plancher) async {
    final adhesion = await _familles.adhesionActive(familleId);
    if (adhesion == null) return plancher;
    final mois = await _sessions.moisDe(adhesion.sessionId);
    final nonOuvert = premierMoisNonOuvert(mois);
    if (nonOuvert == null) return plancher;
    return nonOuvert.isAfter(plancher) ? nonOuvert : plancher;
  }

  /// Premier [SessionMois] `aVenir` (jamais ouvert) ; null si tout est ouvert.
  static DateTime? premierMoisNonOuvert(List<SessionMois> mois) {
    final aVenir = mois.where((m) => m.statut == StatutSessionMois.aVenir);
    if (aVenir.isEmpty) return null;
    return aVenir.map((m) => m.debut).reduce((a, b) => a.isBefore(b) ? a : b);
  }

  /// §4.6 : dernier membre parti → famille `sortie` (soft delete, règle 10)
  /// + `AdhesionCotisation` en `sortieFamille`, `fin_effet` = 1er du mois de
  /// la date réelle, inclusif (6.7 : le mois de sortie compte). Obligations
  /// ouvertes restantes dues ; crédit > 0 → « en attente » (affiché par
  /// l'appelant).
  Future<void> _sortieDeLaFamille(
    int familleId,
    DateTime dateReelle,
    int auteur,
  ) async {
    final famille = await _familleOuErreur(familleId);
    await _familles.majFamille(famille.marquerSortie());

    final adhesion = await _familles.adhesionActive(familleId);
    if (adhesion != null) {
      await _familles.majAdhesionCotisation(
        adhesion.terminer(
          StatutAdhesionCotisation.sortieFamille,
          dateReelle: dateReelle,
        ),
      );
    }

    await _familles.journaliser(
      JournalAudit.tracer(
        objet: 'Famille',
        objetId: familleId,
        operation: OperationAudit.modification,
        auteur: auteur,
        date: dateReelle,
        champ: 'statut',
        valeurAvant: famille.statut.name,
        valeurApres: StatutFamille.sortie.name,
        motif: 'Départ du dernier membre (§4.6)',
      ),
    );
  }

  Future<void> _verifierAucuneAdhesionEnCours(int personneId) async {
    final enCours = await _familles.adhesionFamilleEnCours(personneId);
    if (enCours != null) {
      throw OverlapError(
        'La personne $personneId est déjà membre de la famille '
        '${enCours.familleId} (règle 10).',
      );
    }
  }

  /// Réentrée 6.7 : le mois demandé ne doit pas être **déjà porté** par une
  /// autre période de la même personne dans la même famille — la tête serait
  /// comptée deux fois ce mois-là. Le refus nomme le mois en conflit.
  Future<void> _verifierReentree(
    int familleId,
    Personne personne,
    DateTime effet, {
    int? exclureId,
  }) async {
    for (final a in await _familles.membresDeFamille(familleId)) {
      if (a.personneId != personne.id || a.id == exclureId) continue;
      if (!periodesChevauchent(
        effet,
        null,
        a.periode.debutEffet,
        a.periode.finEffet,
      )) {
        continue;
      }
      final conflit = effet.isAfter(a.periode.debutEffet)
          ? effet
          : a.periode.debutEffet;
      throw ReentreeChevauchementError(
        '${personne.nomComplet} compte déjà dans cette famille pour '
        '${libelleMoisFr(conflit)} : la réentrée ne reprend pas un mois '
        'déjà porté. Choisissez une date postérieure à cette période.',
      );
    }
  }

  void _familleActive(Famille famille) {
    if (famille.statut == StatutFamille.sortie) {
      // O3 non tranché : rien n'est inventé pour le retour d'une famille sortie.
      throw IllegalTransitionError(
        'Famille en sortie : réactivation non spécifiée (O3).',
      );
    }
  }

  Future<Famille> _familleOuErreur(int id) async {
    final f = await _familles.familleParId(id);
    if (f == null) throw ValidationError('Famille introuvable (id: $id).');
    return f;
  }

  Future<Personne> _personneOuErreur(int id) async {
    final p = await _familles.personneParId(id);
    if (p == null) throw ValidationError('Personne introuvable (id: $id).');
    return p;
  }

  Future<AdhesionFamille> _adhesionOuErreur(int id) async {
    final a = await _familles.adhesionFamilleParId(id);
    if (a == null) {
      throw ValidationError('Adhésion familiale introuvable (id: $id).');
    }
    return a;
  }
}
