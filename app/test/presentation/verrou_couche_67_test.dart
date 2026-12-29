import 'dart:async';

import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/verrou/verrouillage.dart';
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

/// Lot 6.7 (Tâche 6) — verrou en COUCHE : le sous-arbre du routeur reste monté
/// porte fermée (State survit) mais inatteignable, et le PIN prend le focus au
/// tap.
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

  tearDown(() => cycle.dispose());

  ProviderContainer container() => ProviderContainer(
    overrides: overridesCoque(db, [
      horlogeProvider.overrideWithValue(() => maintenant),
      appLifecycleProvider.overrideWithValue(cycle),
    ]),
  );

  testWidgets('saisie puis verrouillage en cours : le State survit, valeur '
      'toujours presente apres deverrouillage', (tester) async {
    await ecrireDelai(DelaiVerrou.uneMinute);
    final c = container();
    addTearDown(c.dispose);
    await coqueDeverrouillee(tester, c);

    // Un champ de formulaire pousse, puis on y saisit.
    c.read(goRouterProvider).push('/familles/nouvelle');
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('champ-nom-famille')),
      'Rakoto',
    );
    await tester.pump();

    // Le verrou tombe en cours de saisie : la porte se pose, rien ne se vide.
    maintenant = maintenant.add(const Duration(seconds: 10));
    cycle.pause();
    maintenant = maintenant.add(const Duration(minutes: 2));
    cycle.resume();
    await tester.pump();
    expect(find.byType(VerrouPage), findsOneWidget);

    // State survit sous l'Offstage du garde : skipOffstage: false vérifie la survie, pas la visibilité.
    expect(
      find.byKey(const Key('champ-nom-famille'), skipOffstage: false),
      findsOneWidget,
    );
    final sousPorte = tester.widget<TextFormField>(
      find.byKey(const Key('champ-nom-famille'), skipOffstage: false),
    );
    expect(sousPorte.controller?.text, 'Rakoto');

    // Deverrouille : la valeur est toujours a l ecran.
    c.read(controleurVerrouProvider.notifier).lever();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byType(VerrouPage), findsNothing);
    final reveille = tester.widget<TextFormField>(
      find.byKey(const Key('champ-nom-famille')),
    );
    expect(reveille.controller?.text, 'Rakoto');
    await coquePropre(tester, c, db);
  });

  testWidgets('porte fermee : le sous-arbre est eteint, un tap ne le rouvre '
      'jamais', (tester) async {
    final c = container();
    addTearDown(c.dispose);
    await coqueDeverrouillee(tester, c, lever: false);
    expect(find.byType(VerrouPage), findsOneWidget);

    // Un tap la ou vivrait une commande du sous-arbre ne traverse pas la porte.
    await tester.tapAt(const Offset(400, 590));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byType(VerrouPage), findsOneWidget);
    expect(find.text(AppTexts.sessionDuJour), findsNothing);
    await coquePropre(tester, c, db);
  });

  testWidgets('PIN obligatoire : mauvais PIN ne developpe jamais le contenu', (
    tester,
  ) async {
    final c = container();
    addTearDown(c.dispose);
    await coqueDeverrouillee(tester, c, lever: false);

    await tester.enterText(find.byKey(const Key('verrou-champ-pin')), '9999');
    await tester.tap(find.byKey(const Key('verrou-bouton-deverrouiller')));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byType(VerrouPage), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text(AppTexts.sessionDuJour), findsNothing);
    await coquePropre(tester, c, db);
  });

  testWidgets('tap champ PIN : la focale va dans CE champ (S27)', (
    tester,
  ) async {
    final c = container();
    addTearDown(c.dispose);
    await coqueDeverrouillee(tester, c, lever: false);

    final champ = find.byKey(const Key('verrou-champ-pin'));
    await tester.tap(champ);
    await tester.pump();
    final noeud = tester
        .widget<EditableText>(
          find.descendant(of: champ, matching: find.byType(EditableText)),
        )
        .focusNode;
    expect(noeud.hasFocus, isTrue);
    await coquePropre(tester, c, db);
  });
}

/// Cycle de vie pilotable : pause/reveil horodate a l horloge injectee.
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
