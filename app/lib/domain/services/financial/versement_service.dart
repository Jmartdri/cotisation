import '../../errors.dart';
import '../../models/journal_audit.dart';
import '../../models/versement.dart';
import '../../repositories/encaissement_repository.dart';
import '../../repositories/journal_audit_ecriture.dart';
import '../../values/date_effects.dart';
import '../../values/horloge.dart';
import '../../values/montant.dart';
import 'fifo_engine.dart';

/// Résultat visible à l'écran après encaissement : ce qui a été lettré et
/// ce qui est devenu crédit (workflow §4.2, points 2–3).
class ResultatEncaissement {
  const ResultatEncaissement({
    required this.versement,
    required this.lettres,
    required this.reliquat,
  });

  final Versement versement;
  final List<LettreFifo> lettres;
  final Montant reliquat;
}

/// Encaissement et lettrage automatique (README §3.4, D1/D11) : l'opérateur
/// saisit un montant, **le système décide** sur quels mois il s'applique.
class VersementService {
  VersementService({
    required EncaissementRepository encaissements,
    required Horloge horloge,
    required JournalAuditWriter journal,
  }) : _cash = encaissements,
       _horloge = horloge,
       _journal = journal;

  final EncaissementRepository _cash;
  final Horloge _horloge;

  /// Trace de chaque écriture (règle 31, 6.4).
  final JournalAuditWriter _journal;

  /// Déclencheur a (règle 18) : la ligne `Versement` et son lettrage FIFO
  /// forment une seule écriture logique — jamais un mois non ouvert,
  /// jamais un montant ≤ 0 (règle 14).
  Future<ResultatEncaissement> encaisser({
    required int familleId,
    required int payeurPersonneId,
    required Montant montant,
    required DateTime date,
    required int encaissePar,
    String? transactionRef,
    int? remplaceId,
  }) async {
    if (!montant.isPositive) {
      throw ValidationError(
        'Un versement est une entrée d’argent strictement positive '
        '(règle 14, reçu: ${montant.value}).',
      );
    }
    // D38 : un encaissement constaté en caisse ne peut pas porter une date
    // postérieure à aujourd'hui. Comparaison au **jour civil** près : l'heure
    // du clavier reste libre dans la journée (23 h 59 aujourd'hui = valide).
    final aujourdhui = _horloge();
    final franchitDemain = DateTime(
      date.year,
      date.month,
      date.day,
    ).isAfter(DateTime(aujourdhui.year, aujourdhui.month, aujourdhui.day));
    if (franchitDemain) {
      throw ValidationError(
        'La date du versement ne peut pas être dans le futur (D38).',
      );
    }
    final versement = Versement.encaisser(
      familleId: familleId,
      payeurPersonneId: payeurPersonneId,
      montant: montant,
      date: date,
      transactionRef: transactionRef,
      encaissePar: encaissePar,
      remplaceId: remplaceId,
    );
    final cibles = await _cash.ciblesDeFamille(familleId);
    final plan = planFifo(cibles: cibles, disponible: versement.montant);
    // Engagement M2 (6.5) : l'écriture et sa ligne d'audit partagent la
    // même transaction — crash après le point d'audit = ni versement, ni
    // lettrage, ni ligne (`enregistrerVersementEtLettrage` roule aussi).
    final ecrit = await _cash.transaction(() async {
      final ecrit = await _cash.enregistrerVersementEtLettrage(
        versement: versement,
        lettres: plan.lettres,
      );
      // Règle 31 : l'auteur est celui porté par l'écriture (encaisse_par).
      await _journal.journaliser(
        JournalAudit.tracer(
          objet: 'Versement',
          objetId: ecrit.id!,
          operation: OperationAudit.creation,
          auteur: encaissePar,
          date: dateOnly(date),
          motif:
              'Versement de ${montant.value} Ar encaissé'
              '${transactionRef == null ? '' : ' (réf. $transactionRef)'}',
        ),
      );
      return ecrit;
    });
    return ResultatEncaissement(
      versement: ecrit,
      lettres: plan.lettres,
      reliquat: plan.reliquat,
    );
  }

  /// Déclencheur b (règle 18) : branché à l'ouverture de mois par la
  /// composition. Chaque famille endettée éponge son arriéré avec le crédit
  /// disponible, versements les plus anciens d'abord. FIFO oblige, un mois
  /// qui s'ouvre peut réveiller l'arriéré d'une autre session : le passage
  /// est donc familial, pas limité au mois qui vient de naître.
  Future<void> imputerCredit() async {
    final date = _horloge();
    for (final familleId in await _cash.famillesImputables()) {
      await imputerCreditDeFamille(familleId, date);
    }
  }

  /// Version ciblée (6.7, E3) : imputer le crédit d'**une** famille —
  /// branchée par la réconciliation des lignes, dans la transaction du
  /// déclencheur qui vient de créer des dettes.
  Future<void> imputerCreditDeFamille(int familleId, DateTime date) =>
      _lettrer(familleId, date);

  /// Contre-passation (4.2) : après annulation d'une écriture, le lettrage
  /// n'a plus de raison d'être historique — on remet à plat et on rejoue
  /// le FIFO canonique de tous les versements encore valides.
  Future<void> replayFifo(int familleId) async {
    await _cash.annulerLettragesDeFamille(familleId);
    await _lettrer(familleId, _horloge());
  }

  Future<void> _lettrer(int familleId, DateTime date) async {
    // D29 (4.2) : le total imputable est plafonné au crédit disponible,
    // remboursements déduits — la vue `solde_famille` est le plafond exact.
    final plafond = await _cash.soldeFamille(familleId);
    if (plafond <= 0) return;
    final resultat = lettrerFamille(
      versements: await _cash.versementsImputables(familleId),
      cibles: await _cash.ciblesDeFamille(familleId),
      plafond: Montant.derive(plafond),
    );
    if (resultat.lettresParVersement.isEmpty) return;
    await _cash.appliquerLettrage(
      lettresParVersement: resultat.lettresParVersement,
      date: date,
    );
  }
}
