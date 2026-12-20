import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Facteur « qui est connecté », isolé dans le stockage sécurisé (5.2) :
/// une session perdue n'emporte jamais une donnée métier, elle redemande
/// seulement le PIN.
abstract interface class SessionStockage {
  Future<int?> lire();

  Future<void> ecrire(int utilisateurId);

  Future<void> effacer();
}

/// Implémentation V1 : cache mémoire **sourdé au démarrage** (`rehydrater`,
/// appelé par `main` avant `runApp`), écritures en write-through vers le
/// keystore de la plateforme. La lecture est immédiate : ni la restauration
/// de session ni les Commands ne peuvent rester pendues sur un plugin —
/// sous `testWidgets` (fake async), un appel de plateforme ne répond jamais.
class SessionStockageSecurisee implements SessionStockage {
  const SessionStockageSecurisee();

  static const _cle = 'session_utilisateur_id';
  static const _stockage = FlutterSecureStorage();

  static int? _cache;

  /// À appeler avant `runApp` : la session survit ainsi au redémarrage.
  static Future<void> rehydrater() async {
    try {
      final brut = await _stockage.read(key: _cle);
      _cache = brut == null ? null : int.tryParse(brut);
    } on Object {
      // Plugin absent (tests) ou Keystore corrompue : pas de session, mais
      // l'app démarre — le PIN sera redemandé.
      _cache = null;
    }
  }

  @override
  Future<int?> lire() async => _cache;

  @override
  Future<void> ecrire(int utilisateurId) async {
    _cache = utilisateurId;
    unawaited(_persister('$utilisateurId'));
  }

  @override
  Future<void> effacer() async {
    _cache = null;
    unawaited(_persister(null));
  }

  static Future<void> _persister(String? valeur) async {
    try {
      if (valeur == null) {
        await _stockage.delete(key: _cle);
      } else {
        await _stockage.write(key: _cle, value: valeur);
      }
    } on Object {
      // Échec du keystore : la session reste valable pour cette exécution ;
      // après redémarrage, le PIN sera simplement redemandé.
    }
  }
}
