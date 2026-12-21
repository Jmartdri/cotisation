import 'dart:async';

import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/core/theme/app_theme.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/pin.dart';
import 'package:cotisation/domain/values/roles.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/domain/verrou/verrouillage.dart';
import 'package:cotisation/presentation/auth_controller.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:cotisation/presentation/verrou_controllers.dart';
import 'package:cotisation/presentation/verrou_page.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// Garde de session de la coque (6.3, task 6) : tant que la session est
/// absente ou le verrou armé, le corps du shell EST la porte S27 — aucun
/// contenu de branche, aucun rattrapage actif. Verrou levé et session
/// présents, l'état transitoire « Ouverture des mois… » se peint pendant que
/// `demarrageOuvertureProvider` court, et S01 n'arrive qu'après : au premier
/// texte d'accueil, les mois rattrapés sont déjà ouverts en base (A23).
void main() {
  late AppDatabase db;
  late _CycleFake cycle;
  late DateTime maintenant;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    maintenant = DateTime(2026, 12, 21);
    cycle = _CycleFake(() => maintenant);
  });

  tearDown(() async {
    cycle.dispose();
    await db.close().timeout(const Duration(seconds: 5));
  });

  ProviderContainer container({List<Override> autres = const []}) =>
      ProviderContainer(
        overrides: overridesCoque(db, [
          horlogeProvider.overrideWithValue(() => maintenant),
          appLifecycleProvider.overrideWithValue(cycle),
          ...autres,
        ]),
      );

  /// Compte avec PIN connecté, comme le fait le helper — mais sans monter la
  /// coque, pour observer le TOUT premier frame.
  Future<void> sessionPinPosee(ProviderContainer c) async {
    await c.read(authControllerProvider.future);
    await c
        .read(depotUtilisateursProvider)
        .creer(
          nom: 'Odile',
          role: RoleUtilisateur.operateur,
          pin: Pin.saisi('2468'),
        );
    await c.read(authControllerProvider.notifier).connexion('2468');
  }

  Future<void> monterCoque(WidgetTester tester, ProviderContainer c) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp.router(
          theme: AppTheme.de(Brightness.light),
          routerConfig: c.read(goRouterProvider),
        ),
      ),
    );
  }

  /// Session 2026 validée + famille admise au 05/11 : au 21/12/2026, les
  /// 12 mois sont dus et aucun n'est encore ouvert — le rattrapage A23 a du
  /// travail, donc le transitoire est observable et l'ordre testable.
  Future<int> sessionAvecMoisDu(ProviderContainer c) async {
    final sessions = c.read(sessionServiceProvider);
    final s = await sessions.creerSession(
      libelle: 'Session 2026',
      dateDebut: DateTime(2026, 1, 1),
      dateFin: DateTime(2026, 12, 31),
      nbMois: 12,
      montantBareme: Montant.positif(10000),
    );
    await sessions.validerSession(s.id!, montantBareme: Montant.positif(10000));
    final annuaire = c.read(familleServiceProvider);
    final awa = await annuaire.creerPersonne(nom: 'Awa');
    await annuaire.creerFamille(
      nom: 'Rakoto',
      membres: [awa],
      sessionId: s.id,
      dateEntree: DateTime(2026, 11, 5),
    );
    return s.id!;
  }

  /// Frame par frame jusqu'à l'état transitoire (le rattrapage Drift rend sa
  /// parole sous fake-async ; on veut la PEINTURE du transitoire, pas sa fin).
  Future<void> attendreTransitoire(WidgetTester tester) async {
    for (var i = 0; i < 300; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text(AppTexts.ouvertureEnCours).evaluate().isNotEmpty) return;
    }
  }

  testWidgets('froid avec PIN pose : premier frame = porte S27, aucun '
      'contenu d accueil ni barre de navigation', (tester) async {
    final c = container();
    addTearDown(c.dispose);
    await sessionPinPosee(c);
    await monterCoque(tester, c);
    await tester.pump();

    // Tout premier frame : la porte, rien qu'elle — le garde est piloté par
    // l'état (pas de navigation post-frame), la coque ne se peint jamais
    // « une seconde » avant le déverrouillage.
    expect(find.byType(VerrouPage), findsOneWidget);
    expect(find.text(AppTexts.verrouTitre), findsOneWidget);
    expect(find.text(AppTexts.verrouSaisiePin), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text(AppTexts.accueil), findsNothing);
    expect(find.text(AppTexts.sessionDuJour), findsNothing);
  });

  testWidgets('restauration a froid : rien de la coque ne se peint avant '
      'l identite resolue, puis la porte', (tester) async {
    final c = container();
    addTearDown(c.dispose);
    await monterCoque(tester, c);

    // Identité en cours de restauration : ni porte (elle jugerait pose vs
    // saisie sur une identité fictive), ni coque.
    expect(find.byType(VerrouPage), findsNothing);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text(AppTexts.ouvertureEnCours), findsNothing);

    await tester.pumpAndSettle();
    // Résolue : le gestionnaire seedé sans PIN → pose obligatoire S27.
    expect(find.byType(VerrouPage), findsOneWidget);
    expect(find.text(AppTexts.verrouTitre), findsOneWidget);
  });

  testWidgets('porte verrouillee : un tap n atteint jamais le contenu S01', (
    tester,
  ) async {
    final c = container();
    addTearDown(c.dispose);
    await sessionAvecMoisDu(c);
    await coqueDeverrouillee(tester, c, lever: false);
    expect(find.byType(VerrouPage), findsOneWidget);

    // Là où vivraient la barre du bas et le contenu d'accueil.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 590));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text(AppTexts.accueil), findsNothing);
    expect(find.text(AppTexts.sessionDuJour), findsNothing);
    expect(find.text(AppTexts.ouvertureEnCours), findsNothing);
    expect(find.byType(VerrouPage), findsOneWidget);
  });

  testWidgets('apres deverrouillage : transitoire d ouverture puis S01 ; au '
      'premier texte d accueil le mois est ouvert en base (A23)', (
    tester,
  ) async {
    final c = container();
    addTearDown(c.dispose);
    final sessionId = await sessionAvecMoisDu(c);
    await coqueDeverrouillee(tester, c, lever: false);

    await tester.enterText(find.byKey(const Key('verrou-champ-pin')), '2468');
    await tester.tap(find.byKey(const Key('verrou-bouton-deverrouiller')));

    // L'état transitoire se peint PENDANT que le rattrapage court : la porte
    // est levée, le contenu de branche attend le futur.
    await attendreTransitoire(tester);
    expect(find.text(AppTexts.ouvertureEnCours), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text(AppTexts.sessionDuJour), findsNothing);

    // Puis S01. À cette peinture, le rattrapage est FINI : les 12 mois sont
    // ouverts et Rakoto doit décembre — vérifié en base, pas sur l'écran.
    await tester.pumpAndSettle();
    expect(find.text(AppTexts.ouvertureEnCours), findsNothing);
    expect(find.text(AppTexts.sessionDuJour), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);

    final mois = await c.read(sessionRepositoryProvider).moisDe(sessionId);
    expect(
      mois.where((m) => m.statut == StatutSessionMois.ouvert),
      hasLength(12),
      reason:
          'le premier texte d accueil ne se peint jamais avant le '
          'rattrapage A23',
    );
    final obligations = await db.select(db.obligationMensuelles).get();
    expect(obligations, isNotEmpty);
  });

  testWidgets('delai jamais : aucune porte, coque peinte directement', (
    tester,
  ) async {
    await ecrireDelai(DelaiVerrou.jamais);
    final c = container();
    addTearDown(c.dispose);
    // Verrou NON levé à dessein : « jamais » arme faux, la porte n'existe pas.
    await coqueDeverrouillee(tester, c, lever: false);

    expect(find.byType(VerrouPage), findsNothing);
    expect(find.text(AppTexts.verrouTitre), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text(AppTexts.accueil), findsWidgets);
  });

  testWidgets('pause puis reprise apres le delai 1 min : verrou rearme, la '
      'page courante disparait', (tester) async {
    await ecrireDelai(DelaiVerrou.uneMinute);
    final c = container();
    addTearDown(c.dispose);
    await coqueDeverrouillee(tester, c);
    // La coque est bien montée : guidage première session à l'accueil.
    expect(find.textContaining('première session'), findsOneWidget);

    // L'observateur de cycle de vie vit dans le verrou, écouté par la coque
    // montée : rien de plus n'est nécessaire dans main.dart (task 3).
    maintenant = maintenant.add(const Duration(seconds: 10));
    cycle.pause();
    maintenant = maintenant.add(const Duration(minutes: 2));
    cycle.resume();
    await tester.pump();

    // La porte est revenue par-dessus tout : plus de NavigationBar, plus de
    // contenu d'accueil — l'URL est restée dans le routeur.
    expect(find.byType(VerrouPage), findsOneWidget);
    expect(find.text(AppTexts.verrouTitre), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.textContaining('première session'), findsNothing);
  });
}

/// Seam cycle de vie pilotable (précédent verrou_controllers_test) : pause
/// et réveil horodatés à l'horloge injectée, pour juger le sommeil à l'heure
/// simulée.
class _CycleFake extends AppLifecycle {
  _CycleFake(this._horloge);

  final DateTime Function() _horloge;
  final _etats = StreamController<AppLifecycleState>.broadcast(sync: true);

  @override
  Stream<AppLifecycleState> get etats => _etats.stream;

  @override
  DateTime? dernierPause;

  @override
  DateTime? dernierReveil;

  void pause() {
    dernierPause = _horloge();
    _etats.add(AppLifecycleState.paused);
  }

  void resume() {
    dernierReveil = _horloge();
    _etats.add(AppLifecycleState.resumed);
  }

  void dispose() => _etats.close();
}
