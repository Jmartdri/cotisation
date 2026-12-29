import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/core/theme/app_theme.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// Lot 6.7 (Tâche 7) — dates en français. Le défaut visé (TEST-EMULATEUR
/// 27/12, priorité 5) : « Select date / Switch to input / Enter date » en
/// anglais dans une app française, format `jj/MM/aaaa` jamais indiqué, et
/// texte saisi en append. Ici : l'aide du sélecteur est française, la saisie
/// manuelle REMPLACE et parse, une date invalide ferme l'action et nomme sa
/// cause, et `AppFormats` (les mois français de l'app) ne bouge pas.
void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => DateTime(2026, 12, 28)),
      ]),
    );
  });
  tearDown(() => container.dispose());

  // Le champ date d'entrée ne se peint que si la famille s'inscrit à une
  // session ACTIVE (D36) — sans elle, l'interrupteur reste décoché et la
  // date se saisit ailleurs. Une session 2026 active suffit.
  Future<void> semerSessionActive() async {
    await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            libelle: 'S-2026',
            dateDebut: DateTime(2026, 1, 1),
            dateFin: DateTime(2026, 12, 31),
            nbMois: 12,
            statut: StatutSession.active,
          ),
        );
  }

  testWidgets('6.7 T7 : le sélecteur de date parle français '
      '(« Sélectionner la date », jamais « Select date »)', (tester) async {
    // Coque AVEC delegates fr (le câblage de main.dart, répété à
    // l'identique) : c'est lui que le test vérifie, pas un texte arbitraire.
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.de(Brightness.light),
          locale: const Locale('fr'),
          supportedLocales: const [Locale('fr')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showDatePicker(
                    context: context,
                    initialDate: DateTime(2026, 12, 28),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  ),
                  child: const Text('dater'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('dater'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Le sélecteur peint ses libellés en Text.rich (pas de data) :
    // textContaining + findRichText, et match tiède sur l'accent.
    expect(
      find.textContaining(
        RegExp("s.l?ectionner une date", caseSensitive: false),
        findRichText: true,
      ),
      findsOneWidget,
    );
    // Bouton « Annuler » en français (le défaut peignait « Cancel »).
    expect(find.text('Annuler'), findsOneWidget);
    expect(find.text('Select date'), findsNothing);
    expect(find.text('Cancel'), findsNothing);
    await coquePropre(tester, container, db);
  });

  test('6.7 T7 : non-régression locale — AppFormats rend toujours '
      'jj/MM/aaaa et les mois français, sans package intl', () {
    // La locale de l'app est fr par câblage (main.dart), pas par le
    // formatage : ces affichages ne doivent rien devoir à la locale.
    expect(AppFormats.date(DateTime(2026, 7, 1)), '01/07/2026');
    expect(AppFormats.date(DateTime(2025, 1, 31)), '31/01/2025');
    expect(AppFormats.mois(DateTime(2025, 1, 1)), 'janvier 2025');
    expect(AppFormats.mois(DateTime(2026, 12, 15)), 'décembre 2026');
    expect(AppFormats.moisSansAnnee(DateTime(2026, 8, 9)), 'août');
  });

  group('6.7 T7 : AppFormats.parseDate — la forme stricte jj/MM/aaaa', () {
    test('les formes valides se lisent', () {
      expect(AppFormats.parseDate('01/07/2025'), DateTime(2025, 7, 1));
      expect(AppFormats.parseDate('31/12/2026'), DateTime(2026, 12, 31));
      expect(AppFormats.parseDate(' 05/03/2024 '), DateTime(2024, 3, 5));
    });

    test('les formes invalides rendent null — jamais un glissement', () {
      expect(AppFormats.parseDate(''), isNull);
      expect(AppFormats.parseDate('01-07-2025'), isNull);
      expect(AppFormats.parseDate('1/7/2025'), isNull);
      expect(AppFormats.parseDate('2025-07-01'), isNull);
      // append du défaut visé : la frappe collée à un texte existant.
      expect(AppFormats.parseDate('01/07/202502/08/2025'), isNull);
      // Dates impossibles : pas de glissement au mois suivant.
      expect(AppFormats.parseDate('31/02/2026'), isNull);
      expect(AppFormats.parseDate('00/01/2026'), isNull);
      expect(AppFormats.parseDate('15/13/2026'), isNull);
    });
  });

  testWidgets('6.7 T7 : la saisie manuelle REMPLACE (jamais append) et '
      'parse — le champ garde la date tapée, pas les chiffres collés', (
    tester,
  ) async {
    await semerSessionActive();
    await coqueDeverrouillee(tester, container);
    container.read(navigateurProvider).pousser('/familles/nouvelle');
    await tester.pumpAndSettle();

    final champ = find.byKey(const Key('champ-date-entree'));
    expect(champ, findsOneWidget);
    // Le format est indiqué (défaut visé : « Ex : 01/07/2025 » absent).
    expect(find.text(AppTexts.hintDateEntree), findsWidgets);

    await tester.enterText(champ, '15/11/2026');
    await tester.pump();
    // enterText remplace le contenu : le champ porte la frappe seule, pas
    // l'ancienne date suivie de la nouvelle.
    expect(tester.widget<TextFormField>(champ).controller?.text, '15/11/2026');
    // Date valide : aucune cause affichée.
    expect(find.text(AppTexts.erreurDateInvalide), findsNothing);

    await tester.enterText(champ, '02/09/2026');
    await tester.pump();
    expect(
      tester.widget<TextFormField>(champ).controller?.text,
      '02/09/2026',
      reason: 'la seconde frappe remplace la première',
    );
    expect(find.text(AppTexts.erreurDateInvalide), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await coquePropre(tester, container, db);
  });

  testWidgets('6.7 T7 : date invalide ⇒ cause affichée et bouton fermé '
      '(jamais de création muette)', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await semerSessionActive();
    await coqueDeverrouillee(tester, container);
    container.read(navigateurProvider).pousser('/familles/nouvelle');
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('champ-nom-famille')), 'Rabe');
    await tester.enterText(
      find.byKey(const Key('champ-recherche-membre')),
      'Kro',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('creer-personne-a-la-volee')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('champ-date-entree')),
      '31/02/2026',
    );
    await tester.pump();

    // La cause se lit (§1.7 : le blocage est expliqué, jamais silencieux).
    expect(find.text(AppTexts.erreurDateInvalide), findsOneWidget);
    // Le bouton est désactivé tant que la date est fausse.
    FilledButton bouton() => tester.widget<FilledButton>(
      find.ancestor(
        of: find.text(AppTexts.creerLaFamille),
        matching: find.byType(FilledButton),
      ),
    );
    expect(bouton().onPressed, isNull);

    // Frappe valide : la cause part, le bouton se rouvre.
    await tester.enterText(
      find.byKey(const Key('champ-date-entree')),
      '01/11/2026',
    );
    await tester.pump();
    expect(find.text(AppTexts.erreurDateInvalide), findsNothing);
    expect(bouton().onPressed, isNotNull);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await coquePropre(tester, container, db);
  });

  testWidgets('6.7 T7 : écran session — la date de début se saisit en dur '
      '(hint Ex : 01/07/2025), la frappe invalide nomme sa cause au tap', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await coqueDeverrouillee(tester, container);
    container.read(navigateurProvider).pousser('/plus/sessions/nouvelle');
    await tester.pumpAndSettle();

    final champ = find.byKey(const Key('champ-date-debut'));
    expect(champ, findsOneWidget);
    expect(find.text(AppTexts.hintDateEntree), findsWidgets);

    // frappe qui remplace : le champ porte la date tapée, seule.
    await tester.enterText(champ, '01/01/2025');
    await tester.pump();
    expect(tester.widget<TextFormField>(champ).controller?.text, '01/01/2025');

    await tester.enterText(champ, '01/2025');
    await tester.pump();
    await tester.tap(find.byKey(const Key('bouton-enregistrer-session')));
    await tester.pump();
    expect(find.text(AppTexts.erreurDateInvalide), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await coquePropre(tester, container, db);
  });
}
