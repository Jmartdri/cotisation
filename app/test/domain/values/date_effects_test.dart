import 'package:cotisation/domain/values/date_effects.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('moisSuivant — règle du mois d\'effet (D30, O2 option a)', () {
    test('31/01/2026 → 01/02/2026', () {
      expect(moisSuivant(DateTime(2026, 1, 31)), DateTime(2026, 2, 1));
    });

    test('décembre → janvier de l\'année suivante', () {
      expect(moisSuivant(DateTime(2026, 12, 15)), DateTime(2027, 1, 1));
    });

    test('événement daté du 1er → mois suivant quand même (O2 pending)', () {
      expect(moisSuivant(DateTime(2026, 3, 1)), DateTime(2026, 4, 1));
    });

    test('année bissextile', () {
      expect(moisSuivant(DateTime(2024, 1, 31)), DateTime(2024, 2, 1));
      expect(moisSuivant(DateTime(2024, 2, 29)), DateTime(2024, 3, 1));
    });

    test('premierDuMois normalise (ignore l\'heure)', () {
      expect(
        premierDuMois(DateTime(2026, 5, 17, 14, 30)),
        DateTime(2026, 5, 1),
      );
    });

    test('écart de mois en mois inclus', () {
      expect(ecartMois(DateTime(2026, 1, 1), DateTime(2026, 12, 31)), 12);
      expect(ecartMois(DateTime(2026, 1, 1), DateTime(2026, 1, 31)), 1);
      expect(ecartMois(DateTime(2026, 6, 1), DateTime(2027, 5, 31)), 12);
    });
  });

  group('estPremierDuMois — validateur strict (suivi 6.1)', () {
    test('minuit pile un 1er : accepté', () {
      expect(estPremierDuMois(DateTime(2026, 3, 1)), isTrue);
      expect(estPremierDuMois(DateTime(2026, 12, 1)), isTrue);
    });

    test('1er avec heure refusé', () {
      expect(estPremierDuMois(DateTime(2026, 3, 1, 8)), isFalse);
    });

    test('1er avec minutes, secondes ou nonantes refusé', () {
      expect(estPremierDuMois(DateTime(2026, 3, 1, 0, 1)), isFalse);
      expect(estPremierDuMois(DateTime(2026, 3, 1, 0, 0, 1)), isFalse);
      expect(estPremierDuMois(DateTime(2026, 3, 1, 0, 0, 0, 1)), isFalse);
      expect(estPremierDuMois(DateTime(2026, 3, 1, 0, 0, 0, 0, 1)), isFalse);
    });

    test('jour autre que 1er refusé (comportement existant)', () {
      expect(estPremierDuMois(DateTime(2026, 3, 2)), isFalse);
    });
  });

  group('periodesChevauchent', () {
    test(
      'frontière partagée [01/01..01/02] et [01/02..) : chevauchement '
      '(convention inclusive 6.7 — le mois de fin compte des deux côtés)',
      () {
        expect(
          periodesChevauchent(
            DateTime(2026, 1, 1),
            DateTime(2026, 2, 1),
            DateTime(2026, 2, 1),
            null,
          ),
          isTrue,
        );
      },
    );

    test(
      'mois distincts [01/01..01/01] et [02/01..) : pas de chevauchement',
      () {
        expect(
          periodesChevauchent(
            DateTime(2026, 1, 1),
            DateTime(2026, 1, 1),
            DateTime(2026, 2, 1),
            null,
          ),
          isFalse,
        );
      },
    );

    test('un jour de recoupement suffit (-bornes mensuelles ici-)', () {
      expect(
        periodesChevauchent(
          DateTime(2026, 1, 1),
          DateTime(2026, 3, 1),
          DateTime(2026, 2, 1),
          null,
        ),
        isTrue,
      );
    });

    test('période ouverte = chevauche tout le futur', () {
      expect(
        periodesChevauchent(
          DateTime(2026, 1, 1),
          null,
          DateTime(2030, 1, 1),
          null,
        ),
        isTrue,
      );
    });
  });
}
