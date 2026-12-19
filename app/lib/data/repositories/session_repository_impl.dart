import 'package:drift/drift.dart';

import '../../domain/models/session.dart';
import '../../domain/models/session_mois.dart';
import '../../domain/repositories/session_repository.dart';
import '../../domain/values/horloge.dart';
import '../../domain/values/statuts.dart';
// `SessionMois` désigne la TABLE drift ; l'entité domaine est seule visible ici.
import '../datasources/database.dart' hide SessionMois;

class SessionRepositoryImpl implements SessionRepository {
  SessionRepositoryImpl(this._db, {Horloge? horloge})
    : _horloge = horloge ?? DateTime.now;

  final AppDatabase _db;

  /// Horloge injectée : la liste des mois « en attente » doit se juger à la
  /// même date que l'automate (jamais l'heure système en dur), sinon la carte
  /// « en attente » contredit l'état réellement facturé.
  final Horloge _horloge;

  @override
  Future<int> inserer(Session session) =>
      _db.into(_db.sessions).insert(_companion(session));

  @override
  Future<void> maj(Session session) async {
    final id = session.id;
    if (id == null) {
      throw ArgumentError('maj exige une session persistée (id null).');
    }
    await (_db.update(
      _db.sessions,
    )..where((t) => t.id.equals(id))).write(_companion(session));
  }

  @override
  Future<Session?> parId(int id) async {
    final row = await (_db.select(
      _db.sessions,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : _toDomain(row);
  }

  @override
  Future<List<Session>> chevauchant(
    DateTime debut,
    DateTime fin, {
    int? excludeId,
  }) async {
    final q = _db.select(_db.sessions)
      ..where(
        (t) =>
            t.statut.equalsValue(StatutSession.brouillon).not() &
            t.dateDebut.isSmallerOrEqualValue(fin) &
            t.dateFin.isBiggerOrEqualValue(debut),
      );
    if (excludeId != null) {
      q.where((t) => t.id.equals(excludeId).not());
    }
    return (await q.get()).map(_toDomain).toList(growable: false);
  }

  @override
  Future<void> syncEcheancier(int sessionId, DateTime dateDebut, int nbMois) =>
      _db.transaction(() async {
        final existants = {
          for (final r in await (_db.select(
            _db.sessionMois,
          )..where((t) => t.sessionId.equals(sessionId))).get())
            r.sequence: r,
        };
        for (var seq = 1; seq <= nbMois; seq++) {
          final debut = DateTime(dateDebut.year, dateDebut.month + seq - 1);
          final mois = SessionMois.creer(
            sessionId: sessionId,
            sequence: seq,
            debut: debut,
          );
          final existant = existants[seq];
          if (existant == null) {
            await _db
                .into(_db.sessionMois)
                .insert(
                  SessionMoisCompanion.insert(
                    sessionId: sessionId,
                    sequence: seq,
                    mois: mois.mois,
                    debut: mois.debut,
                    fin: mois.fin,
                    statut: mois.statut,
                  ),
                );
          } else {
            await (_db.update(
              _db.sessionMois,
            )..where((t) => t.id.equals(existant.id))).write(
              SessionMoisCompanion(
                mois: Value(mois.mois),
                debut: Value(mois.debut),
                fin: Value(mois.fin),
                statut: const Value(StatutSessionMois.aVenir),
                ouvertLe: const Value(null),
              ),
            );
          }
        }
        // Surplus : légal uniquement car la session est brouillon (trigger).
        await (_db.delete(_db.sessionMois)..where(
              (t) =>
                  t.sessionId.equals(sessionId) &
                  t.sequence.isBiggerThanValue(nbMois),
            ))
            .go();
      });

  @override
  Future<List<SessionMois>> moisDe(int sessionId) async {
    final q = _db.select(_db.sessionMois)
      ..where((t) => t.sessionId.equals(sessionId))
      ..orderBy([(t) => OrderingTerm.asc(t.sequence)]);
    return (await q.get()).map(_moisToDomain).toList(growable: false);
  }

  @override
  Stream<List<SessionMois>> watchMoisDe(int sessionId) {
    final q = _db.select(_db.sessionMois)
      ..where((t) => t.sessionId.equals(sessionId))
      ..orderBy([(t) => OrderingTerm.asc(t.sequence)]);
    return q.watch().map(
      (rows) => rows.map(_moisToDomain).toList(growable: false),
    );
  }

  @override
  Future<void> majMois(SessionMois mois) async {
    final id = mois.id;
    if (id == null) {
      throw ArgumentError('majMois exige un mois persisté (id null).');
    }
    await (_db.update(_db.sessionMois)..where((t) => t.id.equals(id))).write(
      SessionMoisCompanion(
        debut: Value(mois.debut),
        fin: Value(mois.fin),
        statut: Value(mois.statut),
        ouvertLe: Value(mois.ouvertLe),
      ),
    );
  }

  @override
  Future<void> cloturerSessionsEchues(DateTime maintenant) async {
    final echues =
        await (_db.select(_db.sessions)..where(
              (t) =>
                  t.statut.equalsValue(StatutSession.active) &
                  t.dateFin.isSmallerOrEqualValue(
                    DateTime(maintenant.year, maintenant.month, maintenant.day),
                  ),
            ))
            .get();
    for (final row in echues) {
      await (_db.update(_db.sessions)..where((t) => t.id.equals(row.id))).write(
        SessionsCompanion(statut: Value(StatutSession.cloturee)),
      );
    }
  }

  @override
  Stream<List<SessionMois>> watchMoisEnRetard() {
    final q =
        _db.select(_db.sessionMois).join([
            innerJoin(
              _db.sessions,
              _db.sessions.id.equalsExp(_db.sessionMois.sessionId),
            ),
          ])
          ..where(
            _db.sessions.statut.equalsValue(StatutSession.active) &
                _db.sessionMois.statut.equalsValue(StatutSessionMois.aVenir) &
                _db.sessionMois.debut.isSmallerOrEqualValue(_aujourdhui()),
          )
          ..orderBy([OrderingTerm.asc(_db.sessionMois.debut)]);
    return q.watch().map(
      (rows) =>
          rows.map((r) => _moisToDomain(r.readTable(_db.sessionMois))).toList(),
    );
  }

  DateTime _aujourdhui() {
    final n = _horloge();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  Future<List<Session>> tout() async {
    final q = _db.select(_db.sessions)
      ..orderBy([(t) => OrderingTerm.asc(t.dateDebut)]);
    return (await q.get()).map(_toDomain).toList(growable: false);
  }

  @override
  Stream<List<Session>> watchTout() {
    final q = _db.select(_db.sessions)
      ..orderBy([(t) => OrderingTerm.asc(t.dateDebut)]);
    return q.watch().map((rows) => rows.map(_toDomain).toList(growable: false));
  }

  SessionsCompanion _companion(Session s) => SessionsCompanion(
    libelle: Value(s.libelle),
    dateDebut: Value(s.dateDebut),
    dateFin: Value(s.dateFin),
    nbMois: Value(s.nbMois),
    statut: Value(s.statut),
  );

  Session _toDomain(SessionRow row) => Session(
    id: row.id,
    libelle: row.libelle,
    dateDebut: row.dateDebut,
    dateFin: row.dateFin,
    nbMois: row.nbMois,
    statut: row.statut,
  );

  SessionMois _moisToDomain(SessionMoisRow row) => SessionMois(
    id: row.id,
    sessionId: row.sessionId,
    sequence: row.sequence,
    mois: row.mois,
    debut: row.debut,
    fin: row.fin,
    statut: row.statut,
    ouvertLe: row.ouvertLe,
  );

  @override
  Future<int> nbAdhesionsDe(int sessionId) async => (await (_db.select(
    _db.adhesionCotisations,
  )..where((t) => t.sessionId.equals(sessionId))).get()).length;

  @override
  Future<void> supprimerBrouillon(int sessionId) => _db.transaction(() async {
    // Ordre imposé par les FK restrict ; les triggers n'autorisent ces
    // DELETE que tant que la session est brouillon.
    await (_db.delete(
      _db.baremes,
    )..where((t) => t.sessionId.equals(sessionId))).go();
    await (_db.delete(
      _db.sessionMois,
    )..where((t) => t.sessionId.equals(sessionId))).go();
    await (_db.delete(_db.sessions)..where((t) => t.id.equals(sessionId))).go();
  });
}
