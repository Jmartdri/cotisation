import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Montant (D27 : entiers, jamais de flottant)', () {
    test('saisie strictement positive', () {
      expect(Montant.positif(1).value, 1);
      expect(() => Montant.positif(0), throwsA(isA<ValidationError>()));
      expect(() => Montant.positif(-5), throwsA(isA<ValidationError>()));
    });

    test('dérivé >= 0, jamais négatif (D29)', () {
      expect(Montant.derive(0).isZero, isTrue);
      expect(() => Montant.derive(-1), throwsA(isA<ValidationError>()));
    });

    test('soustraction plafonnée : le dérivé refusé ne peut être négatif', () {
      expect(Montant.positif(40) - Montant.positif(25), Montant.derive(15));
      expect(
        () => Montant.zero - Montant.positif(1),
        throwsA(isA<ValidationError>()),
      );
    });

    test('arithmétique et comparaison', () {
      expect(Montant.positif(40) + Montant.positif(30), Montant.positif(70));
      expect(Montant.positif(25) < Montant.positif(40), isTrue);
      expect(Montant.positif(40) >= Montant.positif(40), isTrue);
      expect(Montant.positif(10).compareTo(Montant.positif(20)), lessThan(0));
    });
  });
}
