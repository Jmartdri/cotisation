import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/services/auth/pin_hasher.dart';
import 'package:cotisation/presentation/biometrie.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'biometrie_fake.dart';

/// Seam biométrie (6.3) en container pur : le fake est pilotable, la
/// préférence « biométrie » est opt-in (défaut false) et survit au
/// « redémarrage » (nouveau Notifier, mêmes prefs).
void main() {
  late AppDatabase db;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  ProviderContainer container({Biomtrie? biometrie}) => ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(db),
      pinHasherProvider.overrideWithValue(PinHasher(iterations: 200)),
      biometrieProvider.overrideWithValue(biometrie ?? BiomtrieFake()),
    ],
  );

  test('biometrieProvider fake : disponible/verifier pilotables', () async {
    final c = container(biometrie: BiomtrieFake(dispo: false, succes: false));
    addTearDown(c.dispose);

    final bio = c.read(biometrieProvider);
    expect(await bio.disponible(), isFalse);
    expect(await bio.verifier('Déverrouiller'), isFalse);

    final c2 = container(biometrie: BiomtrieFake());
    addTearDown(c2.dispose);
    final bio2 = c2.read(biometrieProvider);
    expect(await bio2.disponible(), isTrue);
    expect(await bio2.verifier('Déverrouiller'), isTrue);
  });

  test(
    'prefererBiometrieProvider : false par defaut, activation persistee',
    () async {
      final c = container();
      addTearDown(c.dispose);
      expect(c.read(prefererBiometrieProvider), isFalse);

      await c.read(prefererBiometrieProvider.notifier).activer(true);
      expect(c.read(prefererBiometrieProvider), isTrue);
      expect(PreferencesStore.lireBool(cleBiometrie), isTrue);

      // « Redémarrage » : l'opérateur a choisi, le choix survit.
      final c2 = container();
      addTearDown(c2.dispose);
      expect(c2.read(prefererBiometrieProvider), isTrue);

      await c2.read(prefererBiometrieProvider.notifier).activer(false);
      expect(c2.read(prefererBiometrieProvider), isFalse);
      expect(PreferencesStore.lireBool(cleBiometrie), isFalse);
    },
  );
}
