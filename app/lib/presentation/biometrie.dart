import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import 'preferences_store.dart';

/// Seam biométrie (6.3) : le plugin `local_auth` ne répond jamais sous
/// fake-async, donc tout test l'écrase — `biometrieProvider
/// .overrideWithValue(BiomtrieFake())`. L'impl réelle n'est exercée que sur
/// appareil.
abstract class Biomtrie {
  /// Au moins un capteur disponible ET l'appareil pris en charge.
  Future<bool> disponible();

  /// Prompt système (« Déverrouiller cotisation »), true = visage/doigt
  /// reconnu.
  Future<bool> verifier(String raison);
}

/// Implémentation réelle : `LocalAuthentication`. Jamais construite en test.
class BiomtrieReelle implements Biomtrie {
  final _local = LocalAuthentication();

  @override
  Future<bool> disponible() async {
    try {
      // Les deux conditions : un capteur ne suffit pas si l'appareil n'est
      // pas pris en charge (Android < 6, iOS sans code).
      return await _local.canCheckBiometrics ||
          await _local.isDeviceSupported();
    } on Object {
      // PlatformException (plugin sans binding) : sans biométrie, jamais un
      // crash — le PIN reste la porte.
      return false;
    }
  }

  @override
  Future<bool> verifier(String raison) async {
    try {
      // biometricOnly : jamais de repli code PIN par le plugin — S27 gère le
      // PIN lui-même ; persistAcrossBackgrounding (stickyAuth) : le prompt
      // survit à une rotation/pause, sans quoi l'échec serait un faux refus.
      return await _local.authenticate(
        localizedReason: raison,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } on Object {
      return false;
    }
  }
}

final biometrieProvider = Provider<Biomtrie>((ref) => BiomtrieReelle());

/// Biométrie activée par l'opérateur (S26) : opt-in, défaut false. Tenter la
/// biométrie sans le vouloir serait une surprise ; l'afficher sans capteur
/// serait un mensonge — la page vérifie aussi `disponible()`.
class ControleurBiometrie extends Notifier<bool> {
  @override
  bool build() => PreferencesStore.lireBool(cleBiometrie) ?? false;

  Future<void> activer(bool valeur) async {
    state = valeur;
    await PreferencesStore.ecrireBool(cleBiometrie, valeur);
  }
}

final prefererBiometrieProvider = NotifierProvider<ControleurBiometrie, bool>(
  ControleurBiometrie.new,
);

/// Fake pilotable pour les tests (jamais le plugin) : disponibilité et succès
/// sont de simples booléens.
class BiomtrieFake implements Biomtrie {
  BiomtrieFake({this.dispo = true, this.succes = true});

  bool dispo;
  bool succes;

  @override
  Future<bool> disponible() async => dispo;

  @override
  Future<bool> verifier(String raison) async => succes;
}
