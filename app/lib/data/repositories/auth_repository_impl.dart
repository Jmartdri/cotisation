import 'package:drift/drift.dart';

import '../../domain/errors.dart';
import '../../domain/models/utilisateur.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/depot_utilisateurs.dart';
import '../../domain/services/auth/pin_hasher.dart';
import '../../domain/values/pin.dart';
import '../../domain/values/roles.dart';
import '../datasources/database.dart';
import '../datasources/session_stockage.dart';

/// Comptes opérateurs en SQLite (5.2) : seul le hash PBKDF2 est écrit,
/// jamais le PIN (DoD, test d'inspection base).
class DriftDepotUtilisateurs implements DepotUtilisateurs {
  DriftDepotUtilisateurs(this._db, this._hasher);

  final AppDatabase _db;
  final PinHasher _hasher;

  @override
  Future<Utilisateur> creer({
    required String nom,
    required RoleUtilisateur role,
    Pin? pin,
  }) async {
    if (pin != null) await _guarderPinLibre(pin);
    final row = await _db
        .into(_db.utilisateurs)
        .insertReturning(
          UtilisateursCompanion.insert(
            nom: nom,
            role: role,
            pinStock: Value(pin == null ? null : _hasher.hacher(pin)),
            dateCreation: DateTime.now(),
          ),
        );
    return _vers(row);
  }

  @override
  Future<void> definirPin(int utilisateurId, Pin pin) async {
    final existant = await (_db.select(
      _db.utilisateurs,
    )..where((t) => t.id.equals(utilisateurId))).getSingleOrNull();
    if (existant == null) {
      throw ValidationError('Aucun utilisateur n’a l’id $utilisateurId.');
    }
    await _guarderPinLibre(pin, exclus: utilisateurId);
    await (_db.update(_db.utilisateurs)
          ..where((t) => t.id.equals(utilisateurId)))
        .write(UtilisateursCompanion(pinStock: Value(_hasher.hacher(pin))));
  }

  @override
  Future<List<Utilisateur>> tout() async =>
      (await _db.select(_db.utilisateurs).get()).map(_vers).toList();

  @override
  Future<Utilisateur?> parId(int id) async {
    final row = await (_db.select(
      _db.utilisateurs,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : _vers(row);
  }

  /// Le login adresse une personne par son PIN seul (S27) : deux comptes
  /// partageant un PIN seraient indistinguibles — refus à la pose.
  Future<void> _guarderPinLibre(Pin pin, {int? exclus}) async {
    for (final u in await tout()) {
      if (u.id == exclus || !u.aUnPin) continue;
      final enveloppe = await _enveloppe(u.id!);
      if (_hasher.verifier(pin, enveloppe)) {
        throw PinDejaPrisError(
          'Ce PIN est déjà celui d’un autre utilisateur : chaque opérateur '
          'doit pouvoir être reconnu au PIN seul.',
        );
      }
    }
  }

  Future<String?> _enveloppe(int id) async {
    final row = await (_db.select(
      _db.utilisateurs,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row?.pinStock;
  }

  static Utilisateur _vers(UtilisateurRow row) => Utilisateur(
    id: row.id,
    nom: row.nom,
    role: row.role,
    createdAt: row.dateCreation,
    aUnPin: row.pinStock != null,
  );
}

/// Auth locale V1 : PIN haché en base, session courante dans le stockage
/// sécurisé. La V2 Supabase remplacera cette classe derrière le même port.
class DriftAuthRepository implements AuthRepository {
  DriftAuthRepository({
    required AppDatabase db,
    required DepotUtilisateurs depot,
    required SessionStockage stockage,
    required PinHasher hasher,
  }) : _db = db,
       _depot = depot,
       _stockage = stockage,
       _hasher = hasher;

  final AppDatabase _db;
  final DepotUtilisateurs _depot;
  final SessionStockage _stockage;
  final PinHasher _hasher;

  @override
  Future<Utilisateur> login(Pin pin) async {
    final rows = await _db.select(_db.utilisateurs).get();
    for (final row in rows) {
      if (_hasher.verifier(pin, row.pinStock)) {
        await _stockage.ecrire(row.id);
        return DriftDepotUtilisateurs._vers(row);
      }
    }
    // Message volontairement vague : ne dit jamais si un compte existe.
    throw const PinIncorrectError('PIN incorrect.');
  }

  @override
  Future<void> logout() => _stockage.effacer();

  @override
  Future<Utilisateur> deverrouiller() async {
    // Même chemin de lecture que `currentUser`, sans écriture ni repli
    // bootstrap : verrou ≠ logout, la session posée par `login` est toujours
    // là — sinon il n'y a rien à déverrouiller.
    final id = await _stockage.lire();
    final utilisateur = id == null ? null : await _depot.parId(id);
    return utilisateur ??
        (throw const PinIncorrectError('Aucune session à déverrouiller.'));
  }

  @override
  Future<Utilisateur?> currentUser() async {
    final id = await _stockage.lire();
    if (id != null) return _depot.parId(id);
    // Provisoire O1 jusqu'à S27 (6.3) : pendant la phase d'amorçage — aucun
    // compte n'a encore de PIN, donc personne ne PEUT se connecter — le
    // gestionnaire seedé porte les écritures. Dès qu'un PIN existe dans
    // l'app, ce repli disparaît et seule une session ouverte fait foi.
    final tous = await _depot.tout();
    if (tous.any((u) => u.aUnPin)) return null;
    return tous.length == 1 ? tous.single : null;
  }
}
