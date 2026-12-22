import 'dart:io';

import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/repositories/savegarde.dart';
import 'package:cotisation/domain/verrou/verrouillage.dart';
import 'package:cotisation/presentation/biometrie.dart';
import 'package:cotisation/presentation/caisse_controllers.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/reglages_page.dart';
import 'package:cotisation/presentation/verrou_controllers.dart';
import 'package:cotisation/presentation/verrou_page.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'biometrie_fake.dart';
import 'coque_test_helper.dart';

/// S26 (6.2) — Réglages et sauvegarde : ligne connecté lecture seule,
/// export, date de dernière sauvegarde, ConfirmSheet fort de restauration
/// (saisie `REMPLACER`, non contournable d'un tap), thème persisté,
/// bloc technique. Jamais de ligne langue MG (N8 hors périmètre).
void main() {
  late Directory repertoire;
  late AppDatabase db;
  late _SavegardeSpy sauvegarde;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    repertoire = Directory.systemTemp.createTempSync('s26_test');
    db = AppDatabase.forTesting(NativeDatabase.memory());
    sauvegarde = _SavegardeSpy(repertoire);
  });

  tearDown(() async {
    await db.close().timeout(const Duration(seconds: 5));
    try {
      repertoire.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows peut garder une anse : le temp s'en débarrassera.
    }
  });

  ProviderContainer container({DateTime? maintenant, DateTime? derniere}) {
    final horloge = maintenant ?? DateTime(2026, 12, 21);
    // Le spy du setUp est réutilisé (et seulement re-posé pour sa date) :
    // le test compte les restaurations sur CETTE instance.
    sauvegarde.derniere = derniere;
    return ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => horloge),
        savegardeProvider.overrideWithValue(sauvegarde),
        repertoireExportProvider.overrideWith((_) async => repertoire.path),
      ]),
    );
  }

  Future<void> boot(
    WidgetTester tester,
    ProviderContainer container, {
    bool hook = false,
  }) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            appBar: AppBar(title: const Text(AppTexts.reglagesSauvegarde)),
            body: ReglagesPage(hookFeuilleRestauration: hook),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Boot de la carte Sécurité (6.3) : le verrou consomme le cycle de vie,
  /// dont le stream réel ne répond jamais sous fake-async — la seam écrasée
  /// livre un muet. Le container est rendu pour que le test affirme par le
  /// même seam que `changerDelai` (préférence relue par le notifier).
  Future<ProviderContainer> bootSecurite(
    WidgetTester tester, {
    Biomtrie? biometrie,
  }) async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    final c = ProviderContainer(
      overrides: overridesCoque(db, [
        appLifecycleProvider.overrideWithValue(AppLifecycleSimule()),
        biometrieProvider.overrideWithValue(biometrie ?? BiomtrieFake()),
      ]),
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          home: Scaffold(
            appBar: AppBar(title: const Text(AppTexts.reglagesSauvegarde)),
            body: ReglagesPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return c;
  }

  /// Amène la carte Sécurité à l'écran : ses lignes sont peintes mais hors
  /// viewport — `scrollUntilVisible` échoue sur sa garde « déjà visible »
  /// quand la cible est peinte hors écran, d'où le `drag` direct borné.
  Future<void> versSecurite(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      final cible = find.text(AppTexts.verrouDelai);
      if (cible.evaluate().isNotEmpty && tester.getRect(cible).bottom <= 600) {
        return;
      }
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    fail('la carte Sécurité ne vient jamais à l’écran');
  }

  testWidgets('S26 affiche l’opérateur connecté en lecture seule', (
    tester,
  ) async {
    // Repli bootstrap (5.2) : le gestionnaire seedé, sans PIN, est connecté.
    await boot(tester, container());

    // Le nom vient de la base — jamais un champ modifiable ici. Le titre de
    // section porte le même mot que le compte seedé : le nom n'est cherché
    // que dans la tuile connecté.
    expect(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.textContaining('Opérateur'),
      ),
      findsOneWidget,
    );
    expect(find.text(AppTexts.roleGestionnaire), findsOneWidget);
  });

  testWidgets('Exporter maintenant écrit le fichier et marque la date', (
    tester,
  ) async {
    final spy = _SavegardeSpy(repertoire);
    final c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        horlogeProvider.overrideWithValue(() => DateTime(2026, 12, 21)),
        savegardeProvider.overrideWithValue(spy),
        repertoireExportProvider.overrideWith((_) async => repertoire.path),
      ],
    );
    await boot(tester, c);

    await tester.tap(find.text(AppTexts.exporterMaintenant));
    await tester.pumpAndSettle();

    expect(spy.nbExports, 1);
    // La date est marquée : S26 la relit, S01 l'affichera en rappel (6.1).
    expect(spy.derniereMarquee, isNotNull);
    expect(find.text(AppTexts.aucuneSauvegardeConnue), findsNothing);
  });

  testWidgets('sans sauvegarde connue, S26 dit « aucune sauvegarde » — '
      'jamais un faux « il y a N jours »', (tester) async {
    await boot(tester, container());
    expect(find.text(AppTexts.aucuneSauvegardeConnue), findsOneWidget);
  });

  testWidgets('avec une sauvegarde de 9 jours, S26 dit « il y a 9 j »', (
    tester,
  ) async {
    final maintenant = DateTime(2026, 12, 21);
    await boot(
      tester,
      container(
        maintenant: maintenant,
        derniere: maintenant.subtract(const Duration(days: 9)),
      ),
    );
    expect(find.text(AppTexts.sauvegardeIlYA(9)), findsOneWidget);
  });

  testWidgets('Restaurer sans choix de fichier ne remplace rien '
      '(annulé au sélecteur = sans-suite)', (tester) async {
    // file_picker ne répond jamais sous fake-async : seul un chemin posé
    // par le test (hook) ouvre la feuille ; sans lui, aucun appel.
    await boot(tester, container());
    await tester.tap(find.text(AppTexts.restaurerSauvegarde));
    await tester.pumpAndSettle();

    expect(sauvegarde.nbRestaurations, 0);
    expect(find.text(AppTexts.restaurerConfirmerTitre), findsNothing);
  });

  testWidgets('ConfirmSheet de restauration : non contournable d’un tap, '
      'REMPLACER exigé, Annuler explicite', (tester) async {
    // Hook de test : la feuille s'ouvre comme si le sélecteur avait répondu
    // (le plugin ne répond jamais sous fake-async).
    await boot(tester, container(), hook: true);
    await tester.tap(find.byKey(const Key('test-hook-feuille-restauration')));
    await tester.pumpAndSettle();
    expect(find.text(AppTexts.restaurerConfirmerTitre), findsOneWidget);

    // Tap extérieur (barrière) : la feuille NE SE FERGE PAS.
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.text(AppTexts.restaurerConfirmerTitre), findsOneWidget);

    // Saisie inexacte : le remplacement reste interdit.
    await tester.enterText(
      find.byKey(const Key('champ-confirmer-restauration')),
      'REmplac',
    );
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const Key('bouton-confirmer-restauration')),
          )
          .onPressed,
      isNull,
    );

    // Bouton Annuler : ferme sans rien remplacer.
    await tester.tap(find.text(AppTexts.annuler));
    await tester.pumpAndSettle();
    expect(find.text(AppTexts.restaurerConfirmerTitre), findsNothing);
    expect(sauvegarde.nbRestaurations, 0);

    // Saisie exacte : le remplacement passe par le port.
    await tester.tap(find.byKey(const Key('test-hook-feuille-restauration')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('champ-confirmer-restauration')),
      'REMPLACER',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('bouton-confirmer-restauration')));
    await tester.pumpAndSettle();
    expect(sauvegarde.nbRestaurations, 1);
  });

  testWidgets('thème sombre persisté depuis S26', (tester) async {
    await boot(tester, container());

    await tester.tap(find.text(AppTexts.themeSombre));
    await tester.pumpAndSettle();

    expect(PreferencesStore.lireString(cleThemeMode), 'sombre');
  });

  testWidgets('jamais de ligne langue à S26 (N8 hors périmètre)', (
    tester,
  ) async {
    await boot(tester, container());
    expect(find.textContaining('Langue'), findsNothing);
    expect(find.textContaining('MG'), findsNothing);
  });

  testWidgets('bloc technique : version et dernier rattrapage visibles', (
    tester,
  ) async {
    await boot(tester, container());
    await tester.scrollUntilVisible(
      find.text(AppTexts.blocTechnique),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(AppTexts.blocTechnique), findsOneWidget);
    expect(find.text(AppTexts.versionApplication), findsOneWidget);
    expect(find.text(AppTexts.dernierRattrapage), findsOneWidget);
  });

  testWidgets(
    'la route /plus/reglages est câblée (Plus n’est plus « bientôt »)',
    (tester) async {
      final c = container();
      await coqueDeverrouillee(tester, c);

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(AppTexts.plus),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppTexts.reglagesSauvegarde));
      await tester.pumpAndSettle();

      expect(find.text(AppTexts.exporterMaintenant), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  // --- Carte Sécurité active (6.3, task 7) -----------------------------------

  testWidgets('S26 : choisir 5 minutes dans le segment délai persiste '
      'cleDelaiVerrou', (tester) async {
    final c = await bootSecurite(tester);
    await versSecurite(tester);

    await tester.tap(find.text(AppTexts.verrouDelaiCinqMinutes));
    await tester.pumpAndSettle();

    // Le même seam que `changerDelai` : PreferencesStore, clé cleDelaiVerrou.
    expect(PreferencesStore.lireString(cleDelaiVerrou), '5min');
    expect(
      c.read(controleurVerrouProvider.notifier).delai(),
      DelaiVerrou.cinqMinutes,
    );
  });

  testWidgets('S26 : « Jamais » reste visible et sélectionnable (jamais '
      'd’impasse)', (tester) async {
    final c = await bootSecurite(tester);
    await versSecurite(tester);

    final segment = tester.widget<SegmentedButton<DelaiVerrou>>(
      find.byType(SegmentedButton<DelaiVerrou>).last,
    );
    // Le segment n'est jamais désactivé, quelle que soit la valeur.
    expect(segment.selected, {DelaiVerrou.immediat});

    await tester.tap(find.text(AppTexts.verrouDelaiJamais));
    await tester.pumpAndSettle();

    expect(PreferencesStore.lireString(cleDelaiVerrou), 'jamais');
    expect(
      c.read(controleurVerrouProvider.notifier).delai(),
      DelaiVerrou.jamais,
    );
  });

  testWidgets('S26 : la ligne PIN pousse VerrouPage en mode réglages', (
    tester,
  ) async {
    await bootSecurite(tester);
    await versSecurite(tester);

    await tester.tap(find.byKey(const Key('s26-ligne-pin')));
    await tester.pumpAndSettle();

    final page = tester.widget<VerrouPage>(find.byType(VerrouPage));
    expect(page.mode, VerrouMode.reglages);
  });

  testWidgets('S26 : la note d’honnêteté (pas de chiffrement) est visible', (
    tester,
  ) async {
    await bootSecurite(tester);
    await versSecurite(tester);

    expect(find.text(AppTexts.securiteNoteHonnete), findsOneWidget);
  });

  testWidgets('S26 : sans capteur, le sous-titre PIN ne promet jamais la '
      'biométrie et la bascule reste absente', (tester) async {
    await bootSecurite(tester, biometrie: BiomtrieFake(dispo: false));
    await versSecurite(tester);

    expect(find.textContaining('biométrie'), findsNothing);
    expect(find.byKey(const Key('s26-bascule-biometrie')), findsNothing);
    // Le sous-titre honnête est là, sans promesse de biométrie.
    expect(find.text(AppTexts.securiteSousTitrePin), findsOneWidget);
  });

  testWidgets('S26 : avec capteur, la bascule biométrie opt-in est visible '
      'et persistée', (tester) async {
    await bootSecurite(tester, biometrie: BiomtrieFake(dispo: true));
    await versSecurite(tester);

    final bascule = find.byKey(const Key('s26-bascule-biometrie'));
    expect(tester.widget<SwitchListTile>(bascule).value, isFalse);
    await tester.tap(bascule);
    await tester.pumpAndSettle();

    expect(PreferencesStore.lireBool(cleBiometrie), isTrue);
  });
}

/// Spy du port : écrit un vrai fichier pour l'export, compte les
/// restaurations. La fermeture/copie réelles de la base sont prouvées en
/// data (`sauvegarde_test.dart`) — l'UI doit seulement appeler le port.
class _SavegardeSpy implements Savegarde {
  _SavegardeSpy(this.repertoire);

  final Directory repertoire;
  DateTime? derniere;

  int nbExports = 0;
  int nbRestaurations = 0;
  DateTime? derniereMarquee;

  @override
  Future<File> exporter({
    required Directory repertoire,
    required DateTime date,
  }) async {
    nbExports++;
    return File('${this.repertoire.path}\\cotisation-export.db')
      ..writeAsStringSync('x');
  }

  @override
  Future<int?> derniereExport() async => derniere?.millisecondsSinceEpoch;

  @override
  Future<void> marquerExport(DateTime instant) async =>
      derniereMarquee = instant;

  @override
  Future<void> restaurer(String cheminSource, String cheminCible) async {
    nbRestaurations++;
  }
}
