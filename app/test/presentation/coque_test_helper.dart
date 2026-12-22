import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/theme/app_theme.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/datasources/session_stockage.dart';
import 'package:cotisation/domain/services/auth/pin_hasher.dart';
import 'package:cotisation/domain/values/pin.dart';
import 'package:cotisation/domain/values/roles.dart';
import 'package:cotisation/presentation/auth_controller.dart';
import 'package:cotisation/presentation/biometrie.dart';
import 'package:cotisation/presentation/garde_global.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:cotisation/presentation/verrou_controllers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'biometrie_fake.dart';

/// Cycle de vie simulé (6.3) : le stream réel de `AppLifecycleReel` ne répond
/// jamais sous fake-async — un boot widget qui monte `controleurVerrouProvider`
/// sans full-router (S26) écrase cette seam par un muet sans horodatages.
class AppLifecycleSimule extends AppLifecycle {
  @override
  Stream<AppLifecycleState> get etats =>
      const Stream<AppLifecycleState>.empty();

  @override
  DateTime? dernierPause;

  @override
  DateTime? dernierReveil;
}

/// Session simulée (6.3) : le stockage sécurisé réel n'est jamais réhydraté
/// en test et son écriture part vers un plugin muet sous fake-async — la
/// coque gardee (task 6) résout l'identité AU DÉMARRAGE, donc tout boot
/// full-router passe par ici.
class StockageSessionSimule implements SessionStockage {
  int? _id;

  @override
  Future<int?> lire() async => _id;

  @override
  Future<void> ecrire(int utilisateurId) async => _id = utilisateurId;

  @override
  Future<void> effacer() async => _id = null;
}

/// Overrides qu'une coque de test DOIT porter : la base mémoire et les deux
/// seams plugin (jamais exercées sous fake-async), plus un hachage bon marché
/// (le PIN se pose et se vérifie à chaque boot). Les overrides du test
/// (horloge, espions…) suivent dans [autres].
List<Override> overridesCoque(
  AppDatabase db, [
  List<Override> autres = const [],
]) => [
  databaseProvider.overrideWithValue(db),
  sessionStockageProvider.overrideWithValue(StockageSessionSimule()),
  pinHasherProvider.overrideWithValue(PinHasher(iterations: 200)),
  biometrieProvider.overrideWithValue(BiomtrieFake()),
  ...autres,
];

/// Monte la coque complète (go_router, les 4 branches) sur [container],
/// identité résolue et verrou levé : un compte avec PIN (2468) est créé et
/// connecté (session dans le stockage simulé), puis le verrou est levé comme
/// le ferait S27 après PIN validé. Le garde de coque enchaîne alors le rattrapage A23
/// (état transitoire « Ouverture des mois… ») avant de peindre S01 —
/// `pumpAndSettle` inclus ici traverse ce transitoire.
///
/// [lever] = false : même préparation, mais le verrou reste armé — la
/// première peinture est la porte S27 (tests du garde lui-même).
///
/// Retourne le container, pour les lectures/assertions du test.
Future<ProviderContainer> coqueDeverrouillee(
  WidgetTester tester,
  ProviderContainer container, {
  bool lever = true,
}) async {
  // Laisse le bootstrap du notifier d'identité se résoudre AVANT la
  // connexion (course de démarrage Riverpod 2, précédent verrou_s27_test) :
  // sa future tarde sinon et écrase l'état posé par `connexion`.
  await container.read(authControllerProvider.future);
  await container
      .read(depotUtilisateursProvider)
      .creer(
        nom: 'Opératrice',
        role: RoleUtilisateur.gestionnaire,
        pin: Pin.saisi('2468'),
      );
  await container.read(authControllerProvider.notifier).connexion('2468');
  if (lever) container.read(controleurVerrouProvider.notifier).lever();
  // Meme forme que main.dart : le garde global au-dessus des pages du
  // routeur. Les tests full-router valident donc la porte QUI COUVRE LES
  // ROUTES POUSSEES, pas seulement le corps du shell.
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.de(Brightness.light),
        routerConfig: container.read(goRouterProvider),
        builder: (_, enfant) =>
            GardeGlobal(enfant: enfant ?? const SizedBox.shrink()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  // Le bootstrap peut laisser un SnackBar dans la file Material : les boots
  // antérieurs (sans garde) n'en peignaient aucun — on part du même état
  // neutre pour que les SnackBars affichés par les tests restent seuls.
  // Sous le GARDE GLOBAL, la porte remplace le routeur : pas de Navigator
  // (ni de SnackBar) dans l'arbre quand la porte est fermée — on ne nettoie
  // que si le routeur est réellement peint.
  if (find.byType(Navigator).evaluate().isNotEmpty) {
    ScaffoldMessenger.of(
      tester.element(find.byType(Navigator).first),
    ).clearSnackBars();
  }
  await tester.pump();
  return container;
}

/// Monte la coque complète (go_router, les 4 branches) sous le GARDE GLOBAL
/// (la même forme que main.dart), sans session ni déverrouillage : le test
/// pilote lui-même ce qui se passe (compte, connexion, levée du verrou).
/// Les assertions du garde — premier frame, porte au-dessus des routes
/// poussées — exigent de peindre frame par frame, d'où ce boot nu.
Future<void> coqueDeTest(
  WidgetTester tester,
  ProviderContainer container,
) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.de(Brightness.light),
        routerConfig: container.read(goRouterProvider),
        builder: (_, enfant) =>
            GardeGlobal(enfant: enfant ?? const SizedBox.shrink()),
      ),
    ),
  );
}

/// Fermeture propre d'une coque gardee (task 6) apres un test full-router :
/// la garde de coque ouvre des flux Drift dont le timer de fermeture (duree 0,
/// StreamQueryStore.markAsClosed) ne repond jamais sous fake-async —
/// `db.close()` attendrait eternellement. Dans la vraie boucle
/// d'evenements (`tester.runAsync`), dispose et close se repondent.
///
/// Le `.timeout` est un filet : si quelque chose rebouche la boucle reelle,
/// la fermeture Echoue (le test tombe en echec) au lieu de pendre 30 min.
///
/// Appeler cette fonction a la fin du test (dans `testWidgets`) ou dans
/// `tearDown` avec le container/la base en parametre explicite.
Future<void> coquePropre(
  WidgetTester tester,
  ProviderContainer container,
  AppDatabase db,
) => tester.runAsync(() async {
  container.dispose();
  await db.close().timeout(const Duration(seconds: 10));
});
