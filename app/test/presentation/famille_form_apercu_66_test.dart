import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// Lot 6.6 (Tâche 3, but 4, D1) retraduit 6.7 (règle 4 neuve) : l'aperçu S03
/// annonce le **premier mois facturé** calculé par la règle 7 — max(1ᵉʳ du
/// mois courant « aujourd'hui », premier mois non ouvert de la session
/// courante), la même autorité que le moteur — et non plus « effet le 1ᵉʳ du
/// mois prochain » peint à la date du jour. Session de l'opérateur 2025
/// (juil. 2025 → juin 2026, tous les mois ouverts), horloge au 26/12/2026 :
/// premier mois facturé = décembre 2026, le mois de la date saisie.
void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => DateTime(2026, 12, 26)),
      ]),
    );
  });

  testWidgets(
    'S03 (6.6) : session active 2025-2026 entièrement ouverte, « aujourd\'hui » '
    'déc. 2026 → l\'aperçu annonce « Première facture : décembre 2026 »',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      // Semis dans le corps du test (piège fake-async connu).
      final s = await db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              libelle: 'S-2025',
              dateDebut: DateTime(2025, 7, 1),
              dateFin: DateTime(2026, 6, 30),
              nbMois: 12,
              statut: StatutSession.active,
            ),
          );
      await db
          .into(db.baremes)
          .insert(
            BaremesCompanion.insert(
              sessionId: s,
              montant: 16000,
              dateDebut: DateTime(2025, 7, 1),
            ),
          );
      for (var i = 0; i < 12; i++) {
        final debut = DateTime(2025, 7 + i, 1);
        await db
            .into(db.sessionMois)
            .insert(
              SessionMoisCompanion.insert(
                sessionId: s,
                sequence: i + 1,
                mois: MoisCalendaire.fromDateTime(debut),
                debut: debut,
                fin: DateTime(debut.year, debut.month + 1, 0),
                statut: StatutSessionMois.ouvert,
              ),
            );
      }

      await coqueDeverrouillee(tester, container);
      container.read(navigateurProvider).pousser('/familles/nouvelle');
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('champ-nom-famille')),
        'Rabe',
      );
      await tester.enterText(
        find.byKey(const Key('champ-recherche-membre')),
        'Kro',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('creer-personne-a-la-volee')));
      await tester.pumpAndSettle();

      // T13 (terrain 29/12) : le formulaire ne fait QUE créer — la carte
      // d'aperçu vit à l'étape suivante, la feuille « Inscrire à la session »
      // ouverte par le bouton Créer. On crée, la feuille s'ouvre, la carte
      // s'y peint avec les mêmes lectures du moteur.
      await tester.ensureVisible(
        find.byKey(const Key('bouton-enregistrer-famille')),
      );
      await tester.tap(find.byKey(const Key('bouton-enregistrer-famille')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('feuille-inscrire-session')), findsOneWidget);

      // Tous les mois de la session sont ouverts → la règle 7 retombe sur le
      // 1ᵉʳ du mois courant (règle 4 neuve 6.7) : décembre 2026, en toutes
      // lettres à l'écran.
      final apercu = find.byKey(const Key('impact-preview'));
      expect(apercu, findsOneWidget);
      expect(
        find.descendant(
          of: apercu,
          matching: find.textContaining('Première facture : décembre 2026'),
        ),
        findsOneWidget,
      );
      // L'ancienne annonce peinte à la date du jour a disparu.
      expect(
        find.descendant(of: apercu, matching: find.textContaining('Effet le')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );
}
