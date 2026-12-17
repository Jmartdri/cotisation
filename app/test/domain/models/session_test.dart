import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/session.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Session brouillon() => Session.brouillon(
    libelle: 'S1 2026',
    dateDebut: DateTime(2026, 1, 1),
    dateFin: DateTime(2026, 12, 31),
    nbMois: 12,
  );

  group('Session — cycle de vie (règle 1, §4.1)', () {
    test('création en brouillon', () {
      expect(brouillon().statut, StatutSession.brouillon);
    });

    test('nb_mois incohérent avec les dates → refus', () {
      expect(
        () => Session.brouillon(
          libelle: 'X',
          dateDebut: DateTime(2026, 1, 1),
          dateFin: DateTime(2026, 12, 31),
          nbMois: 10,
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('date_fin antérieure à date_debut → refus', () {
      expect(
        () => Session.brouillon(
          libelle: 'X',
          dateDebut: DateTime(2026, 12, 31),
          dateFin: DateTime(2026, 1, 1),
          nbMois: 12,
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('libellé vide → refus', () {
      expect(
        () => Session.brouillon(
          libelle: '   ',
          dateDebut: DateTime(2026, 1, 1),
          dateFin: DateTime(2026, 6, 30),
          nbMois: 6,
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('brouillon → active → cloturee', () {
      final s = brouillon().valider();
      expect(s.statut, StatutSession.active);
      expect(s.cloturer().statut, StatutSession.cloturee);
    });

    test('double validation → transition illégale', () {
      expect(
        () => brouillon().valider().valider(),
        throwsA(isA<IllegalTransitionError>()),
      );
    });

    test('clôture d\'un brouillon → refus', () {
      expect(
        () => brouillon().cloturer(),
        throwsA(isA<IllegalTransitionError>()),
      );
    });

    test(
      'modifier seulement le libellé conserve dates et nb_mois (règle 1)',
      () {
        final modifiee = brouillon().modifierBrouillon(libelle: 'Renommé');
        expect(modifiee.libelle, 'Renommé');
        expect(modifiee.dateDebut, DateTime(2026, 1, 1));
        expect(modifiee.dateFin, DateTime(2026, 12, 31));
        expect(modifiee.nbMois, 12);
        expect(modifiee.id, isNull);
      },
    );

    test('dates modifiables en brouillon seulement (règle 1)', () {
      final modifiee = brouillon().modifierBrouillon(
        nbMois: 6,
        dateFin: DateTime(2026, 6, 30),
      );
      expect(modifiee.nbMois, 6);

      expect(
        () => brouillon().valider().modifierBrouillon(libelle: 'triché'),
        throwsA(isA<IllegalTransitionError>()),
      );
    });
  });
}
