import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/core/widgets/month_strip.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/statuts.dart';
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

/// S20 — Sessions et tarif (tâche 6.4) : refonte /plus/sessions en cartes.
/// Horloge figée au 20/11/2026 : les mois ouverts semés (oct./nov.) ne sont
/// pas rattrapés par l'automate, le mois de déc. reste « à venir ».
void main() {
  late AppDatabase db;
  late ProviderContainer container;
  // Horloge pilotée : le cas D35 l'avance au-delà de date_fin.
  var maintenant = DateTime(2026, 11, 20);

  setUp(() async {
    maintenant = DateTime(2026, 11, 20);
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => maintenant),
      ]),
    );
  });

  /// Boot sur une surface haute (précédent accueil_s01) + navigation S20.
  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await coqueDeverrouillee(tester, container);
    container.read(navigateurProvider).pousser('/plus/sessions');
    await tester.pumpAndSettle();
  }

  // --- Semis (mêmes formes que accueil_s01_test) -----------------------------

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

  // --- 1. Carte session active --------------------------------------------------

  testWidgets(
    'carte session active : libellé, période, MonthStrip, effectif et dû',
    (tester) async {
      final s = await session('S-2026');
      await mois(s, 1, DateTime(2026, 10, 1));
      await mois(s, 2, DateTime(2026, 11, 1));
      await mois(s, 3, DateTime(2026, 12, 1), statut: StatutSessionMois.aVenir);
      await bareme(s, 16000);
      // Effectif 5 (têtes) au 1er nov., mois ouvert le plus récent.
      final f1 = await famille('Rakoto');
      await cotiser(f1, s);
      for (var i = 0; i < 3; i++) {
        await adherer(
          await personne('T$i'),
          f1,
          debutEffet: DateTime(2026, 1, 1),
        );
      }
      final f2 = await famille('Andria');
      await cotiser(f2, s);
      for (var i = 0; i < 2; i++) {
        await adherer(
          await personne('U$i'),
          f2,
          debutEffet: DateTime(2026, 1, 1),
        );
      }

      await boot(tester);

      final carte = find.byKey(const Key('carte-session-active'));
      expect(carte, findsOneWidget);
      expect(
        find.descendant(of: carte, matching: find.text('S-2026')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: carte,
          matching: find.text(
            AppTexts.periodeSession(
              AppFormats.date(DateTime(2026, 1, 1)),
              AppFormats.date(DateTime(2026, 12, 31)),
              12,
            ),
          ),
        ),
        findsOneWidget,
      );

      // MonthStrip rendu avec les 3 mois semés : 2 ouverts + 1 à venir.
      final strip = find.descendant(
        of: carte,
        matching: find.byKey(const Key('month-strip')),
      );
      expect(strip, findsOneWidget);
      final frise = tester.widget<MonthStrip>(strip);
      expect(frise.mois.where((m) => m.estOuvert).length, 2);
      expect(frise.mois.where((m) => !m.estOuvert).length, 1);
      // La distinction ouvert/à venir ne repose pas sur la seule couleur :
      // une légende textuelle est rendue dans la frise.
      expect(
        find.descendant(of: strip, matching: find.text(AppTexts.friseOuvert)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: strip, matching: find.text(AppTexts.friseAVenir)),
        findsOneWidget,
      );

      // Valeurs du semis : 5 têtes inscrites, 5 × 16 000 = 80 000 Ar.
      expect(
        find.descendant(
          of: carte,
          matching: find.text(AppTexts.famillesInscrites(5)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: carte,
          matching: find.text(AppTexts.duMensuel(AppFormats.montant(80000))),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 2. Carte tarif par tête ----------------------------------------------------

  testWidgets(
    'carte tarif : montant en vigueur, historique dépliable, bouton S22',
    (tester) async {
      final s = await session('S-2026');
      final m = await mois(s, 11, DateTime(2026, 11, 1));
      // Deux versions « utilisées » : l'ancienne a facturé (sinon elle ne
      // serait pas dans l'historique), la courante est active.
      final v1 = await db
          .into(db.baremes)
          .insert(
            BaremesCompanion.insert(
              sessionId: s,
              montant: 12000,
              dateDebut: DateTime(2026, 1, 1),
              dateFin: Value(DateTime(2026, 4, 30)),
              actif: const Value(false),
            ),
          );
      final v2 = await bareme(s, 16000, dateDebut: DateTime(2026, 5, 1));
      final f = await famille('Rakoto');
      final ac = await cotiser(f, s);
      await obliger(adhesionId: ac, moisId: m, baremeId: v1, du: 12000);

      await boot(tester);

      final carte = find.byKey(const Key('carte-tarif'));
      expect(carte, findsOneWidget);
      expect(
        find.descendant(
          of: carte,
          matching: find.text(
            AppTexts.tarifDepuis(
              AppFormats.montant(16000),
              AppFormats.mois(DateTime(2026, 5, 1)),
            ),
          ),
        ),
        findsOneWidget,
      );

      // Historique replié → déplié : deux lignes « montant · début → fin ».
      expect(find.textContaining('12 000 Ar'), findsNothing);
      await tester.tap(
        find.descendant(of: carte, matching: find.text(AppTexts.historique)),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          AppTexts.tarifHistoriqueLigne(
            AppFormats.montant(12000),
            AppFormats.date(DateTime(2026, 1, 1)),
            AppFormats.date(DateTime(2026, 4, 30)),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          AppTexts.tarifHistoriqueLigne(
            AppFormats.montant(16000),
            AppFormats.date(DateTime(2026, 5, 1)),
            null,
          ),
        ),
        findsOneWidget,
      );
      expect(v2, greaterThan(v1));

      // Le bouton ouvre la feuille S22 (T5) : sa structure est testée dans
      // tarif_s22_test, on vérifie ici seulement le branchement.
      await tester.tap(
        find.descendant(of: carte, matching: find.text(AppTexts.changerTarif)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('feuille-tarif')), findsOneWidget);
      await coquePropre(tester, container, db);
    },
  );

  // --- 3. Carte brouillon de reconduction --------------------------------------------

  testWidgets(
    'brouillon semé : carte « 2 / 3 familles reconduites » + Continuer → S23',
    (tester) async {
      final active = await session('S-2026');
      final brouillon = await session(
        'Session 2027',
        statut: StatutSession.brouillon,
        debut: DateTime(2027, 1, 1),
        fin: DateTime(2027, 12, 31),
      );
      final a = await famille('A');
      final b = await famille('B');
      final c = await famille('C');
      for (final f in [a, b, c]) {
        await cotiser(f, active);
      }
      // Sortie : exclue du total (population watchFamillesActives).
      final sortie = await famille('Sortie', statut: StatutFamille.sortie);
      await cotiser(sortie, active);
      await cotiser(
        a,
        brouillon,
        statut: StatutAdhesionCotisation.planifiee,
        debutEffet: DateTime(2027, 1, 1),
      );
      await cotiser(
        b,
        brouillon,
        statut: StatutAdhesionCotisation.planifiee,
        debutEffet: DateTime(2027, 1, 1),
      );

      await boot(tester);

      final carte = find.byKey(const Key('carte-brouillon-reconduction'));
      expect(carte, findsOneWidget);
      expect(
        find.descendant(
          of: carte,
          matching: find.text(AppTexts.reconduitesResume('Session 2027', 2, 3)),
        ),
        findsOneWidget,
      );

      // 30/12 : le gros bouton « Continuer » de la carte est devenu une entrée
      // du menu ⋯ — mêmes effets (sélection du brouillon puis S23).
      await tester.tap(
        find.descendant(of: carte, matching: find.byIcon(Icons.more_vert)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppTexts.continuerReconduction));
      await tester.pumpAndSettle();
      expect(find.byType(ReconductionPage), findsOneWidget);
      await coquePropre(tester, container, db);
    },
  );

  // --- 4. Clôture manuelle A22 avec récap ---------------------------------------------

  testWidgets('clôture : bouton sur active seulement, récap valeurs du semis, '
      'puis clôturée en lecture seule', (tester) async {
    final s = await session('S-2026');
    final bar = await bareme(s, 10000);
    await mois(s, 10, DateTime(2026, 10, 1));
    final nov = await mois(s, 11, DateTime(2026, 11, 1));
    await session(
      'Session 2027',
      statut: StatutSession.brouillon,
      debut: DateTime(2027, 1, 1),
      fin: DateTime(2027, 12, 31),
    );
    await session(
      'S-2025',
      statut: StatutSession.cloturee,
      debut: DateTime(2025, 1, 1),
      fin: DateTime(2025, 12, 31),
    );
    // Arriéré 30 000 (novembre impayé) et crédit 12 000 (versement sec).
    final retard = await famille('Retard');
    final ac = await cotiser(retard, s);
    await obliger(adhesionId: ac, moisId: nov, baremeId: bar, du: 30000);
    final crediteuse = await famille('Credite');
    await cotiser(crediteuse, s);
    await verser(crediteuse, await personne('Payeur'), 12000);

    await boot(tester);

    // Un seul bouton de clôture, dans la carte active ; brouillon et
    // clôturée n'en ont aucun.
    final bouton = find.byKey(const Key('bouton-cloturer'));
    expect(bouton, findsOneWidget);
    expect(
      find.ancestor(
        of: bouton,
        matching: find.byKey(const Key('carte-session-active')),
      ),
      findsOneWidget,
    );

    await tester.tap(bouton);
    await tester.pumpAndSettle();

    final sheet = find.byKey(const Key('confirm-sheet-cloture'));
    expect(sheet, findsOneWidget);
    expect(
      find.descendant(
        of: sheet,
        matching: find.text(AppTexts.clotureRecapMois(2)),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: sheet,
        matching: find.text(
          AppTexts.clotureRecapArriere(AppFormats.montant(30000)),
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: sheet,
        matching: find.text(
          AppTexts.clotureRecapCredits(AppFormats.montant(12000)),
        ),
      ),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(of: sheet, matching: find.text(AppTexts.cloturer)),
    );
    // Snack de résultat (le geste est asynchrone : quelques pompes courtes).
    var garde = 0;
    while (find.text(AppTexts.sessionCloturee).evaluate().isEmpty &&
        garde++ < 20) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text(AppTexts.sessionCloturee), findsOneWidget);
    await tester.pumpAndSettle();

    // La session rejoint les clôturées, sans carte active ni bouton.
    expect(find.byKey(const Key('carte-session-active')), findsNothing);
    expect(find.byKey(const Key('bouton-cloturer')), findsNothing);
    expect(find.text(AppTexts.sessionsCloturees), findsOneWidget);

    // Tap sur la ligne clôturée = détail lecture seule : aucun geste
    // d'écriture n'y figure (ni clôture, ni validation, ni suppression).
    await tester.tap(find.text('S-2026'));
    await tester.pumpAndSettle();
    final detail = find.byKey(const Key('detail-session-cloturee'));
    expect(detail, findsOneWidget);
    expect(
      find.descendant(of: detail, matching: find.text(AppTexts.cloturer)),
      findsNothing,
    );
    expect(
      find.descendant(of: detail, matching: find.text(AppTexts.supprimer)),
      findsNothing,
    );
    expect(
      find.descendant(of: detail, matching: find.text(AppTexts.valider)),
      findsNothing,
    );
    await coquePropre(tester, container, db);
  });

  // --- 5. D35 : l'horloge ne clôture rien ---------------------------------------------

  testWidgets(
    'horloge au-delà de date_fin : statut actif conservé, aucun dialog '
    'spontané, aucune clôture automatique (D35)',
    (tester) async {
      final s = await session('S-2026');
      await bareme(s, 16000);
      await mois(s, 12, DateTime(2026, 12, 1));

      maintenant = DateTime(2027, 6, 1);
      await boot(tester);
      // Laisse respirer l'automate de rattrapage : il ne doit rien conclure.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      final carte = find.byKey(const Key('carte-session-active'));
      expect(carte, findsOneWidget);
      expect(
        find.descendant(
          of: carte,
          matching: find.text(AppTexts.statutSession(StatutSessionUi.active)),
        ),
        findsOneWidget,
      );
      expect(find.text(AppTexts.sessionsCloturees), findsNothing);
      // Aucun dialog ni feuille de clôture spontané (la clôture est un acte).
      expect(find.byType(Dialog), findsNothing);
      expect(find.byKey(const Key('confirm-sheet-cloture')), findsNothing);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );
}
