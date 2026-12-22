import '../models/utilisateur.dart';
import '../values/pin.dart';

/// Port d'authentification (5.2) : la V2 Supabase branchera sa propre
/// implémentation sur cette interface, sans toucher au domaine.
abstract interface class AuthRepository {
  /// Le PIN identifie la personne à lui seul (S27, écran sans sélecteur
  /// d'utilisateur). `PinIncorrectError` si aucun compte ne correspond.
  Future<Utilisateur> login(Pin pin);

  /// Oubli de la session locale : le compte et son PIN survivent.
  Future<void> logout();

  /// Session jamais effacée par le verrou (6.3) : on relit l'id stocké et on
  /// résout l'utilisateur, sans rien écrire de neuf. Session absente (vrai
  /// logout) → `PinIncorrectError` : on ne déverrouille pas ce qui n'existe
  /// pas.
  Future<Utilisateur> deverrouiller();

  /// Utilisateur courant (session restaurée après redémarrage), ou `null`.
  Future<Utilisateur?> currentUser();
}
