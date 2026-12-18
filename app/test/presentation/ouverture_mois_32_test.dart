import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/core/theme/app_theme.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/models/bareme.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Boot de la tranche UI F3 (3.2) sur SQLite en mémoire : la carte « Ouvrir le
/// mois » déclenche l'automate, les dûs apparaissent sans refresh. Horloge
/// figée au 15/03/2025 pour rendre « mois dus » déterministe.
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
        horlogeProvider.overrideWithValue(() => DateTime(2025, 3, 15)),
      ],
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

  testWidgets('ouvrir le mois a l ecran cree les dus, listes a jour', (
    tester,
  ) async {
    // Session active 2025, barème 10 000 ; famille de 2 têtes admise au 01/02
    // (règle 5 : effet 01/03) -> au 15/03, seul mars est dû et facturable.
    final sessions = container.read(sessionServiceProvider);
    final s = await sessions.creerSession(
      libelle: 'Session 2025',
      dateDebut: DateTime(2025, 1, 1),
      dateFin: DateTime(2025, 12, 31),
      nbMois: 12,
    );
    await sessions.validerSession(s.id!);
    // Premier barème de la session : inséré directement (changerMontant exige
    // un barème déjà actif ; la 1re valeur d'une session active n'a pas d'UI
    // dédiée dans cette tranche).
    await container
        .read(baremeRepositoryProvider)
        .inserer(
          Bareme.creer(
            sessionId: s.id!,
            montant: Montant.positif(10000),
            dateDebut: DateTime(2025, 1, 1),
          ),
        );
    final annuaire = container.read(familleServiceProvider);
    final p1 = await annuaire.creerPersonne(nom: 'A');
    final p2 = await annuaire.creerPersonne(nom: 'B');
    final famille = await annuaire.creerFamille(
      nom: 'Rakoto',
      membres: [p1, p2],
      sessionId: s.id,
      dateEntree: DateTime(2025, 2, 5),
    );
    final familleId = famille.famille.id!;

    await tester.pumpWidget(boot());
    await tester.pumpAndSettle();

    container.read(goRouterProvider).go('/mois');
    await tester.pumpAndSettle();

    // Le CTA d'ouverture est visible (mars dû, jamais ouvert).
    expect(find.text('Ouvrir le mois'), findsOneWidget);

    await tester.tap(find.text('Ouvrir le mois').first);
    await tester.pumpAndSettle();
    // Bouton de confirmation, dans la boîte de dialogue.
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Ouvrir le mois'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();

    // SnackBar de l'automate : ouverture terminée, 1 famille facturée.
    expect(find.textContaining('Ouverture terminée'), findsOneWidget);
    expect(find.textContaining('1 famille'), findsOneWidget);

    // Le détail du mois de mars liste Rakoto : 2 têtes, 20 000 Ar.
    // Le detail du mois facture (mars) liste Rakoto : 2 tetes, 20 000 Ar.
    final moisMars =
        (await container.read(sessionRepositoryProvider).moisDe(s.id!))
            .firstWhere((m) => m.debut == DateTime(2025, 3, 1));
    container.read(goRouterProvider).go('/mois/${moisMars.id}');
    await tester.pumpAndSettle();
    expect(find.text('Rakoto'), findsOneWidget);
    expect(find.textContaining('20'), findsWidgets);

    // Drill-down famille : ses obligations des 12 derniers mois, du plus
    // recent. La ligne du mois facture (mars) est presente ; pas d'en-tete
    // « Total du mois » (reserver au detail d'un mois) : c'est bien l'ecran
    // famille.
    container.read(goRouterProvider).go('/familles/$familleId/obligations');
    await tester.pumpAndSettle();
    expect(find.textContaining('ars 2025'), findsWidgets);
    expect(find.textContaining('2 tete'), findsWidgets);
    expect(find.text(AppTexts.totalDuMois), findsNothing);
  });
}
