import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/presentation/active_session_provider.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// Parcours F2 complet à l'écran (DoD 2.4) : annuaire → famille créée avec
/// membres à la volée → effet au mois suivant affiché (règle 5) → ajout,
/// retrait motivé, transfert vers une autre famille. Horloge figée au
/// 15/03/2025 : l'effet de tout événement saisi aujourd'hui est le 1ᵉʳ mars (règle 5 neuve 6.7).
void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => DateTime(2025, 3, 15)),
      ]),
    );
  });

  tearDown(() async {
    container.dispose();
    // Fermeture best-effort : un flux resté ouvert ne doit pas faire
    // expirer le test, la base mémoire est jetée de toute façon.
    await db.close().timeout(const Duration(seconds: 5));
  });

  Future<void> boot(WidgetTester tester) =>
      coqueDeverrouillee(tester, container);

  Future<void> creerSession() async {
    final sessions = container.read(sessionServiceProvider);
    final s = await sessions.creerSession(
      libelle: 'Session 2025',
      dateDebut: DateTime(2025, 1, 1),
      dateFin: DateTime(2025, 12, 31),
      nbMois: 12,
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    await sessions.validerSession(
      s.id!,
      montantBareme: Montant.positif(10000),
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    container.read(activeSessionProvider.notifier).selectionner(s.id!);
  }

  testWidgets('parcours familles : creation, effet au 1er, retrait, transfert', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await creerSession();
    await boot(tester);

    // 1. Écran Familles vide, avec l'appel à créer (marbre S02, 6.5).
    container.read(goRouterProvider).go('/familles');
    await tester.pumpAndSettle();
    expect(find.text(AppTexts.aucuneFamilleVide), findsOneWidget);

    // 2. Formulaire famille : deux personnes créées à la volée.
    await tester.tap(find.byKey(const Key('bouton-nouvelle-famille')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('champ-nom-famille')),
      'Rakoto',
    );
    for (final nom in ['Rana', 'Bina']) {
      await tester.enterText(
        find.byKey(const Key('champ-recherche-membre')),
        nom,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('creer-personne-a-la-volee')));
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(
      find.byKey(const Key('bouton-enregistrer-famille')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('bouton-enregistrer-famille')));
    await tester.pumpAndSettle();

    // La liste montre la famille, active.
    expect(find.text('Rakoto'), findsWidgets);
    // 6.7 (écrans qui parlent) : le succès se dit — snack « Famille créée. »
    // porté par le ScaffoldMessenger racine, en plus du pop.
    expect(find.text(AppTexts.familleEnregistree), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // T13 (terrain 29/12) : la création ouvre l'étape « Inscrire à la
    // session » — le parcours l'utilise (le parcoreil crée ainsi une famille
    // INSCRITE, comme avant : adhésion en cours au 1ᵉʳ du mois courant).
    expect(find.byKey(const Key('feuille-inscrire-session')), findsOneWidget);
    final boutonInscrire = find.byKey(const Key('bouton-inscrire-confirmer'));
    await tester.ensureVisible(boutonInscrire);
    await tester.pumpAndSettle();
    await tester.tap(boutonInscrire);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    // T13 : le snack d'inscription s'empile derrière celui de la création
    // (file ScaffoldMessenger) et couvre la barre d'actions — on vide la
    // file avant la suite (même nettoyage qu'à la boot du helper).
    ScaffoldMessenger.of(
      tester.element(find.byType(Navigator).first),
    ).clearSnackBars();
    await tester.pumpAndSettle();
    // 3. Fiche : pushReplacement y tient déjà la page (pas de retour
    // liste). Les 2 membres entrent au 1ᵉʳ mars (règle 5 neuve 6.7, saisie
    // 15/03) — marbre S08 (6.5) : la ligne porte la chip verte « arrive le … ».
    // Hub S04 (6.5) : les membres sont dans l'onglet Membres (les onglets
    // non visibles ne sont pas construits).
    await tester.tap(find.byKey(const Key('onglet-membres')));
    await tester.pumpAndSettle();
    final depuisMars = AppTexts.depuisLe(AppFormats.mois(DateTime(2025, 3, 1)));
    expect(find.text('Rana'), findsOneWidget);
    expect(find.text('Bina'), findsOneWidget);
    expect(find.text(depuisMars), findsNWidgets(2));

    // 4. Ajout d'un troisième membre (création à la volée depuis la fiche,
    // puis confirmation — le tap choisit, le bouton écrit, tâche 7 de 6.4).
    // Hub S04 (6.5) : l'ajout s'ouvre depuis la barre d'actions (« + Membre »).
    await tester.tap(find.byKey(const Key('bouton-ajouter-membre')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('champ-ajouter-membre')),
      'Vojo',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('creer-personne-a-la-volee')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('bouton-confirmer-ajouter-membre')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('bouton-confirmer-ajouter-membre')));
    await tester.pumpAndSettle();
    expect(find.text('Vojo'), findsOneWidget);
    // Le SnackBar d'ajout reprend le même texte que les lignes : le laisser
    // passer avant de compter les membres (sinon il en reste un quatrième).
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    // Règle 7 conservée : mars est déjà ouvert à la famille (obligation
    // émise à sa création), donc la 3ᵉ tête prend effet au premier mois
    // non ouvert — avril — et arrive avec sa chip verte.
    final depuisAvril = AppTexts.depuisLe(
      AppFormats.mois(DateTime(2025, 4, 1)),
    );
    expect(find.text(depuisAvril), findsOneWidget);
    expect(
      find.text(AppTexts.chipMembreArrive(DateTime(2025, 4, 1))),
      findsOneWidget,
    );

    // 5. Retrait motivé de Bina : la feuille rend l'effet (tâche 7) puis le
    // bouton « Retirer Bina » écrit — Bina porte la chip ambre « quitte le »
    // (elle compte encore ce mois-ci, marbre S08).
    await _menuMembre(tester, 'Bina');
    await tester.tap(find.text(AppTexts.retirerMembre));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('motif-retrait')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('bouton-confirmer-retrait')));
    await tester.pumpAndSettle();
    expect(find.text(AppTexts.membreRetire), findsOneWidget);
    expect(
      find.text(AppTexts.chipMembreQuitte(DateTime(2025, 3, 1))),
      findsOneWidget,
    );
    // Laisser le SnackBar disparaître : la file Material met le suivant en
    // attente tant que le précédent est affiché.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // 6. Transfert de Rana vers une autre famille (créée par le moteur pour
    // que l'écran n'ait qu'à choisir la destination), puis confirmation sur
    // la feuille S10 (double aperçu F/G, 6.5).
    final annuaire = container.read(familleServiceProvider);
    final p = await annuaire.creerPersonne(nom: 'X');
    final raso = await annuaire.creerFamille(
      nom: 'Raso',
      membres: [p],
      sessionId: null,
    );
    await tester.pumpAndSettle();

    await _menuMembre(tester, 'Rana');
    await tester.tap(find.text(AppTexts.transfertMembre));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(Key('destination-transfert-${raso.famille.id}')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('bouton-confirmer-transfert')));
    await tester.pumpAndSettle();
    expect(find.text(AppTexts.membreTransfere), findsOneWidget);
    // Chez Rakoto, le départ de Rana est tracé (chip ambre, D19) : deux
    // lignes en partance désormais (Bina retirée + Rana transférée).
    expect(
      find.text(AppTexts.chipMembreQuitte(DateTime(2025, 3, 1))),
      findsNWidgets(2),
    );
  });

  testWidgets('annuaire : creation et renommage tracé', (tester) async {
    await creerSession();
    await boot(tester);

    container.read(goRouterProvider).go('/familles');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ouverture-annuaire')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('bouton-nouvelle-personne')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('champ-nouveau-nom')), 'Rabe');
    await tester.tap(find.byKey(const Key('bouton-confirmer-renommage')));
    await tester.pumpAndSettle();
    expect(find.text(AppTexts.personneEnregistree), findsOneWidget);
    expect(find.text('Rabe'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Renommage : confirmation demandée (règle 31), le nom change partout.
    await tester.tap(find.byKey(const Key('renommer-personne-1')));
    await tester.pumpAndSettle();
    expect(find.text(AppTexts.confirmationRenommage), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('champ-nouveau-nom')),
      'Rabeau',
    );
    await tester.tap(find.byKey(const Key('bouton-confirmer-renommage')));
    await tester.pumpAndSettle();
    expect(find.text(AppTexts.nomRenomme), findsOneWidget);
    expect(find.text('Rabeau'), findsOneWidget);
  });
}

/// Ouvre le menu d'actions du membre dont le nom est affiché dans la même
/// ligne (ListTile) que lui.
Future<void> _menuMembre(WidgetTester tester, String nom) async {
  final ligne = find.ancestor(
    of: find.text(nom),
    matching: find.byType(ListTile),
  );
  final menu = find.descendant(
    of: ligne.last,
    matching: find.byType(PopupMenuButton<String>),
  );
  // L'étape d'ajout a pu faire défiler la liste : amener la ligne d'abord.
  await tester.ensureVisible(menu);
  await tester.pumpAndSettle();
  await tester.tap(menu);
  await tester.pumpAndSettle();
}
