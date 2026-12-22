import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/datasources/session_stockage.dart';
import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/services/auth/pin_hasher.dart';
import 'package:cotisation/domain/values/pin.dart';
import 'package:cotisation/domain/values/roles.dart';
import 'package:cotisation/presentation/auth_controller.dart';
import 'package:cotisation/presentation/biometrie.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/verrou_controllers.dart';
import 'package:cotisation/presentation/verrou_page.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'biometrie_fake.dart';

/// S27 (6.3) — porte, pose forcée au 1er lancement, réglages (changement de
/// PIN, biométrie, délai). Le vrai stockage sécurisé ne répond jamais sous
/// fake-async : il est toujours écrasé, comme le plugin biométrie.
class StockageSessionSimule implements SessionStockage {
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
  late StockageSessionSimule stockage;
  late BiomtrieFake biometrie;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    stockage = StockageSessionSimule();
    biometrie = BiomtrieFake();
  });

  tearDown(() => db.close());

  ProviderContainer container() => ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(db),
      sessionStockageProvider.overrideWithValue(stockage),
      pinHasherProvider.overrideWithValue(PinHasher(iterations: 200)),
      biometrieProvider.overrideWithValue(biometrie),
    ],
  );

  Future<void> boot(
    WidgetTester tester,
    ProviderContainer c,
    VerrouMode mode,
  ) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(home: VerrouPage(mode: mode)),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Un compte avec PIN, connecté (session ouverte).
  Future<(ProviderContainer, int)> avecCompteConnecte(
    String pin, {
    String nom = 'Odile',
  }) async {
    final c = container();
    // Laisse le bootstrap (build du notifier) se résoudre AVANT la connexion
    // : sinon sa future tarde et écrase l'état posé par `connexion` (le test
    // verrait « aucun connecté »).
    await c.read(authControllerProvider.future);
    final compte = await c
        .read(depotUtilisateursProvider)
        .creer(nom: nom, role: RoleUtilisateur.operateur, pin: Pin.saisi(pin));
    await c.read(authControllerProvider.notifier).connexion(pin);
    return (c, compte.id!);
  }

  testWidgets('premiere pose : pas de PIN en base → champs pose + '
      'confirmation, PIN valide pose et verrou leve', (tester) async {
    final c = container();
    addTearDown(c.dispose);
    await boot(tester, c, VerrouMode.porte);

    // Repli bootstrap : le gestionnaire seedé sans PIN → pose obligatoire.
    expect(find.text(AppTexts.verrouPosePin), findsOneWidget);
    expect(find.text(AppTexts.verrouConfirmerPin), findsOneWidget);

    await tester.enterText(find.byKey(const Key('verrou-champ-pin')), '2468');
    await tester.enterText(
      find.byKey(const Key('verrou-champ-confirmer')),
      '2468',
    );
    await tester.tap(find.byKey(const Key('verrou-bouton-pose')));
    await tester.pumpAndSettle();

    final tous = await c.read(depotUtilisateursProvider).tout();
    expect(tous.single.aUnPin, isTrue);
    expect(await stockage.lire(), tous.single.id);
    // Handoff : la porte est levée (la task 6 enchaîne le rattrapage A23).
    expect(c.read(controleurVerrouProvider), isFalse);
  });

  testWidgets('confirmation differente → erreur, aucun PIN ecrit en base', (
    tester,
  ) async {
    final c = container();
    addTearDown(c.dispose);
    await boot(tester, c, VerrouMode.porte);

    await tester.enterText(find.byKey(const Key('verrou-champ-pin')), '2468');
    await tester.enterText(
      find.byKey(const Key('verrou-champ-confirmer')),
      '2469',
    );
    await tester.tap(find.byKey(const Key('verrou-bouton-pose')));
    await tester.pumpAndSettle();

    expect(find.text(AppTexts.verrouConfirmationDifferente), findsOneWidget);
    final tous = await c.read(depotUtilisateursProvider).tout();
    expect(tous.single.aUnPin, isFalse);
    expect(await stockage.lire(), isNull);
  });

  testWidgets('pose : 3 chiffres refuse (regex Pin, message FR)', (
    tester,
  ) async {
    final c = container();
    addTearDown(c.dispose);
    await boot(tester, c, VerrouMode.porte);

    await tester.enterText(find.byKey(const Key('verrou-champ-pin')), '123');
    await tester.enterText(
      find.byKey(const Key('verrou-champ-confirmer')),
      '123',
    );
    await tester.tap(find.byKey(const Key('verrou-bouton-pose')));
    await tester.pumpAndSettle();

    expect(find.textContaining('compte 4 à 6 chiffres'), findsOneWidget);
    final tous = await c.read(depotUtilisateursProvider).tout();
    expect(tous.single.aUnPin, isFalse);
  });

  testWidgets('porte : mauvais PIN → message, aucune session', (tester) async {
    final (c, _) = await avecCompteConnecte('2468');
    // Vrai logout : la porte se referme sur une identité sans session.
    await c.read(authControllerProvider.notifier).deconnexion();
    await boot(tester, c, VerrouMode.porte);

    expect(find.text(AppTexts.verrouSaisiePin), findsOneWidget);
    await tester.enterText(find.byKey(const Key('verrou-champ-pin')), '9999');
    await tester.tap(find.byKey(const Key('verrou-bouton-deverrouiller')));
    await tester.pumpAndSettle();

    expect(find.textContaining('PIN incorrect'), findsOneWidget);
    expect(await stockage.lire(), isNull);
    c.dispose();
  });

  testWidgets('porte : bon PIN → session ouverte + verrou leve', (
    tester,
  ) async {
    final (c, id) = await avecCompteConnecte('2468');
    await c.read(authControllerProvider.notifier).deconnexion();
    await boot(tester, c, VerrouMode.porte);

    await tester.enterText(find.byKey(const Key('verrou-champ-pin')), '2468');
    await tester.tap(find.byKey(const Key('verrou-bouton-deverrouiller')));
    await tester.pumpAndSettle();

    expect(await stockage.lire(), id);
    expect(c.read(controleurVerrouProvider), isFalse);
    c.dispose();
  });

  testWidgets('biometrie activee et dispo (fake) → bouton, tap → deverrouille', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({cleBiometrie: true});
    await PreferencesStore.initialiser();
    final (c, id) = await avecCompteConnecte('2468');
    await boot(tester, c, VerrouMode.porte);

    expect(find.byKey(const Key('verrou-bouton-biometrie')), findsOneWidget);
    await tester.tap(find.byKey(const Key('verrou-bouton-biometrie')));
    await tester.pumpAndSettle();

    // Verrou ≠ logout : la session n'a jamais bougé, le PIN n'a pas été redit.
    expect(await stockage.lire(), id);
    expect(c.read(controleurVerrouProvider), isFalse);
    expect(c.read(authControllerProvider).value?.nom, 'Odile');
    c.dispose();
  });

  testWidgets('biometrie non dispo (fake) → aucune ligne biometrie', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({cleBiometrie: true});
    await PreferencesStore.initialiser();
    biometrie.dispo = false;
    final (c, _) = await avecCompteConnecte('2468');
    await boot(tester, c, VerrouMode.porte);

    expect(find.byKey(const Key('verrou-bouton-biometrie')), findsNothing);
    c.dispose();
  });

  testWidgets('changer PIN (reglages) : ancien incorrect refuse, rien n\'est '
      'ecrit', (tester) async {
    final (c, _) = await avecCompteConnecte('2468');
    addTearDown(c.dispose);
    await boot(tester, c, VerrouMode.reglages);

    await tester.tap(find.byKey(const Key('verrou-bouton-changer-pin')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('verrou-champ-ancien')),
      '9999',
    );
    await tester.enterText(
      find.byKey(const Key('verrou-champ-nouveau')),
      '8080',
    );
    await tester.enterText(
      find.byKey(const Key('verrou-champ-confirmer-nouveau')),
      '8080',
    );
    await tester.tap(find.byKey(const Key('verrou-bouton-changement')));
    await tester.pumpAndSettle();

    expect(find.textContaining('PIN incorrect'), findsOneWidget);
    // L'ancien PIN est toujours celui d'Odile : rien n'a été remplacé.
    expect(
      (await c.read(authRepositoryProvider).login(Pin.saisi('2468'))).nom,
      'Odile',
    );
  });

  testWidgets('changer PIN : ancien correct → ancien hash remplace (login '
      'avec nouveau PIN prouve)', (tester) async {
    final (c, _) = await avecCompteConnecte('2468');
    addTearDown(c.dispose);
    await boot(tester, c, VerrouMode.reglages);

    await tester.tap(find.byKey(const Key('verrou-bouton-changer-pin')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('verrou-champ-ancien')),
      '2468',
    );
    await tester.enterText(
      find.byKey(const Key('verrou-champ-nouveau')),
      '8080',
    );
    await tester.enterText(
      find.byKey(const Key('verrou-champ-confirmer-nouveau')),
      '8080',
    );
    await tester.tap(find.byKey(const Key('verrou-bouton-changement')));
    await tester.pumpAndSettle();

    expect(find.text(AppTexts.verrouPinChange), findsOneWidget);
    expect(
      (await c.read(authRepositoryProvider).login(Pin.saisi('8080'))).nom,
      'Odile',
    );
    await expectLater(
      c.read(authRepositoryProvider).login(Pin.saisi('2468')),
      throwsA(isA<PinIncorrectError>()),
    );
  });

  testWidgets('changer PIN : nouveau egal ancien refuse (message distinct)', (
    tester,
  ) async {
    final (c, _) = await avecCompteConnecte('2468');
    addTearDown(c.dispose);
    await boot(tester, c, VerrouMode.reglages);

    await tester.tap(find.byKey(const Key('verrou-bouton-changer-pin')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('verrou-champ-ancien')),
      '2468',
    );
    await tester.enterText(
      find.byKey(const Key('verrou-champ-nouveau')),
      '2468',
    );
    await tester.enterText(
      find.byKey(const Key('verrou-champ-confirmer-nouveau')),
      '2468',
    );
    await tester.tap(find.byKey(const Key('verrou-bouton-changement')));
    await tester.pumpAndSettle();

    expect(find.text(AppTexts.verrouPinIdentique), findsOneWidget);
    expect(find.text(AppTexts.verrouPinChange), findsNothing);
  });

  testWidgets('changer PIN vers le PIN d\'un autre → PinDejaPris refuse '
      '(collision 5.2, jamais d\'ecrasement)', (tester) async {
    final (c, _) = await avecCompteConnecte('2468');
    await c
        .read(depotUtilisateursProvider)
        .creer(
          nom: 'Robine',
          role: RoleUtilisateur.operateur,
          pin: Pin.saisi('1357'),
        );
    addTearDown(c.dispose);
    await boot(tester, c, VerrouMode.reglages);

    await tester.tap(find.byKey(const Key('verrou-bouton-changer-pin')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('verrou-champ-ancien')),
      '2468',
    );
    await tester.enterText(
      find.byKey(const Key('verrou-champ-nouveau')),
      '1357',
    );
    await tester.enterText(
      find.byKey(const Key('verrou-champ-confirmer-nouveau')),
      '1357',
    );
    await tester.tap(find.byKey(const Key('verrou-bouton-changement')));
    await tester.pumpAndSettle();

    expect(find.textContaining('déjà'), findsOneWidget);
    expect(find.text(AppTexts.verrouPinChange), findsNothing);
    // 1357 reste le PIN de Robine : personne n'a été écrasé.
    expect(
      (await c.read(authRepositoryProvider).login(Pin.saisi('1357'))).nom,
      'Robine',
    );
  });

  testWidgets('reglages : delai reglable persiste, biometrie reglable si '
      'dispo', (tester) async {
    final (c, _) = await avecCompteConnecte('2468');
    addTearDown(c.dispose);
    await boot(tester, c, VerrouMode.reglages);

    expect(find.byKey(const Key('verrou-bascule-biometrie')), findsOneWidget);
    expect(find.text(AppTexts.verrouDelai), findsOneWidget);
    await tester.tap(find.text(AppTexts.verrouDelaiUneMinute));
    await tester.pumpAndSettle();
    expect(PreferencesStore.lireString(cleDelaiVerrou), '1min');
  });
}
