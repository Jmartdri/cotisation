import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/core/widgets/empty_state.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/decaissement_page.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// S11 (onglet Transactions, 6.5 T6 — ex-onglet « Argent ») — ledger signé comme la caisse S17 (composant
/// partagé `LedgerRow`) : bloc Crédit en tête (masqué si 0), segmenté
/// Tout·Versements·Décaissements, annulée grisée barrée, ressaisie « remplace
/// le versement du … », tap → feuille S15.
/// S12 (résiliation) — trois cartes de conséquences calculées en direct selon
/// la date, ConfirmSheet, après résiliation en-tête sortie + crédit visible
/// dans « Crédits en attente » S01 ; soudure T5 : après un transfert qui vide
/// F, la case « Résilier F » aboutit au S12 de F en mode figé (le moteur a
/// déjà soldé — aucun replay, aucune exception à l'écran).
/// Horloge figée au 20/11/2026 : juillet/octobre/novembre 2026 ouverts,
/// décembre à venir ; tarif 16 000.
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

  Future<void> changerDeFiche(WidgetTester tester, int familleId) async {
    container.read(goRouterProvider).pushReplacement('/familles/$familleId');
    await tester.pumpAndSettle();
  }

  Future<void> ouvrirTransactions(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('onglet-transactions')));
    await tester.pumpAndSettle();
  }

  // --- Semis (mêmes formes que famille_hub_s04_test) ---------------------------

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

  Future<int> adherer(int personneId, int familleId, {DateTime? finEffet}) => db
      .into(db.adhesionFamilles)
      .insert(
        AdhesionFamillesCompanion.insert(
          personneId: personneId,
          familleId: familleId,
          debut: DateTime(2026, 1, 1),
          debutEffet: DateTime(2026, 1, 1),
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

  /// Session 2026 (juil./oct./nov. ouverts, déc. à venir), tarif 16 000,
  /// Rakoto à 2 têtes : juillet dû 32 000 impayé, octobre soldé, novembre dû
  /// 32 000 impayé → 2 mois d'arriéré (64 000) à la date du semis.
  Future<({int s, int bar, int jul, int oct, int nov})> socle() async {
    final s = await session();
    final bar = await bareme(s, 16000);
    final jul = await mois(s, 7, DateTime(2026, 7, 1));
    final oct = await mois(s, 10, DateTime(2026, 10, 1));
    final nov = await mois(s, 11, DateTime(2026, 11, 1));
    await mois(s, 12, DateTime(2026, 12, 1), statut: StatutSessionMois.aVenir);
    return (s: s, bar: bar, jul: jul, oct: oct, nov: nov);
  }

  /// Rakoto endetté (S12) : aucune écriture, arriéré = juil. + nov. = 64 000.
  Future<({int f, int rana})> familleEndettee(
    ({int s, int bar, int jul, int oct, int nov}) socle1,
  ) async {
    final f = await famille('Rakoto');
    final ac = await cotiser(f, socle1.s);
    final rana = await personne('Rana');
    await adherer(rana, f);
    await adherer(await personne('Bina'), f);
    await obliger(
      adhesionId: ac,
      moisId: socle1.jul,
      baremeId: socle1.bar,
      du: 32000,
    );
    await obliger(
      adhesionId: ac,
      moisId: socle1.oct,
      baremeId: socle1.bar,
      du: 32000,
      paye: 32000,
      statut: StatutObligation.solde,
    );
    await obliger(
      adhesionId: ac,
      moisId: socle1.nov,
      baremeId: socle1.bar,
      du: 32000,
    );
    return (f: f, rana: rana);
  }

  Future<VersementRow> encaisser(
    int familleId,
    int personneId,
    int montant, {
    DateTime? date,
  }) async {
    await container
        .read(versementServiceProvider)
        .encaisser(
          familleId: familleId,
          payeurPersonneId: personneId,
          montant: Montant.positif(montant),
          date: date ?? DateTime(2026, 11, 12),
          encaissePar: 1,
        );
    return (await db.select(db.versements).get()).reduce(
      (a, b) => a.id > b.id ? a : b,
    );
  }

  Future<void> secourir(int sessionId, int familleId, int montant) => db
      .into(db.decaissements)
      .insert(
        DecaissementsCompanion.insert(
          sessionId: sessionId,
          familleId: familleId,
          montant: montant,
          motif: MotifDecaissement.secours,
          date: DateTime(2026, 11, 16),
          traitePar: 1,
          statut: StatutEcriture.valide,
        ),
      );

  Future<void> ouvrirMenu(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('menu-plus-famille')));
    await tester.pumpAndSettle();
  }

  Future<void> attendreSnack(WidgetTester tester, String texte) async {
    var garde = 0;
    while (find.text(texte).evaluate().isEmpty && garde++ < 20) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  Future<void> menuMembre(WidgetTester tester, String nom) async {
    final ligne = find.ancestor(
      of: find.text(nom),
      matching: find.byType(ListTile),
    );
    await tester.tap(
      find.descendant(
        of: ligne.last,
        matching: find.byType(PopupMenuButton<String>),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Ouvre la feuille S12 depuis le menu ⋯ de la fiche.
  Future<void> ouvrirS12(WidgetTester tester) async {
    await ouvrirMenu(tester);
    await tester.tap(find.byKey(const Key('marquer-sortie')));
    await tester.pumpAndSettle();
  }

  /// Change la date de la feuille S12 : ouvre le sélecteur Material, recule
  /// le calendrier de [pas] mois, choisit le jour [jour] (en calendrier, le
  /// tap sur le jour rend la date et ferme le sélecteur).
  Future<void> changerDateS12(
    WidgetTester tester, {
    required int pas,
    required String jour,
  }) async {
    await tapKey(tester, const Key('champ-date-resiliation'));
    for (var i = 0; i < pas; i++) {
      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text(jour));
    await tester.pumpAndSettle();
    final ok = find.widgetWithText(TextButton, 'OK');
    if (ok.evaluate().isNotEmpty) {
      await tester.tap(ok);
      await tester.pumpAndSettle();
    }
  }

  // --- 1. S11 : ledger signé, annulée barrée, mention « remplace », tap → S15 --

  testWidgets(
    'S11 : lignes signées (payeur en entrée, motif en sortie), versement '
    'contre-passé grisé barré, ressaisie « remplace le versement du … », '
    'tap ouvre la feuille S15 ; famille sans écriture = empty state',
    (tester) async {
      final socle1 = await socle();
      final e1 = await familleEndettee(socle1);
      final ancien = await encaisser(e1.f, e1.rana, 20000);
      // Contre-passation RÉELLE via le service (annulation + ressaisie liée).
      final nouveau = await container
          .read(contrePassationServiceProvider)
          .annulerEtRessaisirVersement(
            versementId: ancien.id,
            montant: Montant.positif(24000),
            payeurPersonneId: e1.rana,
            date: DateTime(2026, 11, 15),
            encaissePar: 1,
            auteur: 1,
          );
      await secourir(socle1.s, e1.f, 5000);

      await ouvrirFiche(tester, e1.f);
      await ouvrirTransactions(tester);

      // Crédit 0 après rejeu du FIFO (24 000 imputés à juillet) → bloc masqué.
      expect(find.byKey(const Key('bloc-credit-s11')), findsNothing);

      // Versement ressaisi : « + » + libellé = payeur + mention de lien.
      final ligneNeuve = find.byKey(Key('mouvement-versement-${nouveau.id}'));
      expect(ligneNeuve, findsOneWidget);
      expect(
        find.descendant(
          of: ligneNeuve,
          matching: find.text('+${AppFormats.montant(24000)}'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: ligneNeuve, matching: find.textContaining('Rana')),
        findsOneWidget,
        reason: 'libellé d\'entrée = payeur',
      );
      expect(
        find.descendant(
          of: ligneNeuve,
          matching: find.text(AppTexts.remplaceVersementDu('12/11/2026')),
        ),
        findsOneWidget,
      );

      // Versement annulé : grisée ET barrée (pas la couleur seule).
      final ligneAnnulee = find.byKey(Key('mouvement-versement-${ancien.id}'));
      expect(ligneAnnulee, findsOneWidget);
      final texts = tester.widgetList<Text>(
        find.descendant(of: ligneAnnulee, matching: find.byType(Text)),
      );
      expect(
        texts.any(
          (t) =>
              t.style?.decoration == TextDecoration.lineThrough &&
              t.data != null &&
              t.data!.contains(AppFormats.montant(20000)),
        ),
        isTrue,
        reason: 'l\'annulée est barrée, pas seulement grise',
      );
      expect(
        find.descendant(
          of: ligneAnnulee,
          matching: find.text(AppTexts.ecritureAnnulee),
        ),
        findsOneWidget,
      );

      // Décaissement : « − » + libellé = motif.
      expect(find.text('−${AppFormats.montant(5000)}'), findsOneWidget);
      expect(find.textContaining(AppTexts.motifSecours), findsWidgets);

      // Tap sur la ligne neuve → feuille S15 (détail d'écriture existant).
      await tester.tap(ligneNeuve);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('${AppTexts.payeur} :'),
        findsOneWidget,
        reason: 'la feuille S15 détaille le versement (payeur)',
      );
      container.read(navigateurProvider).remonter();
      await tester.pumpAndSettle();

      // Famille sans écriture : empty state sobre.
      final vide = await famille('Vide');
      await cotiser(vide, socle1.s);
      await adherer(await personne('SansEcriture'), vide);
      await changerDeFiche(tester, vide);
      await ouvrirTransactions(tester);
      expect(find.byKey(const Key('etat-vide-argent')), findsOneWidget);
      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.text(AppTexts.aucunMouvement), findsOneWidget);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 2. S11 : segmenté + bloc Crédit ------------------------------------------

  testWidgets(
    'S11 : le segmenté Tout·Versements·Décaissements filtre le ledger ; bloc '
    'Crédit en tête avec « Rembourser » vers S18 (masqué si crédit 0)',
    (tester) async {
      final socle1 = await socle();
      final e1 = await familleEndettee(socle1);
      await encaisser(e1.f, e1.rana, 20000);
      await secourir(socle1.s, e1.f, 5000);

      await ouvrirFiche(tester, e1.f);
      await ouvrirTransactions(tester);

      final segment = find.byKey(const Key('segment-argent-s11'));
      expect(segment, findsOneWidget);
      expect(find.text('+${AppFormats.montant(20000)}'), findsOneWidget);
      expect(find.text('−${AppFormats.montant(5000)}'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: segment,
          matching: find.text(AppTexts.filtreVersements),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('+${AppFormats.montant(20000)}'), findsOneWidget);
      expect(find.text('−${AppFormats.montant(5000)}'), findsNothing);

      await tester.tap(
        find.descendant(
          of: segment,
          matching: find.text(AppTexts.filtreDecaissements),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('+${AppFormats.montant(20000)}'), findsNothing);
      expect(find.text('−${AppFormats.montant(5000)}'), findsOneWidget);

      await tester.tap(
        find.descendant(of: segment, matching: find.text(AppTexts.filtreTout)),
      );
      await tester.pumpAndSettle();
      expect(find.text('+${AppFormats.montant(20000)}'), findsOneWidget);
      expect(find.text('−${AppFormats.montant(5000)}'), findsOneWidget);

      // Famille créditrice : bloc Crédit en tête + bouton Rembourser (S18).
      final credite = await famille('Credite');
      await cotiser(credite, socle1.s);
      final payeur = await personne('Payeur');
      await adherer(payeur, credite);
      await encaisser(credite, payeur, 30000);
      await changerDeFiche(tester, credite);
      await ouvrirTransactions(tester);

      final bloc = find.byKey(const Key('bloc-credit-s11'));
      expect(bloc, findsOneWidget);
      expect(
        find.descendant(
          of: bloc,
          matching: find.text(AppFormats.montant(30000)),
        ),
        findsOneWidget,
      );
      await tapKey(tester, const Key('bouton-rembourser-s11'));
      expect(find.byType(DecaissementPage), findsOneWidget);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 3. S12 : trois cartes live + date + ConfirmSheet + en-tête sortie --------

  testWidgets(
    'S12 : trois cartes aux valeurs du semis, la carte « dernier mois dû » '
    'suit la date choisie, ConfirmSheet, et la fiche repasse en état sortie',
    (tester) async {
      final socle1 = await socle();
      final e1 = await familleEndettee(socle1);
      await ouvrirFiche(tester, e1.f);
      await ouvrirS12(tester);

      expect(find.byKey(const Key('feuille-resiliation')), findsOneWidget);
      final cartes = find.byKey(const Key('cartes-consequences'));
      expect(cartes, findsOneWidget);

      // Carte 1 — mois ouvert contenant la date du jour (20/11) : novembre.
      final carte1 = find.byKey(const Key('carte-dernier-mois-du'));
      expect(
        find.descendant(
          of: carte1,
          matching: find.text(AppTexts.sortieDernierMoisDu('novembre 2026')),
        ),
        findsOneWidget,
      );

      // Carte 2 — arriérés lus : 2 mois (juil. + nov.), 64 000 Ar.
      final carte2 = find.byKey(const Key('carte-arrieres-resiliation'));
      expect(
        find.descendant(
          of: carte2,
          matching: find.text(
            AppTexts.sortieArrieresMois(2, AppFormats.montant(64000)),
          ),
        ),
        findsOneWidget,
      );

      // Carte 3 — zéro crédit = carte discrète.
      final carte3 = find.byKey(const Key('carte-credit-resiliation'));
      expect(
        find.descendant(
          of: carte3,
          matching: find.text(AppTexts.sortieAucunCredit),
        ),
        findsOneWidget,
      );

      // I1 (revue 6.5) : sous le champ date, le rôle de la date est expliqué —
      // la clôture est immédiate, la date n'estime que les conséquences.
      expect(
        find.descendant(
          of: find.byKey(const Key('feuille-resiliation')),
          matching: find.text(AppTexts.resiliationDateExplication),
        ),
        findsOneWidget,
      );

      // La carte 1 change quand la date change (rétrodatée au 15/10 →
      // octobre, le mois ouvert contenant la date).
      await changerDateS12(tester, pas: 1, jour: '15');
      expect(
        find.descendant(
          of: carte1,
          matching: find.text(AppTexts.sortieDernierMoisDu('octobre 2026')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: carte1,
          matching: find.text(AppTexts.sortieDernierMoisDu('novembre 2026')),
        ),
        findsNothing,
      );

      // L'écran qui demande écoute : le chip « Décès » choisi doit ressortir
      // dans la ligne d'audit que le moteur écrit (6.5, motif porté au journal).
      await tapKey(tester, const Key('motif-resiliation-deces'));

      // Bouton tonal d'alerte → ConfirmSheet → le moteur écrit (tracé).
      await tapKey(tester, const Key('bouton-resilier-famille'));
      expect(
        find.byKey(const Key('confirm-sheet-resiliation')),
        findsOneWidget,
      );
      await tester.tap(
        find.widgetWithText(FilledButton, AppTexts.marquerSortie),
      );
      await tester.pumpAndSettle();
      await attendreSnack(tester, AppTexts.familleSortieMarquee);

      var statut = StatutFamille.active;
      String? motifJournal;
      await tester.runAsync(() async {
        final fraiche = await (db.select(
          db.familles,
        )..where((t) => t.id.equals(e1.f))).getSingle();
        statut = fraiche.statut;
        motifJournal = (await db.select(db.journalAudits).get())
            .where(
              (l) =>
                  l.objet == 'Famille' &&
                  l.objetId == e1.f &&
                  l.champ == 'statut',
            )
            .map((l) => l.motif)
            .join(' | ');
      });
      expect(statut, StatutFamille.sortie);
      // B1 (revue 6.5) : la clôture solde les deux adhésions ouvertes (Rana +
      // Bina) et la ligne unique porte le résumé des clôtures — le libellé du
      // chip reste la racine du motif (assouplissement honnête : égalité →
      // contains).
      expect(
        motifJournal,
        contains(AppTexts.motifResiliationDeces),
        reason: 'la ligne « Famille … sortie » porte le libellé du chip',
      );
      expect(
        motifJournal,
        contains('2 adhésion(s) clôturée(s)'),
        reason: 'les têtes ouvertes sont soldées par la résiliation (B1)',
      );

      // Retour fiche : l'en-tête est en état sortie (bandeau posé par T2),
      // le stream de la famille ayant repoussé après l'écriture.
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bandeau-sortie')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 4. S12 → S01 : crédit en attente visible ----------------------------------

  testWidgets('après résiliation, le crédit de la famille sortie apparaît dans '
      '« Crédits en attente » de l\'accueil (parcours 6.1)', (tester) async {
    final socle1 = await socle();
    final credite = await famille('Sitraka');
    await cotiser(credite, socle1.s);
    final payeur = await personne('Payeur');
    await adherer(payeur, credite);
    await encaisser(credite, payeur, 30000);

    await ouvrirFiche(tester, credite);
    await ouvrirS12(tester);

    // Carte 3 : le crédit est annoncé comme restant en attente.
    expect(
      find.descendant(
        of: find.byKey(const Key('carte-credit-resiliation')),
        matching: find.text(AppTexts.sortieCredit(AppFormats.montant(30000))),
      ),
      findsOneWidget,
    );

    await tapKey(tester, const Key('bouton-resilier-famille'));
    await tester.tap(find.widgetWithText(FilledButton, AppTexts.marquerSortie));
    await tester.pumpAndSettle();
    await attendreSnack(tester, AppTexts.familleSortieMarquee);

    container.read(navigateurProvider).aller('/accueil');
    await tester.pumpAndSettle();

    final bloc = find.byKey(const Key('bloc-credits-sorties'));
    expect(bloc, findsOneWidget);
    expect(
      find.descendant(
        of: bloc,
        matching: find.text(
          AppTexts.creditsSortiesResume(1, AppFormats.montant(30000)),
        ),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await coquePropre(tester, container, db);
  });

  // --- 5. Soudure T5 : transfert dernière tête → S12 figé, zéro réécriture -------

  testWidgets(
    'soudure T5 : transférer la dernière tête avec « Résilier F » coché aboutit '
    'au S12 de F en mode figé — pas de « déjà sortie » à l\'écran, statut '
    'inchangé à l\'appui, aucune ligne d\'audit ajoutée',
    (tester) async {
      final socle1 = await socle();
      final solo = await famille('Solo');
      await cotiser(solo, socle1.s);
      final uniq = await personne('Uniq');
      await adherer(uniq, solo);
      final raso = await famille('Raso');
      await cotiser(raso, socle1.s);
      await adherer(await personne('X1'), raso);

      await ouvrirFiche(tester, solo);
      await tester.tap(find.byKey(const Key('onglet-membres')));
      await tester.pumpAndSettle();
      await menuMembre(tester, 'Uniq');
      await tester.tap(find.text(AppTexts.transfertMembre));
      await tester.pumpAndSettle();
      await tapKey(tester, Key('destination-transfert-$raso'));

      expect(find.byKey(const Key('case-resilier-famille')), findsOneWidget);
      await tapKey(tester, const Key('bouton-confirmer-transfert'));
      await attendreSnack(tester, AppTexts.membreTransfere);

      // Le moteur a soldé F pendant le transfert (§4.6) : le S12 prérempli de
      // F s'ouvre en mode figé, sans message d'erreur.
      expect(find.byKey(const Key('feuille-resiliation')), findsOneWidget);
      expect(
        find.byKey(const Key('bandeau-resiliation-deja-soldee')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('cartes-consequences')), findsOneWidget);
      // Mode figé : pas de champ date, donc pas d'explication de la date (I1).
      expect(
        find.descendant(
          of: find.byKey(const Key('feuille-resiliation')),
          matching: find.text(AppTexts.resiliationDateExplication),
        ),
        findsNothing,
      );
      expect(find.textContaining('Famille déjà sortie'), findsNothing);
      expect(
        find.byType(SnackBar),
        findsOneWidget,
      ); // membreTransfere, rien d'autre

      // Image avant l'appui : statut et journal d'audit de F.
      var statutAvant = StatutFamille.active;
      var auditsAvant = -1;
      await tester.runAsync(() async {
        final fraiche = await (db.select(
          db.familles,
        )..where((t) => t.id.equals(solo))).getSingle();
        statutAvant = fraiche.statut;
        auditsAvant = (await db.select(db.journalAudits).get())
            .where((l) => l.objet == 'Famille' && l.objetId == solo)
            .length;
      });
      expect(statutAvant, StatutFamille.sortie);

      // « Enregistrer la résiliation » est un no-op factuel : rien de réécrit.
      await tapKey(tester, const Key('bouton-enregistrer-resiliation'));
      await attendreSnack(tester, AppTexts.familleSortieMarquee);

      var statutApres = StatutFamille.active;
      var auditsApres = -1;
      await tester.runAsync(() async {
        final fraiche = await (db.select(
          db.familles,
        )..where((t) => t.id.equals(solo))).getSingle();
        statutApres = fraiche.statut;
        auditsApres = (await db.select(db.journalAudits).get())
            .where((l) => l.objet == 'Famille' && l.objetId == solo)
            .length;
      });
      expect(statutApres, StatutFamille.sortie);
      expect(
        auditsApres,
        auditsAvant,
        reason: 'aucun doublon de lignes d\'audit',
      );
      expect(find.textContaining('Famille déjà sortie'), findsNothing);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );
}
