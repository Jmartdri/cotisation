import 'package:drift/drift.dart';

import '../../domain/models/ajustement_obligation.dart';
import '../../domain/repositories/ajustement_repository.dart';
import '../../domain/values/statuts.dart';
import '../datasources/database.dart';

/// Implémentation Drift du port des ajustements.
class AjustementRepositoryImpl implements AjustementRepository {
  AjustementRepositoryImpl(this._db);

  final AppDatabase _db;

  @override
  Future<ObligationAjustable?> obligationAjustable(int id) async {
    final row = await _db
        .customSelect(
          '''
      SELECT od.id, od.famille_id, od.montant_due, od.total_ajustements,
             od.total_lignes, od.montant_paye, od.statut, sm.session_id
      FROM obligation_detail od
      JOIN session_mois sm ON sm.id = od.session_mois_id
      WHERE od.id = ?
      ''',
          variables: [Variable<int>(id)],
          readsFrom: {
            _db.obligationMensuelles,
            _db.sessionMois,
            _db.obligationLignes,
          },
        )
        .getSingleOrNull();
    if (row == null) return null;
    return ObligationAjustable(
      id: row.read<int>('id'),
      familleId: row.read<int>('famille_id'),
      sessionId: row.read<int>('session_id'),
      montantDue: row.read<int>('montant_due'),
      totalAjustements: row.read<int>('total_ajustements'),
      montantPaye: row.read<int>('montant_paye'),
      statut: StatutObligation.values.byName(row.read<String>('statut')),
      totalLignes: row.read<int>('total_lignes'),
    );
  }

  @override
  Future<List<LettreObligation>> lettresValidesDeObligation(int id) async {
    final rows = await _db
        .customSelect(
          '''
      SELECT id, versement_id, montant, seq_fifo, date
      FROM imputations
      WHERE obligation_id = ? AND statut = ?
      ORDER BY date DESC, id DESC
      ''',
          variables: [
            Variable<int>(id),
            Variable<String>(StatutImputation.valide.name),
          ],
          readsFrom: {_db.imputations},
        )
        .get();
    return [
      for (final r in rows)
        LettreObligation(
          id: r.read<int>('id'),
          versementId: r.read<int>('versement_id'),
          montant: r.read<int>('montant'),
          seqFifo: r.read<int>('seq_fifo'),
          date: r.read<DateTime>('date'),
        ),
    ];
  }

  @override
  Future<int> insererAjustement(AjustementObligation ajustement) => _db
      .into(_db.ajustementsObligations)
      .insert(
        AjustementsObligationsCompanion.insert(
          obligationId: ajustement.obligationId,
          montant: ajustement.montant.value,
          motif: ajustement.motif,
          date: ajustement.date,
          auteur: ajustement.auteur,
          decaissementId: Value(ajustement.decaissementId),
          statut: ajustement.statut,
        ),
      );

  @override
  Future<void> lierDecaissement({
    required int ajustementId,
    required int decaissementId,
  }) =>
      (_db.update(
        _db.ajustementsObligations,
      )..where((t) => t.id.equals(ajustementId))).write(
        AjustementsObligationsCompanion(decaissementId: Value(decaissementId)),
      );

  @override
  Future<void> annulerLettres(List<int> lettreIds) async {
    for (final id in lettreIds) {
      await (_db.update(_db.imputations)..where((t) => t.id.equals(id))).write(
        const ImputationsCompanion(statut: Value(StatutImputation.annulee)),
      );
    }
  }

  @override
  Future<void> insererLettre({
    required int versementId,
    required int obligationId,
    required int montant,
    required int seqFifo,
    required DateTime date,
  }) => _db
      .into(_db.imputations)
      .insert(
        ImputationsCompanion.insert(
          versementId: versementId,
          obligationId: obligationId,
          montant: montant,
          seqFifo: seqFifo,
          date: date,
          statut: StatutImputation.valide,
        ),
      );

  @override
  Future<void> majObligation({
    required int obligationId,
    required int montantPaye,
    required StatutObligation statut,
  }) =>
      (_db.update(
        _db.obligationMensuelles,
      )..where((t) => t.id.equals(obligationId))).write(
        ObligationMensuellesCompanion(
          montantPaye: Value(montantPaye),
          statut: Value(statut),
        ),
      );

  @override
  Future<T> transaction<T>(Future<T> Function() action) =>
      _db.transaction(action);
}
