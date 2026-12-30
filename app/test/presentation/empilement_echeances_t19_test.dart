import 'package:cotisation/composition/providers.dart';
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

/// Empilement (retour terrain 30/12) : le parcours échéancier → feuille →
/// fiche famille → détail du mois doit se dépiler UN cran à la fois —
/// retour = la feuille fermée rend la liste, retour = la fiche fermée rend
/// l'échéancier ; le détail du mois est une FEUILLE (pas une page empilée),
/// on peut le rouvrir sans empiler de fiches.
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
  late int fam;

  Future<void> semer() async {
    final s = await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            libelle: 'S-2026',
            dateDebut: DateTime(2026, 1, 1),
            dateFin: DateTime(2026, 12, 31),
            nbMois: 2,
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
    novId = await db
        .into(db.sessionMois)
        .insert(
          SessionMoisCompanion.insert(
            sessionId: s,
            sequence: 1,
            mois: MoisCalendaire.fromDateTime(DateTime(2026, 11, 1)),
            debut: DateTime(2026, 11, 1),
            fin: DateTime(2026, 12, 0),
            statut: StatutSessionMois.ouvert,
          ),
        );
    fam = await db
        .into(db.familles)
        .insert(
          FamillesCompanion.insert(
            nom: 'Rabe',
            dateCreation: DateTime(2026, 1, 1),
            statut: StatutFamille.active,
          ),
        );
    final adhesion = await db
        .into(db.adhesionCotisations)
        .insert(
          AdhesionCotisationsCompanion.insert(
            familleId: fam,
            sessionId: s,
            dateDebut: DateTime(2026, 1, 1),
            debutEffet: DateTime(2026, 1, 1),
            statut: StatutAdhesionCotisation.active,
          ),
        );
    await db
        .into(db.obligationMensuelles)
        .insert(
          ObligationMensuellesCompanion.insert(
            adhesionCotisationId: adhesion,
            sessionMoisId: novId,
            baremeId: b,
            effectif: 2,
            montantDue: 20000,
            montantPaye: const Value(5000),
            statut: StatutObligation.partiel,
          ),
        );
  }

  /// Retour « système » (geste Android) : dépile la route du dessus — le
  /// `pageBack()` du framework refuse quand une barre du dessous garde sa
  /// flèche « Back » dans l'arbre (page empilée sur l'écran à onglets).
  Future<void> retourSysteme(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets(
    'écheancier → famille → détail du mois : chaque retour DÉPILE un cran, '
    'jamais deux, et le détail est une feuille qui se rouvre sans empiler',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await semer();
      await coqueDeverrouillee(tester, container);
      container.read(navigateurProvider).pousser('/plus/echeancier');
      await tester.pumpAndSettle();

      // Cran 1 : la feuille familles de novembre.
      await tester.tap(find.byKey(Key('echeancier-mois-$novId')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('feuille-echeance-detail')), findsOneWidget);

      // Cran 2 : tap famille — la feuille se ferme ELLE-MÊME, une fiche est
      // empilée par-dessus l'échéancier (et une seule).
      await tester.tap(find.byKey(Key('feuille-famille-$fam')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('feuille-echeance-detail')), findsNothing);
      expect(find.byKey(const Key('menu-plus-famille')), findsOneWidget);

      // Cran 3 : tap sur le mois facturé → la feuille détail du mois (S06).
      await tester.tap(find.byKey(Key('ligne-mois-$novId')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('s06-trois-chiffres')), findsOneWidget);

      // Retour 1 : le détail se ferme, la fiche famille RESTE visible.
      await retourSysteme(tester);
      expect(find.byKey(const Key('s06-trois-chiffres')), findsNothing);
      expect(
        find.byKey(const Key('menu-plus-famille')),
        findsOneWidget,
        reason: 'un retour ne doit pas dépasser la fiche',
      );

      // Le détail se rouvre au même endroit — rien ne s'est empilé.
      await tester.tap(find.byKey(Key('ligne-mois-$novId')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('s06-trois-chiffres')), findsOneWidget);
      await retourSysteme(tester);

      // Retour 2 : la fiche se ferme → on retombe sur L'ÉCHÉANCIER (le point
      // d'entrée), pas sur l'accueil ni sur une copie de la fiche.
      await retourSysteme(tester);
      expect(find.byKey(const Key('echeancier-legende')), findsOneWidget);
      expect(find.byKey(const Key('menu-plus-famille')), findsNothing);
      expect(find.byKey(const Key('feuille-echeance-detail')), findsNothing);

      // Le cycle complet est rejouable sans duplicata de fiche.
      await tester.tap(find.byKey(Key('echeancier-mois-$novId')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('feuille-famille-$fam')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('menu-plus-famille')), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(AppTexts.statutEcheancePartiel, isNotEmpty);
    },
  );
}
