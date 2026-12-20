import '../models/decaissement.dart';

/// Port des sorties de caisse (tâche 4.2) : écritures `Decaissement`,
/// bénéficiaires informatifs et défaites liées. Jamais d'UPDATE de montant.
abstract interface class DecaissementRepository {
  /// Écrit le décaissement et ses bénéficiaires dans une seule transaction.
  /// Retourne l'écriture munie de son id.
  Future<Decaissement> inserer(
    Decaissement decaissement, {
    List<int> beneficiaires = const [],
  });

  Future<Decaissement?> parId(int id);

  /// Contre-passation : statut `annule` seulement (D28), écriture conservée.
  Future<void> annulerEcriture(int id);

  /// Règle 31 : l'annulation d'un `rembourseCotisation` annule les
  /// ajustements liés (`decaissement_id`), qui repassent `annule`.
  Future<void> annulerAjustementsLiees(int decaissementId);

  /// Regroupe les écritures liées d'une même commande en une transaction.
  Future<T> transaction<T>(Future<T> Function() action);
}
