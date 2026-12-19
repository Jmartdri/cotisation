import '../models/bareme.dart';

/// Port de persistance des barèmes versionnés (D9).
abstract interface class BaremeRepository {
  Future<int> inserer(Bareme bareme);

  /// Mise à jour d'un enregistrement existant — en pratique uniquement le
  /// montant/dateDebut **tant que la session est brouillon** (tâche 1.2).
  Future<void> maj(Bareme bareme);

  /// Passage de témoin atomique (D9) : l'ancien est borné + désactivé,
  /// le nouveau inséré actif. Les deux ou rien.
  Future<int> temoin({required Bareme ancien, required Bareme nouveau});

  Future<Bareme?> actif(int sessionId);

  /// Enregistrement dont la période couvre [premierDuMois] (consommé par 3.1).
  Future<Bareme?> appliquantAu(int sessionId, DateTime premierDuMois);

  /// Historique complet, dateDebut croissant.
  Future<List<Bareme>> historique(int sessionId);

  Stream<List<Bareme>> watchHistorique(int sessionId);

  /// Historique **utilisé** : enregistrements actifs ou ayant servi à
  /// facturer au moins un mois. Un barème abandonné sans effet (brouillon
  /// remplacé avant la première ouverture) n'a rien à afficher.
  Stream<List<Bareme>> watchHistoriqueUtilise(int sessionId);

  /// Obligations déjà facturées avec un barème de cette session (garde de la
  /// suppression de brouillon : un barème ayant servi ne disparaît jamais).
  Future<int> nbObligationsFacturees(int sessionId);
}
