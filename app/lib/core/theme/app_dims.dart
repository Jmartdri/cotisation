/// Espacement, rayons et tailles : les seules valeurs littérales permises
/// en UI vivent ici (grep du DoD 5.3 : zéro padding littéral ailleurs).
abstract final class AppSpacing {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 16;
  static const double l = 24;
  static const double xl = 32;
}

abstract final class AppRadius {
  static const double s = 4;
  static const double m = 8;
  static const double l = 16;
}

abstract final class AppSizes {
  static const double icone = 24;
  static const double iconeL = 32;
  static const double toucheMin = 48;

  /// S28 — ruban de statut (fin liseré de la ligne de mois) et point de légende.
  static const double ruban = 4;
  static const double pointLegende = 10;

  /// Seuil mobile ↔ desktop (shell 1.3 : NavigationBar vs NavigationRail).
  static const double breakpointRail = 600;

  /// Largeur la plus étroite testée (DoD 5.6 hérité : pas d'overflow).
  static const double ecranEtroit = 360;
  static const double ecranLarge = 1440;
}
