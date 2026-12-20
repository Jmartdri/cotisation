/// Rôles minimaux de l'application (tâche 5.2) : la garde se fait au niveau
/// des Commands, pas des écrans.
library;

enum RoleUtilisateur {
  /// Saisie courante : versements, décaissements simples (secours, entraide…).
  operateur,

  /// Validation de session et remboursements (qui touchent au crédit).
  gestionnaire,
}
