import 'dart:async';

import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/repositories/encaissement_repository_impl.dart';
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

/// Parcours F1 complet (README_UI S13→S14) : choisir la famille, taper le
/// montant au pavé, vérifier la ventilation calculée par le vrai FIFO,
/// enregistrer, lire le reçu. Session 2026 validée le 19/12/2026 (12 mois
/// ouverts, Rakoto 1 tête × 10 000 Ar).
void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late int familleId;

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
  // test via [fermerCoque] (voir sa raison — fake-async).

  /// Préparation F1 : session 2026 validée + Rakoto 1 tête + rattrapage
  /// (11 mois ouverts au 19/12/2026). Exécutée dans le CORPS du test, pas
  /// dans setUp : sous fake-async, les allers-retours isolate de Drift ne
  /// se répondent de façon fiable qu'une fois le test engagé (précédent :
  /// caisse_s17, qui prépare déjà ses données hors setUp widget).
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
    final p = await annuaire.creerPersonne(nom: 'Awa');
    final creee = await annuaire.creerFamille(
      nom: 'Rakoto',
      membres: [p],
      dateEntree: DateTime(2026, 1, 5),
    );
    familleId = creee.famille.id!;
    // Rattrapage : les 12 mois de 2026 s'ouvrent (validation hors écran).
    await container.read(ouvertureMoisServiceProvider).openMonth();
  }

  Future<void> boot(WidgetTester tester) =>
      coqueDeverrouillee(tester, container);

  /// Fermeture propre après un boot full-router : la garde de coque laisse
  /// des flux Drift ouverts dont le timer de fermeture (durée 0) ne répond
  /// jamais sous fake-async — `db.close()` attendrait éternellement. Dans la
  /// vraie boucle d'événements (`runAsync`), dispose et close se répondent.
  Future<void> fermerCoque(WidgetTester tester) =>
      coquePropre(tester, container, db);

  Future<void> taper(WidgetTester tester, String chiffres) async {
    for (final c in chiffres.split('')) {
      await tester.tap(find.widgetWithText(InkWell, c).last);
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  testWidgets('F1 complet : famille choisie, 60 000 ventile 6 mois, reçu', (
    tester,
  ) async {
    await seed();
    await boot(tester);
    container
        .read(goRouterProvider)
        .push('/versement/nouveau?familleId=$familleId');
    await tester.pumpAndSettle();

    // Famille pré-choisie depuis une fiche : pas d'étape 2.
    expect(find.text('Rakoto'), findsWidgets);

    await taper(tester, '60000');

    // Ventilation en direct (FIFO : janvier → juin soldés, juillet →
    // décembre restants).
    expect(find.text(AppTexts.ventilationTitre), findsOneWidget);
    expect(
      find.text('+${AppFormats.montant(10000)}'),
      findsNWidgets(6),
      reason: '6 mois à 10 000 absorbaient 60 000',
    );

    await tester.tap(
      find.text(AppTexts.enregistrerMontant(AppFormats.montant(60000))),
    );
    await tester.pumpAndSettle();

    // Reçu S14 : photographie de l'écriture.
    expect(find.text(AppTexts.recu), findsWidgets);
    expect(find.text(AppTexts.recuNumero(1)), findsOneWidget);
    expect(find.text(AppFormats.montant(60000)), findsOneWidget);

    // En base : lettrage réel, crédit retombé à 0. (Ouverture automatique à
    // la validation : 11 mois ouverts au 19/12/2026, décembre reste à venir.)
    final obligations = await db.select(db.obligationMensuelles).get();
    expect(obligations, hasLength(11));
    expect(
      obligations.where((o) => o.statut == StatutObligation.solde),
      hasLength(6),
    );
    final solde = await EncaissementRepositoryImpl(db).soldeFamille(familleId);
    expect(solde, 0, reason: 'tout est imputé, rien ne reste en crédit');
    await fermerCoque(tester);
  });

  testWidgets('sans famille : recherche puis sélection avant le montant', (
    tester,
  ) async {
    await seed();
    await boot(tester);
    container.read(goRouterProvider).push('/versement/nouveau');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('champ-recherche-famille')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('champ-recherche-famille')),
      'Rak',
    );
    await tester.pumpAndSettle();
    // Le retard s'affiche sur la tuile : 12 mois × 10 000.
    expect(find.text('Rakoto'), findsOneWidget);
    expect(find.textContaining(AppTexts.manqueLabel), findsOneWidget);

    await tester.tap(find.text('Rakoto'));
    await tester.pumpAndSettle();

    // Formulaire d'encaissement visible (montant héros + pavé).
    expect(find.byKey(const Key('champ-montant')), findsOneWidget);
    expect(
      find.text(AppTexts.enregistrerMontant(AppFormats.montant(0))),
      findsOneWidget,
      reason: 'bouton présent mais désactivé tant que le montant est 0',
    );
    final bouton = tester.widget<FilledButton>(
      find.byKey(const Key('bouton-enregistrer')),
    );
    expect(bouton.onPressed, isNull);
    await fermerCoque(tester);
  });

  testWidgets(
    'suggestion « Solder » préremplit ; au-delà de la dette, crédit',
    (tester) async {
      // Dette ouverte : 11 mois × 10 000 = 110 000.
      await seed();
      await boot(tester);
      container
          .read(goRouterProvider)
          .push('/versement/nouveau?familleId=$familleId');
      await tester.pumpAndSettle();

      // La puce « Solder » = manque du mois en retard le plus ancien (janvier).
      await tester.tap(find.text(AppTexts.solder(AppFormats.montant(10000))));
      await tester.pumpAndSettle();
      expect(
        find.text(AppTexts.enregistrerMontant(AppFormats.montant(10000))),
        findsOneWidget,
      );

      // 115 000 > dette : tout est lettréd et 5 000 restent en crédit.
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byTooltip('Effacer'));
        await tester.pump();
      }
      await taper(tester, '115000');
      expect(find.text(AppTexts.creditLigne), findsOneWidget);
      expect(find.text('+${AppFormats.montant(5000)}'), findsOneWidget);

      await tester.tap(
        find.text(AppTexts.enregistrerMontant(AppFormats.montant(115000))),
      );
      await tester.pumpAndSettle();

      expect(
        await EncaissementRepositoryImpl(db).soldeFamille(familleId),
        5000,
      );
      final obligations = await db.select(db.obligationMensuelles).get();
      expect(
        obligations.where((o) => o.statut == StatutObligation.solde),
        hasLength(11),
      );
      // Purge les timers de fermeture des streams drift avant la fin du test.
      await fermerCoque(tester);
    },
  );
}
