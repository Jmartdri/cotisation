/// Erreurs métier typées, remontées telles quelles jusqu'à l'UI (cf. state_management.md).
library;

import 'values/roles.dart';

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

/// Détail du calcul de crédit projeté après une opération refusée (S16) :
/// « Versements / Imputations / Remboursements → Crédit obtenu ».
class CreditProjete {
  const CreditProjete({
    required this.versements,
    required this.imputations,
    required this.remboursements,
  });

  final int versements;
  final int imputations;
  final int remboursements;

  int get credit => versements - imputations - remboursements;
}

/// Opération refusée car le crédit famille deviendrait négatif (D29).
class InsufficientCreditError extends DomainError {
  const InsufficientCreditError(super.message, {this.plafond, this.projete});

  /// Crédit disponible au moment du refus, si connu.
  final int? plafond;

  /// Décomposition affichée par la feuille de refus guidé (S16).
  final CreditProjete? projete;
}

/// Connexion refusée (5.2) : PIN faux ou aucun utilisateur ne correspond.
/// Message volontairement vague — ne dit jamais si l'utilisateur existe.
class PinIncorrectError extends DomainError {
  const PinIncorrectError(super.message);
}

/// Commande refusée car le rôle de l'auteur est insuffisant (5.2).
class RoleInsuffisantError extends DomainError {
  const RoleInsuffisantError(super.message, {required this.attendu});

  final RoleUtilisateur attendu;
}

/// PIN déjà choisi par un autre utilisateur (5.2) : le login adresse une
/// personne par son PIN seul (S27), deux PIN identiques seraient ambigus.
class PinDejaPrisError extends DomainError {
  const PinDejaPrisError(super.message);
}

/// Inscription refusée dans une session **clôturée** (6.6, R5/D1bis) : le
/// chemin recommandé est la reconduction, le message le dit. Une session
/// active dont le terme est dépassé n'est PAS refusée (arbitrage 26/12 :
/// « active tant que non clôturée »).
class SessionTermineeError extends DomainError {
  const SessionTermineeError(super.message);
}

/// Entrée refusée (6.7, E4) : la date saisie est antérieure au **début de la
/// session** (chemin création de famille). Le message nomme la borne ;
/// l'inscription en session est gardée plus strictement (règle 38 : fenêtre).
class EntreeAvantSessionError extends ValidationError {
  const EntreeAvantSessionError(super.message);
}

/// Inscription refusée (règle 38, D43) : la date saisie est **hors de la
/// fenêtre** [début, fin] de la session — y compris pour une session finie
/// non clôturée, qui reste bornée par ses deux dates. Le message les nomme.
class EntreeHorsFenetreError extends ValidationError {
  const EntreeHorsFenetreError(super.message);
}

/// Réentrée refusée (6.7) : le mois demandé est **déjà porté** par une autre
/// période de la même personne dans la même famille — la tête serait comptée
/// deux fois ce mois-là. Le message nomme le mois en conflit.
class ReentreeChevauchementError extends DomainError {
  const ReentreeChevauchementError(super.message);
}
