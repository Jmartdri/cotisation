import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// Régression (19/12/2026) : valider une session déclenche le rattrapage de
/// l'automate **immédiatement** — parcours rapporté : session 2026 (janv →
/// déc) validée le 19/12/2026, l'onglet Mois affichait « tout est à jour »
/// sans que les mois aient jamais été ouverts (il fallait redémarrer).
void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => DateTime(2026, 12, 19)),
      ]),
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close().timeout(const Duration(seconds: 5));
  });

  Future<void> boot(WidgetTester tester) =>
      coqueDeverrouillee(tester, container);

  testWidgets(
    'validation depuis la liste : les 12 mois dus sont ouverts de suite, '
    'la session reste active (pas de clôture automatique)',
    (tester) async {
      final sessions = container.read(sessionServiceProvider);
      final s = await sessions.creerSession(
        libelle: 'Session 2026',
        dateDebut: DateTime(2026, 1, 1),
        dateFin: DateTime(2026, 12, 31),
        nbMois: 12,
        montantBareme: Montant.positif(10000),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      await boot(tester);

      // Sous-écran Sessions (via Plus), puis menu de la carte brouillon
      // (refonte S20 6.4 : l'appui long a laissé place à une carte) →
      // Valider → confirmation.
      container.read(goRouterProvider).push('/plus/sessions');
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('carte-brouillon-reconduction')),
          matching: find.byIcon(Icons.more_vert),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppTexts.valider));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, AppTexts.valider));
      await tester.pumpAndSettle();
      expect(find.text(AppTexts.sessionValidee), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      final mois = await container
          .read(sessionRepositoryProvider)
          .moisDe(s.id!);
      expect(
        mois.where((m) => m.statut == StatutSessionMois.ouvert),
        hasLength(12),
        reason: 'le rattrapage suit la validation, sans redémarrage',
      );
      final validee = await container
          .read(sessionRepositoryProvider)
          .parId(s.id!);
      expect(validee!.statut, StatutSession.active);

      // L'accueil devient cohérent : file vide → carte masquée (30/12), mois
      // ouverts listés.
      container.read(goRouterProvider).go('/accueil');
      await tester.pumpAndSettle();
      expect(find.text(AppTexts.moisEnRetardTitre), findsNothing);
      // Les blocs S01 (6.1) ajoutent de la hauteur : la liste paresseuse ne
      // peint le titre des mois ouverts qu'une fois visible.
      await tester.scrollUntilVisible(
        find.text(AppTexts.moisOuvertsTitre),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(AppTexts.moisOuvertsTitre), findsOneWidget);
    },
  );
}
