import 'package:drift/drift.dart';

import '../../domain/models/decaissement.dart';
import '../../domain/repositories/decaissement_repository.dart';
import '../../domain/values/montant.dart';
import '../../domain/values/statuts.dart';
import '../datasources/database.dart';

/// Implémentation Drift du port des sorties de caisse.
class DecaissementRepositoryImpl implements DecaissementRepository {
  DecaissementRepositoryImpl(this._db);

  final AppDatabase _db;

  @override
  Future<Decaissement> inserer(
    Decaissement decaissement, {
    List<int> beneficiaires = const [],
  }) => _db.transaction(() async {
    final id = await _db
        .into(_db.decaissements)
        .insert(
          DecaissementsCompanion.insert(
            sessionId: decaissement.sessionId,
            familleId: decaissement.familleId,
            montant: decaissement.montant.value,
            motif: decaissement.motif,
            date: decaissement.date,
            traitePar: decaissement.traitePar,
            statut: decaissement.statut,
            remplaceId: Value(decaissement.remplaceId),
            note: Value(decaissement.note),
          ),
        );
    for (final personneId in beneficiaires.toSet()) {
      await _db
          .into(_db.decaissementBeneficiaires)
          .insert(
            DecaissementBeneficiairesCompanion.insert(
              decaissementId: id,
              personneId: personneId,
            ),
          );
    }
    return Decaissement(
      id: id,
      sessionId: decaissement.sessionId,
      familleId: decaissement.familleId,
      montant: decaissement.montant,
      motif: decaissement.motif,
      date: decaissement.date,
      traitePar: decaissement.traitePar,
      statut: decaissement.statut,
      remplaceId: decaissement.remplaceId,
      note: decaissement.note,
    );
  });

  @override
  Future<Decaissement?> parId(int id) async {
    final row = await (_db.select(
      _db.decaissements,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    return Decaissement(
      id: row.id,
      sessionId: row.sessionId,
      familleId: row.familleId,
      montant: Montant.derive(row.montant),
      motif: row.motif,
      date: row.date,
      traitePar: row.traitePar,
      statut: row.statut,
      remplaceId: row.remplaceId,
      note: row.note,
    );
  }

  @override
  Future<void> annulerEcriture(int id) =>
      (_db.update(
        _db.decaissements,
      )..where((t) => t.id.equals(id) & t.statut.equals(_valide.name))).write(
        const DecaissementsCompanion(statut: Value(StatutEcriture.annule)),
      );

  @override
  Future<void> annulerAjustementsLiees(int decaissementId) =>
      _db.customStatement(
        '''
        UPDATE ajustements_obligations SET statut = ?
        WHERE statut = ? AND decaissement_id = ?
        ''',
        [StatutEcriture.annule.name, _valide.name, decaissementId],
      );

  @override
  Future<T> transaction<T>(Future<T> Function() action) =>
      _db.transaction(action);

  static const _valide = StatutEcriture.valide;
}
