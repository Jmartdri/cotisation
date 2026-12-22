import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/pages/familles_page.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// S02 conforme (6.5) — liste des familles : chips de filtre à choix unique
/// (la puce 6.1 est absorbée), recherche sur nom de famille ET membres,
/// tuiles à trois chiffres, compteur AppBar, tri, badge de reconduite.
/// Horloge figée au 20/12/2026, semis direct AVANT le boot, valeurs lues par
/// les lectures seules (aucune peinture).
void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => DateTime(2026, 12, 20)),
      ]),
    );
  });

  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await coqueDeverrouillee(tester, container);
    container.read(goRouterProvider).go('/familles');
    await tester.pumpAndSettle();
  }

  // --- Semis ----------------------------------------------------------------

  Future<int> sessionActive() => db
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

  Future<int> moisOuvert(int sessionId, DateTime debut) => db
      .into(db.sessionMois)
      .insert(
        SessionMoisCompanion.insert(
          sessionId: sessionId,
          sequence: 12,
          mois: MoisCalendaire.fromDateTime(debut),
          debut: debut,
          fin: DateTime(debut.year, debut.month + 1, 0),
          statut: StatutSessionMois.ouvert,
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

  Future<int> personne(String nom, {String? prenom}) => db
      .into(db.personnes)
      .insert(PersonnesCompanion.insert(nom: nom, prenom: Value(prenom)));

  Future<int> cotiser(
    int familleId,
    int sessionId, {
    StatutAdhesionCotisation statut = StatutAdhesionCotisation.active,
    DateTime? effet,
  }) => db
      .into(db.adhesionCotisations)
      .insert(
        AdhesionCotisationsCompanion.insert(
          familleId: familleId,
          sessionId: sessionId,
          dateDebut: effet ?? DateTime(2026, 1, 1),
          debutEffet: effet ?? DateTime(2026, 1, 1),
          statut: statut,
        ),
      );

  Future<void> obliger({
    required int adhesionId,
    required int moisId,
    required int baremeId,
    required int du,
    int paye = 0,
  }) => db
      .into(db.obligationMensuelles)
      .insert(
        ObligationMensuellesCompanion.insert(
          adhesionCotisationId: adhesionId,
          sessionMoisId: moisId,
          baremeId: baremeId,
          effectif: 1,
          montantDue: du,
          montantPaye: Value(paye),
          statut: StatutObligation.enAttente,
        ),
      );

  Future<void> adherer(
    int personneId,
    int familleId, {
    required DateTime debutEffet,
  }) => db
      .into(db.adhesionFamilles)
      .insert(
        AdhesionFamillesCompanion.insert(
          personneId: personneId,
          familleId: familleId,
          debut: debutEffet,
          debutEffet: debutEffet,
          finEffet: const Value(null),
        ),
      );

  Future<void> verser(int familleId, int payeurId, int montant) => db
      .into(db.versements)
      .insert(
        VersementsCompanion.insert(
          familleId: familleId,
          payeurPersonneId: payeurId,
          montant: montant,
          date: DateTime(2026, 12, 12),
          encaissePar: 1,
          statut: StatutEcriture.valide,
        ),
      );

  /// Semis standard : 5 familles — Rakoto (2 membres dont Fidy, 30 000 de
  /// manque), Rasoa (1 membre, à jour), Aina (1 membre, 10 000 de manque),
  /// Sitraka (sortie, crédit 12 000), Bema (sortie, en retard).
  Future<({int rakoto, int rasoa, int aina, int sitraka, int bema})>
  semisStandard() async {
    final s = await sessionActive();
    final mois = await moisOuvert(s, DateTime(2026, 12, 1));
    final bar = await bareme(s, 10000);

    final rakoto = await famille('Rakoto');
    final acRakoto = await cotiser(rakoto, s);
    await obliger(adhesionId: acRakoto, moisId: mois, baremeId: bar, du: 30000);
    await adherer(
      await personne('Rakoto', prenom: 'Fidy'),
      rakoto,
      debutEffet: DateTime(2026, 1, 1),
    );
    await adherer(
      await personne('Rakoto', prenom: 'Njaka'),
      rakoto,
      debutEffet: DateTime(2026, 1, 1),
    );

    final rasoa = await famille('Rasoa');
    final acRasoa = await cotiser(rasoa, s);
    await obliger(
      adhesionId: acRasoa,
      moisId: mois,
      baremeId: bar,
      du: 10000,
      paye: 10000,
    );
    await adherer(
      await personne('Soa'),
      rasoa,
      debutEffet: DateTime(2026, 1, 1),
    );

    final aina = await famille('Aina');
    final acAina = await cotiser(aina, s);
    await obliger(adhesionId: acAina, moisId: mois, baremeId: bar, du: 10000);
    await adherer(
      await personne('Kely'),
      aina,
      debutEffet: DateTime(2026, 1, 1),
    );

    final sitraka = await famille('Sitraka', statut: StatutFamille.sortie);
    await cotiser(sitraka, s);
    await verser(sitraka, await personne('Payeur'), 12000);

    final bema = await famille('Bema', statut: StatutFamille.sortie);
    final acBema = await cotiser(bema, s);
    await obliger(adhesionId: acBema, moisId: mois, baremeId: bar, du: 10000);

    return (
      rakoto: rakoto,
      rasoa: rasoa,
      aina: aina,
      sitraka: sitraka,
      bema: bema,
    );
  }

  // --- 1. Recherche sur nom de famille ET membres -----------------------------

  testWidgets(
    'recherche membre : « Fidy » trouve sa famille, tuile « Rakoto · +2 »',
    (tester) async {
      await semisStandard();
      await boot(tester);

      await tester.enterText(
        find.byKey(const Key('recherche-familles')),
        'Fidy',
      );
      await tester.pumpAndSettle();

      final page = find.byType(FamillesPage);
      // Le nom de famille ne matche pas : la tuile porte le suffixe « · +{n} »
      // (n = membres de la famille, marbre S02).
      expect(
        find.descendant(of: page, matching: find.text('Rakoto · +2')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: page, matching: find.text('Rasoa')),
        findsNothing,
      );
      expect(
        find.descendant(of: page, matching: find.text('Aina')),
        findsNothing,
      );
      expect(
        find.descendant(of: page, matching: find.text('Sitraka')),
        findsNothing,
      );

      // Le nom de famille reste cherché : tuile simple, sans suffixe.
      await tester.enterText(
        find.byKey(const Key('recherche-familles')),
        'Raso',
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: page, matching: find.text('Rasoa')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: page, matching: find.text('Rakoto · +2')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 2. Chips de filtre (choix unique, sélection visible) -------------------

  testWidgets(
    'chip « En retard » : manque > 0 seulement, sorties exclues, sélection visible',
    (tester) async {
      await semisStandard();
      await boot(tester);

      final page = find.byType(FamillesPage);
      expect(find.byKey(const Key('chips-filtre-familles')), findsOneWidget);
      await tester.tap(find.byKey(const Key('chip-filtre-retard')));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const Key('chip-filtre-retard')))
            .selected,
        isTrue,
      );
      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const Key('chip-filtre-toutes')))
            .selected,
        isFalse,
      );
      expect(
        find.descendant(of: page, matching: find.text('Rakoto')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: page, matching: find.text('Aina')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: page, matching: find.text('Rasoa')),
        findsNothing,
      );
      // Bema est en retard MAIS sortie : « En retard » exclut les sorties.
      expect(
        find.descendant(of: page, matching: find.text('Bema')),
        findsNothing,
      );

      // « Sorties » : les deux sorties, rien d'autre.
      await tester.tap(find.byKey(const Key('chip-filtre-sorties')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: page, matching: find.text('Sitraka')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: page, matching: find.text('Bema')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: page, matching: find.text('Rakoto')),
        findsNothing,
      );

      // « Toutes » exclut les sorties et remet tout le reste.
      await tester.tap(find.byKey(const Key('chip-filtre-toutes')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: page, matching: find.text('Rakoto')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: page, matching: find.text('Sitraka')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  testWidgets('chip « Avec crédit » : crédit > 0, famille sortie incluse', (
    tester,
  ) async {
    await semisStandard();
    await boot(tester);

    final page = find.byType(FamillesPage);
    await tester.tap(find.byKey(const Key('chip-filtre-credit')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: page, matching: find.text('Sitraka')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: page, matching: find.text('Rakoto')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    await coquePropre(tester, container, db);
  });

  // --- 3. `?etat=` arrive sur la chip présélectionnée -------------------------

  testWidgets(
    '?etat=retard pré-sélectionne la chip « En retard », sans bandeau séparé',
    (tester) async {
      await semisStandard();
      await boot(tester);
      container.read(goRouterProvider).go('/familles?etat=retard');
      await tester.pumpAndSettle();

      final page = find.byType(FamillesPage);
      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const Key('chip-filtre-retard')))
            .selected,
        isTrue,
      );
      // La puce-filtre 6.1 est absorbée : plus de bandeau « Filtré : … ».
      expect(find.byKey(const Key('puce-filtre-actif')), findsNothing);
      expect(
        find.descendant(of: page, matching: find.text('Rakoto')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: page, matching: find.text('Rasoa')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  testWidgets('?etat=credit pré-sélectionne la chip « Avec crédit »', (
    tester,
  ) async {
    await semisStandard();
    await boot(tester);
    container.read(goRouterProvider).go('/familles?etat=credit');
    await tester.pumpAndSettle();

    final page = find.byType(FamillesPage);
    expect(
      tester
          .widget<ChoiceChip>(find.byKey(const Key('chip-filtre-credit')))
          .selected,
      isTrue,
    );
    expect(
      find.descendant(of: page, matching: find.text('Sitraka')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: page, matching: find.text('Rakoto')),
      findsNothing,
    );
    await coquePropre(tester, container, db);
  });

  // --- 4. Tuile à trois chiffres -----------------------------------------------

  testWidgets(
    'tuile : reste dû ambre, coche « à jour », pastille crédit, sous-titre membres · tarif',
    (tester) async {
      final semis = await semisStandard();
      await boot(tester);

      // Rakoto : reste dû 30 000 (manque du mois ouvert, lu par la lecture
      // des retards) + sous-titre effectif · tarif en vigueur.
      final tuileRakoto = find.ancestor(
        of: find.text('Rakoto'),
        matching: find.byType(FamilyTile),
      );
      expect(
        find.descendant(
          of: tuileRakoto,
          matching: find.text(AppFormats.montant(30000)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: tuileRakoto,
          matching: find.text(
            AppTexts.membresEtTarif(2, AppFormats.montant(10000)),
          ),
        ),
        findsOneWidget,
      );

      // Rasoa est à jour : coche, pas de montant dû.
      final tuileRasoa = find.ancestor(
        of: find.text('Rasoa'),
        matching: find.byType(FamilyTile),
      );
      expect(
        find.descendant(of: tuileRasoa, matching: find.text(AppTexts.aJour)),
        findsOneWidget,
      );

      // Sitraka (sortie) : pastille bleue du crédit de 12 000.
      await tester.tap(find.byKey(const Key('chip-filtre-sorties')));
      await tester.pumpAndSettle();
      final pastille = find.byKey(Key('pastille-credit-${semis.sitraka}'));
      expect(pastille, findsOneWidget);
      expect(
        find.descendant(
          of: pastille,
          matching: find.text(AppFormats.montant(12000)),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 5. Compteur AppBar --------------------------------------------------------

  testWidgets(
    'compteur AppBar : total des familles de la session, filtre inclus',
    (tester) async {
      await semisStandard();
      await boot(tester);

      expect(find.byKey(const Key('compteur-familles')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(FamillesPage),
          matching: find.text(AppTexts.compteurFamilles(5)),
        ),
        findsOneWidget,
      );
      // Le compteur est un compteur de POPULATION : il ne bouge pas au filtre.
      await tester.tap(find.byKey(const Key('chip-filtre-retard')));
      await tester.pumpAndSettle();
      expect(find.text(AppTexts.compteurFamilles(5)), findsOneWidget);
      await coquePropre(tester, container, db);
    },
  );

  // --- 6. Badge de reconduite ------------------------------------------------------

  testWidgets(
    'badge « reconduite pour {brouillon} » sur les planifiées du brouillon',
    (tester) async {
      final semis = await semisStandard();
      final brouillon = await db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              libelle: 'Session 2027',
              dateDebut: DateTime(2027, 1, 1),
              dateFin: DateTime(2027, 12, 31),
              nbMois: 12,
              statut: StatutSession.brouillon,
            ),
          );
      // Rakoto est planifiée dans le brouillon, Rasoa non.
      await cotiser(
        semis.rakoto,
        brouillon,
        statut: StatutAdhesionCotisation.planifiee,
        effet: DateTime(2027, 1, 1),
      );

      await boot(tester);

      final page = find.byType(FamillesPage);
      final badge = find.text(AppTexts.reconduitePour('Session 2027'));
      expect(find.descendant(of: page, matching: badge), findsOneWidget);
      final tuileRakoto = find.ancestor(
        of: find.text('Rakoto'),
        matching: find.byType(FamilyTile),
      );
      expect(find.descendant(of: tuileRakoto, matching: badge), findsOneWidget);
      final tuileRasoa = find.ancestor(
        of: find.text('Rasoa'),
        matching: find.byType(FamilyTile),
      );
      expect(find.descendant(of: tuileRasoa, matching: badge), findsNothing);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 7. Tri ----------------------------------------------------------------------

  testWidgets('tri « reste dû décroissant » ordonne le semis, retour au nom', (
    tester,
  ) async {
    await semisStandard();
    await boot(tester);

    // Défaut : ordre alphabétique (Aina avant Rakoto, toutes deux non sorties).
    expect(
      tester.getTopLeft(find.text('Aina')).dy <
          tester.getTopLeft(find.text('Rakoto')).dy,
      isTrue,
    );

    await tester.tap(find.byKey(const Key('bouton-tri-familles')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppTexts.triResteDuDecroissant));
    await tester.pumpAndSettle();

    // Reste dû décroissant : Rakoto (30 000) avant Aina (10 000), Rasoa (0) en
    // dernier parmi les familles affichées.
    expect(
      tester.getTopLeft(find.text('Rakoto')).dy <
          tester.getTopLeft(find.text('Aina')).dy,
      isTrue,
    );
    expect(
      tester.getTopLeft(find.text('Aina')).dy <
          tester.getTopLeft(find.text('Rasoa')).dy,
      isTrue,
    );

    // Retour au tri par nom.
    await tester.tap(find.byKey(const Key('bouton-tri-familles')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppTexts.triNom));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Aina')).dy <
          tester.getTopLeft(find.text('Rakoto')).dy,
      isTrue,
    );
    expect(tester.takeException(), isNull);
    await coquePropre(tester, container, db);
  });

  // --- 8. Vide ------------------------------------------------------------------------

  testWidgets('aucune famille : « Créer la première » mène au formulaire S03', (
    tester,
  ) async {
    await sessionActive();
    await boot(tester);

    expect(find.text(AppTexts.aucuneFamilleVide), findsOneWidget);
    await tester.tap(find.byKey(const Key('bouton-nouvelle-famille-vide')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('champ-nom-famille')), findsOneWidget);
    await coquePropre(tester, container, db);
  });
}
