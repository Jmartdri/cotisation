import '../models/utilisateur.dart';
import '../values/pin.dart';
import '../values/roles.dart';

/// Port d'administration des opérateurs (5.2). La création de comptes et la
/// pose de PIN sont alimentées par S24/S27 (6.3–6.4) ; côté moteur, seuls
/// les tests et l'initialisation s'en servent.
abstract interface class DepotUtilisateurs {
  /// PIN optionnel : le compte seedé en migration naît sans PIN. Refus si le
  /// PIN est déjà celui d'un autre utilisateur (login par PIN seul).
  Future<Utilisateur> creer({
    required String nom,
    required RoleUtilisateur role,
    Pin? pin,
  });

  /// Pose ou remplace le PIN (S27). Le PIN précédent devient immédiatement
  /// invalide.
  Future<void> definirPin(int utilisateurId, Pin pin);

  Future<List<Utilisateur>> tout();

  Future<Utilisateur?> parId(int id);
}
