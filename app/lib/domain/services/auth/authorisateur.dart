import 'dart:async';

import '../../models/utilisateur.dart';

/// Source de « qui opère maintenant », injectée dans les Commands sensibles
/// (5.2). `FutureOr` : l'identité peut être en cours de restauration au
/// premier appel — la garde attend au lieu de refuser à tort. L'implémentation
/// réelle lit l'état d'auth ; les tests posent un auteur fixe (`AuteurPonctuel`,
/// synchrone). `null` = personne n'est connecté.
abstract interface class Authorisateur {
  FutureOr<Utilisateur?> get courant;
}

/// Auteur fixe, pour les tests et l'amorçage.
class AuteurPonctuel implements Authorisateur {
  const AuteurPonctuel(this.courant);

  @override
  final Utilisateur? courant;
}
