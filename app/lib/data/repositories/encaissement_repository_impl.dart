import 'package:drift/drift.dart';

import '../../domain/models/imputation.dart';
import '../../domain/models/obligation_mensuelle.dart';
import '../../domain/models/versement.dart';
import '../../domain/repositories/encaissement_repository.dart';
import '../../domain/services/financial/fifo_engine.dart';
import '../../domain/values/motifs.dart';
import '../../domain/values/montant.dart';
import '../../domain/values/statuts.dart';
import '../datasources/database.dart';

/// Implémentation Drift du port de caisse. Les statuts sont stockés par
/// leur nom d'enum (`_EnumText.toSql`) : les requêtes lient `.name`, jamais
/// de chaînes recopiées à la main.
class EncaissementRepositoryImpl implements EncaissementRepository {
  EncaissementRepositoryImpl(this._db);

  final AppDatabase _db;

  static const _valide = StatutEcriture.valide;

  @override
  Future<List<CibleFifo>> ciblesDeFamille(int familleId) async {
    final rows = await _db
        .customSelect(
          '''
      SELECT od.id, od.mois_debut, od.du_net, od.montant_paye,
             sm.statut AS mois_statut
      FROM obligation_detail od
      JOIN session_mois sm ON sm.id = od.session_mois_id
      WHERE od.famille_id = ?
        AND od.statut IN (?, ?)
      ORDER BY od.mois_debut ASC, od.id ASC
      ''',
          variables: [
            Variable<int>(familleId),
            Variable<String>(StatutObligation.enAttente.name),
            Variable<String>(StatutObligation.partiel.name),
          ],
          readsFrom: {
            _db.obligationMensuelles,
            _db.sessionMois,
            _db.obligationLignes,
          },
        )
        .get();
    return [
      for (final r in rows)
        CibleFifo(
          obligationId: r.read<int>('id'),
          moisDebut: r.read<DateTime>('mois_debut'),
          duNet: Montant.derive(r.read<int>('du_net')),
          paye: Montant.derive(r.read<int>('montant_paye')),
          moisOuvert:
              r.read<String>('mois_statut') == StatutSessionMois.ouvert.name,
        ),
    ];
  }

  @override
  Future<List<VersementFifo>> versementsImputables(int familleId) async {
    final rows = await _db
        .customSelect(
          '''
      SELECT ve.id, ve.date,
             ve.montant - COALESCE(
               (SELECT SUM(im.montant) FROM imputations im
                WHERE im.versement_id = ve.id AND im.statut = ?), 0
             ) AS restant,
             COALESCE(
               (SELECT COUNT(*) FROM imputations im
                WHERE im.versement_id = ve.id AND im.statut = ?), 0
             ) AS seq_courant
      FROM versements ve
      WHERE ve.famille_id = ? AND ve.statut = ?
      ORDER BY ve.date ASC, ve.id ASC
      ''',
          variables: [
            Variable<String>(StatutImputation.valide.name),
            Variable<String>(StatutImputation.valide.name),
            Variable<int>(familleId),
            Variable<String>(_valide.name),
          ],
          readsFrom: {_db.versements, _db.imputations},
        )
        .get();
    return [
      for (final r in rows)
        if (r.read<int>('restant') > 0)
          VersementFifo(
            versementId: r.read<int>('id'),
            date: r.read<DateTime>('date'),
            restant: Montant.derive(r.read<int>('restant')),
            seqCourant: r.read<int>('seq_courant'),
          ),
    ];
  }

  @override
  Future<Set<int>> famillesImputables() async {
    final rows = await _db
        .customSelect(
          '''
      SELECT DISTINCT ve.famille_id AS famille_id
      FROM versements ve
      WHERE ve.statut = ?
        AND ve.montant - COALESCE(
          (SELECT SUM(im.montant) FROM imputations im
           WHERE im.versement_id = ve.id AND im.statut = ?), 0
        ) > 0
        AND EXISTS (
          SELECT 1 FROM obligation_detail od
          JOIN session_mois sm ON sm.id = od.session_mois_id
          WHERE od.famille_id = ve.famille_id
            AND od.statut IN (?, ?) AND sm.statut = ?
        )
      ''',
          variables: [
            Variable<String>(_valide.name),
            Variable<String>(StatutImputation.valide.name),
            Variable<String>(StatutObligation.enAttente.name),
            Variable<String>(StatutObligation.partiel.name),
            Variable<String>(StatutSessionMois.ouvert.name),
          ],
          readsFrom: {
            _db.versements,
            _db.imputations,
            _db.obligationMensuelles,
            _db.sessionMois,
          },
        )
        .get();
    return {for (final r in rows) r.read<int>('famille_id')};
  }

  @override
  Future<Versement> enregistrerVersementEtLettrage({
    required Versement versement,
    required List<LettreFifo> lettres,
  }) => _db.transaction(() async {
    final id = await _db
        .into(_db.versements)
        .insert(
          VersementsCompanion.insert(
            familleId: versement.familleId,
            payeurPersonneId: versement.payeurPersonneId,
            montant: versement.montant.value,
            date: versement.date,
            transactionRef: Value(versement.transactionRef),
            encaissePar: versement.encaissePar,
            statut: versement.statut,
            remplaceId: Value(versement.remplaceId),
          ),
        );
    for (final l in lettres) {
      await _insererLettre(id, l, versement.date);
    }
    await _majObligations(lettres);
    return Versement(
      id: id,
      familleId: versement.familleId,
      payeurPersonneId: versement.payeurPersonneId,
      montant: versement.montant,
      date: versement.date,
      transactionRef: versement.transactionRef,
      encaissePar: versement.encaissePar,
      statut: versement.statut,
      remplaceId: versement.remplaceId,
    );
  });

  @override
  Future<void> appliquerLettrage({
    required Map<int, List<LettreFifo>> lettresParVersement,
    required DateTime date,
  }) => _db.transaction(() async {
    final toutes = <LettreFifo>[];
    for (final entry in lettresParVersement.entries) {
      for (final l in entry.value) {
        await _insererLettre(entry.key, l, date);
        toutes.add(l);
      }
    }
    await _majObligations(toutes);
  });

  @override
  Future<void> annulerLettragesDeFamille(int familleId) =>
      _db.transaction(() async {
        await _db.customStatement(
          '''
          UPDATE imputations SET statut = ?
          WHERE statut = ? AND versement_id IN (
            SELECT id FROM versements WHERE famille_id = ?
          )
          ''',
          [
            StatutImputation.annulee.name,
            StatutImputation.valide.name,
            familleId,
          ],
        );
        // Les dettes non annulées repartent de zéro : le rejeu relettrera
        // intégralement, dans l'ordre FIFO canonique.
        await _db.customStatement(
          '''
          UPDATE obligation_mensuelles
          SET montant_paye = 0, statut = ?
          WHERE statut IN (?, ?, ?) AND id IN (
            SELECT od.id FROM obligation_detail od
            WHERE od.famille_id = ?
          )
          ''',
          [
            StatutObligation.enAttente.name,
            StatutObligation.enAttente.name,
            StatutObligation.partiel.name,
            StatutObligation.solde.name,
            familleId,
          ],
        );
      });

  @override
  Future<int> soldeFamille(int familleId) async {
    final row = await _db
        .customSelect(
          'SELECT credit FROM solde_famille WHERE famille_id = ?',
          variables: [Variable<int>(familleId)],
          readsFrom: {
            _db.familles,
            _db.versements,
            _db.imputations,
            _db.decaissements,
          },
        )
        .getSingle();
    return row.read<int>('credit');
  }

  @override
  Stream<int> watchSoldeFamille(int familleId) =>
      _db.watchSoldeFamille(familleId);

  @override
  Stream<List<Imputation>> watchImputations(int obligationId) {
    final q = _db.select(_db.imputations)
      ..where((t) => t.obligationId.equals(obligationId))
      ..orderBy([(t) => OrderingTerm.asc(t.seqFifo)]);
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          Imputation(
            id: r.id,
            versementId: r.versementId,
            obligationId: r.obligationId,
            montant: Montant.derive(r.montant),
            seqFifo: r.seqFifo,
            date: r.date,
            statut: r.statut,
          ),
      ],
    );
  }

  @override
  Future<T> transaction<T>(Future<T> Function() action) =>
      _db.transaction(action);

  @override
  Future<Versement?> versementParId(int id) async {
    final row = await (_db.select(
      _db.versements,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    return Versement(
      id: row.id,
      familleId: row.familleId,
      payeurPersonneId: row.payeurPersonneId,
      montant: Montant.derive(row.montant),
      date: row.date,
      transactionRef: row.transactionRef,
      encaissePar: row.encaissePar,
      statut: row.statut,
      remplaceId: row.remplaceId,
    );
  }

  @override
  Future<Versement> insererVersementSansLettrage(Versement versement) =>
      _db.transaction(() async {
        final id = await _db
            .into(_db.versements)
            .insert(
              VersementsCompanion.insert(
                familleId: versement.familleId,
                payeurPersonneId: versement.payeurPersonneId,
                montant: versement.montant.value,
                date: versement.date,
                transactionRef: Value(versement.transactionRef),
                encaissePar: versement.encaissePar,
                statut: versement.statut,
                remplaceId: Value(versement.remplaceId),
              ),
            );
        return Versement(
          id: id,
          familleId: versement.familleId,
          payeurPersonneId: versement.payeurPersonneId,
          montant: versement.montant,
          date: versement.date,
          transactionRef: versement.transactionRef,
          encaissePar: versement.encaissePar,
          statut: versement.statut,
          remplaceId: versement.remplaceId,
        );
      });

  @override
  Future<void> annulerVersementEcriture(int versementId) =>
      (_db.update(
        _db.versements,
      )..where((t) => t.id.equals(versementId))).write(
        const VersementsCompanion(statut: Value(StatutEcriture.annule)),
      );

  @override
  Future<int> totalVersementsValides(int familleId) => _somme(
    '''
    SELECT COALESCE(SUM(montant), 0) AS n FROM versements
    WHERE famille_id = ? AND statut = ?
    ''',
    [Variable<int>(familleId), Variable<String>(_valide.name)],
  );

  @override
  Future<int> lettresValidesDeVersement(int versementId) => _somme(
    '''
    SELECT COALESCE(SUM(im.montant), 0) AS n
    FROM imputations im
    JOIN versements ve ON ve.id = im.versement_id
    WHERE im.versement_id = ? AND im.statut = ? AND ve.statut = ?
    ''',
    [
      Variable<int>(versementId),
      Variable<String>(StatutImputation.valide.name),
      Variable<String>(_valide.name),
    ],
  );

  @override
  Future<int> totalRemboursements(int familleId) => _somme(
    '''
    SELECT COALESCE(SUM(montant), 0) AS n FROM decaissements
    WHERE famille_id = ? AND statut = ? AND motif IN (?, ?)
    ''',
    [
      Variable<int>(familleId),
      Variable<String>(_valide.name),
      Variable<String>(MotifDecaissement.rembourseCredit.name),
      Variable<String>(MotifDecaissement.rembourseCotisation.name),
    ],
  );

  Future<int> _somme(String sql, List<Variable> variables) async {
    final row = await _db.customSelect(sql, variables: variables).getSingle();
    return row.read<int>('n');
  }

  Future<void> _insererLettre(int versementId, LettreFifo l, DateTime date) =>
      _db
          .into(_db.imputations)
          .insert(
            ImputationsCompanion.insert(
              versementId: versementId,
              obligationId: l.obligationId,
              montant: l.montant.value,
              seqFifo: l.seqFifo,
              date: date,
              statut: StatutImputation.valide,
            ),
          );

  /// `montant_paye` et statut recalculés via le modèle (garde de surpaiement
  /// incluse) ; le dû net vient de la vue, jamais d'un total stocké.
  Future<void> _majObligations(List<LettreFifo> lettres) async {
    final parObligation = <int, int>{};
    for (final l in lettres) {
      parObligation.update(
        l.obligationId,
        (total) => total + l.montant.value,
        ifAbsent: () => l.montant.value,
      );
    }
    for (final entry in parObligation.entries) {
      final obligation = await _obligationParDetail(entry.key);
      final maj = obligation.avecPaiement(Montant.derive(entry.value));
      await (_db.update(
        _db.obligationMensuelles,
      )..where((t) => t.id.equals(entry.key))).write(
        ObligationMensuellesCompanion(
          montantPaye: Value(maj.montantPaye.value),
          statut: Value(maj.statut),
        ),
      );
    }
  }

  Future<ObligationMensuelle> _obligationParDetail(int id) async {
    final row = await _db
        .customSelect(
          'SELECT * FROM obligation_detail WHERE id = ?',
          variables: [Variable<int>(id)],
        )
        .getSingle();
    return ObligationMensuelle(
      id: row.read<int>('id'),
      adhesionCotisationId: row.read<int>('adhesion_cotisation_id'),
      sessionMoisId: row.read<int>('session_mois_id'),
      baremeId: row.read<int>('bareme_id'),
      effectif: row.read<int>('effectif'),
      montantDue: Montant.derive(row.read<int>('montant_due')),
      montantPaye: Montant.derive(row.read<int>('montant_paye')),
      totalAjustements: Montant.derive(row.read<int>('total_ajustements')),
      statut: StatutObligation.values.byName(row.read<String>('statut')),
      totalLignes: Montant.derive(row.read<int>('total_lignes')),
    );
  }
}
