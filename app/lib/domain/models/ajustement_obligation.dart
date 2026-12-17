import '../errors.dart';
import '../values/date_effects.dart';
import '../values/montant.dart';
import '../values/statuts.dart';

/// Réduction tracée du dû d'une obligation (README §2, D34).
/// Seul mécanisme de régularisation (règle 7) ET de remboursement de
/// cotisation (règle 26). Jamais modifié après création.
class AjustementObligation {
  const AjustementObligation({
    required this.id,
    required this.obligationId,
    required this.montant,
    required this.motif,
    required this.date,
    required this.auteur,
    this.decaissementId,
    required this.statut,
  });

  /// [decaissementId] renseigné seulement quand l'ajustement fait partie d'un
  /// remboursement de cotisation ; vide pour une simple régularisation.
  factory AjustementObligation.regulariser({
    required int obligationId,
    required Montant montant,
    required String motif,
    required DateTime date,
    required int auteur,
    int? decaissementId,
  }) {
    if (motif.trim().isEmpty) {
      throw ValidationError(
        'Le motif de l\'ajustement est obligatoire (règle 25).',
      );
    }
    return AjustementObligation(
      id: null,
      obligationId: obligationId,
      montant: montant,
      motif: motif.trim(),
      date: dateOnly(date),
      auteur: auteur,
      decaissementId: decaissementId,
      statut: StatutEcriture.valide,
    );
  }

  final int? id;
  final int obligationId;
  final Montant montant;
  final String motif;
  final DateTime date;
  final int auteur;

  /// Lien vers le décaissement `rembourse_cotisation` lié, le cas échéant.
  final int? decaissementId;
  final StatutEcriture statut;

  bool get estValide => statut == StatutEcriture.valide;

  /// Annulé avec son décaissement lié (règle 31).
  AjustementObligation annuler() {
    if (!estValide) {
      throw IllegalTransitionError('Ajustement déjà annulé.');
    }
    return AjustementObligation(
      id: id,
      obligationId: obligationId,
      montant: montant,
      motif: motif,
      date: date,
      auteur: auteur,
      decaissementId: decaissementId,
      statut: StatutEcriture.annule,
    );
  }
}
