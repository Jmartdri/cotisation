import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../composition/providers.dart';
import 'caisse_controllers.dart' show repertoireExportProvider;

/// Dossier des fichiers de l'app (export de base S26, reçus, CSV) : dérivé
/// du dossier d'export unique, écrasé en test vers un dossier temporaire —
/// l'UI ne parle jamais à path_provider directement.
final repertoireFichiersProvider = Provider<Future<Directory>>(
  (ref) async => Directory(await ref.watch(repertoireExportProvider)),
);

/// Horodatage de la dernière exportation (millisecondes epoch, `null` =
/// jamais) : « Sauvegarde il y a N j » de S26, rappel hebdo de S01 (6.1).
/// Préférence locale — le contrôleur relit le port, jamais l'inverse.
class ControleurSauvegarde extends Notifier<int?> {
  @override
  int? build() => null;

  Future<void> charger() async {
    state = await ref.read(savegardeProvider).derniereExport();
  }

  Future<void> marquer(DateTime instant) async {
    await ref.read(savegardeProvider).marquerExport(instant);
    state = instant.millisecondsSinceEpoch;
  }
}

final controleurSauvegardeProvider =
    NotifierProvider<ControleurSauvegarde, int?>(ControleurSauvegarde.new);

/// Feuille de partage système (A24, S14/S17) : le fichier est d'abord écrit
/// par `Partage`, puis présenté ici. Seam écrasé en test — sous fake-async
/// le channel du plugin ne répond jamais.
final partagerFichierProvider =
    Provider<Future<void> Function(File fichier, String sujet)>((ref) {
      return (fichier, sujet) => SharePlus.instance.share(
        ShareParams(
          files: [XFile(fichier.path)],
          subject: sujet,
          text: fichier.uri.pathSegments.last,
        ),
      );
    });
