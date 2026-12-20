import '../../errors.dart';
import '../../models/utilisateur.dart';
import '../../values/roles.dart';

/// Garde des Commands sensibles (5.2) : le rôle se vérifie au moteur, pas à
/// l'écran — un appel direct du service est soumis à la même loi.
abstract final class GardeRole {
  /// Validation de session, remboursements (qui touchent au crédit famille).
  static void exigerGestionnaire(Utilisateur? auteur) {
    if (auteur?.role != RoleUtilisateur.gestionnaire) {
      throw RoleInsuffisantError(
        'Cette opération est réservée au gestionnaire : un opérateur ne peut '
        'ni valider une session ni rembourser.',
        attendu: RoleUtilisateur.gestionnaire,
      );
    }
  }
}
