import '../models/obligation_mensuelle.dart';

/// Port de persistance des obligations (créé par la tâche 3.1).
abstract interface class ObligationRepository {
  /// Obligation **non annulée** pour ce couple adhésion × mois — garde
  /// d'**idempotence** de l'automate (la base la protège aussi, index
  /// `ux_obligation_non_annulee`). Une obligation annulée (4.3) peut donc être
  /// remplacée par une nouvelle.
  Future<ObligationMensuelle?> parAdhesionEtMois(
    int adhesionCotisationId,
    int sessionMoisId,
  );

  Future<int> inserer(ObligationMensuelle obligation);
}

/// Ce que l'ouverture d'un mois a produit, par famille.
class ObligationCreee {
  const ObligationCreee({required this.familleId, required this.obligation});

  final int familleId;
  final ObligationMensuelle obligation;
}

/// Résultat d'une exécution de l'automate (§4.3) : deux exécutions = un effet,
/// `moisOuverts` vide = il n'y avait rien à faire.
class ResultatOuverture {
  const ResultatOuverture({
    required this.moisOuverts,
    required this.obligations,
    this.moisSansTarif = const [],
  });

  /// `(sessionId, 1er du mois)` de chaque mois passé à `ouvert`.
  final List<(int, DateTime)> moisOuverts;
  final List<ObligationCreee> obligations;

  /// 1ers de mois d'une session **active** que l'automate n'a pas pu ouvrir
  /// faute de **aucun** tarif sur la session (6.6, D3 : cas corrompu — la
  /// validation exige un tarif). Chronologiques ; l'accueil nomme le blocage
  /// au lieu de l'avaler (R9-c).
  final List<DateTime> moisSansTarif;

  bool get rienAFaire => moisOuverts.isEmpty;

  /// moisOuverts mais aucune tête à facturer (pas de famille, ou familles
  /// admises trop récemment pour compter ce mois). Distinguer de rienAFaire
  /// évite d'afficher « tout est à jour » quand le mois vient de s'ouvrir.
  bool get moisVides => moisOuverts.isNotEmpty && obligations.isEmpty;
}
