import '../values/roles.dart';

/// Opérateur humain de l'application (5.2) : qui saisit une écriture.
/// Le PIN n'apparaît jamais ici — seulement son existence (`aUnPin`) pour la
/// règle de démarrage ; le hash vit côté persistance.
class Utilisateur {
  const Utilisateur({
    this.id,
    required this.nom,
    required this.role,
    required this.createdAt,
    this.aUnPin = false,
  });

  final int? id;
  final String nom;
  final RoleUtilisateur role;
  final DateTime createdAt;

  /// Faux tant que l'utilisateur n'a jamais défini de PIN (compte service
  /// seedé en migration, avant l'écran de verrouillage S27 de 6.3).
  final bool aUnPin;
}
