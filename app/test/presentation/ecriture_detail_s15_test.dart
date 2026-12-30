import 'dart:async';

import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/repositories/encaissement_repository_impl.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// S15 (détail d'écriture, annulation par effets calculés) et S16 (refus
/// D29 → reversement guidé → reprise automatique) sur la fiche famille.
/// Session 2026 validée au 19/12/2026, Rakoto 1 tête × 10 000 Ar, 11 mois
/// ouverts (janv→nov, dette 110 000).
void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late int familleId;
  late int personneId;

  // Filet (revue 6.3) : un `expect` qui échoue saute [fermerCoque] et laisse
  // container+DB ouverts. Ce `addTearDown` de sécurité ne ferme qu'une base
  // ENCORE ouverte (`close()` sur une base fermée lève StateError — le filet
  // ne doit jamais échouer le test à la place de la vraie faute).
  void filetFermeture() {
    var fermee = false;
    addTearDown(() async {
      if (fermee) return;
      fermee = true;
      try {
        await db.close().timeout(const Duration(seconds: 5));
      } on StateError {
        // déjà fermée par [fermerCoque] : rien à faire.
      } on TimeoutException {
        // le close de filet pend sous fake-async : ignorable.
      }
    });
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    filetFermeture();
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => DateTime(2026, 12, 19)),
      ]),
    );
  });

  // Pas de tearDown : la fermeture container+db se fait dans le corps du
  // test via [fermerCoque] — sous fake-async, le timer de fermeture des
  // flux Drift (durée 0) ne répond jamais et `db.close()` attendrait.

  /// Données S15/S16 : session 2026 validée, Rakoto 1 tête, 11 mois ouverts.
  /// Préparées dans le CORPS du test (pas setUp) : les allers-retours
  /// isolate de Drift ne se répondent de façon fiable qu'une fois le test
  /// engagé sous fake-async (précédent versement_s13).
  Future<void> seed() async {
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
    personneId = await annuaire.creerPersonne(nom: 'Awa');
    final creee = await annuaire.creerFamille(
      nom: 'Rakoto',
      membres: [personneId],
      dateEntree: DateTime(2026, 2, 1),
    );
    familleId = creee.famille.id!;
    await container.read(ouvertureMoisServiceProvider).openMonth();
  }

  Future<void> fermerCoque(WidgetTester tester) =>
      coquePropre(tester, container, db);

  Future<void> boot(WidgetTester tester) async {
    // Fenêtre haute : la fiche (ListView) et les feuilles doivent tout
    // construire sans dépendre du pliage à 600 px.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await coqueDeverrouillee(tester, container);
  }

  Future<VersementRow> encaisser(int montant) async {
    await container
        .read(versementServiceProvider)
        .encaisser(
          familleId: familleId,
          payeurPersonneId: personneId,
          montant: Montant.positif(montant),
          date: DateTime(2026, 12, 19),
          encaissePar: 1,
        );
    final rows = await db.select(db.versements).get();
    return rows.reduce((a, b) => a.id > b.id ? a : b);
  }

  Future<void> rembourserCredit(int montant) => container
      .read(decaissementServiceProvider)
      .decaisser(
        familleId: familleId,
        montant: Montant.positif(montant),
        motif: MotifDecaissement.rembourseCredit,
        date: DateTime(2026, 12, 19),
        traitePar: 1,
      );

  Future<void> ouvrirFiche(WidgetTester tester, int versementId) async {
    container.read(goRouterProvider).push('/familles/$familleId');
    await tester.pumpAndSettle();
    // Hub S04 (6.5) : les mouvements vivent dans l'onglet Transactions (les
    // autres onglets ne sont pas construits tant qu'ils ne sont pas visibles).
    await tester.tap(find.byKey(const Key('onglet-transactions')));
    await tester.pumpAndSettle();
    final ligne = find.byKey(Key('mouvement-versement-$versementId'));
    await tester.ensureVisible(ligne);
    await tester.pumpAndSettle();
    await tester.tap(ligne);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'S15 : détail du versement, annulation confirmée par effets calculés',
    (tester) async {
      await seed();
      final v1 = await encaisser(60000); // lettres janv→juin
      await encaisser(60000); // lettres juil→nov, crédit 10 000
      await boot(tester);
      await ouvrirFiche(tester, v1.id);

      // Feuille de détail : entête + ventilation de 6 mois à 10 000.
      expect(find.text(AppTexts.ventilationTitre), findsOneWidget);
      expect(find.text('+${AppFormats.montant(10000)}'), findsNWidgets(6));
      expect(find.byKey(const Key('action-annuler-versement')), findsOneWidget);

      await tester.tap(find.byKey(const Key('action-annuler-versement')));
      await tester.pumpAndSettle();

      // ConfirmSheet : ce que l'annulation déferait, calculé en lecture.
      expect(find.text(AppTexts.confirmerAnnulation), findsOneWidget);
      expect(
        find.text(AppTexts.lettresDefaites(AppFormats.montant(60000))),
        findsOneWidget,
      );
      expect(
        find.text(
          AppTexts.moisTouche('novembre 2026', AppFormats.montant(10000)),
        ),
        findsOneWidget,
        reason: 'sans ce versement, nov repartirait à 0',
      );
      expect(
        find.text(
          AppTexts.creditProjeteLigne(
            AppFormats.montant(10000),
            AppFormats.montant(0),
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('bouton-confirmer-annulation')));
      await tester.pumpAndSettle();
      expect(find.text(AppTexts.ecritureAnnuleeConfirme), findsOneWidget);

      final apres = await db.select(db.versements).get();
      expect(
        apres.firstWhere((v) => v.id == v1.id).statut,
        StatutEcriture.annule,
      );
      // Le rejeu laisse v2 seul : tout est imputé, crédit retombé à 0.
      expect(await EncaissementRepositoryImpl(db).soldeFamille(familleId), 0);
      await fermerCoque(tester);
    },
  );

  testWidgets(
    'S16 : refus D29 avec détail, reversement guidé puis annulation reprise',
    (tester) async {
      await seed();
      final v1 = await encaisser(60000);
      await encaisser(60000);
      await rembourserCredit(10000); // crédit 10 000 remboursé, crédit 0
      await boot(tester);
      await ouvrirFiche(tester, v1.id);

      await tester.tap(find.byKey(const Key('action-annuler-versement')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bouton-confirmer-annulation')));
      await tester.pumpAndSettle();

      // Refus S16 : décomposition 60 000 − 60 000 − 10 000 → sous zéro.
      expect(find.text(AppTexts.refusSoldeTitre), findsOneWidget);
      expect(find.text(AppTexts.refusCreditObtenu), findsOneWidget);
      expect(
        find.text(AppTexts.boutonReversement(AppFormats.montant(10000))),
        findsOneWidget,
        reason: 'le reversement proposé couvre les remboursements sortis',
      );

      await tester.tap(find.byKey(const Key('bouton-reversement')));
      await tester.pumpAndSettle();

      // S13 prérempli : montant du reversement + référence tracée.
      expect(find.byKey(const Key('champ-montant')), findsOneWidget);
      expect(find.text(AppTexts.reversementReference), findsOneWidget);

      await tester.tap(
        find.text(AppTexts.enregistrerMontant(AppFormats.montant(10000))),
      );
      await tester.pumpAndSettle();

      // La commande interrompue a repris toute seule après le reçu.
      expect(find.text(AppTexts.recuNumero(3)), findsOneWidget);
      expect(find.text(AppTexts.ecritureAnnuleeConfirme), findsOneWidget);

      final apres = await db.select(db.versements).get();
      expect(apres, hasLength(3));
      expect(
        apres.firstWhere((v) => v.id == v1.id).statut,
        StatutEcriture.annule,
        reason: 'l annulation refusée a pu passer après le reversement',
      );
      expect(await EncaissementRepositoryImpl(db).soldeFamille(familleId), 0);
      await fermerCoque(tester);
    },
  );

  testWidgets(
    'S13 mode correction : bandeau avant/après, annulation-ressaisie liée',
    (tester) async {
      await seed();
      final v1 = await encaisser(60000); // sous-saisie : 50 000 en réalité
      await boot(tester);
      await ouvrirFiche(tester, v1.id);

      await tester.tap(find.byKey(const Key('action-corriger-versement')));
      await tester.pumpAndSettle();

      // S13 en mode correction : bandeau + champs préremplis.
      expect(find.byKey(const Key('bandeau-correction')), findsOneWidget);
      expect(
        find.text(
          AppTexts.bandeauCorrection(
            AppFormats.date(DateTime(2026, 12, 19)),
            AppFormats.montant(60000),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          '${AppFormats.montant(60000)} → ${AppFormats.montant(60000)}',
        ),
        findsOneWidget,
      );

      // Ressaisie à 70 000 : l ancien est annulé, le nouveau lui succède.
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byTooltip('Effacer'));
        await tester.pump();
      }
      for (final c in '70000'.split('')) {
        await tester.tap(find.widgetWithText(InkWell, c).last);
        await tester.pump();
      }
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(AppTexts.enregistrerMontant(AppFormats.montant(70000))),
      );
      await tester.pumpAndSettle();
      expect(find.text(AppTexts.correctionEnregistree), findsOneWidget);

      final rows = await db.select(db.versements).get();
      final nouveau = rows.firstWhere((v) => v.remplaceId == v1.id);
      expect(nouveau.montant, 70000);
      expect(
        rows.firstWhere((v) => v.id == v1.id).statut,
        StatutEcriture.annule,
      );
      // 70 000 valides pour 110 000 de dette : tout est imputé, crédit 0.
      expect(await EncaissementRepositoryImpl(db).soldeFamille(familleId), 0);
      await fermerCoque(tester);
    },
  );
}
