import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/services/auth/pin_hasher.dart';
import 'package:cotisation/domain/values/pin.dart';
import 'package:flutter_test/flutter_test.dart';

/// 5.2 — le PIN n'existe que pour être haché : validation stricte, aucune
/// fuite en clair (valeur, toString, enveloppe).
void main() {
  group('Pin', () {
    test('4 à 6 chiffres exactement', () {
      expect(Pin.saisi('1234').chiffres, '1234');
      expect(Pin.saisi('123456').chiffres, '123456');
      for (final invalide in ['123', '1234567', 'abcd', '12 34', '', '12a4']) {
        expect(
          () => Pin.saisi(invalide),
          throwsA(isA<ValidationError>()),
          reason: '« $invalide » n’est pas un PIN',
        );
      }
    });

    test('toString ne révèle jamais les chiffres', () {
      expect(Pin.saisi('4321').toString(), isNot(contains('4321')));
    });
  });

  group('PinHasher', () {
    // 500 itérations : les tests ne passent pas leur temps en crypto.
    final hasher = PinHasher(iterations: 500);

    test('enveloppe auto-descriptive, sans PIN en clair', () {
      final enveloppe = hasher.hacher(Pin.saisi('1234'));
      expect(enveloppe, startsWith(r'pbkdf2$sha256$500$'));
      expect(enveloppe.split(r'$'), hasLength(5));
      expect(enveloppe, isNot(contains('1234')));
    });

    test('deux hachages du même PIN diffèrent (sel aléatoire)', () {
      final pin = Pin.saisi('2468');
      expect(hasher.hacher(pin), isNot(hasher.hacher(pin)));
    });

    test('vérifie le bon PIN, refuse le mauvais', () {
      final enveloppe = hasher.hacher(Pin.saisi('1357'));
      expect(hasher.verifier(Pin.saisi('1357'), enveloppe), isTrue);
      expect(hasher.verifier(Pin.saisi('1358'), enveloppe), isFalse);
      expect(hasher.verifier(Pin.saisi('1357'), null), isFalse);
    });

    test('enveloppe mal formée = refus, jamais d’exception', () {
      for (final mauvaise in ['']) {
        expect(
          hasher.verifier(Pin.saisi('1234'), mauvaise),
          isFalse,
          reason: '« $mauvaise » n’est pas une enveloppe',
        );
      }
      expect(
        hasher.verifier(Pin.saisi('1234'), r'pbkdf2$sha256$X$a$b'),
        isFalse,
      );
      expect(hasher.verifier(Pin.saisi('1234'), r'sha256$un$deux'), isFalse);
    });

    test('le nombre d’itérations stocké fait foi à la vérification', () {
      final rapide = PinHasher(iterations: 100).hacher(Pin.saisi('9999'));
      // Vérifieur « coûteux » : doit retrouver le PIN grâce à l'enveloppe.
      expect(
        PinHasher(iterations: 100000).verifier(Pin.saisi('9999'), rapide),
        isTrue,
      );
    });
  });
}
