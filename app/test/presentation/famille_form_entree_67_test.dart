import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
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

/// Lot 6.7 (Tâche 4) — la date d'entrée se saisit à l'écran et la carte
/// d'aperçu lit le rattrapage du MOTEUR (mode lecture E5) : une famille
/// créée le 26/12/2026 avec une entrée datée de novembre 2026, dans une
/// session dont novembre et décembre sont ouverts, annonce le rattrapé —
/// la somme relue par le moteur, jamais une estimation peinte par l'écran.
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
  tearDown(() => container.dispose());

  // Session 2026-2027 (sept. 2026 → août 2027), ouverte de septembre à
  // décembre (l'automate d'ouverture, déclenché par la coque, ouvrirait de
  // toute façon les mois atteints). Barème unique 5 000 Ar.
  Future<void> semer() async {
    final s = await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            libelle: 'S-2026',
            dateDebut: DateTime(2026, 9, 1),
            dateFin: DateTime(2027, 8, 31),
            nbMois: 12,
            statut: StatutSession.active,
          ),
        );
    await db
        .into(db.baremes)
        .insert(
          BaremesCompanion.insert(
            sessionId: s,
            montant: 5000,
            dateDebut: DateTime(2026, 9, 1),
          ),
        );
    for (var i = 0; i < 4; i++) {
      final debut = DateTime(2026, 9 + i, 1);
      await db
          .into(db.sessionMois)
          .insert(
            SessionMoisCompanion.insert(
              sessionId: s,
              sequence: 1 + i,
              mois: MoisCalendaire.fromDateTime(debut),
              debut: debut,
              fin: DateTime(debut.year, debut.month + 1, 0),
              statut: StatutSessionMois.ouvert,
            ),
          );
    }
  }

  Future<void> ouvrirFormulaire(WidgetTester tester) async {
    await coqueDeverrouillee(tester, container);
    container.read(navigateurProvider).pousser('/familles/nouvelle');
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('champ-nom-famille')), 'Rabe');
    await tester.enterText(
      find.byKey(const Key('champ-recherche-membre')),
      'Kro',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('creer-personne-a-la-volee')));
    await tester.pumpAndSettle();
  }

  // T13 (terrain 29/12) : le formulaire ne fait QUE créer — la carte
  // d'aperçu vit à l'étape suivante (feuille « Inscrire à la session »).
  // Les saisies d'entrée se font dans la feuille, pas dans le formulaire.
  Future<void> creerPuisFeuille(
    WidgetTester tester, {
    String? dateNaissance,
  }) async {
    await ouvrirFormulaire(tester);
    if (dateNaissance != null) {
      await tester.enterText(
        find.byKey(const Key('champ-date-entree')),
        dateNaissance,
      );
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(
      find.byKey(const Key('bouton-enregistrer-famille')),
    );
    await tester.tap(find.byKey(const Key('bouton-enregistrer-famille')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('feuille-inscrire-session')), findsOneWidget);
  }

  testWidgets(
    '6.7 T4 : entrée datée novembre → la carte annonce le rattrapage lu '
    '(2 mois, novembre–décembre, 10 000 Ar) sous la première facture',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await semer();
      // Règle 38 : l'entrée ne précède jamais la naissance de la famille —
      // née le 01/11/2026 pour pouvoir datée son entrée en novembre.
      await creerPuisFeuille(tester, dateNaissance: '01/11/2026');

      // 6.7 T7 (retraduit T13) : le champ date de la feuille se saisit en
      // dur — vide, il laisse le défaut (aujourd'hui, tranché par le moteur)
      // et le calendrier est derrière un bouton ; la carte dessous annonce
      // l'effet (test suivant).
      final champ = find.byKey(const Key('champ-date-inscrire'));
      expect(champ, findsOneWidget);
      expect(
        find.byKey(const Key('bouton-selecteur-date-inscrire')),
        findsOneWidget,
      );

      // Saisie : novembre 2026 (calendrier ouvert sur le défaut règle 38,
      // 01/11/2026 → jour 1, bouton d'acceptation).
      await tester.tap(find.byKey(const Key('bouton-selecteur-date-inscrire')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1').hitTestable().first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'OK'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: champ, matching: find.text('01/11/2026')),
        findsOneWidget,
        reason: 'le champ affiche la date saisie',
      );

      final apercu = find.byKey(const Key('impact-preview'));
      expect(apercu, findsOneWidget);
      // Novembre et décembre sont ouverts sans ligne : 2 × 5 000 relus par
      // le moteur (octobre l'est aussi mais précède l'entrée saisie).
      expect(
        find.descendant(
          of: apercu,
          matching: find.textContaining(
            AppTexts.rattrapageApercu(
              2,
              'novembre 2026',
              'décembre 2026',
              AppFormats.montant(10000),
            ),
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  testWidgets('6.7 T4 : saisie par défaut (1ᵉʳ du mois courant) → la carte '
      'annonce le seul mois ouvert relu (décembre, 5 000 Ar)', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await semer();
    await creerPuisFeuille(tester);

    final apercu = find.byKey(const Key('impact-preview'));
    expect(apercu, findsOneWidget);
    // Le défaut (1ᵉʳ décembre) : le moteur relit le seul mois ouvert de la
    // fenêtre (décembre = 5 000 Ar) — une famille nouvelle doit ce mois.
    expect(
      find.descendant(
        of: apercu,
        matching: find.textContaining(
          AppTexts.rattrapageApercu(
            1,
            'décembre 2026',
            'décembre 2026',
            AppFormats.montant(5000),
          ),
        ),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await coquePropre(tester, container, db);
  });
}
