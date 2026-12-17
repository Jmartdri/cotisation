import '../values/montant.dart';
import '../values/statuts.dart';

/// Lettrage automatique d'un versement sur une obligation (README §2, D1/D11).
/// Créée par le FIFO uniquement ; jamais modifiée après création.
class Imputation {
  const Imputation({
    required this.id,
    required this.versementId,
    required this.obligationId,
    required this.montant,
    required this.seqFifo,
    required this.date,
    required this.statut,
  });

  static Imputation creer({
    required int versementId,
    required int obligationId,
    required Montant montant,
    required int seqFifo,
    required DateTime date,
  }) {
    return Imputation(
      id: null,
      versementId: versementId,
      obligationId: obligationId,
      montant: montant,
      seqFifo: seqFifo,
      date: date,
      statut: StatutImputation.valide,
    );
  }

  final int? id;
  final int versementId;
  final int obligationId;
  final Montant montant;

  /// Rang du lettrage dans la chronologie du versement (traçabilité FIFO).
  final int seqFifo;
  final DateTime date;
  final StatutImputation statut;

  bool get estValide => statut == StatutImputation.valide;

  /// Contre-passation / rejou : la ligne reste, statut annulee (D28).
  Imputation annuler() => Imputation(
    id: id,
    versementId: versementId,
    obligationId: obligationId,
    montant: montant,
    seqFifo: seqFifo,
    date: date,
    statut: StatutImputation.annulee,
  );
}
