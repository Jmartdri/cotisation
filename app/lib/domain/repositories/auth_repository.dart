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

  /// Utilisateur courant (session restaurée après redémarrage), ou `null`.
  Future<Utilisateur?> currentUser();
}
