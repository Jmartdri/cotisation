import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../composition/providers.dart';
import '../domain/errors.dart';
import '../domain/models/utilisateur.dart';
import '../domain/values/pin.dart';

/// État d'identité de l'app (5.2) : `AsyncLoading` = restauration de la
/// session, `AsyncData(null)` = non connecté, `AsyncData(u)` = connecté.
class AuthController extends AsyncNotifier<Utilisateur?> {
  @override
  Future<Utilisateur?> build() =>
      ref.watch(authRepositoryProvider).currentUser();

  /// Saisie du PIN depuis S27 (6.3) ; `PinIncorrectError` ou
  /// `ValidationError` remontent telles quelles dans l'état.
  Future<void> connexion(String pinBrut) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(authRepositoryProvider).login(Pin.saisi(pinBrut)),
    );
  }

  /// Sortie du verrou (S27, 6.3) : PIN ou biométrie validés hors caméra ici —
  /// on recharge l'état comme `connexion`, depuis la session que le verrou
  /// n'a jamais effacée. `PinIncorrectError` si aucune session (vrai logout).
  Future<void> deverrouiller() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(authRepositoryProvider).deverrouiller(),
    );
  }

  /// Pose du premier PIN (S27) : on équipe le compte courant puis on ouvre la
  /// session — la page tient la main sur l'écrit, le dépôt d'auth sur la
  /// session ; l'état d'identité reste posé par le notifier, jamais par la
  /// page. `PinDejaPrisError` remonte telle quelle (collision 5.2).
  Future<Utilisateur> poserPin(int utilisateurId, Pin pin) async {
    await ref.read(depotUtilisateursProvider).definirPin(utilisateurId, pin);
    final utilisateur = await ref.read(authRepositoryProvider).login(pin);
    state = AsyncData(utilisateur);
    return utilisateur;
  }

  /// Purge l'état scopé utilisateur : l'identité courante d'abord. La
  /// session active est un réglage de l'opérateur (non scopé), elle survit
  /// ; tout provider scopé ajouté plus tard s'invalidera ici.
  Future<void> deconnexion() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await ref.read(authRepositoryProvider).logout();
      return null;
    });
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, Utilisateur?>(AuthController.new);

/// Id de l'auteur pour une écriture (5.2) : remplace le `1` codé en dur de
/// l'O1. L'app ne propose jamais une saisie sans utilisateur (le repli
/// bootstrap le garantit) ; un null ici est un bug de garde, pas un cas géré.
int auteurIdCourant(WidgetRef ref) {
  final auteur = ref.read(authControllerProvider).value;
  final id = auteur?.id;
  if (id == null) {
    throw const ValidationError(
      "Aucun utilisateur connecté : reconnectez-vous avant de saisir.",
    );
  }
  return id;
}
