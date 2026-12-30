import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/montant.dart';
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

/// Repères du semis (mois = ids `session_mois`, obligations = ids
/// `obligation_mensuelles`).
typedef Semis = ({
  int f,
  int s,
  int bar,
  int idRana,
  int mJuil,
  int mOct,
  int mNov,
  int mDec,
  int oJuil,
  int oOct,
});

/// S05/S06 (6.5, tâche 3) — onglet Mois de la fiche famille (liste des mois
/// du plus récent à l'ancien, sous-titres et mini-barre aux valeurs lues, à
/// venir pointillé non cliquable, annulé barré) et feuille détail d'un mois
/// (trois chiffres égaux à la base relue après encaissement partiel RÉEL,
/// calcul dépliable avec effectif et tarif FIGÉS, ajustements, « payé par »
/// ouvrant S15, « Corriger ce mois » désactivé quand le dû net est à 0).
/// Horloge figée au 20/11/2026 : décembre 2026 est le premier mois à venir.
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

  // --- Semis (même forme que famille_hub_s04_test) ----------------------------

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

  Future<int> famille(String nom) => db
      .into(db.familles)
      .insert(
        FamillesCompanion.insert(
          nom: nom,
          dateCreation: DateTime(2026, 1, 1),
          statut: StatutFamille.active,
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

  Future<int> adherer(int personneId, int familleId) => db
      .into(db.adhesionFamilles)
      .insert(
        AdhesionFamillesCompanion.insert(
          personneId: personneId,
          familleId: familleId,
          debut: DateTime(2026, 1, 1),
          debutEffet: DateTime(2026, 1, 1),
        ),
      );

  /// Obligation à effectif ET tarif figés (colonnes de la table) : le calcul
  /// S06 doit lire ces valeurs-là, jamais le tarif du jour.
  Future<int> obliger({
    required int adhesionId,
    required int moisId,
    required int baremeId,
    required int effectif,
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
          effectif: effectif,
          montantDue: du,
          montantPaye: Value(paye),
          statut: statut,
        ),
      );

  /// Session 2026 (juil./oct./nov. ouverts, déc. à venir), tarif 10 000,
  /// Rakoto à 4 têtes : chaque mois facturé est figé à « 4 × 10 000 =
  /// 40 000 » ; novembre soldé au semis, juillet et octobre impayés.
  Future<Semis> semis() async {
    final s = await session();
    final bar = await bareme(s, 10000);
    final mJuil = await mois(s, 7, DateTime(2026, 7, 1));
    final mOct = await mois(s, 10, DateTime(2026, 10, 1));
    final mNov = await mois(s, 11, DateTime(2026, 11, 1));
    final mDec = await mois(
      s,
      12,
      DateTime(2026, 12, 1),
      statut: StatutSessionMois.aVenir,
    );
    final f = await famille('Rakoto');
    final ac = await cotiser(f, s);
    final idRana = await adherer(await personne('Rana'), f);
    await adherer(await personne('Bina'), f);
    await adherer(await personne('Vola'), f);
    await adherer(await personne('Dana'), f);
    final oJuil = await obliger(
      adhesionId: ac,
      moisId: mJuil,
      baremeId: bar,
      effectif: 4,
      du: 40000,
    );
    final oOct = await obliger(
      adhesionId: ac,
      moisId: mOct,
      baremeId: bar,
      effectif: 4,
      du: 40000,
    );
    await obliger(
      adhesionId: ac,
      moisId: mNov,
      baremeId: bar,
      effectif: 4,
      du: 40000,
      paye: 40000,
      statut: StatutObligation.solde,
    );
    return (
      f: f,
      s: s,
      bar: bar,
      idRana: idRana,
      mJuil: mJuil,
      mOct: mOct,
      mNov: mNov,
      mDec: mDec,
      oJuil: oJuil,
      oOct: oOct,
    );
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

  /// Écritures réelles du scénario : 15 000 encaissés (FIFO → juillet),
  /// juillet régularisé de 8 000 (`AdjustmentService.regulariser`), octobre
  /// annulé PAR le même chemin 4.x (ajustement = dû net → statut annulée).
  Future<void> ecritures(Semis r) async {
    await encaisser(r.f, r.idRana, 15000);
    await container
        .read(adjustmentServiceProvider)
        .regulariser(
          obligationId: r.oJuil,
          montant: Montant.positif(8000),
          motif: 'BAISSE EXCEPTIONNELLE',
          auteur: 1,
          date: DateTime(2026, 11, 15),
        );
    await container
        .read(adjustmentServiceProvider)
        .regulariser(
          obligationId: r.oOct,
          montant: Montant.positif(40000),
          motif: 'ANNULATION TEST',
          auteur: 1,
          date: DateTime(2026, 11, 16),
        );
  }

  /// Lignes relues de `watchMoisFamille` (la base fait foi, pas l'écran) —
  /// `watch().first` sous `runAsync` (piège fake-async hérité).
  Future<Map<int, MoisFamille>> lignesLues(
    WidgetTester tester,
    Semis r,
  ) async => (await tester.runAsync(() async {
    final lignes = await db.watchMoisFamille(r.f, r.s).first;
    return {for (final l in lignes) l.sessionMoisId: l};
  }))!;

  String sansUnite(String montant) => montant.replaceFirst('\u00A0Ar', '');

  // --- 1. S05 : ordre récent → ancien, sous-titres lus, mini-barre ------------

  testWidgets(
    'S05 : mois du plus récent à l’ancien, sous-titre « {dû net} · {effectif '
    'figé} membres » aux valeurs relues, mini-barre = part payée, pastilles',
    (tester) async {
      final r = await semis();
      await ecritures(r);
      await ouvrirFiche(tester, r.f);
      final lues = await lignesLues(tester, r);
      final juil = lues[r.mJuil]!;
      // Garde-fou du semis : FIFO 15 000 + regulariser 8 000 → 32 000 / 15 000.
      expect(juil.duNet, 32000);
      expect(juil.paye, 15000);
      expect(juil.effectif, 4);

      // Ordre : décembre (à venir) en haut, puis nov., oct., juil. en bas.
      double dy(int moisId) =>
          tester.getTopLeft(find.byKey(Key('ligne-mois-$moisId'))).dy;
      expect(dy(r.mDec), lessThan(dy(r.mNov)));
      expect(dy(r.mNov), lessThan(dy(r.mOct)));
      expect(dy(r.mOct), lessThan(dy(r.mJuil)));

      // Sous-titres = valeurs LUES (dû net et effectif figé de l'obligation).
      for (final l in [lues[r.mJuil]!, lues[r.mNov]!]) {
        expect(
          find.descendant(
            of: find.byKey(Key('ligne-mois-${l.sessionMoisId}')),
            matching: find.text(
              AppTexts.moisEffectif(AppFormats.montant(l.duNet), l.effectif!),
            ),
          ),
          findsOneWidget,
        );
      }

      // Mini-barre du mois partiel : proportion payé / dû net (15 000/32 000).
      final barre = tester.widget<LinearProgressIndicator>(
        find.byKey(Key('mini-barre-${r.mJuil}')),
      );
      expect(barre.value, closeTo(15000 / 32000, 0.0001));

      // R12 : le statut ne se porte plus en pastille-texte sur la ligne —
      // ruban de couleur par ligne (patron S28) + légende commune au-dessus
      // de la liste (« même mot, même couleur »).
      expect(find.byKey(Key('ruban-mois-${r.mNov}')), findsOneWidget);
      expect(find.byKey(Key('ruban-mois-${r.mJuil}')), findsOneWidget);
      Color ruban(Key k) => tester.widget<Container>(find.byKey(k)).color!;
      expect(
        ruban(Key('ruban-mois-${r.mNov}')),
        isNot(equals(ruban(Key('ruban-mois-${r.mJuil}')))),
      );
      final legende = find.byKey(const Key('mois-legende'));
      expect(
        find.descendant(
          of: legende,
          matching: find.text(AppTexts.statutEcheanceSolde),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: legende,
          matching: find.text(AppTexts.statutEcheancePartiel),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 2. S05 : mois à venir — ligne pointillée, non cliquable ----------------

  testWidgets(
    'S05 : mois à venir = ligne pointillée, texte « Ouvre le 1ᵉʳ {mois} », '
    'un tap neouvre aucune feuille',
    (tester) async {
      final r = await semis();
      await ecritures(r);
      await ouvrirFiche(tester, r.f);

      final ligne = find.byKey(Key('ligne-mois-${r.mDec}'));
      expect(ligne, findsOneWidget);
      expect(
        find.descendant(
          of: ligne,
          matching: find.text(AppTexts.moisOuvreLe('décembre 2026')),
        ),
        findsOneWidget,
      );
      // Le pointillé est rendu (peintre dédié), pas seulement un libellé.
      expect(find.byKey(Key('pointille-mois-${r.mDec}')), findsOneWidget);

      // Le tap tombe sur le libellé (le centre de la ligne est occupé par la
      // bordure pointillée) : aucun geste ne doit ouvrir de feuille.
      await tester.tap(
        find.descendant(
          of: ligne,
          matching: find.text(AppFormats.mois(DateTime(2026, 12, 1))),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('feuille-mois-detail')), findsNothing);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 3. S05 : mois annulé (annulation 4.x = regulariser au dû net) ----------

  testWidgets(
    'S05 : mois annulé (obligation annulée par AdjustmentService.regulariser) '
    '= libellé barré + ruban dont le mot « Annulée » est rendu dans la légende',
    (tester) async {
      final r = await semis();
      await ecritures(r);
      await ouvrirFiche(tester, r.f);
      final lues = await lignesLues(tester, r);
      expect(lues[r.mOct]!.annulee, isTrue);

      final titre = tester.widget<Text>(
        find.descendant(
          of: find.byKey(Key('ligne-mois-${r.mOct}')),
          matching: find.text(AppFormats.mois(DateTime(2026, 10, 1))),
        ),
      );
      expect(titre.style?.decoration, TextDecoration.lineThrough);
      expect(find.byKey(Key('ruban-mois-${r.mOct}')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('mois-legende')),
          matching: find.text(AppTexts.statutEcheanceAnnulee),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 4. S06 : trois chiffres relus, calcul figé, ajustements, payé par ------

  testWidgets(
    'S06 : trois chiffres égaux à la base relue après encaissement partiel '
    'réel ; calcul dépliable « 4 × 10 000 = 40 000 » (effectif et tarif '
    'FIGÉS) ; ajustement listé (montant/motif/date/auteur) ; « payé par » '
    'ouvre S15',
    (tester) async {
      final r = await semis();
      await ecritures(r);
      final v = await (db.select(db.versements).get()).then(
        (rows) => rows.reduce((a, b) => a.id > b.id ? a : b),
      );
      await ouvrirFiche(tester, r.f);
      final lues = await lignesLues(tester, r);
      final juil = lues[r.mJuil]!;

      await tester.tap(find.byKey(Key('ligne-mois-${r.mJuil}')));
      await tester.pumpAndSettle();
      final feuille = find.byKey(const Key('feuille-mois-detail'));
      expect(feuille, findsOneWidget);
      expect(
        find.descendant(
          of: feuille,
          matching: find.text(AppFormats.mois(DateTime(2026, 7, 1))),
        ),
        findsOneWidget,
      );

      // Trois chiffres = dû net / payé / manque TELS QUE RELUS en base.
      final chiffres = find.descendant(
        of: feuille,
        matching: find.byKey(const Key('s06-trois-chiffres')),
      );
      expect(
        find.descendant(
          of: chiffres,
          matching: find.text(AppFormats.montant(juil.duNet)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: chiffres,
          matching: find.text(AppFormats.montant(juil.paye)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: chiffres,
          matching: find.text(AppFormats.montant(juil.manque)),
        ),
        findsOneWidget,
      );

      // Calcul dépliable : effectif et tarif FIGÉS sur l'obligation (4 ×
      // 10 000 = 40 000), pliés tant que la section n'est pas ouverte.
      final calcul =
          '${juil.effectif} × '
          '${sansUnite(AppFormats.montant(juil.tarifApplique!))} = '
          '${sansUnite(AppFormats.montant(juil.duOrigine!))}';
      expect(
        find.descendant(of: feuille, matching: find.text(calcul)),
        findsNothing,
      );
      await tester.tap(find.byKey(const Key('s06-calcul')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: feuille, matching: find.text(calcul)),
        findsOneWidget,
      );

      // Ajustement semé via AdjustmentService.regulariser : montant, motif,
      // date, auteur (compte gestionnaire seedé « Opérateur »).
      expect(
        find.descendant(
          of: feuille,
          matching: find.textContaining('BAISSE EXCEPTIONNELLE'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: feuille,
          matching: find.textContaining(AppFormats.montant(8000)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: feuille,
          matching: find.textContaining(
            AppFormats.date(DateTime(2026, 11, 15)),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: feuille,
          matching: find.textContaining('Opérateur'),
        ),
        findsOneWidget,
      );

      // « Payé par » : le payeur et la part imputée du versement RÉEL ;
      // tap → feuille S15 existante.
      expect(
        find.descendant(of: feuille, matching: find.text('Rana')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: feuille,
          matching: find.text('+${AppFormats.montant(15000)}'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(Key('s06-payeur-${v.id}')));
      await tester.pumpAndSettle();
      // Feuille S15 existante ouverte sur le versement (payeur + montant).
      expect(find.text('${AppTexts.payeur} : Rana'), findsOneWidget);
      expect(find.text(AppFormats.montant(v.montant)), findsWidgets);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 5. « Corriger ce mois » : ouvre S07, désactivé si dû net à 0 --------------

  testWidgets(
    'S06 : « Corriger ce mois » ouvre la feuille S07 (tâche 4) quand le dû '
    'net > 0 ; désactivé quand le dû net est à 0 (mois annulé)',
    (tester) async {
      final r = await semis();
      await ecritures(r);
      await ouvrirFiche(tester, r.f);

      await tester.tap(find.byKey(Key('ligne-mois-${r.mJuil}')));
      await tester.pumpAndSettle();
      final bouton = find.byKey(const Key('bouton-corriger-mois'));
      expect(bouton, findsOneWidget);
      expect(tester.widget<FilledButton>(bouton).onPressed, isNotNull);
      await tester.tap(bouton);
      await tester.pumpAndSettle();
      // S07 (branchée en T4) s'ouvre par-dessus S06, toujours présente.
      expect(find.byKey(const Key('feuille-corriger-mois')), findsOneWidget);
      expect(find.byKey(const Key('feuille-mois-detail')), findsOneWidget);
      Navigator.of(
        tester.element(find.byKey(const Key('feuille-corriger-mois'))),
      ).pop();
      await tester.pumpAndSettle();

      // Fermer la feuille de juillet, ouvrir celle d'octobre (dû net à 0).
      Navigator.of(
        tester.element(find.byKey(const Key('feuille-mois-detail'))),
      ).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(Key('ligne-mois-${r.mOct}')));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(bouton).onPressed, isNull);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 6. Frise : tap pastille → S06 du mois correspondant ---------------------

  testWidgets(
    'frise famille : tap sur la pastille « oct. ✗ » ouvre S06 d’octobre 2026',
    (tester) async {
      final r = await semis();
      await ecritures(r);
      await ouvrirFiche(tester, r.f);

      await tester.tap(find.text('oct. ✗'));
      await tester.pumpAndSettle();
      final feuille = find.byKey(const Key('feuille-mois-detail'));
      expect(feuille, findsOneWidget);
      expect(
        find.descendant(
          of: feuille,
          matching: find.text(AppFormats.mois(DateTime(2026, 10, 1))),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: feuille,
          matching: find.text(AppTexts.obligationAnnulee),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );
}
