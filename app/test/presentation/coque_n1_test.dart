import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/core/theme/app_theme.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Régression coque N1 (README_UI §1.1) : barre Accueil · Familles · Caisse ·
/// Plus, écran Plus qui mène aux sessions, anciens chemins redirigés.
void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        horlogeProvider.overrideWithValue(() => DateTime(2026, 12, 20)),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close().timeout(const Duration(seconds: 5));
  });

  Future<void> boot(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.de(Brightness.light),
          routerConfig: container.read(goRouterProvider),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('démarrage sur Accueil avec les 4 destinations', (tester) async {
    await boot(tester);
    expect(find.text(AppTexts.accueil), findsWidgets);
    for (final label in [AppTexts.familles, AppTexts.caisse, AppTexts.plus]) {
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('Plus mène à Sessions et tarif', (tester) async {
    await boot(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(AppTexts.plus),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(AppTexts.sessionsEtTarif), findsOneWidget);

    await tester.tap(find.text(AppTexts.sessionsEtTarif));
    await tester.pumpAndSettle();
    expect(find.byTooltip(AppTexts.nouvelleSession), findsOneWidget);

    // Les deux gestes doivent se tenir sans déborder (coque + listes).
    expect(tester.takeException(), isNull);
  });
}
