import '../../data/datasources/database.dart';
import '../../data/datasources/drift_variable.dart';
import '../../data/repositories/bareme_repository_impl.dart';
import '../../data/repositories/encaissement_repository_impl.dart';
import '../../data/repositories/journal_audit_ecriture_impl.dart';
import '../errors.dart';
import '../models/bareme.dart';
import '../models/journal_audit.dart';
import '../values/date_effects.dart';
import '../values/statuts.dart';
import 'financial/versement_service.dart';

/// Lot 6.7 (E2/E3/E5) — réconciliation des lignes de facture.
///
/// Le modèle : une facture = une famille pour un mois ; une ligne = une
/// personne membre CE mois-là, au tarif du mois. Le dû vit dans les lignes ;
/// la facture n'est que l'ancrage du paiement. Quand un effet daté change la
/// composition d'un mois **ouvert**, on ne réécrit rien : la réconciliation
/// crée les lignes absentes, annule celles dont la personne n'est plus là,
/// jamais de doublon actif (famille, mois, personne).
///
/// [reconcilierLignesFamille] est **nue** : elle s'appelle dans la
/// transaction du déclencheur (création de famille, inscription, ajout,
/// sortie, transfert) et ne prend JAMAIS sa propre transaction — l'audit
/// vit dans la transaction de son effet (règle 31).

/// Résultat du mode lecture (E5) : ce que la réconciliation VA écrire.
class ApercuReconciliation {
  const ApercuReconciliation({
    required this.nbMois,
    required this.premier,
    required this.dernier,
    required this.totalBrut,
  });

  /// Nombre de mois qui recevront au moins une ligne nouvelle.
  final int nbMois;
  final DateTime premier;
  final DateTime dernier;

  /// Somme des lignes nouvelles (avant l'imputation du crédit existant).
  final int totalBrut;
}

/// Résultat de l'écriture : les mêmes champs lus/après, plus les compteurs.
class ResultatReconciliation {
  const ResultatReconciliation({
    required this.nbMois,
    required this.premier,
    required this.dernier,
    required this.totalBrut,
    required this.lignesCrees,
    required this.lignesAnnulees,
  });

  final int nbMois;
  final DateTime premier;
  final DateTime dernier;
  final int totalBrut;
  final int lignesCrees;
  final int lignesAnnulees;
}

/// Un mois ouvert inspecté pour une famille : sa facture (résolue, jamais
/// dupliquée), ses têtes du mois, ses lignes actuelles.
class _PlanMois {
  _PlanMois({
    required this.moisId,
    required this.premier,
    this.factureId,
    required this.tetes,
    required this.lignesActives,
  });

  final int moisId;
  final DateTime premier;
  int? factureId;
  final List<int> tetes;
  final List<({int id, int? membreId})> lignesActives;

  /// Têtes sans ligne active : la ligne de ce mois est à créer. Une ligne
  /// annulée ne compte pas — une réentrée la RECREE (la trace survit).
  List<int> get aCreer => [
    for (final p in tetes)
      if (!lignesActives.any((l) => l.membreId == p)) p,
  ];

  /// Lignes actives d'une personne qui n'est plus tête ce mois : à annuler.
  /// Les lignes anonymes (membreId null, issues de la migration) ne bougent
  /// jamais ici — leur personne est inconnue par construction.
  List<({int id, int? membreId})> get aAnnuler => [
    for (final l in lignesActives)
      if (l.membreId != null && !tetes.contains(l.membreId)) l,
  ];
}

/// Mode lecture pour une famille **qui n'existe pas encore** (feuille de
/// création, E5) : sans adhésion en base, [apercuReconciliation] n'aurait
/// rien à lire. Le moteur du rattrapage est le même — chaque mois **ouvert**
/// de la fenêtre reçoit une ligne par tête, jamais une estimation peinte.
Future<ApercuReconciliation> apercuRattrapageNouvelleFamille(
  AppDatabase db, {
  required int sessionId,
  required DateTime depuisMois,
  required DateTime aujourdhui,
  required int tetes,
}) async {
  final baremes = BaremeRepositoryImpl(db);
  final tarifs = <DateTime, Future<Bareme?>>{};
  var nbMois = 0, totalBrut = 0;
  DateTime? premier, dernier;
  final mois = await db
      .customSelect(
        '''SELECT debut FROM session_mois
       WHERE session_id = ? AND statut = ? AND debut >= ? AND debut <= ?
       ORDER BY debut''',
        variables: [
          DriftVariable.sqlInt(sessionId),
          DriftVariable.sqlString(StatutSessionMois.ouvert.name),
          DriftVariable.sqlDateTime(premierDuMois(depuisMois)),
          DriftVariable.sqlDateTime(premierDuMois(aujourdhui)),
        ],
      )
      .get();
  for (final m in mois) {
    final debut = m.read<DateTime>('debut');
    final tarif = await _tarifAu(
      tarifs,
      baremes,
      sessionId: sessionId,
      premier: debut,
    );
    if (tarif == null) continue;
    nbMois += 1;
    totalBrut += tarif.montant.value * tetes;
    premier ??= debut;
    dernier = debut;
  }
  return ApercuReconciliation(
    nbMois: nbMois,
    premier: premier ?? premierDuMois(aujourdhui),
    dernier: dernier ?? premierDuMois(aujourdhui),
    totalBrut: totalBrut,
  );
}

/// Mode lecture : calcule exactement ce que [reconcilierLignesFamille]
/// écrirait, sans écrire. [familleId] `null` = toutes les familles actives
/// de la session (aperçu global).
Future<ApercuReconciliation> apercuReconciliation(
  AppDatabase db, {
  required int sessionId,
  int? familleId,
  required DateTime depuisMois,
  required DateTime aujourdhui,
}) async {
  final baremes = BaremeRepositoryImpl(db);
  final familles = familleId != null
      ? [familleId]
      : [
          for (final r
              in await db
                  .customSelect(
                    '''SELECT DISTINCT ac.famille_id AS f FROM adhesion_cotisations ac
                 WHERE ac.session_id = ? AND ac.statut = 'active' ''',
                    variables: [DriftVariable.sqlInt(sessionId)],
                  )
                  .get())
            r.read<int>('f'),
        ];
  var nbMois = 0, totalBrut = 0;
  DateTime? premier, dernier;
  for (final f in familles) {
    if (await _adhesionResolution(db, familleId: f, sessionId: sessionId) ==
        null) {
      continue;
    }
    final tarifs = <DateTime, Future<Bareme?>>{};
    for (final plan in await _plans(
      db,
      sessionId: sessionId,
      familleId: f,
      depuisMois: depuisMois,
      aujourdhui: aujourdhui,
    )) {
      if (plan.aCreer.isEmpty) continue;
      final tarif = await _tarifAu(
        tarifs,
        baremes,
        sessionId: sessionId,
        premier: plan.premier,
      );
      if (tarif == null) continue;
      nbMois += 1;
      totalBrut += tarif.montant.value * plan.aCreer.length;
      premier ??= plan.premier;
      dernier = plan.premier;
    }
  }
  return ApercuReconciliation(
    nbMois: nbMois,
    premier: premier ?? premierDuMois(aujourdhui),
    dernier: dernier ?? premierDuMois(aujourdhui),
    totalBrut: totalBrut,
  );
}

/// Écriture nue : par mois ouvert de `premierDuMois(depuisMois)` à
/// [aujourdhui], crée les lignes absentes et annule les lignes des partants,
/// puis impute le crédit familial (E3) et trace **une** ligne d'audit
/// résumée. Sans adhésion de la famille dans la session, no-op silencieux.
Future<ResultatReconciliation> reconcilierLignesFamille(
  AppDatabase db,
  int sessionId,
  int familleId,
  DateTime depuisMois,
  DateTime aujourdhui,
) async {
  // Une session inconnue du moteur est une erreur d'appel : levée avant
  // toute écriture, elle roule aussi la participation du déclencheur.
  final session = await db
      .customSelect(
        'SELECT id FROM sessions WHERE id = ?',
        variables: [DriftVariable.sqlInt(sessionId)],
      )
      .get();
  if (session.isEmpty) {
    throw ValidationError('Session introuvable (id: $sessionId).');
  }
  final zero = ResultatReconciliation(
    nbMois: 0,
    premier: premierDuMois(aujourdhui),
    dernier: premierDuMois(aujourdhui),
    totalBrut: 0,
    lignesCrees: 0,
    lignesAnnulees: 0,
  );
  final adhesionId = await _adhesionResolution(
    db,
    familleId: familleId,
    sessionId: sessionId,
  );
  if (adhesionId == null) return zero;

  final nom =
      (await db
              .customSelect(
                'SELECT nom FROM familles WHERE id = ?',
                variables: [DriftVariable.sqlInt(familleId)],
              )
              .get())
          .single
          .read<String>('nom');

  final baremes = BaremeRepositoryImpl(db);
  final tarifs = <DateTime, Future<Bareme?>>{};
  var lignesCrees = 0,
      lignesAnnulees = 0,
      nbMois = 0,
      totalBrut = 0,
      surplus = false;
  DateTime? premierTouche, dernierTouche, premierRattrapage, dernierRattrapage;

  for (final plan in await _plans(
    db,
    sessionId: sessionId,
    familleId: familleId,
    depuisMois: depuisMois,
    aujourdhui: aujourdhui,
  )) {
    final aCreer = plan.aCreer, aAnnuler = plan.aAnnuler;
    if (aCreer.isEmpty && aAnnuler.isEmpty) continue;
    premierTouche ??= plan.premier;
    dernierTouche = plan.premier;

    Bareme? tarif;
    if (aCreer.isNotEmpty) {
      tarif = await _tarifAu(
        tarifs,
        baremes,
        sessionId: sessionId,
        premier: plan.premier,
      );
      // Comme l'ouverture : un mois sans tarif est un moisSansTarif, jamais
      // une facture inventée au tarif d'un autre mois.
      if (tarif != null) {
        plan.factureId ??= await _creerFacture(
          db,
          plan: plan,
          adhesionId: adhesionId,
          baremeId: tarif.id!,
        );
        for (final personneId in aCreer) {
          await db
              .into(db.obligationLignes)
              .insert(
                ObligationLignesCompanion.insert(
                  obligationId: plan.factureId!,
                  membreId: DriftVariable.val(personneId),
                  montant: tarif.montant.value,
                  statut: StatutLigneObligation.active,
                  cree: aujourdhui,
                ),
              );
          lignesCrees += 1;
        }
        nbMois += 1;
        totalBrut += tarif.montant.value * aCreer.length;
        premierRattrapage ??= plan.premier;
        dernierRattrapage = plan.premier;
      }
    }
    for (final l in aAnnuler) {
      await (db.update(
        db.obligationLignes,
      )..where((t) => t.id.equals(l.id))).write(
        ObligationLignesCompanion(
          statut: DriftVariable.val(StatutLigneObligation.annulee),
        ),
      );
      lignesAnnulees += 1;
    }
    if (plan.factureId != null) {
      surplus |= await _recalculerFacture(db, plan.factureId!);
    }
  }

  if (lignesCrees + lignesAnnulees == 0) {
    return zero;
  }

  // E3 : le crédit existant s'impute aussitôt, par le FIFO existant ciblé
  // sur la famille — jamais deux fois (le solde relu borne l'imputation).
  final caisse = VersementService(
    encaissements: EncaissementRepositoryImpl(db),
    horloge: () => aujourdhui,
    journal: JournalAuditWriterDrift(db),
  );
  await caisse.imputerCreditDeFamille(familleId, aujourdhui);
  // Cas 4 (règle 25) : un mois dont les lignes annulées tombent sous le
  // payé n'est JAMAIS réécrit — le FIFO canonique est rejoué, l'excédent
  // repart en crédit (contre-passation des imputations, mécanisme existant).
  if (surplus) {
    await caisse.replayFifo(familleId);
  }

  // Règle 31 : une seule ligne résumée, dans la transaction de l'effet.
  await JournalAuditWriterDrift(db).journaliser(
    JournalAudit.tracer(
      objet: 'Famille',
      objetId: familleId,
      operation: OperationAudit.modification,
      auteur: 1,
      date: dateOnly(aujourdhui),
      motif:
          'Réconciliation $nom : $lignesCrees lignes créées, '
          '$lignesAnnulees annulées '
          '(${libelleMoisFr(premierTouche!)}–${libelleMoisFr(dernierTouche!)})',
    ),
  );

  return ResultatReconciliation(
    nbMois: nbMois,
    premier: premierRattrapage ?? premierDuMois(aujourdhui),
    dernier: dernierRattrapage ?? premierDuMois(aujourdhui),
    totalBrut: totalBrut,
    lignesCrees: lignesCrees,
    lignesAnnulees: lignesAnnulees,
  );
}

// ---------------------------------------------------------------------------
// Pièces internes — le calcul par mois est UNIQUE (apercu = écriture).
// ---------------------------------------------------------------------------

/// L'adhésion qui ancre les factures de la réconciliation : l'active si elle
/// existe, sinon la plus récente de la famille pour cette session (résiliée
/// ou sortie — annuler les lignes d'un départ daté passe par elle).
Future<int?> _adhesionResolution(
  AppDatabase db, {
  required int familleId,
  required int sessionId,
}) async {
  final rows = await db
      .customSelect(
        '''SELECT id FROM adhesion_cotisations
       WHERE famille_id = ? AND session_id = ?
       ORDER BY (statut = 'active') DESC, id DESC LIMIT 1''',
        variables: [
          DriftVariable.sqlInt(familleId),
          DriftVariable.sqlInt(sessionId),
        ],
      )
      .get();
  return rows.isEmpty ? null : rows.single.read<int>('id');
}

/// Les mois **ouverts** de la session dans la fenêtre, avec pour chacun la
/// facture de la famille (résolue, jamais dupliquée), ses têtes et ses
/// lignes actives.
Future<List<_PlanMois>> _plans(
  AppDatabase db, {
  required int sessionId,
  required int familleId,
  required DateTime depuisMois,
  required DateTime aujourdhui,
}) async {
  final mois = await db
      .customSelect(
        '''SELECT id, debut FROM session_mois
       WHERE session_id = ? AND statut = ? AND debut >= ? AND debut <= ?
       ORDER BY debut''',
        variables: [
          DriftVariable.sqlInt(sessionId),
          DriftVariable.sqlString(StatutSessionMois.ouvert.name),
          DriftVariable.sqlDateTime(premierDuMois(depuisMois)),
          DriftVariable.sqlDateTime(premierDuMois(aujourdhui)),
        ],
      )
      .get();
  final plans = <_PlanMois>[];
  for (final m in mois) {
    final premier = m.read<DateTime>('debut');
    final facture = await db
        .customSelect(
          '''SELECT o.id FROM obligation_mensuelles o
         JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
         JOIN session_mois sm ON sm.id = o.session_mois_id
         WHERE ac.famille_id = ? AND sm.debut = ?
         ORDER BY (o.statut <> 'annulee') DESC, o.id DESC LIMIT 1''',
          variables: [
            DriftVariable.sqlInt(familleId),
            DriftVariable.sqlDateTime(premier),
          ],
        )
        .get();
    final factureId = facture.isEmpty ? null : facture.single.read<int>('id');
    plans.add(
      _PlanMois(
        moisId: m.read<int>('id'),
        premier: premier,
        factureId: factureId,
        tetes: await db.tetesDuMois(familleId, premier),
        lignesActives: factureId == null
            ? const []
            : [
                for (final l
                    in await db
                        .customSelect(
                          '''SELECT id, membre_id FROM obligation_lignes
                       WHERE obligation_id = ? AND statut = 'active' ''',
                          variables: [DriftVariable.sqlInt(factureId)],
                        )
                        .get())
                  (id: l.read<int>('id'), membreId: l.read<int?>('membre_id')),
              ],
      ),
    );
  }
  return plans;
}

/// Tarif du mois : celui dont la période couvre le 1ᵉʳ, sinon le tarif
/// actif de la session. Un seul aller par mois (cache), jamais de N+1.
Future<Bareme?> _tarifAu(
  Map<DateTime, Future<Bareme?>> cache,
  BaremeRepositoryImpl baremes, {
  required int sessionId,
  required DateTime premier,
}) => cache.putIfAbsent(premier, () async {
  final applique = await baremes.appliquantAu(sessionId, premier);
  return applique ?? await baremes.actif(sessionId);
});

/// Facture inexistante pour un mois qui reçoit des lignes : elle naît avec
/// `montant_due = 0` — le dû vit dans les lignes.
Future<int> _creerFacture(
  AppDatabase db, {
  required _PlanMois plan,
  required int adhesionId,
  required int baremeId,
}) => db
    .into(db.obligationMensuelles)
    .insert(
      ObligationMensuellesCompanion.insert(
        adhesionCotisationId: adhesionId,
        sessionMoisId: plan.moisId,
        baremeId: baremeId,
        effectif: plan.tetes.length,
        montantDue: 0,
        statut: StatutObligation.enAttente,
      ),
    );

/// Après création/annulation de lignes : le statut est recalculé depuis
/// Σ lignes actives − ajustements valides. Mois sans ligne active ni
/// paiement ⇒ facture annulée. Un payé passé au-dessus du dû (cas 4) n'est
/// JAMAIS réécrit ici : la fonction le signale, et la réconciliation rejoue
/// le FIFO canonique — l'excédent repart en crédit (règle 25).
/// Rend vrai si un excédent payé a été détecté.
Future<bool> _recalculerFacture(AppDatabase db, int obligationId) async {
  final lignes = await db.sommeLignesActives(obligationId);
  final facture =
      (await db
              .customSelect(
                'SELECT montant_paye, statut FROM obligation_mensuelles WHERE id = ?',
                variables: [DriftVariable.sqlInt(obligationId)],
              )
              .get())
          .single;
  final paye = facture.read<int>('montant_paye');
  final ajustements =
      (await db
              .customSelect(
                '''SELECT COALESCE(SUM(montant), 0) AS s FROM ajustements_obligations
       WHERE obligation_id = ? AND statut = 'valide' ''',
                variables: [DriftVariable.sqlInt(obligationId)],
              )
              .get())
          .single
          .read<int>('s');
  final duNet = lignes - ajustements;
  final StatutObligation statut;
  if (lignes == 0 && paye == 0) {
    statut = StatutObligation.annulee;
  } else if (paye >= duNet) {
    statut = StatutObligation.solde;
  } else if (paye > 0) {
    statut = StatutObligation.partiel;
  } else {
    statut = StatutObligation.enAttente;
  }
  if (facture.read<String>('statut') != statut.name) {
    await (db.update(
      db.obligationMensuelles,
    )..where((t) => t.id.equals(obligationId))).write(
      ObligationMensuellesCompanion(statut: DriftVariable.val(statut)),
    );
  }
  return paye > duNet;
}
