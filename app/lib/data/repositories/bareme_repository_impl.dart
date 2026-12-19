import 'package:drift/drift.dart';

import '../../domain/models/bareme.dart';
import '../../domain/repositories/bareme_repository.dart';
import '../../domain/values/montant.dart';
import '../datasources/database.dart';

class BaremeRepositoryImpl implements BaremeRepository {
  BaremeRepositoryImpl(this._db);

  final AppDatabase _db;

  @override
  Future<int> inserer(Bareme bareme) =>
      _db.into(_db.baremes).insert(_companion(bareme));

  @override
  Future<void> maj(Bareme bareme) async {
    final id = bareme.id;
    if (id == null) {
      throw ArgumentError('maj exige un barème persisté (id null).');
    }
    await (_db.update(
      _db.baremes,
    )..where((t) => t.id.equals(id))).write(_companion(bareme));
  }

  @override
  Future<int> temoin({required Bareme ancien, required Bareme nouveau}) =>
      _db.transaction(() async {
        // Ordre important : désactiver l'ancien AVANT d'insérer le nouveau,
        // sinon l'index partiel ux_bareme_actif (1 actif/session) rejette.
        final idAncien = ancien.id;
        if (idAncien == null) {
          throw ArgumentError('temoin exige un ancien barème persisté.');
        }
        await (_db.update(
          _db.baremes,
        )..where((t) => t.id.equals(idAncien))).write(
          BaremesCompanion(
            dateFin: Value(ancien.dateFin),
            actif: const Value(false),
          ),
        );
        return _db.into(_db.baremes).insert(_companion(nouveau));
      });

  @override
  Future<Bareme?> actif(int sessionId) async {
    final row =
        await (_db.select(_db.baremes)
              ..where(
                (t) => t.sessionId.equals(sessionId) & t.actif.equals(true),
              )
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _toDomain(row);
  }

  @override
  Future<Bareme?> appliquantAu(int sessionId, DateTime premierDuMois) async {
    final row =
        await (_db.select(_db.baremes)
              ..where(
                (t) =>
                    t.sessionId.equals(sessionId) &
                    t.dateDebut.isSmallerOrEqualValue(premierDuMois) &
                    (t.dateFin.isNull() |
                        t.dateFin.isBiggerOrEqualValue(premierDuMois)),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.dateDebut)])
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _toDomain(row);
  }

  @override
  Future<List<Bareme>> historique(int sessionId) async {
    final q = _db.select(_db.baremes)
      ..where((t) => t.sessionId.equals(sessionId))
      ..orderBy([(t) => OrderingTerm.asc(t.dateDebut)]);
    return (await q.get()).map(_toDomain).toList(growable: false);
  }

  @override
  Stream<List<Bareme>> watchHistorique(int sessionId) {
    final q = _db.select(_db.baremes)
      ..where((t) => t.sessionId.equals(sessionId))
      ..orderBy([(t) => OrderingTerm.asc(t.dateDebut)]);
    return q.watch().map((rows) => rows.map(_toDomain).toList(growable: false));
  }

  @override
  Stream<List<Bareme>> watchHistoriqueUtilise(int sessionId) => _db
      .customSelect(
        '''
        SELECT id, session_id, montant, date_debut, date_fin, actif
        FROM baremes
        WHERE session_id = ?
          AND (actif = 1 OR EXISTS (
            SELECT 1 FROM obligation_mensuelles o WHERE o.bareme_id = baremes.id
          ))
        ORDER BY date_debut ASC
        ''',
        variables: [Variable<int>(sessionId)],
        readsFrom: {_db.baremes, _db.obligationMensuelles},
      )
      .watch()
      .map(
        (rows) => [
          for (final r in rows)
            Bareme(
              id: r.read<int>('id'),
              sessionId: r.read<int>('session_id'),
              montant: Montant.positif(r.read<int>('montant')),
              dateDebut: r.read<DateTime>('date_debut'),
              dateFin: r.read<DateTime?>('date_fin'),
              actif: r.read<bool>('actif'),
            ),
        ],
      );

  @override
  Future<int> nbObligationsFacturees(int sessionId) async {
    final q = _db.select(_db.obligationMensuelles).join([
      innerJoin(
        _db.baremes,
        _db.baremes.id.equalsExp(_db.obligationMensuelles.baremeId),
      ),
    ])..where(_db.baremes.sessionId.equals(sessionId));
    return (await q.get()).length;
  }

  BaremesCompanion _companion(Bareme b) => BaremesCompanion.insert(
    sessionId: b.sessionId,
    montant: b.montant.value,
    dateDebut: b.dateDebut,
    dateFin: Value(b.dateFin),
    actif: Value(b.actif),
  );

  Bareme _toDomain(BaremeRow row) => Bareme(
    id: row.id,
    sessionId: row.sessionId,
    montant: Montant.positif(row.montant),
    dateDebut: row.dateDebut,
    dateFin: row.dateFin,
    actif: row.actif,
  );
}
