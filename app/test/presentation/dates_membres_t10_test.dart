import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// Lot 6.7 T10 (arbitrage terrain 29/12) : les dates qui facturent se
/// SAISISSENT — date de création de la famille même hors session, et date
/// d'inclusion par membre (chip-date dans le formulaire, menu « Changer la
/// date d'inclusion » sur la fiche). Épinglage d'affichage, horloge figée.
void main() {
  late AppDatabase db;
  late ProviderContainer container;
  final maintenant = DateTime(2026, 12, 20);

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
  tearDown(() => db.close());

  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await coqueDeverrouillee(tester, container);
  }

  Future<int> semerSessionActive() async {
    final s = await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            libelle: 'S-2026',
            dateDebut: DateTime(2025, 1, 1),
            dateFin: DateTime(2026, 12, 31),
            nbMois: 24,
            statut: StatutSession.active,
          ),
        );
    await db
        .into(db.baremes)
        .insert(
          BaremesCompanion.insert(
            sessionId: s,
            montant: 10000,
            dateDebut: DateTime(2025, 1, 1),
          ),
        );
    return s;
  }

  Future<int> semerPersonne(String nom) =>
      db.into(db.personnes).insert(PersonnesCompanion.insert(nom: nom));

  testWidgets(
    'formulaire famille — hors session : la date de création reste saisie '
    'et chaque membre porte son bouton de date d inclusion',
    (tester) async {
      await semerSessionActive();
      await boot(tester);
      container.read(navigateurProvider).pousser('/familles/nouvelle');
      await tester.pumpAndSettle();

      // T13 (terrain 29/12) : le formulaire ne fait QUE créer — plus
      // d'interrupteur : la date de création est toujours saisie ici,
      // l'adhésion à la session est l'étape suivante (feuille).
      expect(find.byKey(const Key('champ-date-entree')), findsOneWidget);
      expect(
        find.byKey(const Key('interrupteur-inscrire-session')),
        findsNothing,
      );

      // Le membre choisi (à la volée, comme le test T4 voisin) expose son
      // bouton de date d inclusion (défaut : le libellé).
      await tester.enterText(
        find.byKey(const Key('champ-recherche-membre')),
        'Kro',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('creer-personne-a-la-volee')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('date-membre-Kro')), findsOneWidget);
      expect(find.text(AppTexts.dateInclusionMembre), findsOneWidget);

      // Le sélecteur français s'ouvre depuis le bouton du membre.
      await tester.tap(find.byKey(const Key('date-membre-Kro')));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      // Le libellé d'annulation dépend de la locale du test — on referme
      // sans geste (touche retour), seul le dialogue nous intéresse ici.
      Navigator.of(tester.element(find.byType(DatePickerDialog))).pop();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'fiche famille — menu du membre : « Changer la date inclusion » ouvre la '
    'feuille de ressaisie (champ date + bouton fermer sur date invalide)',
    (tester) async {
      final s = await semerSessionActive();
      final p = await semerPersonne('Ka');
      final f = await db
          .into(db.familles)
          .insert(
            FamillesCompanion.insert(
              nom: 'Rabe',
              dateCreation: DateTime(2026, 12, 1),
              statut: StatutFamille.active,
            ),
          );
      await db
          .into(db.adhesionCotisations)
          .insert(
            AdhesionCotisationsCompanion.insert(
              familleId: f,
              sessionId: s,
              dateDebut: DateTime(2026, 12, 1),
              debutEffet: DateTime(2025, 9, 1),
              statut: StatutAdhesionCotisation.active,
            ),
          );
      await db
          .into(db.adhesionFamilles)
          .insert(
            AdhesionFamillesCompanion.insert(
              personneId: p,
              familleId: f,
              debut: DateTime(2026, 12, 1),
              debutEffet: DateTime(2026, 12, 1),
            ),
          );

      await boot(tester);
      container.read(navigateurProvider).pousser('/familles/$f');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('onglet-membres')));
      await tester.pumpAndSettle();

      // Le menu porte la clé de l'adhésion, relue en base avant le geste.
      final adhesion = await db
          .customSelect('SELECT id FROM adhesion_familles LIMIT 1')
          .getSingle();
      await tester.tap(
        find.byKey(Key('actions-membre-${adhesion.read<int>('id')}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-changer-date-membre')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('champ-date-changer-membre')),
        findsOneWidget,
      );
      final bouton = tester.widget<FilledButton>(
        find
            .descendant(
              of: find.byKey(const Key('bouton-confirmer-changer-date')),
              matching: find.byType(FilledButton),
            )
            .first,
      );
      expect(bouton.onPressed, isNull, reason: 'sans date, bouton fermé');

      await tester.enterText(
        find.byKey(const Key('champ-date-changer-membre')),
        '15/09/2025',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .descendant(
              of: find.byKey(const Key('bouton-confirmer-changer-date')),
              matching: find.byType(FilledButton),
            )
            .first,
      );
      await tester.pumpAndSettle();

      // Écriture relue en base + la fiche affiche le nouveau mois.
      final ecrite = await db
          .customSelect(
            'SELECT debut_effet FROM adhesion_familles WHERE id = 1',
          )
          .getSingle();
      expect(ecrite.read<DateTime>('debut_effet'), DateTime(2025, 9, 1));
      expect(
        find.text(AppTexts.depuisLe(AppFormats.mois(DateTime(2025, 9, 1)))),
        findsOneWidget,
      );
      expect(find.text(AppTexts.dateInclusionModifiee), findsOneWidget);
    },
  );
}
