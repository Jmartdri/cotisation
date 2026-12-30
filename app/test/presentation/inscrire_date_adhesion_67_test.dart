import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/datasources/drift_variable.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/pages/famille_detail_page.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// 6.7 T9 + règle 38 (R12) — la feuille « Inscrire à la session » laisse
/// SAISIR la date d'adhésion (patron T7), mais BORNÉE à la fenêtre de la
/// session : 01/09/2025 (avant le 01/01/2026) est refusée et nomme les bornes
/// (la tolérance T9 d'avant est supersédée) ; dans la fenêtre, une réinscription
/// au 01/09/2026, session dont septembre–décembre 2026 sont ouverts, voit la
/// carte rattrapage du moteur (4 mois, 40 000 Ar) et l'adhésion naît au 1ᵉʳ du
/// mois saisi, les lignes dues recréées en base. Une date invalide ferme le
/// bouton et nomme sa cause. Horloge figée au 20/12/2026.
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

  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await coqueDeverrouillee(tester, container);
  }

  Future<void> ouvrirFiche(WidgetTester tester, int familleId) async {
    await boot(tester);
    container.read(navigateurProvider).pousser('/familles/$familleId');
    await tester.pumpAndSettle();
  }

  // --- Semis ------------------------------------------------------------------

  /// Session active S-2026 (2026) avec les mois septembre–décembre OUVERTS et
  /// un barème unique à 10 000 Ar.
  Future<int> semerSession() async {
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
    for (var i = 0; i < 4; i++) {
      final debut = DateTime(2026, 9 + i, 1);
      await db
          .into(db.sessionMois)
          .insert(
            SessionMoisCompanion.insert(
              sessionId: s,
              sequence: 9 + i,
              mois: MoisCalendaire.fromDateTime(debut),
              debut: debut,
              fin: DateTime(debut.year, debut.month + 1, 0),
              statut: StatutSessionMois.ouvert,
            ),
          );
    }
    return s;
  }

  /// Fahra, hors session, avec une tête (Rabe) membre depuis septembre 2025.
  Future<int> semerFamilleHorsSession() async {
    final fahra = await db
        .into(db.familles)
        .insert(
          FamillesCompanion.insert(
            nom: 'Fahra',
            dateCreation: DateTime(2025, 9, 1),
            statut: StatutFamille.active,
          ),
        );
    final rabe = await db
        .into(db.personnes)
        .insert(PersonnesCompanion.insert(nom: 'Rabe'));
    await db
        .into(db.adhesionFamilles)
        .insert(
          AdhesionFamillesCompanion.insert(
            personneId: rabe,
            familleId: fahra,
            debut: DateTime(2025, 9, 1),
            debutEffet: DateTime(2025, 9, 1),
          ),
        );
    return fahra;
  }

  Future<void> ouvrirFeuille(WidgetTester tester, int familleId) async {
    await ouvrirFiche(tester, familleId);
    await tester.tap(find.byKey(const Key('menu-plus-famille')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu-inscrire-session')));
    await tester.pumpAndSettle();
  }

  /// Monte jusqu'à l'apparition du snack (geste asynchrone, précédent 6.6).
  Future<void> attendreSnack(WidgetTester tester, String texte) async {
    var garde = 0;
    while (find.text(texte).evaluate().isEmpty && garde++ < 20) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets(
    'feuille Inscrire : date hors fenêtre (01/09/2025, avant le début '
    'de session) refusée et bornée ; saisie DANS la fenêtre (01/09/2026) → '
    'carte rattrapage lue du moteur (septembre–décembre 2026, 4 mois, '
    '40 000 Ar) puis adhésion + lignes créées en base au 1ᵉʳ du mois saisi',
    (tester) async {
      final session = await semerSession();
      final fahra = await semerFamilleHorsSession();
      await ouvrirFeuille(tester, fahra);

      expect(find.byKey(const Key('feuille-inscrire-session')), findsOneWidget);
      // Défaut peint (règle 38) : max(naissance famille, 1ᵉʳ jour de session)
      // = 01/01/2026 — plus jamais « mois courant » hors fenêtre.
      final champ = find.byKey(const Key('champ-date-inscrire'));
      expect(champ, findsOneWidget);
      expect(
        find.descendant(of: champ, matching: find.text('01/01/2026')),
        findsOneWidget,
      );

      // Saisie invalide : la cause se nomme, le bouton se ferme (§1.7).
      await tester.enterText(champ, '13/13/2025');
      await tester.pumpAndSettle();
      expect(find.text(AppTexts.erreurDateInvalide), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const Key('bouton-inscrire-confirmer')),
            )
            .onPressed,
        isNull,
      );

      // Règle 38 (D43) : avant le début de session, c'est refusé — la faute
      // nomme la fenêtre, le bouton reste fermé (la tolérance T9 est abrogée).
      await tester.enterText(champ, '01/09/2025');
      await tester.pumpAndSettle();
      expect(
        find.text(AppTexts.erreurEntreeHorsFenetre('01/01/2026', '31/12/2026')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const Key('bouton-inscrire-confirmer')),
            )
            .onPressed,
        isNull,
      );

      // Saisie d'histoire DANS la fenêtre : 01/09/2026 (la frappe REMPLACE).
      await tester.enterText(champ, '01/09/2026');
      await tester.pumpAndSettle();
      expect(find.text(AppTexts.erreurDateInvalide), findsNothing);
      expect(
        find.text(AppTexts.premiereFactureLe(DateTime(2026, 9, 1))),
        findsOneWidget,
      );
      // Carte rattrapage = somme relue par le moteur (E5) : les 4 mois
      // ouverts de la fenêtre, 1 tête × 10 000 Ar. T13 : la ligne rattrapage
      // vit dans la carte unique « impact-preview » de la feuille.
      expect(find.byKey(const Key('impact-preview')), findsOneWidget);
      expect(
        find.textContaining(
          AppTexts.rattrapageApercu(
            4,
            'septembre 2026',
            'décembre 2026',
            AppFormats.montant(40000),
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('bouton-inscrire-confirmer')));
      await attendreSnack(tester, AppTexts.familleInscriteSession);
      await tester.pumpAndSettle();

      // Relecture en base : adhésion au 1ᵉʳ du mois SAISI, réconciliation
      // du rattrapage dans la même transaction (une ligne par mois dû).
      List<AdhesionCotisationRow> adhesions = const [];
      var lignes = 0;
      await tester.runAsync(() async {
        adhesions = await (db.select(
          db.adhesionCotisations,
        )..where((t) => t.familleId.equals(fahra))).get();
        lignes =
            (await db
                    .customSelect(
                      '''SELECT COUNT(*) AS n FROM obligation_lignes l
             JOIN obligation_mensuelles o ON o.id = l.obligation_id
             JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
             WHERE ac.famille_id = ? AND l.statut = 'active' ''',
                      variables: [DriftVariable.sqlInt(fahra)],
                    )
                    .get())
                .single
                .read<int>('n');
      });
      expect(adhesions, hasLength(1));
      expect(adhesions.single.sessionId, session);
      expect(adhesions.single.debutEffet, DateTime(2026, 9, 1));
      expect(lignes, 4);

      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  testWidgets(
    'feuille Inscrire : sans date touchée, le défaut règle 38 s\'applique '
    '(max(naissance famille, 1ᵉʳ jour de session) = 01/01/2026)',
    (tester) async {
      await semerSession();
      final fahra = await semerFamilleHorsSession();
      await ouvrirFeuille(tester, fahra);

      await tester.tap(find.byKey(const Key('bouton-inscrire-confirmer')));
      await attendreSnack(tester, AppTexts.familleInscriteSession);
      await tester.pumpAndSettle();

      List<AdhesionCotisationRow> adhesions = const [];
      await tester.runAsync(() async {
        adhesions = await (db.select(
          db.adhesionCotisations,
        )..where((t) => t.familleId.equals(fahra))).get();
      });
      expect(adhesions, hasLength(1));
      expect(adhesions.single.debutEffet, DateTime(2026, 1, 1));

      expect(find.byType(FamilleDetailPage), findsOneWidget);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );
}
