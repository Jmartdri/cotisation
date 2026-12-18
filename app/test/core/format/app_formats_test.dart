import 'package:cotisation/core/format/app_formats.dart';
import 'package:flutter_test/flutter_test.dart';

/// Espace fine insécable : le montant et son « Ar » ne se séparent jamais.
const String _es = '\u00A0';

void main() {
  group('AppFormats.montant — entiers + Ar (D27)', () {
    test('DoD 5.3 : 40 -> « 40 Ar », 1250 -> « 1 250 Ar »', () {
      expect(AppFormats.montant(40), '40 Ar');
      expect(AppFormats.montant(1250), '1${_es}250 Ar');
    });

    test('séparateur de milliers tous les 3 chiffres', () {
      expect(AppFormats.montant(999), '999 Ar');
      expect(AppFormats.montant(1000), '1${_es}000 Ar');
      expect(AppFormats.montant(1000000), '1${_es}000${_es}000 Ar');
      expect(AppFormats.montant(123456789), '123${_es}456${_es}789 Ar');
    });

    test('négatif et zéro', () {
      expect(AppFormats.montant(0), '0 Ar');
      expect(AppFormats.montant(-2500), '-2${_es}500 Ar');
    });
  });

  group('AppFormats.date — jj/mm/aaaa', () {
    test('forme française avec zéros', () {
      expect(AppFormats.date(DateTime(2026, 1, 5)), '05/01/2026');
      expect(AppFormats.date(DateTime(2026, 12, 31)), '31/12/2026');
    });
  });

  group('AppFormats.mois — nom de mois + année', () {
    test('mois en français', () {
      expect(AppFormats.mois(DateTime(2026, 1, 1)), 'janvier 2026');
      expect(AppFormats.mois(DateTime(2026, 12, 1)), 'décembre 2026');
    });
  });
}
