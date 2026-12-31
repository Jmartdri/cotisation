import 'dart:io';

import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/presentation/caisse_controllers.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// S17 — Caisse (toutes familles) : solde D37, période (Ce mois · Session),
/// filtres type + motifs, tap → S15, AppBar Décaisser + export CSV (A24).
/// Session 2026 validée au 19/12/2026, barème 10 000 Ar.
void main() {
  late AppDatabase db;
  late Directory dossierExport;
  late int rakotoId;
  late int ranaId;
  late int awaId;
  late int betaId;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    dossierExport = await Directory.systemTemp.createTemp('caisse_csv');
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = _nouveauContainer(db, dossierExport.path);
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
    await sessions.validerSession(
      s.id!,
      montantBareme: Montant.positif(10000),
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    final annuaire = container.read(familleServiceProvider);
    awaId = await annuaire.creerPersonne(nom: 'Awa');
    betaId = await annuaire.creerPersonne(nom: 'Beta');
    rakotoId = (await annuaire.creerFamille(
      nom: 'Rakoto',
      membres: [awaId],
      dateEntree: DateTime(2026, 1, 5),
    )).famille.id!;
    ranaId = (await annuaire.creerFamille(
      nom: 'Rana',
      membres: [betaId],
      dateEntree: DateTime(2026, 1, 5),
    )).famille.id!;
    await container.read(ouvertureMoisServiceProvider).openMonth();
    container.dispose();
  });

  tearDown(() async {
    await db.close().timeout(const Duration(seconds: 5));
    try {
      await dossierExport.delete(recursive: true);
    } on FileSystemException {
      // Windows peut garder une poignée sur le CSV quelques instants.
    }
  });

  testWidgets(
    'solde depuis l’origine, entrées/sorties de la période, familles citées',
    (tester) async {
      final container = _nouveauContainer(db, dossierExport.path);
      final v1 = await _encaisser(
        container,
        rakotoId,
        awaId,
        30000,
        DateTime(2026, 12, 19),
      );
      final v2 = await _encaisser(
        container,
        ranaId,
        betaId,
        20000,
        DateTime(2026, 2, 10),
      );
      await _secourir(container, rakotoId, 5000);
      final d1 = (await db.select(db.decaissements).get()).single.id;
      await _boot(tester, container);

      // Solde D37 = 50 000 − 5 000 (depuis l'origine, toutes familles).
      expect(find.text(AppFormats.montant(45000)), findsOneWidget);
      // Période « Ce mois » (décembre) : février est hors champ.
      expect(find.byKey(Key('ecriture-versement-${v1.id}')), findsOneWidget);
      expect(find.byKey(Key('ecriture-decaissement-$d1')), findsOneWidget);
      expect(
        find.byKey(Key('ecriture-versement-${v2.id}')),
        findsNothing,
        reason: 'le 10/02 ne fait pas partie de ce mois',
      );
      // Le nom de la famille figure sur le titre de chaque ligne (LedgerRow S17).
      final ligneRakoto = find.byKey(Key('ecriture-versement-${v1.id}'));
      expect(
        find.descendant(of: ligneRakoto, matching: find.text('Rakoto')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: ligneRakoto, matching: find.text('19/12/2026')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: ligneRakoto,
          matching: find.text('+${AppFormats.montant(30000)}'),
        ),
        findsOneWidget,
      );
      // Ligne décaissement : motif Secours dans le sous-titre, montant à droite.
      final ligneSecours = find.byKey(Key('ecriture-decaissement-$d1'));
      expect(
        find.descendant(
          of: ligneSecours,
          matching: find.text('19/12/2026 · Secours'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: ligneSecours,
          matching: find.text('−${AppFormats.montant(5000)}'),
        ),
        findsOneWidget,
      );

      // Période « Session » : toute l'année, février revient.
      await _segment(tester, const Key('segment-periode'), 'Session');
      final ligneRana = find.byKey(Key('ecriture-versement-${v2.id}'));
      expect(ligneRana, findsOneWidget);
      expect(
        find.descendant(of: ligneRana, matching: find.text('Rana')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: ligneRana, matching: find.text('10/02/2026')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: ligneRana,
          matching: find.text('+${AppFormats.montant(20000)}'),
        ),
        findsOneWidget,
      );
      await tester.pump();
    },
  );

  testWidgets(
    'filtres type + motifs : les décaissements seuls, puis le motif secours',
    (tester) async {
      final container = _nouveauContainer(db, dossierExport.path);
      final v1 = await _encaisser(
        container,
        rakotoId,
        awaId,
        30000,
        DateTime(2026, 12, 19),
      );
      await _secourir(container, rakotoId, 5000);
      await _boot(tester, container);

      await _segment(tester, const Key('segment-type'), 'Décaissements');
      expect(find.byKey(const Key('motif-filtre-secours')), findsOneWidget);
      expect(
        find.byKey(Key('ecriture-versement-${v1.id}')),
        findsNothing,
        reason: 'le segment masque les entrées',
      );

      await tester.tap(find.byKey(const Key('motif-filtre-autre')));
      await tester.pumpAndSettle();
      expect(find.text(AppTexts.aucuneEcriturePeriode), findsOneWidget);

      await tester.tap(find.byKey(const Key('motif-filtre-secours')));
      await tester.pumpAndSettle();
      // Nouveau placement : titre = famille, sous-titre = date · motif, trailing = montant
      expect(find.text('Rakoto'), findsOneWidget);
      expect(find.text('19/12/2026 · Secours'), findsOneWidget);
      expect(find.text('−${AppFormats.montant(5000)}'), findsOneWidget);
      await tester.pump();
    },
  );

  testWidgets('tap sur une écriture → feuille S15', (tester) async {
    final container = _nouveauContainer(db, dossierExport.path);
    final v1 = await _encaisser(
      container,
      rakotoId,
      awaId,
      30000,
      DateTime(2026, 12, 19),
    );
    await _boot(tester, container);

    await tester.tap(find.byKey(Key('ecriture-versement-${v1.id}')));
    await tester.pumpAndSettle();
    expect(find.text(AppTexts.ventilationTitre), findsOneWidget);
    expect(find.byKey(const Key('action-annuler-versement')), findsOneWidget);
    await tester.pump();
  });

  testWidgets('AppBar : export CSV de la période puis Décaisser mène à S18', (
    tester,
  ) async {
    // Export bouchonné : le widget test prouve le câblage menu → callback →
    // SnackBar ; l'écriture réelle du fichier est couverte par le test
    // asynchrone direct ci-dessous (hors zone fake-async).
    final container = _nouveauContainer(
      db,
      dossierExport.path,
      extras: [
        exportCsvProvider.overrideWith(
          (_) =>
              () async => 'caisse_test.csv',
        ),
      ],
    );
    await _encaisser(container, rakotoId, awaId, 30000, DateTime(2026, 12, 19));
    await _boot(tester, container);

    expect(find.byKey(const Key('action-decaisser')), findsOneWidget);
    expect(find.byKey(const Key('menu-export-csv')), findsOneWidget);

    await tester.tap(find.byKey(const Key('menu-export-csv')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppTexts.exporterPeriodeCsv));
    await tester.pumpAndSettle();
    expect(find.textContaining('Export CSV : caisse_test.csv'), findsOneWidget);

    // Décaisser depuis l'AppBar : S18 sans famille pré-choisie.
    await tester.tap(find.byKey(const Key('action-decaisser')));
    await tester.pumpAndSettle();
    expect(find.text(AppTexts.nouveauDecaissement), findsOneWidget);
    await tester.pump();
  });

  test(
    'export CSV : entête + écritures de la période « Ce mois » (A24)',
    () async {
      final container = _nouveauContainer(db, dossierExport.path);
      await _encaisser(
        container,
        rakotoId,
        awaId,
        30000,
        DateTime(2026, 12, 19),
      );
      await _encaisser(container, ranaId, betaId, 20000, DateTime(2026, 2, 10));
      await _secourir(container, rakotoId, 5000);

      // Le journal est un flux : attendre la première émission (les 3
      // écritures) avant de demander l'export.
      await container.read(ledgerGlobalProvider.future);
      final nom = await container.read(exportCsvProvider)();
      final lignes = File(
        '${dossierExport.path}${Platform.pathSeparator}$nom',
      ).readAsLinesSync();
      expect(lignes.first, 'date;type;famille;motif;montant;statut');
      expect(lignes, hasLength(3), reason: '2 écritures de décembre + entête');
      expect(
        lignes.any((l) => l.contains('Rakoto') && l.contains('Secours')),
        isTrue,
      );
      expect(lignes.any((l) => l.contains('Rana')), isFalse);
    },
  );
}

ProviderContainer _nouveauContainer(
  AppDatabase db,
  String dossier, {
  List<Override> extras = const [],
}) => ProviderContainer(
  overrides: overridesCoque(db, [
    horlogeProvider.overrideWithValue(() => DateTime(2026, 12, 19)),
    repertoireExportProvider.overrideWith((_) async => dossier),
    ...extras,
  ]),
);

Future<VersementRow> _encaisser(
  ProviderContainer container,
  int familleId,
  int payeurId,
  int montant,
  DateTime date,
) async {
  await container
      .read(versementServiceProvider)
      .encaisser(
        familleId: familleId,
        payeurPersonneId: payeurId,
        montant: Montant.positif(montant),
        date: date,
        encaissePar: 1,
      );
  final database = container.read(databaseProvider);
  final rows = await database.select(database.versements).get();
  return rows.reduce((a, b) => a.id > b.id ? a : b);
}

Future<void> _secourir(
  ProviderContainer container,
  int familleId,
  int montant,
) => container
    .read(decaissementServiceProvider)
    .decaisser(
      familleId: familleId,
      montant: Montant.positif(montant),
      motif: MotifDecaissement.secours,
      date: DateTime(2026, 12, 19),
      traitePar: 1,
    );

Future<void> _boot(WidgetTester tester, ProviderContainer container) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(container.dispose);
  await coqueDeverrouillee(tester, container);
  container.read(goRouterProvider).go('/caisse');
  await tester.pumpAndSettle();
}

Future<void> _segment(WidgetTester tester, Key key, String label) async {
  await tester.tap(
    find.descendant(of: find.byKey(key), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}
