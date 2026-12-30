import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/data/datasources/database.dart';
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

/// Lot 6.7 T11/T12 (terrain 29/12) : la fiche propose « Quitter la session »
/// à la famille inscrite (la feuille NOMME la session et dit le sort des
/// échéances) et « Réintégrer » à la famille sortie (mêmes personnes, date
/// éditée). Épinglage d'affichage, horloge figée.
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

  Future<int> semerSessionEtFamille({required bool inscrite}) async {
    final s = await db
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
    await db
        .into(db.baremes)
        .insert(
          BaremesCompanion.insert(
            sessionId: s,
            montant: 10000,
            dateDebut: DateTime(2026, 1, 1),
          ),
        );
    final f = await db
        .into(db.familles)
        .insert(
          FamillesCompanion.insert(
            nom: 'Rabe',
            dateCreation: DateTime(2026, 1, 1),
            statut: inscrite ? StatutFamille.active : StatutFamille.sortie,
          ),
        );
    if (inscrite) {
      await db
          .into(db.adhesionCotisations)
          .insert(
            AdhesionCotisationsCompanion.insert(
              familleId: f,
              sessionId: s,
              dateDebut: DateTime(2026, 1, 1),
              debutEffet: DateTime(2026, 1, 1),
              statut: StatutAdhesionCotisation.active,
            ),
          );
    } else {
      await db
          .into(db.adhesionCotisations)
          .insert(
            AdhesionCotisationsCompanion.insert(
              familleId: f,
              sessionId: s,
              dateDebut: DateTime(2026, 1, 1),
              debutEffet: DateTime(2026, 1, 1),
              dateFin: Value(DateTime(2026, 11, 30)),
              statut: StatutAdhesionCotisation.sortieFamille,
            ),
          );
    }
    return f;
  }

  Future<void> ouvrirFiche(WidgetTester tester, int familleId) async {
    await coqueDeverrouillee(tester, container);
    container.read(navigateurProvider).pousser('/familles/$familleId');
    await tester.pumpAndSettle();
  }

  testWidgets(
    'famille inscrite : le menu propose « Quitter la session » ; la feuille '
    'nomme la session et dit que les membres restent et les dettes aussi',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final f = await semerSessionEtFamille(inscrite: true);
      await ouvrirFiche(tester, f);

      await tester.tap(find.byKey(const Key('menu-plus-famille')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-quitter-session')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('feuille-quitter-session')), findsOneWidget);
      expect(find.textContaining('S-2026'), findsWidgets);
      expect(find.textContaining('restent'), findsWidgets);
      await tester.tap(find.byKey(const Key('bouton-quitter-confirmer')));
      await tester.pumpAndSettle();

      // Écriture relue : adhésion close, famille toujours active (hors
      // session, pas dissoute).
      final ligne = await db
          .customSelect(
            'SELECT statut, fin_effet FROM adhesion_cotisations WHERE id = 1',
          )
          .getSingle();
      expect(ligne.read<String>('statut'), 'sortieFamille');
      expect(ligne.read<DateTime>('fin_effet'), DateTime(2026, 12, 1));
      final famille = await db
          .customSelect('SELECT statut FROM familles WHERE id = 1')
          .getSingle();
      expect(famille.read<String>('statut'), 'active');
    },
  );

  testWidgets(
    'session déjà finie : la feuille Quitter plafonne la date de sortie à la '
    "fin de session (retour terrain 30/12 — elle proposait aujourd'hui)",
    (tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // Session close le 30/06/2026, horloge au 20/12/2026.
      final s = await db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              libelle: 'S-2026',
              dateDebut: DateTime(2026, 1, 1),
              dateFin: DateTime(2026, 6, 30),
              nbMois: 6,
              statut: StatutSession.active,
            ),
          );
      final f = await db
          .into(db.familles)
          .insert(
            FamillesCompanion.insert(
              nom: 'Rabe',
              dateCreation: DateTime(2026, 1, 1),
              statut: StatutFamille.active,
            ),
          );
      await db
          .into(db.adhesionCotisations)
          .insert(
            AdhesionCotisationsCompanion.insert(
              familleId: f,
              sessionId: s,
              dateDebut: DateTime(2026, 1, 1),
              debutEffet: DateTime(2026, 1, 1),
              statut: StatutAdhesionCotisation.active,
            ),
          );
      await ouvrirFiche(tester, f);

      await tester.tap(find.byKey(const Key('menu-plus-famille')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-quitter-session')));
      await tester.pumpAndSettle();

      // La date affichée par défaut est la fin de session, jamais aujourd'hui.
      final champ = tester.widget<TextFormField>(
        find.byKey(const Key('champ-date-quitter')),
      );
      expect(champ.controller!.text, '30/06/2026');

      await tester.tap(find.byKey(const Key('bouton-quitter-confirmer')));
      await tester.pumpAndSettle();
      final ligne = await db
          .customSelect(
            'SELECT statut, fin_effet FROM adhesion_cotisations WHERE id = 1',
          )
          .getSingle();
      expect(ligne.read<String>('statut'), 'sortieFamille');
      // Sortie au 30/06 → effet arrêté au 1ᵉʳ du mois de sortie (règle 6).
      expect(ligne.read<DateTime>('fin_effet'), DateTime(2026, 6, 1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'famille sortie : le menu propose « Réintégrer la famille » ; la feuille '
    'promet les mêmes personnes et une date de réintégration éditable',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final f = await semerSessionEtFamille(inscrite: false);
      await ouvrirFiche(tester, f);

      await tester.tap(find.byKey(const Key('menu-plus-famille')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-reintegrer-famille')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('feuille-reintegrer-famille')),
        findsOneWidget,
      );
      expect(find.textContaining('S-2026'), findsWidgets);
      expect(find.textContaining('aucune personne ajoutée'), findsWidgets);
      expect(find.byKey(const Key('champ-date-reintegrer')), findsOneWidget);
      await tester.tap(find.byKey(const Key('bouton-reintegrer-confirmer')));
      await tester.pumpAndSettle();

      final famille = await db
          .customSelect('SELECT statut FROM familles WHERE id = 1')
          .getSingle();
      expect(famille.read<String>('statut'), 'active', reason: 'réintégrée');
    },
  );
}
