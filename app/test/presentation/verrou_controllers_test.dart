import 'dart:async';

import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/models/utilisateur.dart';
import 'package:cotisation/domain/values/roles.dart';
import 'package:cotisation/domain/verrou/verrouillage.dart';
import 'package:cotisation/presentation/auth_controller.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/verrou_controllers.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Contrôleurs du verrou (6.3) en container pur : armement à froid selon la
/// pose du PIN, cycle de vie via seam, changerDelai persiste et re-arme.
/// Le verrou n'appelle jamais logout : un simple booléen, aucune navigation.
void main() {
  late AppDatabase db;
  late _CycleFake cycle;
  late DateTime maintenant;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    cycle = _CycleFake(() => maintenant);
    maintenant = DateTime(2026, 12, 21, 10);
  });

  tearDown(() async {
    cycle.dispose();
    await db.close().timeout(const Duration(seconds: 5));
  });

  ProviderContainer container({DelaiVerrou? delai, Utilisateur? utilisateur}) {
    if (delai != null) {
      PreferencesStore.ecrireString(cleDelaiVerrou, code(delai));
    }
    final c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        horlogeProvider.overrideWithValue(() => maintenant),
        appLifecycleProvider.overrideWithValue(cycle),
      ],
    );
    if (utilisateur != null) {
      // L'élément auth existe avant que le verrou ne construise (précédent
      // audit_s25_test) : la coque réelle fait de même — identité résolue
      // avant verrou.
      c.read(authControllerProvider.notifier).state = AsyncData(utilisateur);
    }
    return c;
  }

  Utilisateur usager({bool avecPin = true}) => Utilisateur(
    id: 1,
    nom: 'Alice',
    role: RoleUtilisateur.operateur,
    createdAt: DateTime(2026, 1, 1),
    aUnPin: avecPin,
  );

  test('défaut du délai : immediat ; le réglage se lit sans écriture', () {
    final c = container();
    expect(lireDelai(), DelaiVerrou.immediat);
    expect(c.read(controleurVerrouProvider), isFalse);
  });

  test('froid avec PIN posé → verrouillé', () {
    final c = container(utilisateur: usager());
    expect(c.read(controleurVerrouProvider), isTrue);
  });

  test('froid utilisateur sans PIN (bootstrap) → non verrouillé, la pose '
      'forcée prend le relais', () {
    final c = container(utilisateur: usager(avecPin: false));
    expect(c.read(controleurVerrouProvider), isFalse);
  });

  test('jamais → jamais verrouillé au froid, même avec PIN', () {
    final c = container(delai: DelaiVerrou.jamais, utilisateur: usager());
    expect(c.read(controleurVerrouProvider), isFalse);
  });

  test('lever puis arremer : aller-retour sans logout (un seul booléen)', () {
    final c = container(utilisateur: usager());
    final controlleur = c.read(controleurVerrouProvider.notifier);
    expect(c.read(controleurVerrouProvider), isTrue);

    controlleur.lever();
    expect(c.read(controleurVerrouProvider), isFalse);

    controlleur.arremer();
    expect(c.read(controleurVerrouProvider), isTrue);
  });

  test('délai 5 min : reprise avant l’échéance → pas armé, après → armé', () {
    final c = container(delai: DelaiVerrou.cinqMinutes, utilisateur: usager());
    final controlleur = c.read(controleurVerrouProvider.notifier);
    controlleur.lever();
    expect(c.read(controleurVerrouProvider), isFalse);

    // Le vrai temps de sommeil (pause → réveil) est seul jugeable : l'horloge
    // simulée ne dit pas ce qui s'est passé hors écran. Les horodatages de la
    // seam sont donc réels : 4 min 59 de sommeil → rien ; 5 min 01 → armé.
    final reel = DateTime.now();
    cycle.pause(reel);
    cycle.resume(reel.add(const Duration(minutes: 4, seconds: 59)));
    expect(c.read(controleurVerrouProvider), isFalse);

    cycle.pause(reel);
    cycle.resume(reel.add(const Duration(minutes: 5, seconds: 1)));
    expect(c.read(controleurVerrouProvider), isTrue);
  });

  test('délai immediat : pause puis reprise → re-armé aussitôt', () {
    final c = container(utilisateur: usager());
    final controlleur = c.read(controleurVerrouProvider.notifier);
    controlleur.lever();

    cycle.pause();
    maintenant = DateTime(2026, 12, 21, 10, 0, 1);
    cycle.resume();
    expect(c.read(controleurVerrouProvider), isTrue);
  });

  test('délai jamais : pause puis reprise → ne verrouille jamais', () {
    final c = container(delai: DelaiVerrou.jamais, utilisateur: usager());
    expect(c.read(controleurVerrouProvider), isFalse);

    cycle.pause();
    maintenant = DateTime(2026, 12, 21, 12);
    cycle.resume();
    expect(c.read(controleurVerrouProvider), isFalse);
  });

  test('changerDelai persiste et re-arme selon la valeur (jamais → levé, '
      'réglage visible)', () async {
    final c = container(utilisateur: usager());
    final controlleur = c.read(controleurVerrouProvider.notifier);
    expect(c.read(controleurVerrouProvider), isTrue);

    await controlleur.changerDelai(DelaiVerrou.jamais);
    expect(c.read(controleurVerrouProvider), isFalse);
    expect(PreferencesStore.lireString(cleDelaiVerrou), 'jamais');
    expect(lireDelai(), DelaiVerrou.jamais);
  });

  test('changerDelai(5min) depuis immediat : action récente → levé, puis '
      'armé dès que le délai est écoulé', () async {
    final c = container(utilisateur: usager());
    final controlleur = c.read(controleurVerrouProvider.notifier);
    controlleur.lever();

    await controlleur.changerDelai(DelaiVerrou.cinqMinutes);
    expect(c.read(controleurVerrouProvider), isFalse);
    expect(PreferencesStore.lireString(cleDelaiVerrou), '5min');

    maintenant = maintenant.add(const Duration(minutes: 6));
    controlleur.arremer();
    expect(c.read(controleurVerrouProvider), isTrue);
  });

  test('un témoin branché suit les états sans erreur pendante', () async {
    final c = container(utilisateur: usager());
    final etats = <bool>[];
    final souscription = c.listen(controleurVerrouProvider, (_, next) {
      etats.add(next);
    });
    c.read(controleurVerrouProvider.notifier).lever();
    await Future<void>.delayed(Duration.zero);
    expect(etats, [false]);
    souscription.close();
  });
}

/// Seam cycle de vie pilotable : jamais de binding réel en test container.
/// Comme le réel, il horodate la pause et le réveil ; sans instant explicite,
/// à l'heure réelle (le temps de sommeil doit être honnête même quand
/// l'horloge simulée de l'app est gelée entre-temps).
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

  void pause([DateTime? quand]) {
    dernierPause = quand ?? _horloge();
    _etats.add(AppLifecycleState.paused);
  }

  void resume([DateTime? quand]) {
    dernierReveil = quand ?? DateTime.now();
    _etats.add(AppLifecycleState.resumed);
  }

  void dispose() => _etats.close();
}
