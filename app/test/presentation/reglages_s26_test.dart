import 'dart:io';

import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/repositories/savegarde.dart';
import 'package:cotisation/presentation/caisse_controllers.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/reglages_page.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      overrides: [
        databaseProvider.overrideWithValue(db),
        horlogeProvider.overrideWithValue(() => horloge),
        savegardeProvider.overrideWithValue(sauvegarde),
        repertoireExportProvider.overrideWith((_) async => repertoire.path),
      ],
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
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp.router(routerConfig: c.read(goRouterProvider)),
        ),
      );
      await tester.pumpAndSettle();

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
