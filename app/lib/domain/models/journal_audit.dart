import '../errors.dart';

/// Trace de toute modification directe (README §2, D17, règle 31).
class JournalAudit {
  const JournalAudit({
    required this.id,
    required this.objet,
    required this.objetId,
    required this.operation,
    this.champ,
    this.valeurAvant,
    this.valeurApres,
    required this.auteur,
    required this.date,
    this.motif,
  });

  static JournalAudit tracer({
    required String objet,
    required int objetId,
    required OperationAudit operation,
    String? champ,
    String? valeurAvant,
    String? valeurApres,
    required int auteur,
    required DateTime date,
    String? motif,
  }) {
    if (champ != null && valeurAvant == valeurApres) {
      throw ValidationError(
        'Journalisation inutile : valeur inchangée ($champ).',
      );
    }
    return JournalAudit(
      id: null,
      objet: objet,
      objetId: objetId,
      operation: operation,
      champ: champ,
      valeurAvant: valeurAvant,
      valeurApres: valeurApres,
      auteur: auteur,
      date: date,
      motif: motif,
    );
  }

  final int? id;

  /// Nom de l'entité concernée (« Famille », « Session »…).
  final String objet;
  final int objetId;
  final OperationAudit operation;

  /// Champ touché (modification directe uniquement).
  final String? champ;
  final String? valeurAvant;
  final String? valeurApres;
  final int auteur;
  final DateTime date;
  final String? motif;
}

enum OperationAudit { creation, modification, annulation }
