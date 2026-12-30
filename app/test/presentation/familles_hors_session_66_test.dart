import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/pages/famille_detail_page.dart';
import 'package:cotisation/presentation/pages/familles_page.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// 6.6 T4 (R2/R6) — les familles **hors session** restent visibles : puce
/// comptée dans S02 (jamais muette : absente quand rien n'est hors session),
/// section dépliable, puis feuille « Inscrire à la session » depuis le menu ⋯
/// de la fiche (patron 6.5) — session cible, première facture annoncée (règle
/// 7, T3), écriture réelle relue en base. Horloge figée au 20/12/2026 :
/// l'effet d'inscription est le 1ᵉʳ décembre 2026 (règle 4 neuve 6.7).
void main() {
  late AppDatabase db;
  late ProviderContainer container;
  final maintenant = DateTime(2026, 12, 20);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => maintenant),
      ]),
    );
  });

  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await coqueDeverrouillee(tester, container);
  }

  Future<void> bootFamilles(WidgetTester tester) async {
    await boot(tester);
    container.read(goRouterProvider).go('/familles');
    await tester.pumpAndSettle();
  }

  Future<void> ouvrirFiche(WidgetTester tester, int familleId) async {
    await boot(tester);
    container.read(navigateurProvider).pousser('/familles/$familleId');
    await tester.pumpAndSettle();
  }

  // --- Semis ------------------------------------------------------------------

  Future<int> sessionActive({
    StatutSession statut = StatutSession.active,
    String libelle = 'S-2026',
  }) => db
      .into(db.sessions)
      .insert(
        SessionsCompanion.insert(
          libelle: libelle,
          dateDebut: DateTime(2026, 1, 1),
          dateFin: DateTime(2026, 12, 31),
          nbMois: 12,
          statut: statut,
        ),
      );

  Future<int> bareme(int sessionId, int montant) => db
      .into(db.baremes)
      .insert(
        BaremesCompanion.insert(
          sessionId: sessionId,
          montant: montant,
          dateDebut: DateTime(2026, 1, 1),
        ),
      );

  Future<int> famille(
    String nom, {
    StatutFamille statut = StatutFamille.active,
  }) => db
      .into(db.familles)
      .insert(
        FamillesCompanion.insert(
          nom: nom,
          dateCreation: DateTime(2026, 1, 1),
          statut: statut,
        ),
      );

  Future<int> cotiser(int familleId, int sessionId) => db
      .into(db.adhesionCotisations)
      .insert(
        AdhesionCotisationsCompanion.insert(
          familleId: familleId,
          sessionId: sessionId,
          dateDebut: DateTime(2026, 1, 1),
          debutEffet: DateTime(2026, 1, 1),
          statut: StatutAdhesionCotisation.active,
        ),
      );

  /// Rakoto est inscrite à la session active, Fahra est **hors session**.
  Future<({int session, int rakoto, int fahra})> semis() async {
    final s = await sessionActive();
    await bareme(s, 10000);
    final rakoto = await famille('Rakoto');
    await cotiser(rakoto, s);
    final fahra = await famille('Fahra');
    return (session: s, rakoto: rakoto, fahra: fahra);
  }

  /// Monte jusqu'à l'apparition du snack (geste asynchrone, précédent S22).
  Future<void> attendreSnack(WidgetTester tester, String texte) async {
    var garde = 0;
    while (find.text(texte).evaluate().isEmpty && garde++ < 20) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  // --- a. La hors session est visible, la liste principale est intacte ---------

  testWidgets(
    'famille hors session : puce comptée « Hors session (1) », section '
    'dépliable avec sa tuile, liste principale = familles de la session',
    (tester) async {
      final semis_ = await semis();
      await bootFamilles(tester);

      final page = find.byType(FamillesPage);
      // Liste principale : uniquement les familles de la session (inchangé).
      expect(
        find.descendant(of: page, matching: find.text('Rakoto')),
        findsOneWidget,
      );

      // Puce comptée, jamais muette : la section est repliée par défaut.
      final chip = find.byKey(const Key('chip-familles-hors-session'));
      expect(chip, findsOneWidget);
      expect(
        find.descendant(
          of: chip,
          matching: find.text(AppTexts.horsSessionCompteur(1)),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('liste-familles-hors-session')),
        findsNothing,
      );
      expect(find.text('Fahra'), findsNothing);

      // Tap sur la puce → la tuile hors session apparaît.
      await tester.tap(chip);
      await tester.pumpAndSettle();
      final section = find.byKey(const Key('liste-familles-hors-session'));
      expect(section, findsOneWidget);
      expect(
        find.descendant(of: section, matching: find.text('Fahra')),
        findsOneWidget,
      );

      // Tap sur la tuile → la fiche famille existante.
      await tester.tap(
        find.descendant(of: section, matching: find.text('Fahra')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FamilleDetailPage), findsOneWidget);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
      expect(semis_.fahra, isNotNull);
    },
  );

  testWidgets(
    'aucune famille hors session : aucune puce, aucun compteur muet',
    (tester) async {
      final s = await sessionActive();
      await bareme(s, 10000);
      final rakoto = await famille('Rakoto');
      await cotiser(rakoto, s);
      await bootFamilles(tester);

      expect(find.byKey(const Key('chip-familles-hors-session')), findsNothing);
      expect(find.text(AppTexts.horsSessionCompteur(0)), findsNothing);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- b. Feuille « Inscrire à la session » depuis le menu ⋯ -------------------

  testWidgets(
    'fiche hors session : menu ⋯ → « Inscrire à la session » → confirmer → '
    'adhésion créée au 1ᵉʳ du mois de la date, famille rendue dans la liste session',
    (tester) async {
      final semis_ = await semis();
      await ouvrirFiche(tester, semis_.fahra);

      await tester.tap(find.byKey(const Key('menu-plus-famille')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-inscrire-session')));
      await tester.pumpAndSettle();

      // Feuille (patron 6.5) : session cible + dates + première facture règle 7.
      expect(find.byKey(const Key('feuille-inscrire-session')), findsOneWidget);
      expect(
        find.text(AppTexts.inscrireSessionCible('S-2026')),
        findsOneWidget,
      );
      expect(
        find.text(
          AppTexts.inscrireSessionDates(
            AppFormats.date(DateTime(2026, 1, 1)),
            AppFormats.date(DateTime(2026, 12, 31)),
          ),
        ),
        findsOneWidget,
      );
      // Règle 38 : le défaut est max(naissance famille, 1ᵉʳ jour de session)
      // = 01/01/2026, plus jamais le 1ᵉʳ du mois courant (décembre ici).
      expect(
        find.text(AppTexts.premiereFactureLe(DateTime(2026, 1, 1))),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('bouton-inscrire-confirmer')));
      await attendreSnack(tester, AppTexts.familleInscriteSession);
      await tester.pumpAndSettle();

      // Relecture en base : adhésion créée dans la session active, effet au
      // 1ᵉʳ du mois de la date (règle 4 neuve 6.7).
      List<AdhesionCotisationRow> adhesions = const [];
      await tester.runAsync(() async {
        adhesions = await (db.select(
          db.adhesionCotisations,
        )..where((t) => t.familleId.equals(semis_.fahra))).get();
      });
      expect(adhesions, hasLength(1));
      expect(adhesions.single.sessionId, semis_.session);
      expect(adhesions.single.debutEffet, DateTime(2026, 1, 1));

      // La famille est déplacée dans la liste de la session ; la puce
      // « Hors session » a disparu (plus rien n'attend).
      container.read(goRouterProvider).go('/familles');
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(FamillesPage),
          matching: find.text('Fahra'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('chip-familles-hors-session')), findsNothing);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- c. Aucune session active : la feuille explique (D2) ---------------------

  testWidgets(
    'aucune session active : la feuille explique et ne propose pas de '
    'confirmation (l\'inscription reste le geste hors session D36)',
    (tester) async {
      await sessionActive(statut: StatutSession.cloturee, libelle: 'S-2025');
      final fahra = await famille('Fahra');
      await ouvrirFiche(tester, fahra);

      await tester.tap(find.byKey(const Key('menu-plus-famille')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-inscrire-session')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('feuille-inscrire-session')), findsOneWidget);
      expect(find.byKey(const Key('bouton-inscrire-confirmer')), findsNothing);
      final message = find.text(
        AppTexts.inscrireSessionClotureeExplication('S-2025'),
      );
      expect(message, findsOneWidget);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );
}
