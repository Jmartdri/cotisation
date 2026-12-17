/// Erreurs métier typées, remontées telles quelles jusqu'à l'UI (cf. state_management.md).
library;

sealed class DomainError implements Exception {
  const DomainError(this.message);

  /// Message lisible, destiné à l'utilisateur final.
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// Invariant de domaine violé à la construction d'un objet.
class ValidationError extends DomainError {
  const ValidationError(super.message);
}

/// Transition de statut illégale (ex : valider deux fois une session).
class IllegalTransitionError extends DomainError {
  const IllegalTransitionError(super.message);
}

/// Périodes qui se chevauchent alors que l'exclusion est requise.
class OverlapError extends DomainError {
  const OverlapError(super.message);
}

/// Opération refusée car le crédit famille deviendrait négatif (D29).
class InsufficientCreditError extends DomainError {
  const InsufficientCreditError(super.message, {this.plafond});

  /// Crédit disponible au moment du refus, si connu.
  final int? plafond;
}
