import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// Lot 6.7 (Tâche 5) — « Écrans qui parlent » : une feuille de route vivante
/// là où l'écran se taisait. Chaque test épingle UNE correction, libellés
/// exacts lus à l'écran (les chiffres viennent toujours d'une lecture).
///
///  - #1 S02 sans session : plus de court-circuit muet « Aucune session ». La
///    page rend la famille hors session, une bannière explique et mène à la
///    création ; les filtres qui exigent une session (retard, crédit) sont
///    absents, jamais présents et vides.
///  - #2 feuille famille : enregistrer sans membre ne revient plus en silence,
///    la raison se lit sous le champ membres.
void main() {
  late AppDatabase db;
  late ProviderContainer container;
  final maintenant = DateTime(2026, 12, 26);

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
  tearDown(() {
    container.dispose();
  });

  /// Conteneur du test #4 : horloge hors session (26/02/2027, après la fin de
  /// la seule session 2026). Le `tearDown` libère le conteneur courant.
  ProviderContainer containerAvecHorloge(DateTime quand) {
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => quand),
      ]),
    );
    return container;
  }

  Future<void> bootFamilles(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await coqueDeverrouillee(tester, container);
    container.read(goRouterProvider).go('/familles');
    await tester.pumpAndSettle();
  }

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

  // --- #1 — S02 vivant sans session --------------------------------------------

  testWidgets(
    'S02 sans session : la famille hors session reste visible, bannière '
    '« Aucune session » avec action « Nouvelle session », filtres retard/'
    'crédit absents (la page n est plus morte)',
    (tester) async {
      // Aucune session en base : une seule famille active, donc hors session.
      await famille('Fahra');
      await bootFamilles(tester);

      // 1. La bannière explique l'état (plus d'écran nu « Aucune session »).
      expect(find.byKey(const Key('bandeau-aucune-session')), findsOneWidget);
      expect(
        find.textContaining(AppTexts.aucuneSession),
        findsWidgets,
        reason: 'la bannière nomme l état : aucune session',
      );
      expect(find.textContaining(AppTexts.guiderPremiereSession), findsWidgets);

      // 2. La famille hors session est atteignable — jamais muette (R2).
      final chip = find.byKey(const Key('chip-familles-hors-session'));
      expect(chip, findsOneWidget);
      expect(
        find.descendant(
          of: chip,
          matching: find.text(AppTexts.horsSessionCompteur(1)),
        ),
        findsOneWidget,
      );
      await tester.tap(chip);
      await tester.pumpAndSettle();
      final section = find.byKey(const Key('liste-familles-hors-session'));
      expect(section, findsOneWidget);
      expect(
        find.descendant(of: section, matching: find.text('Fahra')),
        findsOneWidget,
        reason: 'la famille hors session ne disparait plus de l écran',
      );

      // 3. Les filtres qui exigent une session sont absents (jamais vides).
      expect(find.byKey(const Key('chip-filtre-retard')), findsNothing);
      expect(find.byKey(const Key('chip-filtre-credit')), findsNothing);
      // ... mais « Toutes » et « Sorties » (qui ne dépendent pas du tarif) restent.
      expect(find.byKey(const Key('chip-filtre-toutes')), findsOneWidget);
      expect(find.byKey(const Key('chip-filtre-sorties')), findsOneWidget);

      // 4. L'action de la bannière mène bien à la création de session.
      await tester.tap(find.byKey(const Key('bouton-creer-session')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await coquePropre(tester, container, db);
    },
  );

  // --- #2 — enregistrer sans membre parle ---------------------------------------

  testWidgets(
    'Feuille famille : enregistrer sans membre ne revient plus en silence — '
    'la raison « Choisissez au moins un membre » se lit sous le champ, et '
    's efface dès qu un membre est choisi',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await coqueDeverrouillee(tester, container);
      container.read(navigateurProvider).pousser('/familles/nouvelle');
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('champ-nom-famille')),
        'Rabe',
      );
      await tester.pumpAndSettle();

      // Pas encore de membre, pas encore de refus affiché.
      expect(find.byKey(const Key('erreur-membres-requis')), findsNothing);

      // Enregistrer sans membre : le nom est valide, la raison est le membre.
      await tester.tap(find.byKey(const Key('bouton-enregistrer-famille')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('erreur-membres-requis')),
        findsOneWidget,
        reason: 'la sauvegarde refuse a voix haute, pas en silence',
      );
      expect(find.text(AppTexts.auMoinUnMembre), findsOneWidget);

      // Un membre choisi : le champ n'est plus fautif, la raison s efface.
      await tester.enterText(
        find.byKey(const Key('champ-recherche-membre')),
        'Kro',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('creer-personne-a-la-volee')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('erreur-membres-requis')), findsNothing);
      expect(tester.takeException(), isNull);

      await coquePropre(tester, container, db);
    },
  );

  // --- #3 — sortie de famille : la liste et la fiche disent la même chose --------

  testWidgets(
    'Sortie de famille (26/12) : bandeau au MOIS de sortie (01/12, pas de date '
    'décalée au 1ᵉʳ janvier suivant), la famille sort de « Toutes » et entre '
    'dans « Sorties » — liste et fiche cohérentes',
    (tester) async {
      // Session 2026 active, ouverte déc. ; Rakoto cotise (1 tête).
      final s = await db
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
      await db
          .into(db.baremes)
          .insert(
            BaremesCompanion.insert(
              sessionId: s,
              montant: 5000,
              dateDebut: DateTime(2026, 1, 1),
            ),
          );
      final personne = await db
          .into(db.personnes)
          .insert(PersonnesCompanion.insert(nom: 'Awa'));
      final rakoto = await famille('Rakoto');
      await db
          .into(db.adhesionFamilles)
          .insert(
            AdhesionFamillesCompanion.insert(
              familleId: rakoto,
              personneId: personne,
              debut: DateTime(2026, 1, 1),
              debutEffet: DateTime(2026, 12, 1),
            ),
          );
      await db
          .into(db.adhesionCotisations)
          .insert(
            AdhesionCotisationsCompanion.insert(
              familleId: rakoto,
              sessionId: s,
              dateDebut: DateTime(2026, 1, 1),
              debutEffet: DateTime(2026, 12, 1),
              statut: StatutAdhesionCotisation.active,
            ),
          );

      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await coqueDeverrouillee(tester, container);
      container.read(navigateurProvider).pousser('/familles/$rakoto');
      await tester.pumpAndSettle();

      // Marquer sortie depuis le menu ⋯ → feuille S12 → confirmer (aujourdhui).
      await tester.tap(find.byKey(const Key('menu-plus-famille')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('marquer-sortie')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bouton-resilier-famille')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, AppTexts.marquerSortie),
      );
      await tester.pumpAndSettle();
      var garde = 0;
      while (find.text(AppTexts.familleSortieMarquee).evaluate().isEmpty &&
          garde++ < 20) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();

      // Bandeau : le MOIS de sortie (01/12/2026 inclusif, règle 6 neuve),
      // jamais une date décalée au 1ᵉʳ janvier suivant (le péché 1.4.0+5).
      expect(find.byKey(const Key('bandeau-sortie')), findsOneWidget);
      final bandeau = find.descendant(
        of: find.byKey(const Key('bandeau-sortie')),
        matching: find.text(AppTexts.familleSortieLe('01/12/2026')),
      );
      expect(bandeau, findsOneWidget);
      expect(
        find.text(AppTexts.familleSortieLe('01/01/2027')),
        findsNothing,
        reason: 'la sortie ne se peint plus au premier janvier suivant',
      );

      // S02 : « Toutes » ne la rend plus ; « Sorties » la rend.
      container.read(goRouterProvider).go('/familles');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chip-filtre-sorties')));
      await tester.pumpAndSettle();
      expect(
        find.text('Rakoto'),
        findsWidgets,
        reason: 'la famille sortie est dans le filtre Sorties',
      );
      await tester.tap(find.byKey(const Key('chip-filtre-toutes')));
      await tester.pumpAndSettle();
      expect(
        find.text('Rakoto'),
        findsNothing,
        reason: '« Toutes » ne rend plus une famille sortie',
      );
      expect(tester.takeException(), isNull);

      await coquePropre(tester, container, db);
    },
  );

  // --- #4 — Rembourser le crédit : la date proposée est une borne utilisable ------

  testWidgets(
    'Rembourser le crédit hors session : la feuille ne propose plus une date '
    'déjà refusée — elle propose d office le dernier jour de la session la '
    'plus récente (le champ date lit le 31/12/2026, pas « Aujourd hui »)',
    (tester) async {
      // Session 2026 cloturee (le 31/12 est sa derniere journee utilisable),
      // horloge figee au 26/02/2027 : aujourd hui ne tombe dans AUCUNE session.
      await db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              libelle: 'S-2026',
              dateDebut: DateTime(2026, 1, 1),
              dateFin: DateTime(2026, 12, 31),
              nbMois: 12,
              statut: StatutSession.cloturee,
            ),
          );
      final personne = await db
          .into(db.personnes)
          .insert(PersonnesCompanion.insert(nom: 'Awa'));
      final rakoto = await famille('Rakoto');
      // Crédit créé hors écran : la vue solde_famille n'exige aucune obligation.
      await db
          .into(db.versements)
          .insert(
            VersementsCompanion.insert(
              familleId: rakoto,
              payeurPersonneId: personne,
              montant: 5000,
              date: DateTime(2026, 12, 1),
              encaissePar: 1,
              statut: StatutEcriture.valide,
            ),
          );
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await coqueDeverrouillee(
        tester,
        containerAvecHorloge(DateTime(2027, 2, 26)),
      );
      container
          .read(goRouterProvider)
          .push(
            '/decaissement/nouveau?familleId=$rakoto&motif=rembourseCredit',
          );
      await tester.pumpAndSettle();

      // Le champ date ne dit plus « Aujourd'hui » (26/02/2027 serait refusé) :
      // il propose la borne la plus récente encore rattachable, relue à l'écran.
      expect(find.text(AppTexts.aujourdhui), findsNothing);
      expect(
        find.text(AppFormats.date(DateTime(2026, 12, 31))),
        findsOneWidget,
        reason: 'la date proposee est le dernier jour de session',
      );
      // Et cette date est bien couverte par une session : le refus ne tombe pas.
      expect(find.text('S-2026'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await coquePropre(tester, container, db);
    },
  );

  // --- #6/#7 — le succès se dit aussi (retour d'action après enregistrement) --

  testWidgets(
    'Enregistrement de session réussi : lécran le dit (« Session enregistrée. »), '
    'pas seulement les refus',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await coqueDeverrouillee(tester, container);
      container.read(navigateurProvider).pousser('/plus/sessions/nouvelle');
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('champ-libelle')), 'S-2026');
      await tester.enterText(
        find.byKey(const Key('champ-date-debut')),
        '01/01/2026',
      );
      await tester.enterText(find.byKey(const Key('champ-bareme')), '5000');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bouton-enregistrer-session')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.text(AppTexts.sessionEnregistree),
        findsOneWidget,
        reason: 'le succès d enregistrement se lit, pas seulement l erreur',
      );

      await tester.pumpAndSettle();
      await coquePropre(tester, container, db);
    },
  );

  testWidgets(
    'Enregistrement de famille réussi : la liste le dit (« Famille créée. »), '
    'pas seulement les refus',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await coqueDeverrouillee(tester, container);
      container.read(navigateurProvider).pousser('/familles/nouvelle');
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('champ-nom-famille')),
        'Rabe',
      );
      await tester.enterText(
        find.byKey(const Key('champ-recherche-membre')),
        'Kro',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('creer-personne-a-la-volee')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bouton-enregistrer-famille')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.text(AppTexts.familleEnregistree),
        findsOneWidget,
        reason: 'le succès de création se lit après le retour à la liste',
      );

      await tester.pumpAndSettle();
      await coquePropre(tester, container, db);
    },
  );
}
