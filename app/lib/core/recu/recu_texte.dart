import '../format/app_formats.dart';

/// Le reçu que l'on **partage** (A24) : un fichier texte lisible, jamais une
/// capture ni un PDF. La mise en forme est une fonction pure de ce que l'écran
/// a déjà sous les yeux — elle n'écrira jamais en base.
abstract final class RecuTexte {
  static String formater({
    required int numero,
    required String familleNom,
    required String payeurNom,
    required int montant,
    required DateTime date,
    required String? reference,
    required List<(String, int)> ventilation,
    required int credit,
  }) {
    final lignes = <String>[
      'Reçu n° $numero',
      'Famille : $familleNom',
      'Payeur : $payeurNom',
      'Montant : ${AppFormats.montant(montant)}',
      'Date : ${AppFormats.date(date)}',
      if (reference != null && reference.trim().isNotEmpty)
        'Référence : ${reference.trim()}',
      if (ventilation.isNotEmpty) ...[
        'Ventilation :',
        for (final (mois, part) in ventilation)
          '  $mois : ${AppFormats.montant(part)}',
      ],
      'Crédit restant : ${AppFormats.montant(credit)}',
      'Document généré localement, aucune écriture comptable : le crédit '
          'famille reste ${AppFormats.montant(credit)}.',
    ];
    return lignes.join('\n');
  }
}
