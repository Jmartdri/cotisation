import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/theme/app_theme.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/datasources/session_stockage.dart';
import 'package:cotisation/domain/services/auth/pin_hasher.dart';
import 'package:cotisation/domain/values/pin.dart';
import 'package:cotisation/domain/values/roles.dart';
import 'package:cotisation/presentation/auth_controller.dart';
import 'package:cotisation/presentation/biometrie.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:cotisation/presentation/verrou_controllers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.de(Brightness.light),
        routerConfig: container.read(goRouterProvider),
      ),
    ),
  );
  await tester.pumpAndSettle();
  // Le bootstrap peut laisser un SnackBar dans la file Material : les boots
  // antérieurs (sans garde) n'en peignaient aucun — on part du même état
  // neutre pour que les SnackBars affichés par les tests restent seuls.
  ScaffoldMessenger.of(
    tester.element(find.byType(Navigator).first),
  ).clearSnackBars();
  await tester.pump();
  return container;
}

/// Fermeture propre d'une coque gardee (task 6) apres un test full-router :
/// la garde de coque ouvre des flux Drift dont le timer de fermeture (duree 0,
/// StreamQueryStore.markAsClosed) ne repond jamais sous fake-async —
/// `db.close()` attendrait eternellement. Dans la vraie boucle
/// d'evenements (`tester.runAsync`), dispose et close se repondent.
///
/// Appeler cette fonction a la fin du test (dans `testWidgets`) ou dans
/// `tearDown` avec le container/la base en parametre explicite.
Future<void> coquePropre(
  WidgetTester tester,
  ProviderContainer container,
  AppDatabase db,
) => tester.runAsync(() async {
  container.dispose();
  await db.close();
});
