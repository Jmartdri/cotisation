import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Scrollable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// Boot de la tranche UI F3 (3.2) sur SQLite en mémoire. L'ouverture est
/// **automatique** (aucun bouton) : l'automate tourne au démarrage / au
/// changement de session, l'écran n'est qu'un reflet réactif. Horloge figée au
/// 15/03/2025 pour rendre « mois dus » déterministe.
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
    await db.close().timeout(const Duration(seconds: 5));
  });

  Future<void> boot(WidgetTester tester) =>
      coqueDeverrouillee(tester, container);

  /// Session active 2025, famille de 2 têtes admise au 05/02 (règle 5 : effet
  /// 01/03) → au 15/03, seul mars est dû. [avecBareme] valide avec le barème ;
  /// sinon on simule une donnée ancienne (session active sans barème, état
  /// plusreachable par le formulaire) en passant par le dépôt.
  Future<(int sessionId, int familleId)> setupFamille({
    required bool avecBareme,
  }) async {
    final sessions = container.read(sessionServiceProvider);
    final s = await sessions.creerSession(
      libelle: 'Session 2025',
      dateDebut: DateTime(2025, 1, 1),
      dateFin: DateTime(2025, 12, 31),
      nbMois: 12,
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    if (avecBareme) {
      await sessions.validerSession(
        s.id!,
        montantBareme: Montant.positif(10000),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
    } else {
      final repo = container.read(sessionRepositoryProvider);
      final brouillon = (await repo.tout()).firstWhere((x) => x.id == s.id);
      await repo.maj(brouillon.valider());
    }
    final annuaire = container.read(familleServiceProvider);
    final p1 = await annuaire.creerPersonne(nom: 'A');
    final p2 = await annuaire.creerPersonne(nom: 'B');
    final famille = await annuaire.creerFamille(
      nom: 'Rakoto',
      membres: [p1, p2],
      sessionId: s.id,
      dateEntree: DateTime(2025, 2, 5),
    );
    return (s.id!, famille.famille.id!);
  }

  testWidgets(
    'ouverture automatique : le rattrapage cree les dus, listes a jour',
    (tester) async {
      final (sessionId, familleId) = await setupFamille(avecBareme: true);
      // L'équivalent de la passe de démarrage/ouverture de session : le moteur
      // ouvre mars tout seul (aucun bouton à cliquer).
      await container.read(ouvertureMoisServiceProvider).openMonth();

      await boot(tester);

      container.read(goRouterProvider).go('/accueil');
      await tester.pumpAndSettle();

      // Plus aucun bouton « Ouvrir le mois » : l'automate tourne tout seul.
      expect(find.text('Ouvrir le mois'), findsNothing);

      // Mars ouvert et facturé → rien en attente : la carte se MASQUE (30/12,
      // plus de « tout est à jour » muet) et le mois figure dans « ouverts ».
      expect(find.text(AppTexts.moisEnRetardTitre), findsNothing);
      // Le bloc « mois en cours » (6.1) a ajouté de la hauteur sous la
      // bannière : la liste paresseuse ne peint le titre qu'une fois visible.
      await tester.scrollUntilVisible(
        find.text(AppTexts.moisOuvertsTitre),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(AppTexts.moisOuvertsTitre), findsOneWidget);

      final moisMars =
          (await container.read(sessionRepositoryProvider).moisDe(sessionId))
              .firstWhere((m) => m.debut == DateTime(2025, 3, 1));
      expect(moisMars.estOuvert, isTrue);

      // Le détail du mois de mars liste Rakoto : 2 têtes, 20 000 Ar.
      container.read(goRouterProvider).go('/mois/${moisMars.id}');
      await tester.pumpAndSettle();
      expect(find.text('Rakoto'), findsOneWidget);
      expect(find.textContaining('20'), findsWidgets);

      // Drill-down famille : obligations des 12 derniers mois, du plus récent.
      // La ligne du mois facturé (mars) est présente ; pas d'en-tête « Total du
      // mois » (réservé au détail d'un mois) : c'est l'écran famille.
      container.read(goRouterProvider).go('/familles/$familleId/obligations');
      await tester.pumpAndSettle();
      expect(find.textContaining('ars 2025'), findsWidgets);
      expect(find.textContaining('2 tete'), findsWidgets);
      expect(find.text(AppTexts.totalDuMois), findsNothing);
    },
  );

  testWidgets(
    'sans barème : le rattrapage saute le mois, la carte l\'explique',
    (tester) async {
      await setupFamille(avecBareme: false);
      // Aucun barème → openMonth saute mars (jamais de mois à 0) : il reste en
      // attente, même après un rattrapage.
      await container.read(ouvertureMoisServiceProvider).openMonth();

      await boot(tester);

      container.read(goRouterProvider).go('/accueil');
      await tester.pumpAndSettle();

      // Le mois en attente est annoncé et expliqué, sans proposer de clic.
      // (3 mois : janvier→mars, tous sous le 15/03, aucun barème.)
      expect(find.textContaining('attendent leur ouverture'), findsOneWidget);
      expect(find.text(AppTexts.moisEnAttenteBareme), findsOneWidget);
      expect(find.text('Ouvrir le mois'), findsNothing);
    },
  );
}
