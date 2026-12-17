import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/adhesion_famille.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/periode_effet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PeriodeEffet', () {
    test('bornes non au 1er du mois → refus', () {
      expect(
        () => PeriodeEffet.valide(debutEffet: DateTime(2026, 3, 15)),
        throwsA(isA<ValidationError>()),
      );
      expect(
        () => PeriodeEffet.valide(
          debutEffet: DateTime(2026, 3, 1),
          finEffet: DateTime(2026, 4, 2),
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('finEffet exclusive : couvre debut, pas fin', () {
      final p = PeriodeEffet.valide(
        debutEffet: DateTime(2026, 1, 1),
        finEffet: DateTime(2026, 3, 1),
      );
      expect(p.couvre(DateTime(2026, 1, 1)), isTrue);
      expect(p.couvre(DateTime(2026, 2, 1)), isTrue);
      expect(p.couvre(DateTime(2026, 3, 1)), isFalse);
      expect(p.couvre(DateTime(2025, 12, 1)), isFalse);
    });

    test(
      'période vide (finEffet == debutEffet) ne couvre jamais (règle 9)',
      () {
        final p = PeriodeEffet.valide(
          debutEffet: DateTime(2026, 4, 1),
          finEffet: DateTime(2026, 4, 1),
        );
        expect(p.couvre(DateTime(2026, 4, 1)), isFalse);
        expect(p.couvre(DateTime(2026, 3, 1)), isFalse);
      },
    );

    test('clôturerA(20/01) → finEffet 01/02 (règle 6)', () {
      final p = PeriodeEffet.valide(debutEffet: DateTime(2026, 1, 1));
      expect(p.cloturerA(DateTime(2026, 1, 20)).finEffet, DateTime(2026, 2, 1));
    });
  });

  group('AdhesionFamille — moteur d\'effet', () {
    test('entrée le 15/03 → compte à partir du 01/04 uniquement (règle 5)', () {
      final a = AdhesionFamille.entree(
        personneId: 1,
        familleId: 1,
        debut: DateTime(2026, 3, 15),
      );
      expect(a.compteAu(DateTime(2026, 3, 1)), isFalse);
      expect(a.compteAu(DateTime(2026, 4, 1)), isTrue);
      expect(a.compteAu(DateTime(2026, 12, 1)), isTrue);
    });

    test(
      'sortie le 20/01 → compte encore en janvier, plus en février (règle 6)',
      () {
        final a =
            AdhesionFamille.entree(
              personneId: 1,
              familleId: 1,
              debut: DateTime(2025, 11, 3),
            ).cloturer(
              finReelle: DateTime(2026, 1, 20),
              motif: MotifFinAdhesion.retrait,
            );
        expect(a.compteAu(DateTime(2026, 1, 1)), isTrue);
        expect(a.compteAu(DateTime(2026, 2, 1)), isFalse);
        expect(a.motifFin, MotifFinAdhesion.retrait);
      },
    );

    test(
      'entrée 05/03 + sortie 25/03 (aucun 1er franchi) → n\'a jamais compté (règle 9)',
      () {
        final a =
            AdhesionFamille.entree(
              personneId: 1,
              familleId: 1,
              debut: DateTime(2026, 3, 5),
            ).cloturer(
              finReelle: DateTime(2026, 3, 25),
              motif: MotifFinAdhesion.retrait,
            );
        for (final m in [
          DateTime(2026, 2, 1),
          DateTime(2026, 3, 1),
          DateTime(2026, 4, 1),
        ]) {
          expect(a.compteAu(m), isFalse, reason: 'ne doit compter en $m');
        }
      },
    );

    test('adhésion déjà clôturée → refus de re-clôture', () {
      final a =
          AdhesionFamille.entree(
            personneId: 1,
            familleId: 1,
            debut: DateTime(2026, 1, 10),
          ).cloturer(
            finReelle: DateTime(2026, 2, 1),
            motif: MotifFinAdhesion.retrait,
          );
      expect(
        () => a.cloturer(
          finReelle: DateTime(2026, 3, 1),
          motif: MotifFinAdhesion.retrait,
        ),
        throwsA(isA<IllegalTransitionError>()),
      );
    });
  });
}
