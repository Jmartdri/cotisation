import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../composition/providers.dart';
import '../domain/models/utilisateur.dart';
import '../domain/verrou/verrouillage.dart';
import 'auth_controller.dart';

/// Decision du garde de session (6.3, task 6) — UN SEUL endroit pour les
/// deux gardes (global au-dessus du routeur, coque dans le shell) : la porte
/// S27 est fermée tant que l'identité n'est pas résolue ET présentée avec un
/// PIN posé, ou tant que le verrou est armé. L'état d'identité en chargement
/// (`AsyncLoading`) n'est PAS la porte : le garde choisit le blanc neutre.
bool porteFermee(AsyncValue<Utilisateur?> identite, bool verrou) =>
    verrou ||
    identite.hasError ||
    identite.value == null ||
    !identite.value!.aUnPin;

/// Seam cycle de vie (6.3) : le verrou observe l'app sans jamais toucher
/// `WidgetsBinding` directement — en test container, la seam s'écrase par un
/// faux pilotable (pas de binding réel, pas de stream attendu en peinture).
abstract class AppLifecycle {
  /// États du cycle de vie, dans l'ordre (broadcast, livrés de façon
  /// synchrone : les tests container n'attendent pas de microtâches).
  Stream<AppLifecycleState> get etats;

  /// Dernière mise en pause connue ; null tant que l'app n'a pas été mise en
  /// pause depuis son démarrage.
  DateTime? get dernierPause;

  /// Dernier réveil connu ; null tant que l'app n'a pas repris depuis son
  /// démarrage.
  DateTime? get dernierReveil;
}

/// Implémentation réelle : `WidgetsBindingObserver`. Sûre avant
/// `ensureInitialized` : pas de binding → pas d'observateur. Les horodatages
/// viennent de l'horloge injectée (jamais `DateTime.now` seul : le domaine
/// reçoit son temps, le test le pose).
class AppLifecycleReel extends AppLifecycle with WidgetsBindingObserver {
  AppLifecycleReel(DateTime Function() horloge) : _horloge = horloge {
    try {
      // L'accès à `instance` lève tant que le binding n'est pas initialisé.
      WidgetsBinding.instance.addObserver(this);
    } on Error {
      // Pas de binding (test container pur) : rien à observer.
    }
  }

  final DateTime Function() _horloge;
  final _etats = StreamController<AppLifecycleState>.broadcast(sync: true);

  @override
  Stream<AppLifecycleState> get etats => _etats.stream;

  @override
  DateTime? dernierPause;

  @override
  DateTime? dernierReveil;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) dernierPause = _horloge();
    if (state == AppLifecycleState.resumed) dernierReveil = _horloge();
    _etats.add(state);
  }

  void dispose() {
    try {
      WidgetsBinding.instance.removeObserver(this);
    } on Error {
      // Pas de binding : rien à désinscrire.
    }
    _etats.close();
  }
}

final appLifecycleProvider = Provider<AppLifecycle>((ref) {
  final reel = AppLifecycleReel(ref.watch(horlogeProvider));
  ref.onDispose(reel.dispose);
  return reel;
});

/// Verrou d'app (6.3) : `true` = porte fermée. Jamais `logout()` — la session
/// survit, seule la coque se referme. L'état reste un simple booléen : le
/// garde de coque (task 6) le consomme tel quel.
class ControleurVerrou extends Notifier<bool> {
  StreamSubscription<AppLifecycleState>? _ecoute;

  /// Dernière activité de l'opérateur, à l'horloge : lever ou changer le
  /// délai. Le point de branchement futur pour les interactions d'écran.
  DateTime? _derniereAction;

  /// Repère d'ouverture : l'horloge à la construction du contrôleur, jamais
  /// re-pusée (ouvrir n'est pas une activité — sinon la reprise effacerait le
  /// temps de sommeil qu'on vient de mesurer). Une porte jamais levée est
  /// inactive depuis l'ouverture : `immediat` arme (une session a existé), un
  /// délai compté demande une vraie attente, mesurée ou depuis l'ouverture.
  late final DateTime _ouverture = ref.read(horlogeProvider)();

  /// Identité courante (seule `aUnPin` compte). Lu, jamais monté : monter le
  /// provider auth déclencherait une restauration de session (base, stockage
  /// sécurisé) dans un chemin de verrou. Là où le garde vit, il a monté
  /// l'identité AVANT de lire le verrou, dans le même frame — [build] écoute
  /// alors sa résolution (armement à froid, revue finale 6.3).
  Utilisateur? get _utilisateur => ref.exists(authControllerProvider)
      ? ref.read(authControllerProvider).value
      : null;

  /// La décision d'armement à froid ne se joue QU'UNE FOIS par exécution, à
  /// la première résolution de l'identité ([_premiereResolution]). Un
  /// `connexion` en cours, une identité rafraîchie ou revalidée ne re-ferme
  /// jamais la porte que l'opérateur a levée dans cette exécution.
  bool _armementFait = false;

  @override
  bool build() {
    final cycle = ref.watch(appLifecycleProvider);
    _brancher(cycle);
    // Armement à froid piloté par l'identité (revue finale 6.3) : en
    // production, le garde monte les deux providers dans le MÊME frame — à la
    // construction, l'identité est encore `AsyncLoading` et rien d'autre ne
    // re-évalue jamais l'armement : un PIN posé n'aurait jamais fermé la
    // porte. `listen`, pas `watch` : la première résolution décide, les
    // suivantes ne doivent rien rejouer du tout.
    if (ref.exists(authControllerProvider)) {
      ref.listen<AsyncValue<Utilisateur?>>(
        authControllerProvider,
        (_, apres) => _premiereResolution(apres),
      );
      // Déjà résolue à la construction (boots de test, lecture hors garde) :
      // la décision initiale de [_armed] VA première résolution.
      if (!ref.read(authControllerProvider).isLoading) _armementFait = true;
    }
    ref.onDispose(() {
      _ecoute?.cancel();
      _ecoute = null;
    });
    return _armed(cycle);
  }

  /// « Tout démarrage à froid arme le verrou » (doc 6.3) : la première
  /// identité résolue qui porte un PIN pose ferme la porte, QUEL QUE SOIT le
  /// délai — `DelaiVerrou.jamais` ne gouverne que les réarmements à la
  /// reprise ([arremer]), jamais ce premier armement (README_UI S27 : « écran
  /// plein AU LANCEMENT et à la reprise après le délai »). Sans PIN, la pose
  /// obligatoire de S27 prend la main via `porteFermee`. Après cette
  /// décision, plus rien n'arme ici.
  void _premiereResolution(AsyncValue<Utilisateur?> identite) {
    if (_armementFait || identite.isLoading) return;
    _armementFait = true;
    if (identite.value?.aUnPin ?? false) state = true;
  }

  /// Écoute le cycle de vie : à la reprise, on re-arme selon le temps de
  /// sommeil. La re-souscription se fait dans un microtask : le stream est
  /// synchrone, se re-brancher dans le propre callback de ses émissions
  /// perdrait les événements suivants.
  void _brancher(AppLifecycle cycle) {
    unawaited(_ecoute?.cancel());
    late final StreamSubscription<AppLifecycleState> souscription;
    souscription = cycle.etats.listen((etat) {
      if (etat == AppLifecycleState.resumed) arremer();
      if (!identical(_ecoute, souscription)) return;
      scheduleMicrotask(() {
        if (identical(_ecoute, souscription)) _brancher(cycle);
      });
    });
    _ecoute = souscription;
    ref.onDispose(souscription.cancel);
  }

  /// Règle d'armement. Référence d'inactivité, la plus récente des deux :
  /// l'action de l'opérateur, ou l'heure de la pause en cours ; à défaut, le
  /// repère d'ouverture. Une porte levée puis mise en pause compte son
  /// inactivité depuis la pause — personne n'a tenu l'app pendant qu'elle
  /// dormait, le temps de sommeil est exactement celui qu'on lui reproche.
  /// La pause n'est annulée que par une action postérieure (lever, changer le
  /// délai) ; une reprise ne l'annule pas. Jugée à l'heure réelle du réveil
  /// quand l'app a dormi puis repris : l'horloge simulée ne dit pas ce qui
  /// s'est passé hors écran.
  bool _armed(AppLifecycle cycle) {
    final maintenant = ref.read(horlogeProvider)();
    var reference = _ouverture;
    final action = _derniereAction;
    if (action != null && action.isAfter(reference)) reference = action;
    final pause = cycle.dernierPause;
    var evaluation = maintenant;
    if (pause != null && pause.isAfter(reference)) {
      reference = pause;
      final reveil = cycle.dernierReveil;
      // Jugeable à l'heure réelle uniquement si la reprise est arrivée après
      // l'action la plus récente — sinon l'opérateur a tenu l'app depuis.
      if (reveil != null &&
          reveil.isAfter(pause) &&
          (action == null || !action.isAfter(reveil))) {
        evaluation = reveil;
      }
    }
    return Verrouillage(lireDelai()).armed(
      avaitUnPin: _utilisateur?.aUnPin ?? false,
      derniereActivite: reference,
      maintenant: evaluation,
    );
  }

  /// Délai réglé, lu à la source (préférence courante) : S26 peint la valeur
  /// sans que le notifier ait à la mémoriser.
  DelaiVerrou delai() => lireDelai();

  /// Referme la porte si le délai l'exige (le « jamais » ne ferme jamais).
  void arremer() {
    if (state) return;
    state = _armed(ref.read(appLifecycleProvider));
  }

  /// Déverrouillé par S27 (PIN ou biométrie validés). Ne touche ni session ni
  /// base : verrou ≠ logout.
  void lever() {
    _derniereAction = ref.read(horlogeProvider)();
    state = false;
  }

  /// Changement depuis S26 : persiste, puis re-arme (ou lève) selon la valeur
  /// — « jamais » lève la porte et le réglage reste visible. Un changement de
  /// réglage est une action de l'opérateur : la porte ne se referme pas sur
  /// lui dans le même souffle, le décompte repart de maintenant.
  Future<void> changerDelai(DelaiVerrou delai) async {
    await ecrireDelai(delai);
    _derniereAction = ref.read(horlogeProvider)();
    state = false;
  }
}

final controleurVerrouProvider = NotifierProvider<ControleurVerrou, bool>(
  ControleurVerrou.new,
);
