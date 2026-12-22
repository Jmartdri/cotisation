import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/active_session_provider.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// S23 — assistant de reconduction (tâche 6.4) : stepper ① Session ② Familles
/// ③ Récap, coches persistées IMMÉDIATEMENT (l'état coché vient de la base),
/// récap asserté et validation + bascule O4 à l'ouverture du premier mois.
/// Horloge figée au 20/12/2026 ; le parcours DoD l'avance au 01/01/2027.
void main() {
  late AppDatabase db;
  late ProviderContainer container;
  var maintenant = DateTime(2026, 12, 20);

  setUp(() async {
    maintenant = DateTime(2026, 12, 20);
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => maintenant),
      ]),
    );
  });

  /// Boot coque haute + ouverture de S23 sur le brouillon rendu courant
  /// (le geste réel : carte brouillon → Continuer sélectionne le brouillon).
  Future<void> bootS23(WidgetTester tester, {int? cible}) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await coqueDeverrouillee(tester, container);
    if (cible != null) {
      container.read(activeSessionProvider.notifier).selectionner(cible);
    }
    container.read(goRouterProvider).push('/plus/reconduction');
    await tester.pumpAndSettle();
  }

  Future<void> allerEtape(WidgetTester tester, String libelle) async {
    await tester.tap(find.text(libelle));
    await tester.pumpAndSettle();
  }

  bool coche(WidgetTester tester, int familleId) =>
      tester
          .widget<CheckboxListTile>(
            find.byKey(Key('reconduire-famille-$familleId')),
          )
          .value ??
      false;

  // --- Semis (mêmes formes que sessions_s20_test) -----------------------------

  Future<int> session(
    String libelle, {
    StatutSession statut = StatutSession.active,
    DateTime? debut,
    DateTime? fin,
  }) => db
      .into(db.sessions)
      .insert(
        SessionsCompanion.insert(
          libelle: libelle,
          dateDebut: debut ?? DateTime(2026, 1, 1),
          dateFin: fin ?? DateTime(2026, 12, 31),
          nbMois: 12,
          statut: statut,
        ),
      );

  Future<int> mois(
    int sessionId,
    int sequence,
    DateTime debut, {
    StatutSessionMois statut = StatutSessionMois.ouvert,
  }) => db
      .into(db.sessionMois)
      .insert(
        SessionMoisCompanion.insert(
          sessionId: sessionId,
          sequence: sequence,
          mois: MoisCalendaire.fromDateTime(debut),
          debut: debut,
          fin: DateTime(debut.year, debut.month + 1, 0),
          statut: statut,
        ),
      );

  Future<int> bareme(int sessionId, int montant, {DateTime? dateDebut}) => db
      .into(db.baremes)
      .insert(
        BaremesCompanion.insert(
          sessionId: sessionId,
          montant: montant,
          dateDebut: dateDebut ?? DateTime(2026, 1, 1),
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

  Future<int> cotiser(
    int familleId,
    int sessionId, {
    StatutAdhesionCotisation statut = StatutAdhesionCotisation.active,
    DateTime? debutEffet,
  }) => db
      .into(db.adhesionCotisations)
      .insert(
        AdhesionCotisationsCompanion.insert(
          familleId: familleId,
          sessionId: sessionId,
          dateDebut: debutEffet ?? DateTime(2026, 1, 1),
          debutEffet: debutEffet ?? DateTime(2026, 1, 1),
          statut: statut,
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

  Future<void> verser(int familleId, int payeurId, int montant) => db
      .into(db.versements)
      .insert(
        VersementsCompanion.insert(
          familleId: familleId,
          payeurPersonneId: payeurId,
          montant: montant,
          date: DateTime(2026, 11, 12),
          encaissePar: 1,
          statut: StatutEcriture.valide,
        ),
      );

  /// Semis DoD : 2026 active (Rakoto 3 membres, Andria 2 + crédit 25 000,
  /// Randria 1 + arriéré 30 000, Sortie exclue) + brouillon 2027 créé par le
  /// service (échéancier + barème 12 000). Retourne les ids utiles.
  Future<
    ({
      int active,
      int brouillon,
      int rakoto,
      int andria,
      int randria,
      int sortie,
    })
  >
  semisDoD() async {
    final active = await session('S-2026');
    final bar = await bareme(active, 10000);
    final nov = await mois(active, 11, DateTime(2026, 11, 1));

    final rakoto = await famille('Rakoto');
    await cotiser(rakoto, active);
    for (final nom in ['Rakoto Fils', 'Rakoto Fille', 'Rakoto Junior']) {
      await adherer(
        await personne(nom),
        rakoto,
        debutEffet: DateTime(2026, 1, 1),
      );
    }
    final andria = await famille('Andria');
    await cotiser(andria, active);
    for (final nom in ['Andria Aîné', 'Andria Cadet']) {
      await adherer(
        await personne(nom),
        andria,
        debutEffet: DateTime(2026, 1, 1),
      );
    }
    // Crédit reporté : 25 000 versés sans dette correspondante.
    await verser(andria, await personne('Payeur Andria'), 25000);
    final randria = await famille('Randria');
    final acRandria = await cotiser(randria, active);
    await adherer(
      await personne('Randria Seul'),
      randria,
      debutEffet: DateTime(2026, 1, 1),
    );
    // Arriéré reporté : novembre ouvert impayé.
    await obliger(adhesionId: acRandria, moisId: nov, baremeId: bar, du: 30000);

    final sortie = await famille('Sortie', statut: StatutFamille.sortie);
    await cotiser(sortie, active);

    final creee = await container
        .read(sessionServiceProvider)
        .creerSession(
          libelle: 'Session 2027',
          dateDebut: DateTime(2027, 1, 1),
          dateFin: DateTime(2027, 12, 31),
          nbMois: 12,
          montantBareme: Montant.positif(12000),
          auteur: 1,
          date: DateTime(2026, 12, 20),
        );
    return (
      active: active,
      brouillon: creee.id!,
      rakoto: rakoto,
      andria: andria,
      randria: randria,
      sortie: sortie,
    );
  }

  Future<List<AdhesionCotisationRow>> planifieesDe(int sessionId) =>
      (db.select(db.adhesionCotisations)..where(
            (t) =>
                t.sessionId.equals(sessionId) &
                t.statut.equalsValue(StatutAdhesionCotisation.planifiee),
          ))
          .get();

  // --- 1. Stepper navigable + étape ① récap -------------------------------------

  testWidgets('stepper ① Session ② Familles ③ Récap navigable ; étape ① récap '
      'précédente → brouillon (libellés, périodes, nb mois)', (tester) async {
    final s = await semisDoD();
    await bootS23(tester, cible: s.brouillon);

    expect(find.byKey(const Key('stepper-reconduction')), findsOneWidget);
    expect(find.text('① Session'), findsOneWidget);
    expect(find.text('② Familles'), findsOneWidget);
    expect(find.text('③ Récap'), findsOneWidget);

    // Étape ① : les deux sessions avec période et nombre de mois.
    expect(find.text('S-2026'), findsWidgets);
    expect(
      find.text(
        AppTexts.periodeSession(
          AppFormats.date(DateTime(2026, 1, 1)),
          AppFormats.date(DateTime(2026, 12, 31)),
          12,
        ),
      ),
      findsOneWidget,
    );
    expect(find.text('Session 2027'), findsWidgets);
    expect(
      find.text(
        AppTexts.periodeSession(
          AppFormats.date(DateTime(2027, 1, 1)),
          AppFormats.date(DateTime(2027, 12, 31)),
          12,
        ),
      ),
      findsOneWidget,
    );

    await allerEtape(tester, '② Familles');
    expect(find.byKey(Key('reconduire-famille-${s.rakoto}')), findsOneWidget);
    expect(find.byKey(Key('reconduire-famille-${s.andria}')), findsOneWidget);
    expect(find.byKey(Key('reconduire-famille-${s.randria}')), findsOneWidget);
    // Les sorties ne sont pas proposées.
    expect(find.byKey(Key('reconduire-famille-${s.sortie}')), findsNothing);
    expect(find.text('Sortie'), findsNothing);

    await allerEtape(tester, '③ Récap');
    final recap = find.byKey(const Key('recap-reconduction'));
    expect(recap, findsOneWidget);
    // Rien de coché encore : le récap l'affiche sans inventer de valeur.
    expect(
      find.descendant(
        of: recap,
        matching: find.text(AppTexts.recapFamillesReconduites(0)),
      ),
      findsOneWidget,
    );

    await allerEtape(tester, '① Session');
    expect(find.text('S-2026'), findsWidgets);
    expect(tester.takeException(), isNull);
    await coquePropre(tester, container, db);
  });

  // --- 2. Coche/décoche persistée immédiatement + repères + audit ---------------

  testWidgets(
    'tap une ligne = écriture immédiate (planifiée en base + audit) ; '
    'redécoche = suppression + audit ; repères arriéré/crédit rendus',
    (tester) async {
      final s = await semisDoD();
      await bootS23(tester, cible: s.brouillon);
      await allerEtape(tester, '② Familles');

      // Repères par famille (lectures de solde existantes, valeurs du semis).
      final ligneRandria = find.byKey(Key('reconduire-famille-${s.randria}'));
      expect(
        find.descendant(
          of: ligneRandria,
          matching: find.text(
            AppTexts.repereArriere(AppFormats.montant(30000)),
          ),
        ),
        findsOneWidget,
      );
      final ligneAndria = find.byKey(Key('reconduire-famille-${s.andria}'));
      expect(
        find.descendant(
          of: ligneAndria,
          matching: find.text(AppTexts.repereCredit(AppFormats.montant(25000))),
        ),
        findsOneWidget,
      );
      // Rakoto : ni arriéré ni crédit → aucun repère sur sa ligne.
      expect(
        find.descendant(
          of: find.byKey(Key('reconduire-famille-${s.rakoto}')),
          matching: find.textContaining('arriéré'),
        ),
        findsNothing,
      );

      // Coche Rakoto : le direct-refresh du stream repeint la case.
      await tester.tap(find.byKey(Key('reconduire-famille-${s.rakoto}')));
      await tester.pumpAndSettle();
      expect(coche(tester, s.rakoto), isTrue);
      var planifies = await planifieesDe(s.brouillon);
      expect(planifies, hasLength(1));
      expect(planifies.single.familleId, s.rakoto);
      expect(planifies.single.debutEffet, DateTime(2027, 1, 1));
      expect(planifies.single.statut, StatutAdhesionCotisation.planifiee);

      // Décoche : la planifiée disparaît (la recoche deux fois ne laisse
      // AUCUNE adhésion orpheline).
      await tester.tap(find.byKey(Key('reconduire-famille-${s.rakoto}')));
      await tester.pumpAndSettle();
      expect(coche(tester, s.rakoto), isFalse);
      planifies = await planifieesDe(s.brouillon);
      expect(planifies, isEmpty);

      // Les deux gestes sont tracés (règle 31).
      final lignes = await (db.select(
        db.journalAudits,
      )..where((t) => t.objet.equals('Adhesion'))).get();
      expect(lignes.where((l) => l.operation == 'annulation'), hasLength(1));
      expect(
        lignes.where((l) => l.motif!.contains('Rakoto')).length,
        greaterThanOrEqualTo(2),
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 3. Persistance + Tout cocher / Tout décocher --------------------------------

  testWidgets('quitter la page et revenir retrouve les coches (état en base) ; '
      'Tout cocher / Tout décocher en bloc', (tester) async {
    final s = await semisDoD();
    await bootS23(tester, cible: s.brouillon);
    await allerEtape(tester, '② Familles');

    await tester.tap(find.byKey(Key('reconduire-famille-${s.rakoto}')));
    await tester.pumpAndSettle();
    expect(coche(tester, s.rakoto), isTrue);

    // Quitter → accueil → revenir : la coche est en base, pas en mémoire.
    container.read(goRouterProvider).go('/accueil');
    await tester.pumpAndSettle();
    container.read(goRouterProvider).push('/plus/reconduction');
    await tester.pumpAndSettle();
    await allerEtape(tester, '② Familles');
    expect(coche(tester, s.rakoto), isTrue);

    await tester.tap(find.byKey(const Key('bouton-tout-cocher')));
    await tester.pumpAndSettle();
    expect(coche(tester, s.rakoto), isTrue);
    expect(coche(tester, s.andria), isTrue);
    expect(coche(tester, s.randria), isTrue);
    expect(await planifieesDe(s.brouillon), hasLength(3));

    await tester.tap(find.byKey(const Key('bouton-tout-decocher')));
    await tester.pumpAndSettle();
    expect(coche(tester, s.rakoto), isFalse);
    expect(coche(tester, s.andria), isFalse);
    expect(coche(tester, s.randria), isFalse);
    expect(await planifieesDe(s.brouillon), isEmpty);
    expect(tester.takeException(), isNull);
    await coquePropre(tester, container, db);
  });

  // --- 4. Feuille membres en lecture seule ------------------------------------------

  testWidgets(
    'Modifier → feuille membres lecture seule : liste + « + Ajouter » '
    'désactivé avec explication',
    (tester) async {
      final s = await semisDoD();
      await bootS23(tester, cible: s.brouillon);
      await allerEtape(tester, '② Familles');

      await tester.tap(find.byKey(Key('modifier-famille-${s.rakoto}')));
      await tester.pumpAndSettle();
      final feuille = find.byKey(const Key('feuille-membres-reconduction'));
      expect(feuille, findsOneWidget);
      for (final nom in ['Rakoto Fils', 'Rakoto Fille', 'Rakoto Junior']) {
        expect(
          find.descendant(of: feuille, matching: find.text(nom)),
          findsOneWidget,
        );
      }
      // L'ajout est désactivé ici : le moteur attache la nouvelle adhésion
      // membre à la session courante de la famille, jamais au brouillon.
      final ajouter = tester.widget<OutlinedButton>(
        find.byKey(const Key('bouton-ajouter-membre')),
      );
      expect(ajouter.onPressed, isNull);
      expect(
        find.descendant(
          of: feuille,
          matching: find.text(AppTexts.membreAjoutBrouillonInterdit),
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: feuille,
          matching: find.byKey(const Key('bouton-fermer-membres')),
        ),
      );
      await tester.pumpAndSettle();
      expect(feuille, findsNothing);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 5. DoD : parcours complet récap → valider → ouverture → bascule --------------

  testWidgets(
    'parcours complet : récap asserté → valider (ConfirmSheet) → session '
    'active, planifiées au 1ᵉʳ du premier mois, bascule active à l\'ouverture',
    (tester) async {
      final s = await semisDoD();
      await bootS23(tester, cible: s.brouillon);
      await allerEtape(tester, '② Familles');
      await tester.tap(find.byKey(const Key('bouton-tout-cocher')));
      await tester.pumpAndSettle();

      await allerEtape(tester, '③ Récap');
      final recap = find.byKey(const Key('recap-reconduction'));
      // Valeurs du semis : 3 familles, 6 têtes, 6 × 12 000 = 72 000,
      // 30 000 d'arriéré et 25 000 de crédit reportés.
      expect(
        find.descendant(
          of: recap,
          matching: find.text(AppTexts.recapFamillesReconduites(3)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: recap,
          matching: find.text(AppTexts.recapEffectifTotal(6)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: recap,
          matching: find.text(
            AppTexts.recapDuEstime(AppFormats.montant(72000)),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: recap,
          matching: find.text(
            AppTexts.recapArrieresReportes(AppFormats.montant(30000)),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: recap,
          matching: find.text(
            AppTexts.recapCreditsReportes(AppFormats.montant(25000)),
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('bouton-valider-session')));
      await tester.pumpAndSettle();
      final sheet = find.byKey(const Key('confirm-sheet-valider-session'));
      expect(sheet, findsOneWidget);
      expect(
        find.descendant(
          of: sheet,
          matching: find.text(AppTexts.confirmerValidationSession),
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: sheet,
          matching: find.widgetWithText(FilledButton, AppTexts.valider),
        ),
      );
      var garde = 0;
      while (find.text(AppTexts.sessionValidee).evaluate().isEmpty &&
          garde++ < 40) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text(AppTexts.sessionValidee), findsOneWidget);
      await tester.pumpAndSettle();

      // La session est active ; les adhésions restent planifiées (O4) avec
      // effet au 1ᵉʳ janvier 2027 — l'horloge n'y est pas encore.
      final validee = await (db.select(
        db.sessions,
      )..where((t) => t.id.equals(s.brouillon))).getSingle();
      expect(validee.statut, StatutSession.active);
      var planifies = await planifieesDe(s.brouillon);
      expect(planifies, hasLength(3));
      expect(
        planifies.every((a) => a.debutEffet == DateTime(2027, 1, 1)),
        isTrue,
      );

      // Ouverture du premier mois (même voie que valider_session_rattrapage) :
      // l'automate bascule les planifiées en actives.
      maintenant = DateTime(2027, 1, 1);
      await container.read(ouvertureMoisServiceProvider).openMonth();
      final nouvelles =
          await (db.select(db.adhesionCotisations)..where(
                (t) =>
                    t.sessionId.equals(s.brouillon) &
                    t.statut.equalsValue(StatutAdhesionCotisation.active),
              ))
              .get();
      expect(nouvelles, hasLength(3));
      expect(
        nouvelles.every((a) => a.debutEffet == DateTime(2027, 1, 1)),
        isTrue,
      );
      final anciennes =
          await (db.select(db.adhesionCotisations)..where(
                (t) =>
                    t.sessionId.equals(s.active) &
                    t.statut.equalsValue(StatutAdhesionCotisation.venueATerme),
              ))
              .get();
      expect(anciennes, hasLength(3));
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 6. Étapes inatteignables sans données -------------------------------------------

  testWidgets(
    'pas de session précédente → EmptyState en ② ; liste vide → EmptyState',
    (tester) async {
      // Un seul brouillon, aucune session antérieure.
      final creee = await container
          .read(sessionServiceProvider)
          .creerSession(
            libelle: 'Session 2027',
            dateDebut: DateTime(2027, 1, 1),
            dateFin: DateTime(2027, 12, 31),
            nbMois: 12,
            montantBareme: Montant.positif(10000),
            auteur: 1,
            date: DateTime(2026, 12, 20),
          );
      await bootS23(tester, cible: creee.id);
      await allerEtape(tester, '② Familles');
      expect(find.text(AppTexts.reconductionSansPrecedente), findsOneWidget);
      await coquePropre(tester, container, db);
    },
  );

  testWidgets(
    'session précédente sans famille active → EmptyState liste vide',
    (tester) async {
      await session('S-2026');
      final creee = await container
          .read(sessionServiceProvider)
          .creerSession(
            libelle: 'Session 2027',
            dateDebut: DateTime(2027, 1, 1),
            dateFin: DateTime(2027, 12, 31),
            nbMois: 12,
            montantBareme: Montant.positif(10000),
            auteur: 1,
            date: DateTime(2026, 12, 20),
          );
      await bootS23(tester, cible: creee.id);
      await allerEtape(tester, '② Familles');
      expect(find.text(AppTexts.reconductionAucune), findsOneWidget);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );
}
