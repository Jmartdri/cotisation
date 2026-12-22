import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/datasources/session_stockage.dart';
import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/services/auth/pin_hasher.dart';
import 'package:cotisation/domain/values/pin.dart';
import 'package:cotisation/domain/values/roles.dart';
import 'package:cotisation/presentation/auth_controller.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// 5.2 — authControllerProvider vit dans un ProviderContainer : connexion,
/// restauration, et déconnexion qui purge l'état (DoD).
class _StockageSimule implements SessionStockage {
  int? _id;

  @override
  Future<int?> lire() async => _id;

  @override
  Future<void> ecrire(int utilisateurId) async => _id = utilisateurId;

  @override
  Future<void> effacer() async => _id = null;
}

void main() {
  late AppDatabase db;
  late _StockageSimule stockage;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    stockage = _StockageSimule();
  });

  tearDown(() => db.close());

  ProviderContainer container() => ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(db),
      sessionStockageProvider.overrideWithValue(stockage),
      pinHasherProvider.overrideWithValue(PinHasher(iterations: 200)),
    ],
  );

  test('au premier lancement, le gestionnaire seedé porte la saisie', () async {
    final c = container();
    addTearDown(c.dispose);

    final etat = await c.read(authControllerProvider.future);
    expect(etat?.role, RoleUtilisateur.gestionnaire);
    expect(etat?.aUnPin, isFalse);
  });

  test('connexion par PIN puis déconnexion purge l’état', () async {
    final c = container();
    addTearDown(c.dispose);
    await c
        .read(depotUtilisateursProvider)
        .creer(
          nom: 'Odile',
          role: RoleUtilisateur.operateur,
          pin: Pin.saisi('2468'),
        );

    final controller = c.read(authControllerProvider.notifier);
    await controller.connexion('2468');
    expect(c.read(authControllerProvider).value?.nom, 'Odile');

    await controller.deconnexion();
    expect(c.read(authControllerProvider).value, isNull);
    expect(await c.read(authRepositoryProvider).currentUser(), isNull);
  });

  test('PIN invalide : l’état porte l’erreur, personne connecté', () async {
    final c = container();
    addTearDown(c.dispose);
    await c
        .read(depotUtilisateursProvider)
        .creer(
          nom: 'Odile',
          role: RoleUtilisateur.operateur,
          pin: Pin.saisi('2468'),
        );

    await c.read(authControllerProvider.notifier).connexion('9999');
    final etat = c.read(authControllerProvider);
    expect(etat.hasError, isTrue);
    expect(etat.error, isA<PinIncorrectError>());
    expect(await c.read(authRepositoryProvider).currentUser(), isNull);
  });

  test('deverrouiller recharge l’etat depuis la session survivante', () async {
    final c = container();
    addTearDown(c.dispose);
    await c
        .read(depotUtilisateursProvider)
        .creer(
          nom: 'Odile',
          role: RoleUtilisateur.operateur,
          pin: Pin.saisi('2468'),
        );

    final controller = c.read(authControllerProvider.notifier);
    await controller.connexion('2468');
    expect(c.read(authControllerProvider).value?.nom, 'Odile');

    // Verrou : la coque se referme, l'état d'identité est vidé — la session,
    // elle, n'est jamais effacée (verrou ≠ logout).
    controller.state = const AsyncData(null);
    expect(c.read(authControllerProvider).value, isNull);

    await controller.deverrouiller();
    expect(c.read(authControllerProvider).value?.nom, 'Odile');
  });

  test('deverrouiller sans session : l’etat porte l’erreur typée', () async {
    final c = container();
    addTearDown(c.dispose);
    await c
        .read(depotUtilisateursProvider)
        .creer(
          nom: 'Odile',
          role: RoleUtilisateur.operateur,
          pin: Pin.saisi('2468'),
        );

    final controller = c.read(authControllerProvider.notifier);
    await controller.deverrouiller();
    final etat = c.read(authControllerProvider);
    expect(etat.hasError, isTrue);
    expect(etat.error, isA<PinIncorrectError>());
    expect(await c.read(authRepositoryProvider).currentUser(), isNull);
  });
}
