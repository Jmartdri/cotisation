import 'dart:io';

import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/repositories/savegarde.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/active_session_provider.dart';
import 'package:cotisation/presentation/caisse_controllers.dart'
    show repertoireExportProvider;
import 'package:cotisation/presentation/pages/familles_page.dart';
import 'package:cotisation/presentation/pages/reconduction_page.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// S01 complet (6.1) — blocs de l'accueil : mois en cours, changements au
/// 1ᵉʳ prochain, en retard, crédits de sortie, rappel de sauvegarde. Horloge
/// figée au 20/12/2026, semis direct dans la base AVANT le boot de la coque.
void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late _SavegardeFaute sauvegarde;
  late Directory repertoireExport;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    sauvegarde = _SavegardeFaute();
    repertoireExport = Directory.systemTemp.createTempSync('s01_export');
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => DateTime(2026, 12, 20)),
        savegardeProvider.overrideWithValue(sauvegarde),
        // L'export S26 écrit dans un dossier temporaire (même seam que le
        // test S26) : le geste complet doit être pilotable depuis S01.
        repertoireExportProvider.overrideWith(
          (_) async => repertoireExport.path,
        ),
      ]),
    );
  });

  // Pas de tearDown : la fermeture container+db se fait dans le corps du
  // test via `coquePropre` (précédent versement_s13_test).

  /// Boot sur une surface haute : la `ListView` de l'accueil construit paresseusement
  /// ses enfants et, à 600 px, les blocs du bas ne seraient jamais montés.
  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await coqueDeverrouillee(tester, container);
  }

  // --- Semis (mêmes formes que test/data/accueil_lectures_test) ------------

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

  Future<int> personne(String nom) =>
      db.into(db.personnes).insert(PersonnesCompanion.insert(nom: nom));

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
    DateTime? finEffet,
  }) => db
      .into(db.adhesionFamilles)
      .insert(
        AdhesionFamillesCompanion.insert(
          personneId: personneId,
          familleId: familleId,
          debut: debutEffet,
          debutEffet: debutEffet,
          finEffet: Value(finEffet),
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

  /// Famille cotisant dans la session avec une due du mois ouvert.
  Future<void> familleAvecDue(
    String nom,
    int sessionId,
    int moisId,
    int baremeId, {
    required int du,
    int paye = 0,
  }) async {
    final f = await famille(nom);
    final ac = await cotiser(f, sessionId);
    await obliger(
      adhesionId: ac,
      moisId: moisId,
      baremeId: baremeId,
      du: du,
      paye: paye,
    );
  }

  // --- 1. Mois en cours ------------------------------------------------------

  testWidgets('mois en cours : dû en grand, ligne encaissé/reste, barre', (
    tester,
  ) async {
    final s = await sessionActive();
    final mois = await moisOuvert(s, DateTime(2026, 12, 1));
    final bar = await bareme(s, 124000);
    final f = await famille('Rakoto');
    final ac = await cotiser(f, s);
    await obliger(
      adhesionId: ac,
      moisId: mois,
      baremeId: bar,
      du: 124000,
      paye: 98000,
    );

    await boot(tester);

    final bloc = find.byKey(const Key('bloc-mois-en-cours'));
    expect(bloc, findsOneWidget);
    expect(
      find.descendant(
        of: bloc,
        matching: find.textContaining(AppFormats.mois(DateTime(2026, 12, 1))),
      ),
      findsOneWidget,
    );
    // Le grand nombre est le dû, jamais le reste.
    expect(
      find.descendant(
        of: bloc,
        matching: find.text(AppFormats.montant(124000)),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: bloc,
        matching: find.text(
          AppTexts.encaisseReste(
            AppFormats.montant(98000),
            AppFormats.montant(26000),
          ),
        ),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<LinearProgressIndicator>(
            find.descendant(
              of: bloc,
              matching: find.byType(LinearProgressIndicator),
            ),
          )
          .value,
      closeTo(98000 / 124000, 0.001),
    );
    expect(tester.takeException(), isNull);
    await coquePropre(tester, container, db);
  });

  // --- 2. Jamais de zéro mensonger -------------------------------------------

  testWidgets('mois ouvert sans aucune due : bloc mois en cours absent', (
    tester,
  ) async {
    final s = await sessionActive();
    await moisOuvert(s, DateTime(2026, 12, 1));

    await boot(tester);

    expect(find.byKey(const Key('bloc-mois-en-cours')), findsNothing);
    expect(tester.takeException(), isNull);
    await coquePropre(tester, container, db);
  });

  // --- 3. En retard + cible « Tout voir » ------------------------------------

  testWidgets(
    'en retard : noms et manques, « Tout voir » → familles filtrées',
    (tester) async {
      final s = await sessionActive();
      final mois = await moisOuvert(s, DateTime(2026, 12, 1));
      final bar = await bareme(s, 10000);
      await familleAvecDue('RetardA', s, mois, bar, du: 30000);
      await familleAvecDue('RetardB', s, mois, bar, du: 20000);
      await familleAvecDue('APoint', s, mois, bar, du: 10000, paye: 10000);

      await boot(tester);

      final bloc = find.byKey(const Key('bloc-en-retard'));
      expect(
        find.descendant(of: bloc, matching: find.text('RetardA')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: bloc, matching: find.text('RetardB')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: bloc,
          matching: find.textContaining(AppFormats.montant(30000)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: bloc, matching: find.text('APoint')),
        findsNothing,
      );

      await tester.tap(
        find.descendant(of: bloc, matching: find.text(AppTexts.toutVoir)),
      );
      await tester.pumpAndSettle();

      // La liste affichée est filtrée sur les retards : les deux familles en
      // retard restent, la famille à jour disparaît.
      final page = find.byType(FamillesPage);
      expect(
        find.descendant(of: page, matching: find.text('RetardA')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: page, matching: find.text('RetardB')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: page, matching: find.text('APoint')),
        findsNothing,
      );
      await coquePropre(tester, container, db);
    },
  );

  testWidgets(
    'en retard : en-tête = total des retards, 5 lignes affichées maximum',
    (tester) async {
      final s = await sessionActive();
      final mois = await moisOuvert(s, DateTime(2026, 12, 1));
      final bar = await bareme(s, 10000);
      // 7 familles en retard, manques décroissants (F1 = plus gros manque).
      for (var i = 1; i <= 7; i++) {
        await familleAvecDue('F$i', s, mois, bar, du: (8 - i) * 10000);
      }

      await boot(tester);

      final bloc = find.byKey(const Key('bloc-en-retard'));
      expect(bloc, findsOneWidget);
      // L'en-tête peint le TOTAL (7), pas le nombre de lignes affichées.
      expect(
        find.descendant(
          of: bloc,
          matching: find.text(AppTexts.enRetardCompteur(7)),
        ),
        findsOneWidget,
      );
      // Le plafonnement est un choix d'affichage : seules les 5 premières
      // lignes (manque décroissant) sont peintes.
      expect(
        find.descendant(
          of: bloc,
          matching: find.textContaining(AppTexts.manqueLabel),
        ),
        findsNWidgets(5),
      );
      for (final nom in ['F1', 'F2', 'F3', 'F4', 'F5']) {
        expect(
          find.descendant(of: bloc, matching: find.text(nom)),
          findsOneWidget,
          reason: nom,
        );
      }
      expect(
        find.descendant(of: bloc, matching: find.text('F6')),
        findsNothing,
      );
      expect(
        find.descendant(of: bloc, matching: find.text('F7')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  testWidgets(
    'détour par les onglets : le filtre ?etat= reste actif mais visible et '
    'réglable',
    (tester) async {
      final s = await sessionActive();
      final mois = await moisOuvert(s, DateTime(2026, 12, 1));
      final bar = await bareme(s, 10000);
      await familleAvecDue('RetardA', s, mois, bar, du: 30000);
      await familleAvecDue('APoint', s, mois, bar, du: 10000, paye: 10000);

      await boot(tester);

      // Accueil → « Tout voir » → Familles filtrée sur les retards.
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('bloc-en-retard')),
          matching: find.text(AppTexts.toutVoir),
        ),
      );
      await tester.pumpAndSettle();

      // Détour : onglet Accueil puis retour par onglet Familles (goBranch —
      // le pageBuilder n'est pas rejoué, l'état filtré survit).
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(AppTexts.accueil),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(AppTexts.familles),
        ),
      );
      await tester.pumpAndSettle();

      // Comportement voulu (6.5) : la liste reste filtrée et le filtre est
      // VISIBLE — la chip « En retard » est sélectionnée (les chips S02 ont
      // absorbé la puce-filtre 6.1, plus de bandeau séparé) — et RÉGLABLE.
      final page = find.byType(FamillesPage);
      expect(find.byKey(const Key('puce-filtre-actif')), findsNothing);
      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const Key('chip-filtre-retard')))
            .selected,
        isTrue,
      );
      expect(
        find.descendant(of: page, matching: find.text('RetardA')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: page, matching: find.text('APoint')),
        findsNothing,
      );

      // Échappatoire : chip « Toutes » → toutes les familles, et c'est elle
      // qui porte désormais la sélection.
      await tester.tap(find.byKey(const Key('chip-filtre-toutes')));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const Key('chip-filtre-toutes')))
            .selected,
        isTrue,
      );
      expect(
        find.descendant(of: page, matching: find.text('RetardA')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: page, matching: find.text('APoint')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 4. Tout à jour ----------------------------------------------------------

  testWidgets(
    'aucun retard avec mois ouvert : « toutes les familles sont à jour »',
    (tester) async {
      final s = await sessionActive();
      final mois = await moisOuvert(s, DateTime(2026, 12, 1));
      final bar = await bareme(s, 10000);
      await familleAvecDue('Zeta', s, mois, bar, du: 10000, paye: 10000);

      await boot(tester);

      expect(find.byKey(const Key('bloc-en-retard')), findsOneWidget);
      expect(find.text(AppTexts.toutesFamillesAJour), findsOneWidget);
      await coquePropre(tester, container, db);
    },
  );

  testWidgets(
    'mois ouvert sans aucune famille inscrite : pas de verdict « à jour »',
    (tester) async {
      // Suivi 6.1 (6.5) : on ne déclare personne à jour quand il n'y a
      // personne à juger — mois ouvert, zéro inscription, zéro retard.
      final s = await sessionActive();
      await moisOuvert(s, DateTime(2026, 12, 1));
      await bareme(s, 10000);

      await boot(tester);

      expect(find.text(AppTexts.toutesFamillesAJour), findsNothing);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 5. Crédits de sortie ----------------------------------------------------

  testWidgets(
    'crédits de sortie : compteur + somme, tap → familles filtrées crédit',
    (tester) async {
      final s = await sessionActive();
      await moisOuvert(s, DateTime(2026, 12, 1));
      final sortie = await famille('Sitraka', statut: StatutFamille.sortie);
      await cotiser(sortie, s);
      final payeur = await personne('Payeur');
      await verser(sortie, payeur, 12000);
      final sansSolde = await famille('Tongolo');
      await cotiser(sansSolde, s);

      await boot(tester);

      final resume = AppTexts.creditsSortiesResume(
        1,
        AppFormats.montant(12000),
      );
      final bloc = find.byKey(const Key('bloc-credits-sorties'));
      expect(bloc, findsOneWidget);
      expect(
        find.descendant(of: bloc, matching: find.text(resume)),
        findsOneWidget,
      );

      await tester.tap(find.descendant(of: bloc, matching: find.text(resume)));
      await tester.pumpAndSettle();

      final page = find.byType(FamillesPage);
      expect(
        find.descendant(of: page, matching: find.text('Sitraka')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: page, matching: find.text('Tongolo')),
        findsNothing,
      );
      await coquePropre(tester, container, db);
    },
  );

  // --- 6. Rappel de sauvegarde --------------------------------------------------

  testWidgets('rappel sauvegarde : jamais sauvegardé → visible avec bouton', (
    tester,
  ) async {
    await sessionActive();
    sauvegarde.ms = null;

    await boot(tester);

    expect(find.byKey(const Key('bloc-rappel-sauvegarde')), findsOneWidget);
    expect(find.text(AppTexts.sauvegardeJamais), findsOneWidget);
    expect(find.text(AppTexts.faire), findsOneWidget);
    await coquePropre(tester, container, db);
  });

  testWidgets('rappel sauvegarde : sauvegarde d il y a 3 jours → absent', (
    tester,
  ) async {
    await sessionActive();
    sauvegarde.ms = DateTime(2026, 12, 17).millisecondsSinceEpoch;

    await boot(tester);

    expect(find.byKey(const Key('bloc-rappel-sauvegarde')), findsNothing);
    await coquePropre(tester, container, db);
  });

  testWidgets('rappel sauvegarde : il y a 12 jours → visible avec ancienneté', (
    tester,
  ) async {
    await sessionActive();
    sauvegarde.ms = DateTime(2026, 12, 8).millisecondsSinceEpoch;

    await boot(tester);

    expect(find.byKey(const Key('bloc-rappel-sauvegarde')), findsOneWidget);
    expect(find.text(AppTexts.sauvegardeIlYA(12)), findsOneWidget);
    await coquePropre(tester, container, db);
  });

  testWidgets('export réussi depuis S26 éteint le rappel de l’accueil', (
    tester,
  ) async {
    await sessionActive();
    sauvegarde.ms = DateTime(2026, 12, 8).millisecondsSinceEpoch;

    await boot(tester);

    // Rappel visible (sauvegarde vieille de 12 j) → « Faire » mène à S26.
    expect(find.byKey(const Key('bloc-rappel-sauvegarde')), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('bloc-rappel-sauvegarde')),
        matching: find.text(AppTexts.faire),
      ),
    );
    await tester.pumpAndSettle();

    // Geste complet de l'export, comme l'usager : tap « Exporter maintenant ».
    expect(find.text(AppTexts.exporterMaintenant), findsOneWidget);
    await tester.tap(find.text(AppTexts.exporterMaintenant));
    await tester.pumpAndSettle();
    expect(
      sauvegarde.ms,
      DateTime(2026, 12, 20).millisecondsSinceEpoch,
      reason: 'l’export doit avoir marqué l’horodatage (horloge figée)',
    );

    // Retour à l’accueil : le rappel doit s’être éteint sans redémarrage.
    container.read(navigateurProvider).aller('/accueil');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('bloc-rappel-sauvegarde')), findsNothing);
    expect(tester.takeException(), isNull);
    await coquePropre(tester, container, db);
  });

  // --- 7. Changements au 1ᵉʳ prochain ---------------------------------------------

  testWidgets('changements au 1ᵉʳ prochain : mouvements + projection du dû', (
    tester,
  ) async {
    final s = await sessionActive();
    final mois = await moisOuvert(s, DateTime(2026, 12, 1));
    final bar = await bareme(s, 16000);
    final f = await famille('Rakoto');
    final ac = await cotiser(f, s);
    await obliger(adhesionId: ac, moisId: mois, baremeId: bar, du: 124000);
    // Effectif au 01/01/2027 = 9 : 6 stables + 2 entrées du jour + la sortie
    // du jour (6.7 : le mois de sortie compte, P est encore une tête).
    for (var i = 0; i < 6; i++) {
      await adherer(await personne('S$i'), f, debutEffet: DateTime(2026, 1, 1));
    }
    for (var i = 0; i < 2; i++) {
      await adherer(await personne('E$i'), f, debutEffet: DateTime(2027, 1, 1));
    }
    await adherer(
      await personne('P'),
      f,
      debutEffet: DateTime(2026, 1, 1),
      finEffet: DateTime(2027, 1, 1),
    );

    await boot(tester);

    final bloc = find.byKey(const Key('bloc-changements'));
    expect(bloc, findsOneWidget);
    expect(
      find.descendant(
        of: bloc,
        matching: find.text(
          AppTexts.au1erProchain(AppFormats.mois(DateTime(2027, 1, 1)), 2, 1),
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: bloc,
        matching: find.text(
          AppTexts.projectionDu(
            AppFormats.montant(124000),
            AppFormats.montant(9 * 16000),
          ),
        ),
      ),
      findsOneWidget,
    );
    await coquePropre(tester, container, db);
  });

  testWidgets('aucun mouvement au 1ᵉʳ prochain : bloc changements absent', (
    tester,
  ) async {
    final s = await sessionActive();
    final mois = await moisOuvert(s, DateTime(2026, 12, 1));
    final bar = await bareme(s, 16000);
    final f = await famille('Rakoto');
    final ac = await cotiser(f, s);
    await obliger(adhesionId: ac, moisId: mois, baremeId: bar, du: 124000);
    await adherer(await personne('S1'), f, debutEffet: DateTime(2026, 1, 1));

    await boot(tester);

    expect(find.byKey(const Key('bloc-changements')), findsNothing);
    await coquePropre(tester, container, db);
  });

  // --- 8. Aucun mois ouvert --------------------------------------------------------

  testWidgets(
    'pas de mois ouvert : pas de carte mois en cours, aucune exception',
    (tester) async {
      await sessionActive();

      await boot(tester);

      expect(find.byKey(const Key('bloc-mois-en-cours')), findsNothing);
      // Pas de mois ouvert → aucun verdict « tout à jour » non plus.
      expect(find.text(AppTexts.toutesFamillesAJour), findsNothing);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 9. Session brouillon ----------------------------------------------------

  testWidgets(
    'session brouillon : carte reconduction, aucun bloc métier, tap → S21',
    (tester) async {
      // Semis de DE QUOI : si le masquage brouillon sautait, les blocs
      // seraient peints (chacune des lectures ci-dessous rend des données).
      final active = await sessionActive();
      final mois = await moisOuvert(active, DateTime(2026, 12, 1));
      final bar = await bareme(active, 10000);
      await familleAvecDue('RetardA', active, mois, bar, du: 30000);
      final sortie = await famille('Sitraka', statut: StatutFamille.sortie);
      await cotiser(sortie, active);
      await verser(sortie, await personne('Payeur'), 12000);
      // Adhésion prenant effet au 1ᵉʳ du mois suivant → bloc changements populated.
      await adherer(
        await personne('Entrant'),
        sortie,
        debutEffet: DateTime(2027, 1, 1),
      );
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

      await boot(tester);
      container.read(activeSessionProvider.notifier).selectionner(brouillon);
      await tester.pumpAndSettle();

      final carte = find.byKey(const Key('carte-reconduction'));
      expect(carte, findsOneWidget);
      expect(
        find.descendant(
          of: carte,
          matching: find.text(AppTexts.continuerReconduction),
        ),
        findsOneWidget,
      );
      // Un brouillon n'a pas de mois ouvert : les blocs mois/retards/crédits
      // ne sont pas peints même si les lectures correspondantes ont des
      // données (verdict « à jour » compris).
      expect(find.byKey(const Key('bloc-mois-en-cours')), findsNothing);
      expect(find.byKey(const Key('bloc-changements')), findsNothing);
      expect(find.byKey(const Key('bloc-en-retard')), findsNothing);
      expect(find.byKey(const Key('bloc-credits-sorties')), findsNothing);
      expect(find.text(AppTexts.toutesFamillesAJour), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(carte);
      await tester.pumpAndSettle();
      expect(find.byType(ReconductionPage), findsOneWidget);
      await coquePropre(tester, container, db);
    },
  );

  // --- 10. Intégration : un encaissement fait bouger la carte en live ----------

  testWidgets(
    'encaissement 20 000 via VersementService : carte mise à jour sans reboot',
    (tester) async {
      final s = await sessionActive();
      final mois = await moisOuvert(s, DateTime(2026, 12, 1));
      final bar = await bareme(s, 50000);
      final f = await famille('Rakoto');
      final ac = await cotiser(f, s);
      await obliger(adhesionId: ac, moisId: mois, baremeId: bar, du: 50000);
      final payeur = await personne('Awa');

      await boot(tester);

      final bloc = find.byKey(const Key('bloc-mois-en-cours'));
      expect(bloc, findsOneWidget);
      expect(
        find.descendant(
          of: bloc,
          matching: find.text(
            AppTexts.encaisseReste(
              AppFormats.montant(0),
              AppFormats.montant(50000),
            ),
          ),
        ),
        findsOneWidget,
      );

      // Même chemin que S13 : le service lettré FIFO, sans redémarrer la
      // coque — le watch drift doit atteindre la carte tout seul.
      await container
          .read(versementServiceProvider)
          .encaisser(
            familleId: f,
            payeurPersonneId: payeur,
            montant: Montant.positif(20000),
            date: DateTime(2026, 12, 19),
            encaissePar: 1,
          );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: bloc,
          matching: find.text(
            AppTexts.encaisseReste(
              AppFormats.montant(20000),
              AppFormats.montant(30000),
            ),
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );
}

/// Faute du port de sauvegarde : horodatage piloté par le test (le port réel
/// garde un statique en mémoire qui fuiterait entre tests).
class _SavegardeFaute implements Savegarde {
  int? ms;

  @override
  Future<int?> derniereExport() async => ms;

  @override
  Future<void> marquerExport(DateTime instant) async =>
      ms = instant.millisecondsSinceEpoch;

  @override
  Future<File> exporter({
    required Directory repertoire,
    required DateTime date,
  }) async =>
      // Écrit un vrai fichier là où la page lui dit d'écrire : le geste
      // complet d'export (S26) doit être testable sans plugin.
      File('${repertoire.path}\\cotisation-export.db')..writeAsStringSync('x');

  @override
  Future<void> restaurer(String cheminSource, String cheminCible) async {}
}
