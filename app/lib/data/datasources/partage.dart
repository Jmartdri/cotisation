import 'dart:io';

import 'package:path/path.dart' as p;

import '../../core/recu/recu_texte.dart';

/// Le partage (A24) : fabriquer un fichier **à partir de** ce que l'écran a
/// déjà sous les yeux. Ces fonctions sont des puristes lectrices — elles
/// écrivent un fichier et ne touchent jamais les comptes (aucun statement
/// d'écriture, vérifié en test).
abstract final class Partage {
  /// Reçu S14 en texte lisible : `recu-<n>.txt` dans [repertoire].
  static Future<File> formulerRecuDans(
    Directory repertoire, {
    required int numero,
    required String familleNom,
    required String payeurNom,
    required int montant,
    required DateTime date,
    required String? reference,
    required List<(String, int)> ventilation,
    required int credit,
  }) async {
    final texte = RecuTexte.formater(
      numero: numero,
      familleNom: familleNom,
      payeurNom: payeurNom,
      montant: montant,
      date: date,
      reference: reference,
      ventilation: ventilation,
      credit: credit,
    );
    final fichier = File(p.join(repertoire.path, 'recu-$numero.txt'));
    await fichier.writeAsString(texte);
    return fichier;
  }

  /// Export CSV d'une vue de caisse (A24) : exactement ce que l'écran
  /// affiche, avec le séparateur `;` et le décimal FR.
  static Future<File> formulerCsvDans(
    Directory repertoire, {
    required DateTime date,
    required List<String> entetes,
    required List<List<String>> lignes,
  }) async {
    final jour = _dateJour(date);
    final fichier = File(p.join(repertoire.path, 'caisse-$jour.csv'));
    final corps = [
      entetes,
      ...lignes,
    ].map((l) => l.map(_cellule).join(';')).join('\r\n');
    await fichier.writeAsString('$corps\r\n');
    return fichier;
  }

  /// Échappement CSV minimal : guillemets si la cellule contient le
  /// séparateur, un guillemet ou un retour ligne.
  static String _cellule(String v) =>
      v.contains(RegExp('[;"\n\r]')) ? '"${v.replaceAll('"', '""')}"' : v;

  static String _dateJour(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
