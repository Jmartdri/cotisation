import '../errors.dart';
import '../values/date_effects.dart';
import '../values/motifs.dart';
import '../values/montant.dart';
import '../values/statuts.dart';

/// Sortie d'argent au profit de la famille (README §2).
/// Rattaché à une **session + famille**, jamais à un mois/obligation/versement (D26).
/// Les décaissements d'autres motifs que remboursement sont **indépendants des
/// versements** (D29) : ils ne débitsent pas le crédit.
class Decaissement {
  const Decaissement({
    required this.id,
    required this.sessionId,
    required this.familleId,
    required this.montant,
    required this.motif,
    required this.date,
    required this.traitePar,
    required this.statut,
    this.remplaceId,
    this.note,
  });

  factory Decaissement.payer({
    required int sessionId,
    required int familleId,
    required Montant montant,
    required MotifDecaissement motif,
    required DateTime date,
    required int traitePar,
    int? remplaceId,
    String? note,
  }) {
    return Decaissement(
      id: null,
      sessionId: sessionId,
      familleId: familleId,
      montant: montant,
      motif: motif,
      date: dateOnly(date),
      traitePar: traitePar,
      statut: StatutEcriture.valide,
      remplaceId: remplaceId,
      note: note,
    );
  }

  final int? id;
  final int sessionId;
  final int familleId;
  final Montant montant;
  final MotifDecaissement motif;
  final DateTime date;
  final int traitePar;
  final StatutEcriture statut;

  /// C1 provisoire (a) : décaissement annulé que celui-ci remplace.
  final int? remplaceId;

  /// Note libre d'information (S18) — jamais un montant.
  final String? note;

  bool get estValide => statut == StatutEcriture.valide;

  /// Débite le crédit famille, donc plafonné (règles 22, 32).
  bool get debiteCredit => motif.debiteCredit;

  Decaissement annuler() {
    if (!estValide) {
      throw IllegalTransitionError('Décaissement déjà annulé.');
    }
    return Decaissement(
      id: id,
      sessionId: sessionId,
      familleId: familleId,
      montant: montant,
      motif: motif,
      date: date,
      traitePar: traitePar,
      statut: StatutEcriture.annule,
      remplaceId: remplaceId,
      note: note,
    );
  }
}

/// Membres bénéficiaires d'un décaissement — raison uniquement,
/// jamais clé de répartition (README §2).
class DecaissementBeneficiaire {
  const DecaissementBeneficiaire({
    required this.decaissementId,
    required this.personneId,
  });

  final int decaissementId;
  final int personneId;

  @override
  bool operator ==(Object other) =>
      other is DecaissementBeneficiaire &&
      other.decaissementId == decaissementId &&
      other.personneId == personneId;

  @override
  int get hashCode => Object.hash(decaissementId, personneId);
}
