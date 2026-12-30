import 'dart:async';

import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/repositories/auth_repository_impl.dart';
import 'package:cotisation/domain/models/utilisateur.dart';
import 'package:cotisation/domain/repositories/auth_repository.dart';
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

/// Garde GLOBAL de session (6.3, task 6) : posé au-dessus du routeur, la
/// porte S27 remplace TOUTE la navigation — coque ET routes poussées — tant
/// que la session est absente ou le verrou armé. Verrou levé et session
/// présents, l'état transitoire « Ouverture des mois… » se peint pendant que
/// `demarrageOuvertureProvider` court, et S01 n'arrive qu'après : au premier
/// texte d'accueil, les mois rattrapés sont DÉJÀ ouverts en base (A23),
/// vérifié à la peinture, pas après coup.
void main() {
  late AppDatabase db;
  late _CycleFake cycle;
  late DateTime maintenant;

  // Filet (revue 6.3, T6-M1) : un échec d'expect saute [coquePropre] et laisse
  // la DB ouverte. Ce filet ne ferme qu'une base ENCORE ouverte — `close()`
  // sur une base fermée lève StateError, le filet ne doit jamais échouer le
  // test à la place de la vraie faute.
  void filetFermeture() {
    var fermee = false;
    addTearDown(() async {
      if (fermee) return;
      fermee = true;
      try {
        await db.close().timeout(const Duration(seconds: 5));
      } on StateError {
        // déjà fermée par [coquePropre] : rien à faire.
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
    maintenant = DateTime(2026, 12, 21);
    cycle = _CycleFake(() => maintenant);
  });

  tearDown(() async {
    cycle.dispose();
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
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    await sessions.validerSession(
      s.id!,
      montantBareme: Montant.positif(10000),
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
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

  /// Compte avec PIN posé et session écrite en stockage, SANS JAMAIS toucher
  /// `authControllerProvider` : c'est L'ORDRE DE LA PRODUCTION — le provider
  /// d'identité naît au premier frame sous le garde, en `AsyncLoading`. Les
  /// boots qui pré-résolvent l'identité (helper, [sessionPinPosee]) ne
  /// produisent jamais cet ordre ; c'est lui qui révélait le défaut d'armement
  /// à froid (revue finale 6.3). Gestionnaire, comme le compte du helper : la
  /// validation de session est réservée au gestionnaire.
  Future<void> pinPoseSessionRestauree(ProviderContainer c) async {
    final odile = await c
        .read(depotUtilisateursProvider)
        .creer(
          nom: 'Odile',
          role: RoleUtilisateur.gestionnaire,
          pin: Pin.saisi('2468'),
        );
    await c.read(sessionStockageProvider).ecrire(odile.id!);
  }

  testWidgets('armement a froid en ordre de production : premier frame blanc '
      '(identite en restauration), puis PORTE a la resolution — meme regle '
      'sur « jamais »', (tester) async {
    // « jamais » ne gouverne QUE les réarmements à la reprise : un démarrage
    // à froid avec PIN posé montre la porte quel que soit le réglage
    // (README_UI S27 : « écran plein AU LANCEMENT et à la reprise »).
    await ecrireDelai(DelaiVerrou.jamais);
    final c = container();
    // Pas d'attente de `authControllerProvider.future` ici, et c'est VOULU :
    // le provider doit naître sous le garde, en `AsyncLoading`, comme en
    // production. Pré-résoudre l'identité avant `pumpWidget` est l'ordre
    // qu'aucun démarrage réel ne produit — et qui masquait le défaut.
    await pinPoseSessionRestauree(c);
    await coqueDeTest(tester, c);

    // Premier frame : l'identité se restaure — ni porte, ni coque.
    expect(find.byType(VerrouPage), findsNothing);
    expect(find.byType(NavigationBar), findsNothing);

    // Résolue sur un compte AVEC PIN : « tout démarrage à froid arme le
    // verrou » — la porte se ferme, le contenu ne se peint jamais.
    await tester.pumpAndSettle();
    expect(find.byType(VerrouPage), findsOneWidget);
    expect(find.text(AppTexts.verrouSaisiePin), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byKey(const Key('carte-session-courante')), findsNothing);
    await coquePropre(tester, c, db);
  });

  testWidgets('deverrouillage PAR LE GARDE : la connexion en cours ne demonte '
      'pas la porte (jamais de blanc en plein PIN), puis transitoire A23 puis '
      'contenu', (tester) async {
    // La fenêtre `AsyncLoading` d'un `connexion` se PLIE sous faux-async :
    // les microtâches Drift se répondent AVANT la peinture suivante, alors
    // qu'en production la requête survit à au moins un frame — c'est dans
    // cette fenêtre que l'ancien garde démonter la porte. La lentille retient
    // la réponse de `login` : la fenêtre devient OBSERVABLE, frame par frame.
    late _AuthALentille lentille;
    final c = container(
      autres: [
        authRepositoryProvider.overrideWith((ref) {
          lentille = _AuthALentille(
            DriftAuthRepository(
              db: ref.watch(databaseProvider),
              depot: ref.watch(depotUtilisateursProvider),
              stockage: ref.watch(sessionStockageProvider),
              hasher: ref.watch(pinHasherProvider),
            ),
          );
          return lentille;
        }),
      ],
    );
    // Construit la lentille AVANT `pumpWidget` (la graine et les services
    // n'ont pas besoin du dépôt d'auth ; ce read ne monte pas l'identité).
    c.read(authRepositoryProvider);
    // Graine AVANT les services : les providers de session/famille résolvent
    // l'identité au premier lecteur (auteur des traces, providers.dart) — la
    // graine posée après figerait le compte bootstrap sans PIN dans l'identité
    // et la porte serait en pose, pas en saisie.
    await pinPoseSessionRestauree(c);
    await sessionAvecMoisDu(c);
    await coqueDeTest(tester, c);
    await tester.pumpAndSettle();
    // Ordre de production : le PIN est saisi DANS la porte que le garde a
    // lui-même armée — pas dans une page montée à part (précédent S27).
    expect(find.byType(VerrouPage), findsOneWidget);

    await tester.tap(find.byKey(const Key('verrou-champ-pin')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('verrou-champ-pin')), '2468');
    await tester.tap(find.byKey(const Key('verrou-bouton-deverrouiller')));

    // Fenêtre de connexion OUVERTE (la réponse est retenue, comme un vrai
    // aller-retour Drift qui survit à un frame) : l'ancien garde peindrait
    // ICI le blanc et démonterait VerrouPage (Navigator compris) ; sa
    // continuation `if (!mounted) return` sauterait `_lever()`, la porte
    // repeinte ne se lèverait plus. Le garde à latch continue de peindre la
    // porte, indémontée.
    await tester.pump();
    expect(
      find.byType(VerrouPage),
      findsOneWidget,
      reason:
          'jamais de blanc pendant connexion : la porte peinte reste montée',
    );
    lentille.laisserPasser();

    // La connexion répond : surveillance frame par frame — JAMAIS de blanc
    // entre la porte et la coque (le démontage d'EditableText focalisé a déjà
    // cassé le framework en test, précédent rev4/rev5), transitoire A23 peint
    // AVANT le contenu.
    var blancVu = false;
    var transitoireVu = false;
    var accueilVu = false;
    for (var i = 0; i < 600 && !accueilVu; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      final porte = find.byType(VerrouPage).evaluate().isNotEmpty;
      final transitoire = find
          .text(AppTexts.ouvertureEnCours)
          .evaluate()
          .isNotEmpty;
      final navigation = find.byType(NavigationBar).evaluate().isNotEmpty;
      // 30/12 : « Session en cours » a laissé place au libellé de la session —
      // la clé de carte est le marqueur d'accueil stable.
      accueilVu = find
          .byKey(const Key('carte-session-courante'))
          .evaluate()
          .isNotEmpty;
      if (transitoire) transitoireVu = true;
      if (!porte && !transitoire && !accueilVu && !navigation) blancVu = true;
    }
    expect(
      blancVu,
      isFalse,
      reason:
          'jamais de blanc entre la porte et la coque : la connexion en '
          'cours ne démonte pas la porte en plein déverrouillage',
    );

    // Déverrouillé : le rattrapage A23 se peint AVANT le contenu — l'ordre est
    // l'affaire du test « apres deverrouillage » ; ici on prouve que la levée
    // passée par le garde y mène bien.
    expect(
      transitoireVu,
      isTrue,
      reason: 'A23 : « Ouverture des mois… » peint avant S01',
    );
    expect(
      accueilVu,
      isTrue,
      reason: "le contenu d'accueil est atteint après le rattrapage",
    );
    expect(find.byType(VerrouPage), findsNothing);
    await coquePropre(tester, c, db);
  });

  testWidgets('froid avec PIN pose : premier frame = porte S27, aucun '
      'contenu d accueil ni barre de navigation', (tester) async {
    final c = container();
    addTearDown(c.dispose);
    await sessionPinPosee(c);
    await coqueDeTest(tester, c);
    await tester.pump();

    // Tout premier frame : la porte, rien qu'elle — le garde est piloté par
    // l'état (pas de navigation post-frame), la coque ne se peint jamais
    // « une seconde » avant le déverrouillage.
    expect(find.byType(VerrouPage), findsOneWidget);
    expect(find.text(AppTexts.verrouTitre), findsOneWidget);
    expect(find.text(AppTexts.verrouSaisiePin), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text(AppTexts.accueil), findsNothing);
    expect(find.byKey(const Key('carte-session-courante')), findsNothing);
  });

  testWidgets('restauration a froid : rien de la coque ne se peint avant '
      'l identite resolue, puis la porte', (tester) async {
    final c = container();
    addTearDown(c.dispose);
    await coqueDeTest(tester, c);

    // Identité en cours de restauration : ni porte (elle jugerait pose vs
    // saisie sur une identité fictive), ni coque.
    expect(find.byType(VerrouPage), findsNothing);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text(AppTexts.ouvertureEnCours), findsNothing);

    await tester.pumpAndSettle();
    // Résolue : le compte seedé sans PIN → pose obligatoire S27.
    expect(find.byType(VerrouPage), findsOneWidget);
    expect(find.text(AppTexts.verrouTitre), findsOneWidget);
  });

  testWidgets('porte verrouillee : un tap n atteint jamais le contenu S01', (
    tester,
  ) async {
    final c = container();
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
    expect(find.byKey(const Key('carte-session-courante')), findsNothing);
    expect(find.text(AppTexts.ouvertureEnCours), findsNothing);
    expect(find.byType(VerrouPage), findsOneWidget);
    await coquePropre(tester, c, db);
  });

  testWidgets('apres deverrouillage : transitoire d ouverture puis S01 ; a la '
      'PREMIERE peinture du texte d accueil les mois sont deja ouverts en '
      'base (A23)', (tester) async {
    final c = container();
    final sessionId = await sessionAvecMoisDu(c);
    await coqueDeverrouillee(tester, c, lever: false);

    // Le déverrouillage se pilote par l'état (comme le helper) : la levée
    // démonte la porte dans le même frame, et AppShell, sous le garde,
    // enchaîne le rattrapage A23 (transitoire peint) avant S01. La saisie
    // PIN dans le champ de la porte est couverte par les tests S27 — ici on
    // prouve l'ORDRE, pas la UX de saisie.
    c.read(controleurVerrouProvider.notifier).lever();
    await tester.pump();

    // L'état transitoire se peint PENDANT que le rattrapage court : la porte
    // est levée, le contenu de branche attend le futur. On l'observe au
    // PREMIER pump — `attendreTransitoire` frame-par-frame le manquerait si
    // le pump de 50 ms le traverse (le rattrapage Drift rend sa parole entre
    // deux frames).
    expect(find.text(AppTexts.ouvertureEnCours), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byKey(const Key('carte-session-courante')), findsNothing);

    // Puis on attends S01 FRAME PAR FRAME : le PREMIER frame où le marqueur
    // d'accueil apparaît est enregistré — l'ordre A23 se joue LÀ, pas après
    // `pumpAndSettle`. (Un `expect` placé après settle laisserait passer un
    // rattrapage qui finit juste après la peinture : ce n'est pas ce qu'on
    // veut prouver.) La lecture DB vient APRÈS le pump : sous fake-async, un
    // `runAsync` en cours de pump casse le framework (EditableText.dispose
    // en plein batch) — le filet est la fermeture `coquePropre` en fin de
    // test, pas un runAsync pendant la peinture.
    var vusAuPremierFrame = false;
    for (var i = 0; i < 600; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find
          .byKey(const Key('carte-session-courante'))
          .evaluate()
          .isNotEmpty) {
        vusAuPremierFrame = true;
        break;
      }
    }
    expect(
      vusAuPremierFrame,
      isTrue,
      reason: "le texte d'accueil doit se peindre",
    );

    // La base est interrogée dès la sortie du pump, à la peinture atteinte :
    // si les 12 mois ne sont PAS encore ouverts ici, c'est que l'accueil a
    // été peint AVANT la fin du rattrapage — l'invariant A23 est violé.
    final mois = await db.select(db.sessionMois).get();
    expect(
      mois.where(
        (m) => m.sessionId == sessionId && m.statut == StatutSessionMois.ouvert,
      ),
      hasLength(12),
      reason:
          'le premier texte d accueil ne se peint jamais avant le '
          'rattrapage A23 : au frame atteint, les 12 mois sont déjà ouverts',
    );
    expect(find.text(AppTexts.ouvertureEnCours), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);

    // Les obligations dues existent déjà à cette peinture (le rattrapage les
    // pose avec les mois).
    final obligations = await db.select(db.obligationMensuelles).get();
    expect(obligations, isNotEmpty);
    await coquePropre(tester, c, db);
  });

  testWidgets('delai jamais : aucune re-arme a la reprise', (tester) async {
    await ecrireDelai(DelaiVerrou.jamais);
    final c = container();
    addTearDown(c.dispose);
    // Le « jamais » ne se juge qu'à la reprise : porte levée, coque peinte.
    await coqueDeverrouillee(tester, c);
    expect(find.byType(NavigationBar), findsOneWidget);

    cycle.pause();
    maintenant = maintenant.add(const Duration(minutes: 10));
    cycle.resume();
    await tester.pump();

    // Dix minutes plus tard, la reprise ne ferme pas la porte : la coque
    // reste peinte. (AU LANCEMENT en revanche la porte s'impose, quel que
    // soit le délai — voir « armement a froid en ordre de production ».)
    expect(find.byType(VerrouPage), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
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

  testWidgets('pause puis reprise sur une ROUTE POUSSEE : la porte remplace '
      'la page poussee, pas seulement la coque', (tester) async {
    await ecrireDelai(DelaiVerrou.uneMinute);
    final c = container();
    await sessionAvecMoisDu(c);
    await coqueDeverrouillee(tester, c);
    await tester.pumpAndSettle();

    // Une fiche poussée par-dessus la coque : la liste des sessions, écran
    // complet du Navigator racine, AU-DESSUS d'AppShell.
    c.read(goRouterProvider).push('/plus/sessions');
    await tester.pumpAndSettle();
    expect(find.text(AppTexts.sessions), findsOneWidget);
    expect(find.byType(VerrouPage), findsNothing);

    maintenant = maintenant.add(const Duration(seconds: 10));
    cycle.pause();
    maintenant = maintenant.add(const Duration(minutes: 2));
    cycle.resume();
    await tester.pump();

    // La porte remplace LA PAGE POUSSÉE : plus de liste, plus de sa barre.
    // C'est précisément ce que le garde de coque seul ne pouvait pas faire —
    // une route poussée vit au-dessus du shell.
    expect(find.byType(VerrouPage), findsOneWidget);
    expect(find.text(AppTexts.verrouTitre), findsOneWidget);
    expect(find.text(AppTexts.sessions), findsNothing);
    await coquePropre(tester, c, db);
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

/// Dépôt d'auth-retard (revue finale 6.3) : `login` attend l'ouverture de la
/// porte — la fenêtre `AsyncLoading` du déverrouillage, pliée par faux-async,
/// devient une fenêtre de FRAMES peints, celle que la production traverse
/// vraiment (requête Drift hors navigateur). Tout le reste passe au travers.
class _AuthALentille implements AuthRepository {
  _AuthALentille(this._reel);

  final AuthRepository _reel;
  final _porte = Completer<void>();

  /// Libère la (première) connexion retenue ; les suivantes passent direct.
  void laisserPasser() {
    if (!_porte.isCompleted) _porte.complete();
  }

  @override
  Future<Utilisateur> login(Pin pin) async {
    await _porte.future;
    return _reel.login(pin);
  }

  @override
  Future<Utilisateur> deverrouiller() => _reel.deverrouiller();

  @override
  Future<void> logout() => _reel.logout();

  @override
  Future<Utilisateur?> currentUser() => _reel.currentUser();
}
