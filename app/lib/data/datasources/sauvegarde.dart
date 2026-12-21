import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/repositories/savegarde.dart';
import 'database.dart';

/// Sauvegarde sur le fichier SQLite unique de l'app (A25).
///
/// Export : `VACUUM INTO` — SQLite produit lui-même un instantané cohérent,
/// compatible avec des écritures en cours. Copier le fichier `.db` à chaud
/// est la faute classique : WAL non rejoué, fichier inutilisable.
///
/// Restauration : `database.close()` (SQLite fait son checkpoint à la
/// fermeture propre), remplacement du fichier cible fourni, suppression des
/// fichiers annexes (`-wal`/`-shm`) qui décrivent l'ancienne base. La cible
/// est un paramètre : cette couche ne connaît pas path_provider.
class SavegardeDrift implements Savegarde {
  SavegardeDrift(this._db);

  final AppDatabase _db;

  @override
  Future<File> exporter({
    required Directory repertoire,
    required DateTime date,
  }) async {
    final nom = 'cotisation-${_dateJour(date)}.db';
    final cible = File(p.join(repertoire.path, nom));
    if (await cible.exists()) await cible.delete();
    await _db.customStatement('VACUUM INTO ?', [cible.path]);
    return cible;
  }

  @override
  Future<void> restaurer(String cheminSource, String cheminCible) async {
    final source = File(cheminSource);
    if (!await source.exists()) {
      throw const FileSystemException(
        'Sauvegarde introuvable',
        "choisissez un fichier .db exporté depuis l'app",
      );
    }
    await _db.close();
    await source.copy(cheminCible);
    for (final annexe in const ['-wal', '-shm']) {
      final f = File('$cheminCible$annexe');
      if (await f.exists()) await f.delete();
    }
  }

  /// Horodatage de la dernière exportation : une préférence, pas une donnée
  /// métier (une perte n'abîme aucun compte). Après la première lecture
  /// réussie, tout est en mémoire : les flux UI ne restent jamais pendus sur
  /// un plugin. Statique : une seule app, une seule base — l'horodatage
  /// survit ainsi volontairement à une restauration (le fichier restauré
  /// vient d'un export récent, ce n'est pas un oubli).
  static int? _derniereExport;
  static bool _dejaLu = false;

  @override
  Future<int?> derniereExport() async {
    final connue = _derniereExport;
    if (connue != null || _dejaLu) return connue;
    try {
      final prefs = await SharedPreferences.getInstance();
      final brut = prefs.getString(_cleExport);
      _derniereExport = brut == null ? null : int.tryParse(brut);
      _dejaLu = true;
    } on Object {
      // Plugin absent (tests hors binding) : l'app continue sans horodatage.
      // Pas de `_dejaLu` ici : si le plugin ne répond jamais (fake-async
      // sans mock), la prochaine lecture réessaiera au lieu de figer l'app.
    }
    return _derniereExport;
  }

  @override
  Future<void> marquerExport(DateTime instant) async {
    final ms = instant.millisecondsSinceEpoch;
    _derniereExport = ms;
    _dejaLu = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cleExport, '$ms');
    } on Object {
      // Perte bénigne : au pire le rappel hebdo sonnera plus tôt.
    }
  }

  static const _cleExport = 'derniere_export_ms';

  static String _dateJour(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
