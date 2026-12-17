import '../errors.dart';
import '../values/date_effects.dart';
import '../values/montant.dart';
import '../values/statuts.dart';

/// Entrée d'argent en caisse (README §2). Écriture **jamais modifiée** :
/// on annule (contre-passation) et on ressaisit via [remplaceId] (D28).
/// Le sens du lien `remplace_id` est le choix provisoire du point **C1**
/// (option a : la nouvelle écriture pointe l'ancienne qu'elle remplace).
class Versement {
  const Versement({
    required this.id,
    required this.familleId,
    required this.payeurPersonneId,
    required this.montant,
    required this.date,
    this.transactionRef,
    required this.encaissePar,
    required this.statut,
    this.remplaceId,
  });

  factory Versement.encaisser({
    required int familleId,
    required int payeurPersonneId,
    required Montant montant,
    required DateTime date,
    String? transactionRef,
    required int encaissePar,
    int? remplaceId,
  }) {
    return Versement(
      id: null,
      familleId: familleId,
      payeurPersonneId: payeurPersonneId,
      montant: montant,
      date: dateOnly(date),
      transactionRef: transactionRef,
      encaissePar: encaissePar,
      statut: StatutEcriture.valide,
      remplaceId: remplaceId,
    );
  }

  final int? id;
  final int familleId;
  final int payeurPersonneId;
  final Montant montant;
  final DateTime date;
  final String? transactionRef;

  /// Référence Utilisateur (O5, tâche 5.2) — plus de texte libre.
  final int encaissePar;
  final StatutEcriture statut;

  /// C1 provisoire (a) : versement annulé que celui-ci remplace.
  final int? remplaceId;

  bool get estValide => statut == StatutEcriture.valide;

  /// Contre-passation : la ligne reste, le statut change seulement (D28).
  Versement annuler() {
    if (!estValide) {
      throw IllegalTransitionError('Versement déjà annulé.');
    }
    return Versement(
      id: id,
      familleId: familleId,
      payeurPersonneId: payeurPersonneId,
      montant: montant,
      date: date,
      transactionRef: transactionRef,
      encaissePar: encaissePar,
      statut: StatutEcriture.annule,
      remplaceId: remplaceId,
    );
  }
}
