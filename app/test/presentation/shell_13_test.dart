import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/theme/app_theme.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/presentation/active_session_provider.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Boot de l'app sur SQLite en mémoire : prouve que le shell 1.3 (sélecteur
/// de session persistant + guidage première session + routes) tient debout.
void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Widget boot() => UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      theme: AppTheme.de(Brightness.light),
      routerConfig: container.read(goRouterProvider),
    ),
  );

  Future<void> creerSessionActive() async {
    await container
        .read(sessionServiceProvider)
        .creerSession(
          libelle: 'Session 2026',
          dateDebut: DateTime(2026, 1, 1),
          dateFin: DateTime(2026, 12, 31),
          nbMois: 12,
        );
  }

  testWidgets('aucune session → guidage + CTA créer', (tester) async {
    await tester.pumpWidget(boot());
    await tester.pumpAndSettle();

    expect(find.textContaining('première session'), findsOneWidget);
    expect(find.text('Nouvelle session'), findsOneWidget);
  });

  Future<void> allerVers(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> ouvrirSessions(WidgetTester tester) async {
    await allerVers(tester, 'Plus');
    await tester.tap(find.text('Sessions et tarif'));
    await tester.pumpAndSettle();
  }

  testWidgets('le sélecteur de session reste visible (jamais masqué)', (
    tester,
  ) async {
    await creerSessionActive();
    await tester.pumpWidget(boot());
    await tester.pumpAndSettle();

    expect(find.byTooltip('Session suivante'), findsOneWidget);
    expect(find.byTooltip('Session précédente'), findsOneWidget);
    // La liste des sessions (sous-écran de Plus) montre bien la session.
    await ouvrirSessions(tester);
    expect(find.text('Session 2026'), findsWidgets);
  });

  testWidgets('le CTA « Nouvelle session » ouvre le formulaire', (
    tester,
  ) async {
    await tester.pumpWidget(boot());
    await tester.pumpAndSettle();

    // On est sur la liste (guidage). Le CTA pousse la route du formulaire.
    expect(find.byKey(const Key('champ-libelle')), findsNothing);
    await tester.tap(find.text('Nouvelle session'));
    await tester.pumpAndSettle();

    // Le formulaire est affiché : ses champs clés sont présents.
    expect(find.byKey(const Key('champ-libelle')), findsOneWidget);
    expect(find.byKey(const Key('champ-nb-mois')), findsOneWidget);
  });

  testWidgets('session courante restaurée depuis les préférences', (
    tester,
  ) async {
    await creerSessionActive();
    final session = (await db.select(db.sessions).get()).first;
    await PreferencesStore.ecrireInt(
      ActiveSessionNotifier.clePreference,
      session.id,
    );

    await tester.pumpWidget(boot());
    await tester.pumpAndSettle();

    // La session enregistrée est bien celle affichée comme courante.
    expect(container.read(sessionCouranteProvider)?.id, session.id);
  });

  testWidgets('menu Parametrages (droite de Sessions) mene au bareme', (
    tester,
  ) async {
    await creerSessionActive();
    await tester.pumpWidget(boot());
    await tester.pumpAndSettle();
    await ouvrirSessions(tester);

    // Le menu de réglage est à droite de l'AppBar de l'écran Sessions.
    await tester.tap(find.byTooltip('Paramétrages'));
    await tester.pumpAndSettle();
    expect(find.text('Barème'), findsOneWidget);
    expect(find.text('Échéancier'), findsOneWidget);

    await tester.tap(find.text('Barème'));
    await tester.pumpAndSettle();

    // On est sur l'écran Barème de la session courante.
    expect(tester.takeException(), isNull);
    expect(find.text('Barème'), findsWidgets);
  });

  testWidgets('menu Parametrages mene au formulaire nouvelle session', (
    tester,
  ) async {
    await creerSessionActive();
    await tester.pumpWidget(boot());
    await tester.pumpAndSettle();
    await ouvrirSessions(tester);

    // Le formulaire est accessible depuis l'écran Sessions, même avec une
    // session existante.
    await tester.tap(find.byTooltip('Nouvelle session'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('champ-libelle')), findsOneWidget);
    expect(find.byKey(const Key('champ-nb-mois')), findsOneWidget);
  });
}
