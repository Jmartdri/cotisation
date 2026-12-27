import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:cotisation/presentation/versement_page.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// 6.6 T5 (R3, D4ter) — « Encaisser » sur le détail du mois : l'action
/// d'en-tête ouvre la liste des familles QUI DOIVENT ce mois (obligation non
/// soldée, tri reste dû décroissant), chaque ligne poussant le versement
/// pré-choisi via la route existante `/versement/nouveau?familleId=`. Aucune
/// saisie directe depuis l'en-tête ; jamais de liste vide muette (« Tout est
/// encaissé pour {mois} »). Horloge figée au 20/12/2026, novembre 2026 ouvert.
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
  }

  // --- Semis (même forme que mois_s05_s06_test) ------------------------------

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

  Future<int> moisOuvert(int sessionId) => db
      .into(db.sessionMois)
      .insert(
        SessionMoisCompanion.insert(
          sessionId: sessionId,
          sequence: 11,
          mois: MoisCalendaire.fromDateTime(DateTime(2026, 11, 1)),
          debut: DateTime(2026, 11, 1),
          fin: DateTime(2026, 11, 30),
          statut: StatutSessionMois.ouvert,
        ),
      );

  Future<int> bareme(int sessionId) => db
      .into(db.baremes)
      .insert(
        BaremesCompanion.insert(
          sessionId: sessionId,
          montant: 10000,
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

  /// Novembre 2026 ouvert, deux familles : Rakoto SOLDÉE (40 000 payés),
  /// Rana PARTIELLE (40 000 dus, 15 000 payés → reste dû 25 000).
  Future<({int moisId, int ranaId})> semisMoisAvecRedevables() async {
    final s = await session();
    final bar = await bareme(s);
    final moisId = await moisOuvert(s);
    final rakoto = await famille('Rakoto');
    await obliger(
      adhesionId: await cotiser(rakoto, s),
      moisId: moisId,
      baremeId: bar,
      du: 40000,
      paye: 40000,
      statut: StatutObligation.solde,
    );
    final ranaId = await famille('Rana');
    await obliger(
      adhesionId: await cotiser(ranaId, s),
      moisId: moisId,
      baremeId: bar,
      du: 40000,
      paye: 15000,
      statut: StatutObligation.partiel,
    );
    return (moisId: moisId, ranaId: ranaId);
  }

  Future<void> ouvrirMois(WidgetTester tester, int moisId) async {
    await boot(tester);
    container.read(navigateurProvider).pousser('/mois/$moisId');
    await tester.pumpAndSettle();
  }

  // --- 1. Bouton → feuille → ligne → versement pré-choisi ---------------------

  testWidgets(
    'Encaisser : la feuille liste la seule famille qui doit (nom + reste dû), '
    'un tap pousse le versement pré-choisi',
    (tester) async {
      final r = await semisMoisAvecRedevables();
      await ouvrirMois(tester, r.moisId);

      final bouton = find.byKey(const Key('bouton-encaisser-mois'));
      expect(bouton, findsOneWidget);
      expect(find.text(AppTexts.encaisser), findsOneWidget);

      await tester.tap(bouton);
      await tester.pumpAndSettle();

      final feuille = find.byKey(const Key('feuille-encaisser-mois'));
      expect(feuille, findsOneWidget);
      expect(
        find.descendant(
          of: feuille,
          matching: find.text(
            AppTexts.famillesQuiDoivent(AppFormats.mois(DateTime(2026, 11, 1))),
          ),
        ),
        findsOneWidget,
      );

      // Une seule ligne : Rana (la partielle), avec son reste dû lu ; la
      // famille soldée est absente de la feuille.
      final ligne = find.descendant(
        of: feuille,
        matching: find.byKey(Key('encaisser-famille-${r.ranaId}')),
      );
      expect(ligne, findsOneWidget);
      expect(
        find.descendant(of: ligne, matching: find.text('Rana')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: ligne,
          matching: find.text(AppFormats.montant(25000)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: feuille, matching: find.text('Rakoto')),
        findsNothing,
      );

      // Tap sur la ligne → S13 rendu avec la famille déjà pré-choisie
      // (puce « Rana ») : aucune re-sélection à faire.
      await tester.tap(ligne);
      await tester.pumpAndSettle();
      expect(find.byType(VersementPage), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('puce-famille')),
          matching: find.text('Rana'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 2. Mois tout soldé : la feuille parle, jamais de liste vide muette -----

  testWidgets(
    'mois tout soldé : la feuille dit « Tout est encaissé pour {mois} » au '
    'lieu d\'une liste vide muette',
    (tester) async {
      final s = await session();
      final bar = await bareme(s);
      final moisId = await moisOuvert(s);
      final rakoto = await famille('Rakoto');
      await obliger(
        adhesionId: await cotiser(rakoto, s),
        moisId: moisId,
        baremeId: bar,
        du: 40000,
        paye: 40000,
        statut: StatutObligation.solde,
      );
      await ouvrirMois(tester, moisId);

      await tester.tap(find.byKey(const Key('bouton-encaisser-mois')));
      await tester.pumpAndSettle();

      final feuille = find.byKey(const Key('feuille-encaisser-mois'));
      expect(feuille, findsOneWidget);
      expect(
        find.descendant(
          of: feuille,
          matching: find.text(
            AppTexts.toutEstEncaisse(AppFormats.mois(DateTime(2026, 11, 1))),
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );
}
