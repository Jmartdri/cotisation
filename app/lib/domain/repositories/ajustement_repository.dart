import '../models/ajustement_obligation.dart';
import '../values/statuts.dart';

/// L'obligation qu'on ajuste : lecture de `obligation_detail` + rattachements
/// (famille, **session de l'obligation** pour le remboursement — règle 26).
class ObligationAjustable {
  const ObligationAjustable({
    required this.id,
    required this.familleId,
    required this.sessionId,
    required this.montantDue,
    required this.totalAjustements,
    required this.montantPaye,
    required this.statut,
    this.totalLignes,
  });

  final int id;
  final int familleId;
  final int sessionId;
  final int montantDue;
  final int totalAjustements;
  final int montantPaye;
  final StatutObligation statut;

  /// 6.7 : Σ lignes actives (source du dû depuis la facture par personne) ;
  /// null = facture sans lignes lues, le dû figé sert de source.
  final int? totalLignes;

  /// Dû net : source du dû − Σ ajustements valides (jamais stocké, D34).
  int get duNet => (totalLignes ?? montantDue) - totalAjustements;
}

/// Lettre valide d'une obligation, dans l'ordre de reprise
/// (les plus récentes d'abord — règle 25).
class LettreObligation {
  const LettreObligation({
    required this.id,
    required this.versementId,
    required this.montant,
    required this.seqFifo,
    required this.date,
  });

  final int id;
  final int versementId;
  final int montant;
  final int seqFifo;
  final DateTime date;
}

/// Port des ajustements (tâche 4.3) : lecture de l'obligation ajustable,
/// écriture de l'ajustement et libération de l'excédent payé.
abstract interface class AjustementRepository {
  Future<ObligationAjustable?> obligationAjustable(int id);

  Future<List<LettreObligation>> lettresValidesDeObligation(int id);

  Future<int> insererAjustement(AjustementObligation ajustement);

  /// Le décaissement `rembourseCotisation` est créé après l'ajustement :
  /// le lien est posé dans la même transaction (règle 26).
  Future<void> lierDecaissement({
    required int ajustementId,
    required int decaissementId,
  });

  /// Contre-passation partielle : les lettres reprises passent `annulee`.
  Future<void> annulerLettres(List<int> lettreIds);

  /// Recréation du solde restant après annulation (règle 25).
  Future<void> insererLettre({
    required int versementId,
    required int obligationId,
    required int montant,
    required int seqFifo,
    required DateTime date,
  });

  /// `montant_paye` et statut recalculés après libération ou ajustement.
  Future<void> majObligation({
    required int obligationId,
    required int montantPaye,
    required StatutObligation statut,
  });

  Future<T> transaction<T>(Future<T> Function() action);
}
