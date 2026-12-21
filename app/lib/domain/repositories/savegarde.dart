import 'dart:io';

/// Protéger le dossier (A25) : la base vit sur un seul téléphone, sans
/// export une perte d'appareil est une perte de tout (flux F10).
abstract interface class Savegarde {
  /// Instantané cohérent de la base, écrit dans [repertoire] sous le nom
  /// `cotisation-aaaa-mm-jj.db` ; retourne le fichier. Sûre **pendant des
  /// écritures** : jamais une copie du fichier ouvert.
  Future<File> exporter({
    required Directory repertoire,
    required DateTime date,
  });

  /// Millisecondes epoch de la dernière exportation connue, ou `null`.
  /// Alimente « Sauvegarde il y a N j » (S26) et le rappel hebdo (S01).
  /// C'est une simple horodatage : elle survit à une restauration
  /// volontaire (sinon on s'accuserait à tort d'un oubli de sauvegarde).
  Future<int?> derniereExport();

  Future<void> marquerExport(DateTime instant);

  /// Remplace la base courante ([cheminCible], le fichier que l'app ouvre)
  /// par le fichier [cheminSource]. Opération de maintenance, pas une
  /// écriture comptable : elle précède l'historique et n'entre pas dans
  /// l'audit. L'appelant redémarre le conteneur après.
  Future<void> restaurer(String cheminSource, String cheminCible);
}
