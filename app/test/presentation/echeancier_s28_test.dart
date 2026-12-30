import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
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

/// S28 (règles 32-37, D37/D38) — l'échéancier est un tableau de contrôle :
/// totaux lus par mois, ruban sans pastille, feuille groupée par statut avec
/// le recouvrement étiqueté, mois à venir sans détail. Épinglage d'affichage,
/// horloge figée.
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
  tearDown(() => db.close());

  late int novId;
  late int decId;
  late int janvId;
  late int famSoldee;
  late int famPartielle;
  late int famRecouvre;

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

  /// Famille inscrite (ou sortie : adhésion close par `fin_effet`, D38) avec
  /// une facture [due]/[paye] sur les mois demandés.
  Future<({int familleId, int adhesionId})> familleFacturee(
    int sessionId,
    int baremeId,
    String nom, {
    DateTime? finEffet,
    required List<int> moisIds,
    required int due,
    required int paye,
    required int effectif,
  }) async {
    final familleId = await db
        .into(db.familles)
        .insert(
          FamillesCompanion.insert(
            nom: nom,
            dateCreation: DateTime(2026, 1, 1),
            statut: StatutFamille.active,
          ),
        );
    final adhesionId = await db
        .into(db.adhesionCotisations)
        .insert(
          AdhesionCotisationsCompanion.insert(
            familleId: familleId,
            sessionId: sessionId,
            dateDebut: DateTime(2026, 1, 1),
            debutEffet: DateTime(2026, 1, 1),
            finEffet: Value(finEffet),
            statut: finEffet == null
                ? StatutAdhesionCotisation.active
                : StatutAdhesionCotisation.sortieFamille,
          ),
        );
    for (final m in moisIds) {
      await db
          .into(db.obligationMensuelles)
          .insert(
            ObligationMensuellesCompanion.insert(
              adhesionCotisationId: adhesionId,
              sessionMoisId: m,
              baremeId: baremeId,
              effectif: effectif,
              montantDue: due,
              montantPaye: Value(paye),
              statut: paye <= 0
                  ? StatutObligation.enAttente
                  : paye >= due
                  ? StatutObligation.solde
                  : StatutObligation.partiel,
            ),
          );
    }
    return (familleId: familleId, adhesionId: adhesionId);
  }

  /// Session 2026 à trois échéances : novembre (trois familles : soldée,
  /// partielle, sortie avec dette → en recouvrement), décembre (la soldée
  /// seule — règle 37) et janvier 2027 à venir.
  Future<void> semer() async {
    final s = await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            libelle: 'S-2026',
            dateDebut: DateTime(2026, 1, 1),
            dateFin: DateTime(2026, 12, 31),
            nbMois: 3,
            statut: StatutSession.active,
          ),
        );
    final b = await db
        .into(db.baremes)
        .insert(
          BaremesCompanion.insert(
            sessionId: s,
            montant: 10000,
            dateDebut: DateTime(2026, 1, 1),
          ),
        );
    novId = await mois(s, 1, DateTime(2026, 11, 1));
    decId = await mois(s, 2, DateTime(2026, 12, 1));
    janvId = await mois(
      s,
      3,
      DateTime(2027, 1, 1),
      statut: StatutSessionMois.aVenir,
    );
    famSoldee = (await familleFacturee(
      s,
      b,
      'Solène',
      moisIds: [novId, decId],
      due: 20000,
      paye: 20000,
      effectif: 2,
    )).familleId;
    famPartielle = (await familleFacturee(
      s,
      b,
      'Partien',
      moisIds: [novId],
      due: 20000,
      paye: 5000,
      effectif: 2,
    )).familleId;
    famRecouvre = (await familleFacturee(
      s,
      b,
      'Rabearisoa',
      finEffet: DateTime(2026, 12, 1),
      moisIds: [novId],
      due: 10000,
      paye: 0,
      effectif: 1,
    )).familleId;
  }

  Future<void> ouvrirEcheancier(WidgetTester tester) async {
    await coqueDeverrouillee(tester, container);
    container.read(navigateurProvider).pousser('/plus/echeancier');
    await tester.pumpAndSettle();
  }

  Finder ligne(int moisId) => find.byKey(Key('echeancier-mois-$moisId'));

  testWidgets(
    'ligne de mois : totaux prévu/perçu/reliquat lus, stats familles et têtes, '
    'légende D37 en tête, ordre du plus récent à l\'ancien',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await semer();
      await ouvrirEcheancier(tester);

      expect(find.byKey(const Key('echeancier-legende')), findsOneWidget);
      for (final mot in [
        AppTexts.statutEcheanceAVenir,
        AppTexts.statutEcheanceEnAttente,
        AppTexts.statutEcheancePartiel,
        AppTexts.statutEcheanceSolde,
        AppTexts.statutEcheanceRecouvrement,
        AppTexts.statutEcheanceAnnulee,
      ]) {
        expect(
          find.descendant(
            of: find.byKey(const Key('echeancier-legende')),
            matching: find.text(mot),
          ),
          findsOneWidget,
          reason: mot,
        );
      }

      Finder dansMois(int moisId, Finder cible) =>
          find.descendant(of: ligne(moisId), matching: cible);
      expect(
        dansMois(
          novId,
          find.text(AppTexts.prevuEcheance(AppFormats.montant(50000))),
        ),
        findsOneWidget,
      );
      expect(
        dansMois(
          novId,
          find.text(AppTexts.percuEcheance(AppFormats.montant(25000))),
        ),
        findsOneWidget,
      );
      expect(
        dansMois(
          novId,
          find.text(AppTexts.reliquatEcheance(AppFormats.montant(25000))),
        ),
        findsOneWidget,
      );
      expect(
        dansMois(novId, find.text(AppTexts.tetesFactureesEcheance(5))),
        findsOneWidget,
      );
      expect(
        dansMois(novId, find.text(AppTexts.famillesEcheance(3, 1, 1, 0, 1))),
        findsOneWidget,
      );
      expect(
        dansMois(
          decId,
          find.text(AppTexts.reliquatEcheance(AppFormats.montant(0))),
        ),
        findsOneWidget,
      );

      // Ordre strictement chronologique inversé : janvier 2027 (à venir) est le
      // mois le plus récent — c'est celui qui ouvre le tableau, pas un tri par
      // statut.
      expect(
        tester.getTopLeft(ligne(janvId)).dy,
        lessThan(tester.getTopLeft(ligne(decId)).dy),
      );
      expect(
        tester.getTopLeft(ligne(decId)).dy,
        lessThan(tester.getTopLeft(ligne(novId)).dy),
      );
    },
  );

  testWidgets(
    'feuille : familles groupées par statut (partielles avant recouvrement, '
    'recouvrement étiqueté D38), tap famille → sa fiche',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await semer();
      await ouvrirEcheancier(tester);

      await tester.tap(ligne(novId));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('feuille-echeance-detail')), findsOneWidget);

      expect(find.byKey(const Key('feuille-groupe-enAttente')), findsNothing);
      final partiel = find.byKey(const Key('feuille-groupe-partiel'));
      final recouvr = find.byKey(const Key('feuille-groupe-enRecouvrement'));
      final solde = find.byKey(const Key('feuille-groupe-solde'));
      expect(partiel, findsOneWidget);
      expect(recouvr, findsOneWidget);
      expect(solde, findsOneWidget);
      expect(
        tester.getTopLeft(partiel).dy,
        lessThan(tester.getTopLeft(recouvr).dy),
      );
      expect(
        tester.getTopLeft(recouvr).dy,
        lessThan(tester.getTopLeft(solde).dy),
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('feuille-echeance-detail')),
          matching: find.text(AppTexts.statutEcheanceRecouvrement),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(Key('feuille-famille-$famRecouvre')),
          matching: find.textContaining(
            AppTexts.moisManque(AppFormats.montant(10000)),
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(Key('feuille-famille-$famRecouvre')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('feuille-echeance-detail')), findsNothing);
      expect(find.byKey(const Key('menu-plus-famille')), findsOneWidget);
    },
  );

  testWidgets(
    'règle 37 : décembre ne liste que la famille facturée ce mois-là ; '
    'janvier à venir reste désactivé, sans détail',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await semer();
      await ouvrirEcheancier(tester);

      await tester.tap(ligne(decId));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('feuille-famille-$famSoldee')), findsOneWidget);
      expect(find.byKey(Key('feuille-famille-$famPartielle')), findsNothing);
      expect(find.byKey(Key('feuille-famille-$famRecouvre')), findsNothing);
      // Fermeture de la feuille par sa barrière avant le test du mois à venir.
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('feuille-echeance-detail')), findsNothing);

      final tuile = tester.widget<ListTile>(
        find
            .descendant(of: ligne(janvId), matching: find.byType(ListTile))
            .first,
      );
      expect(tuile.enabled, isFalse);
      await tester.tap(ligne(janvId));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('feuille-echeance-detail')), findsNothing);
    },
  );
}
