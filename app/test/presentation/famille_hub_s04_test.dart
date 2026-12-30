import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/models/journal_audit.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/roles.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// S04 (6.5) — Fiche famille en hub : en-tête à trois chiffres (égal aux
/// lectures drift relues après un encaissement partiel RÉEL), frise des mois
/// de la famille (4 états distincts + légende), bandeau de changements à
/// venir, onglets Mois·Membres·Transactions·Audit sur données réelles, barre d'actions
/// fixe et menu ⋯, état sortie conforme. Horloge figée au 20/11/2026 :
/// décembre 2026 est le premier mois non ouvert.
void main() {
  late AppDatabase db;
  late ProviderContainer container;
  final maintenant = DateTime(2026, 11, 20);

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

  Future<void> ouvrirFiche(WidgetTester tester, int familleId) async {
    await boot(tester);
    container.read(navigateurProvider).pousser('/familles/$familleId');
    await tester.pumpAndSettle();
  }

  // --- Semis (mêmes formes que sessions_s20_test) -----------------------------

  Future<int> session() => db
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

  Future<int> adherer(
    int personneId,
    int familleId, {
    DateTime? debutEffet,
    DateTime? finEffet,
  }) => db
      .into(db.adhesionFamilles)
      .insert(
        AdhesionFamillesCompanion.insert(
          personneId: personneId,
          familleId: familleId,
          debut: debutEffet ?? DateTime(2026, 1, 1),
          debutEffet: debutEffet ?? DateTime(2026, 1, 1),
          finEffet: Value(finEffet),
        ),
      );

  Future<void> obliger({
    required int adhesionId,
    required int moisId,
    required int baremeId,
    required int du,
    int paye = 0,
    StatutObligation statut = StatutObligation.enAttente,
  }) => db
      .into(db.obligationMensuelles)
      .insert(
        ObligationMensuellesCompanion.insert(
          adhesionCotisationId: adhesionId,
          sessionMoisId: moisId,
          baremeId: baremeId,
          effectif: 2,
          montantDue: du,
          montantPaye: Value(paye),
          statut: statut,
        ),
      );

  Future<int> utilisateur(String nom) => db
      .into(db.utilisateurs)
      .insert(
        UtilisateursCompanion.insert(
          nom: nom,
          role: RoleUtilisateur.operateur,
          dateCreation: DateTime(2026, 1, 1),
        ),
      );

  Future<void> tracer({
    required String objet,
    required int objetId,
    required String motif,
  }) => db.journaliser(
    JournalAudit.tracer(
      objet: objet,
      objetId: objetId,
      operation: OperationAudit.modification,
      auteur: 1,
      date: DateTime(2026, 11, 10),
      motif: motif,
    ),
  );

  /// Session 2026 (juil./oct./nov. ouverts, déc. à venir), tarif 16 000,
  /// Rakoto à 2 têtes : juillet dû 32 000 impayé, octobre soldé (32 000
  /// payés), novembre dû 32 000, décembre sans obligation (à venir).
  Future<({int f, int s, int ac, int bar, int idRana})> semis() async {
    final s = await session();
    final bar = await bareme(s, 16000);
    final jul = await mois(s, 7, DateTime(2026, 7, 1));
    final oct = await mois(s, 10, DateTime(2026, 10, 1));
    final nov = await mois(s, 11, DateTime(2026, 11, 1));
    await mois(s, 12, DateTime(2026, 12, 1), statut: StatutSessionMois.aVenir);
    final f = await famille('Rakoto');
    final ac = await cotiser(f, s);
    final idRana = await adherer(await personne('Rana'), f);
    await adherer(await personne('Bina'), f);
    await obliger(adhesionId: ac, moisId: jul, baremeId: bar, du: 32000);
    await obliger(
      adhesionId: ac,
      moisId: oct,
      baremeId: bar,
      du: 32000,
      paye: 32000,
      statut: StatutObligation.solde,
    );
    await obliger(adhesionId: ac, moisId: nov, baremeId: bar, du: 32000);
    return (f: f, s: s, ac: ac, bar: bar, idRana: idRana);
  }

  /// Encaissement partiel RÉEL (VersementService, FIFO) — pas de peinture.
  Future<void> encaisser(int familleId, int personneId, int montant) =>
      container
          .read(versementServiceProvider)
          .encaisser(
            familleId: familleId,
            payeurPersonneId: personneId,
            montant: Montant.positif(montant),
            date: DateTime(2026, 11, 12),
            encaissePar: 1,
          );

  /// Ouvre le menu ⋯ de la barre d'actions.
  Future<void> ouvrirMenu(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('menu-plus-famille')));
    await tester.pumpAndSettle();
  }

  String sansUnite(String montant) => montant.replaceFirst('\u00A0Ar', '');

  // --- 1. Trois chiffres = lectures drift relues (DoD 6.5, pas de peinture) --

  testWidgets(
    'en-tête trois chiffres : après encaissement partiel réel, les valeurs '
    'égalent solde_famille / retards / effectif relus en base',
    (tester) async {
      final semis1 = await semis();
      await encaisser(semis1.f, semis1.idRana, 20000);
      await ouvrirFiche(tester, semis1.f);

      var soldeLu = -1;
      var retardLu = -1;
      var effectifLu = -1;
      var tarifLu = -1;
      await tester.runAsync(() async {
        soldeLu = await db.watchSoldeFamille(semis1.f).first;
        retardLu = (await db.watchRetardsFamilles().first)
            .where((r) => r.familleId == semis1.f)
            .fold(0, (t, r) => t + r.manque.value);
        effectifLu = await db
            .watchEffectifAu(semis1.f, DateTime(2026, 11, 1))
            .first;
        tarifLu = (await db.select(db.baremes).get()).single.montant;
      });
      // Garde-fou du semis : FIFO = 20 000 imputés (juillet partiel), le
      // reste dû est non nul et le crédit d'imputation est nul.
      expect(retardLu, greaterThan(0));
      expect(soldeLu, 0);
      expect(effectifLu, 2);

      final entete = find.byKey(const Key('entete-trois-chiffres'));
      expect(entete, findsOneWidget);
      // Reste dû (ambre > 0) = manque lu ; crédit = solde_famille relu ;
      // par mois = effectif lu × tarif lu.
      expect(
        find.descendant(
          of: entete,
          matching: find.text(AppFormats.montant(retardLu)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: entete,
          matching: find.text(AppFormats.montant(soldeLu)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: entete,
          matching: find.text(AppFormats.montant(effectifLu * tarifLu)),
        ),
        findsOneWidget,
      );
      // Sous-titre « {n} × {tarif} ».
      expect(
        find.descendant(
          of: entete,
          matching: find.text(
            '$effectifLu × ${sansUnite(AppFormats.montant(tarifLu))}',
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 2. Frise des mois de la FAMILLE : 4 états distincts + légende ---------

  testWidgets(
    'frise famille : soldé ✓, partiel (manque affiché), en attente, à venir ┄ '
    'rendus distinctement (légende textuelle, pas la couleur seule)',
    (tester) async {
      final semis1 = await semis();
      await encaisser(semis1.f, semis1.idRana, 20000);
      await ouvrirFiche(tester, semis1.f);

      final strip = find.byKey(const Key('month-strip-famille'));
      expect(strip, findsOneWidget);
      // Juillet : partiel — FIFO 20 000 imputés, manque 12 000 affiché.
      expect(
        find.descendant(
          of: strip,
          matching: find.text(
            '${AppTexts.moisCourt[6]} ${AppFormats.montant(12000)}',
          ),
        ),
        findsOneWidget,
      );
      // Octobre : soldé ✓ ; novembre : en attente (obligation impayée) ;
      // décembre : à venir ┄ (mois aVenir, sans obligation).
      expect(
        find.descendant(
          of: strip,
          matching: find.text('${AppTexts.moisCourt[9]} ✓'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: strip,
          matching: find.text('${AppTexts.moisCourt[10]} …'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: strip,
          matching: find.text('${AppTexts.moisCourt[11]} ┄'),
        ),
        findsOneWidget,
      );
      // Légende textuelle des états présents (jamais la seule couleur).
      for (final legende in [
        AppTexts.friseEtatSolde,
        AppTexts.friseEtatPartiel,
        AppTexts.friseEtatEnAttente,
        AppTexts.friseEtatAVenir,
      ]) {
        expect(
          find.descendant(of: strip, matching: find.text(legende)),
          findsOneWidget,
        );
      }
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 3. Bandeau changements à venir ----------------------------------------

  testWidgets(
    'bandeau : adhésion entrante au 1ᵉʳ du prochain mois non ouvert → '
    '« Au 1ᵉʳ décembre 2026 : +1 membre → {nouveau} par mois » ; absent sans '
    'changement',
    (tester) async {
      final semis1 = await semis();
      // Andria : 1 tête aujourd'hui, +1 au 1ᵉʳ décembre (premier mois non
      // ouvert) → mensuel projeté 2 × 16 000.
      final andria = await famille('Andria');
      await cotiser(andria, semis1.s);
      await adherer(await personne('X1'), andria);
      await adherer(
        await personne('X2'),
        andria,
        debutEffet: DateTime(2026, 12, 1),
      );
      await ouvrirFiche(tester, andria);

      final bandeau = find.byKey(const Key('bandeau-changements'));
      expect(bandeau, findsOneWidget);
      expect(
        find.descendant(
          of: bandeau,
          matching: find.text(
            AppTexts.bandeauChangementsFamille(
              'décembre 2026',
              '+1 membre',
              AppFormats.montant(2 * 16000),
            ),
          ),
        ),
        findsOneWidget,
      );

      // Autre famille sans mouvement futur : bandeau masqué.
      final sansChangement = await famille('SansChangement');
      await cotiser(sansChangement, semis1.s);
      await adherer(await personne('Y1'), sansChangement);
      container
          .read(goRouterProvider)
          .pushReplacement('/familles/$sansChangement');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bandeau-changements')), findsNothing);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 4. Onglets : contenu réel du semis -------------------------------------

  testWidgets(
    'onglets Mois·Membres·Transactions·Audit commutent et montrent les données du semis',
    (tester) async {
      final semis1 = await semis();
      await encaisser(semis1.f, semis1.idRana, 20000);
      final v = await (db.select(db.versements).get()).then(
        (rows) => rows.reduce((a, b) => a.id > b.id ? a : b),
      );
      await ouvrirFiche(tester, semis1.f);

      expect(find.byKey(const Key('onglet-mois')), findsOneWidget);
      expect(find.byKey(const Key('onglet-membres')), findsOneWidget);
      expect(find.byKey(const Key('onglet-transactions')), findsOneWidget);

      // Onglet par défaut (Mois) : les mois de la session, mois lus.
      expect(find.text(AppFormats.mois(DateTime(2026, 10, 1))), findsOneWidget);
      expect(find.text(AppFormats.mois(DateTime(2026, 12, 1))), findsOneWidget);

      // Onglet Membres : les têtes du semis.
      await tester.tap(find.byKey(const Key('onglet-membres')));
      await tester.pumpAndSettle();
      expect(find.text('Rana'), findsOneWidget);
      expect(find.text('Bina'), findsOneWidget);

      // Onglet Transactions : le versement réel du semis (ledger sobre).
      await tester.tap(find.byKey(const Key('onglet-transactions')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('mouvement-versement-${v.id}')), findsOneWidget);
      expect(find.text('+${AppFormats.montant(v.montant)}'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 5. Menu ⋯ : Rembourser conditionnel, Historique filtré famille ---------

  testWidgets(
    'menu ⋯ : « Rembourser le crédit » masqué crédit nul / présent crédit > 0 ; '
    '« Historique de la famille » arrive sur le journal filtré famille',
    (tester) async {
      final semis1 = await semis();
      // Credite : 30 000 encaissés sans obligation imputable → crédit 30 000.
      final credite = await famille('Credite');
      await cotiser(credite, semis1.s);
      await adherer(await personne('Payeur'), credite);
      await db
          .into(db.versements)
          .insert(
            VersementsCompanion.insert(
              familleId: credite,
              payeurPersonneId: await personne('Payeur2'),
              montant: 30000,
              date: DateTime(2026, 11, 12),
              encaissePar: 1,
              statut: StatutEcriture.valide,
            ),
          );
      await utilisateur('Auditrice');
      await tracer(objet: 'Famille', objetId: credite, motif: 'TRACE-CREDITEE');
      await tracer(
        objet: 'Famille',
        objetId: semis1.f,
        motif: 'TRACE-AUTRE-FAMILLE',
      );

      await ouvrirFiche(tester, credite);
      await ouvrirMenu(tester);
      expect(find.byKey(const Key('menu-rembourser-credit')), findsOneWidget);
      expect(find.byKey(const Key('menu-decaisser-secours')), findsOneWidget);
      expect(find.byKey(const Key('menu-historique-famille')), findsOneWidget);

      // Historique → S25 filtré famille : la ligne de la famille est visible,
      // celle d'une autre famille non, et la chip famille affiche le nom.
      await tester.tap(find.byKey(const Key('menu-historique-famille')));
      await tester.pumpAndSettle();
      expect(find.textContaining('TRACE-CREDITEE'), findsOneWidget);
      expect(find.textContaining('TRACE-AUTRE-FAMILLE'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('filtre-famille')),
          matching: find.text('Credite'),
        ),
        findsOneWidget,
      );

      // Famille sans crédit : l'entrée « Rembourser le crédit » est masquée.
      container.read(goRouterProvider).pushReplacement('/familles/${semis1.f}');
      await tester.pumpAndSettle();
      await ouvrirMenu(tester);
      expect(find.byKey(const Key('menu-rembourser-credit')), findsNothing);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 6. Famille sortie -------------------------------------------------------

  testWidgets(
    'sortie : en-tête grisé, bandeau date, bandeau crédit + Rembourser ; '
    '« + Membre » masqué, Versement actif (recouvrement)',
    (tester) async {
      final semis1 = await semis();
      // Sortie le 1ᵉʳ novembre (dernière tête partie à cette date), crédit
      // 30 000 : encaissement 40 000 pour une due de 10 000.
      final sortie = await famille('Partie', statut: StatutFamille.sortie);
      final ac = await cotiser(sortie, semis1.s);
      await adherer(
        await personne('Solo'),
        sortie,
        finEffet: DateTime(2026, 11, 1),
      );
      final nov = await (db.select(
        db.sessionMois,
      )..where((t) => t.debut.equals(DateTime(2026, 11, 1)))).getSingle();
      await obliger(
        adhesionId: ac,
        moisId: nov.id,
        baremeId: semis1.bar,
        du: 10000,
      );
      await encaisser(sortie, await personne('PayeurSortie'), 40000);
      await ouvrirFiche(tester, sortie);

      // En-tête grisé (Carte de couleur surfaceContainerHighest, pas la
      // couleur du thème actif).
      final entete = find.byKey(const Key('entete-trois-chiffres'));
      expect(entete, findsOneWidget);
      final carte = tester.widget<Card>(
        find.ancestor(of: entete, matching: find.byType(Card)).first,
      );
      expect(
        carte.color,
        Theme.of(tester.element(entete)).colorScheme.surfaceContainerHighest,
      );

      // Bandeau « Famille sortie le … » (date lue : départ de la dernière
      // tête, §4.6) + bandeau crédit en attente + bouton Rembourser.
      expect(find.byKey(const Key('bandeau-sortie')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('bandeau-sortie')),
          matching: find.text(AppTexts.familleSortieLe('01/11/2026')),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('bandeau-credit-sortie')), findsOneWidget);
      expect(
        find.text(AppTexts.creditEnAttenteBandeau(AppFormats.montant(30000))),
        findsOneWidget,
      );
      expect(find.byKey(const Key('bouton-rembourser-credit')), findsOneWidget);

      // « + Membre » masqué ; Versement reste actif (recouvrement).
      expect(find.byKey(const Key('bouton-ajouter-membre')), findsNothing);
      expect(find.byKey(const Key('bouton-versement')), findsOneWidget);
      // « Réactiver » n'existe pas (O3 non tranché).
      expect(find.text('Réactiver'), findsNothing);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );
}
