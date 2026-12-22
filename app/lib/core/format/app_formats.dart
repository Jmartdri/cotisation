/// Formats d'affichage uniques de l'app. Les montants sont des **entiers**
/// (D27) : aucune décimale n'existe dans le système, jamais de `double`.
abstract final class AppFormats {
  /// Séparateur de milliers : espace insecable fine (1 250 Ar).
  static const String _millier = '\u00A0';

  /// `40 → « 40 Ar »`, `1250 → « 1 250 Ar »` (DoD 5.3).
  static String montant(int valeur) {
    final negatif = valeur < 0;
    final chiffres = valeur.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < chiffres.length; i++) {
      if (i > 0 && (chiffres.length - i) % 3 == 0) {
        buffer.write(_millier);
      }
      buffer.write(chiffres[i]);
    }
    return '${negatif ? '-' : ''}$buffer Ar';
  }

  /// `dd/MM/yyyy`.
  static String date(DateTime d) =>
      '${_deux(d.day)}/${_deux(d.month)}/${d.year}';

  /// « janvier 2026 » — pour les mois de l'échéancier.
  static String mois(DateTime d) => '${_mois[d.month - 1]} ${d.year}';

  /// « janvier » — le mois seul (les chips de liste portent déjà l'année
  /// ailleurs, marbre S08 « arrive le 1ᵉʳ avril »).
  static String moisSansAnnee(DateTime d) => _mois[d.month - 1];

  static String _deux(int v) => v.toString().padLeft(2, '0');

  static const List<String> _mois = [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ];
}
