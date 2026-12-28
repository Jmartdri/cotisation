import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/adhesion_cotisation.dart';
import 'package:cotisation/domain/models/adhesion_famille.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/periode_effet.dart';
import 'package:cotisation/domain/values/statuts.dart';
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

    test('1er de mois avec heure → refus (validateur strict, suivi 6.1)', () {
      expect(
        () => PeriodeEffet.valide(debutEffet: DateTime(2026, 3, 1, 8)),
        throwsA(isA<ValidationError>()),
      );
      expect(
        () => PeriodeEffet.valide(
          debutEffet: DateTime(2026, 3, 1),
          finEffet: DateTime(2026, 4, 1, 8),
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test(
      'finEffet inclusive : couvre debut, fin et tout entre les deux (6.7)',
      () {
        final p = PeriodeEffet.valide(
          debutEffet: DateTime(2026, 1, 1),
          finEffet: DateTime(2026, 3, 1),
        );
        expect(p.couvre(DateTime(2026, 1, 1)), isTrue);
        expect(p.couvre(DateTime(2026, 2, 1)), isTrue);
        // Le mois de finEffet compte (règle 6 neuve) ; le suivant non.
        expect(p.couvre(DateTime(2026, 3, 1)), isTrue);
        expect(p.couvre(DateTime(2026, 4, 1)), isFalse);
        expect(p.couvre(DateTime(2025, 12, 1)), isFalse);
      },
    );

    test('période vide (finEffet == debutEffet) : compte CE mois-là seulement '
        '(règle 9 abrogée, 6.7)', () {
      final p = PeriodeEffet.valide(
        debutEffet: DateTime(2026, 4, 1),
        finEffet: DateTime(2026, 4, 1),
      );
      expect(p.couvre(DateTime(2026, 4, 1)), isTrue);
      expect(p.couvre(DateTime(2026, 3, 1)), isFalse);
      expect(p.couvre(DateTime(2026, 5, 1)), isFalse);
    });

    test(
      'clôturerA(20/01) → finEffet 01/01, janvier compte (règle 6 neuve)',
      () {
        final p = PeriodeEffet.valide(debutEffet: DateTime(2026, 1, 1));
        expect(
          p.cloturerA(DateTime(2026, 1, 20)).finEffet,
          DateTime(2026, 1, 1),
        );
      },
    );
  });

  group('AdhesionFamille — moteur d\'effet', () {
    test('entrée le 15/03 → compte dès le 01/03 (règle 5 neuve 6.7)', () {
      final a = AdhesionFamille.entree(
        personneId: 1,
        familleId: 1,
        debut: DateTime(2026, 3, 15),
      );
      expect(a.compteAu(DateTime(2026, 2, 1)), isFalse);
      expect(a.compteAu(DateTime(2026, 3, 1)), isTrue);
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

    test('entrée 05/03 + sortie 25/03 (aucun 1er franchi) → une tête en mars '
        '(règle 9 abrogée 6.7)', () {
      final a =
          AdhesionFamille.entree(
            personneId: 1,
            familleId: 1,
            debut: DateTime(2026, 3, 5),
          ).cloturer(
            finReelle: DateTime(2026, 3, 25),
            motif: MotifFinAdhesion.retrait,
          );
      expect(a.compteAu(DateTime(2026, 2, 1)), isFalse);
      expect(a.compteAu(DateTime(2026, 3, 1)), isTrue);
      expect(a.compteAu(DateTime(2026, 4, 1)), isFalse);
    });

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

    test('fin antérieure au debut → refus', () {
      final a = AdhesionFamille.entree(
        personneId: 1,
        familleId: 1,
        debut: DateTime(2026, 5, 10),
      );
      expect(
        () => a.cloturer(
          finReelle: DateTime(2026, 4, 1),
          motif: MotifFinAdhesion.retrait,
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('copyWith conserve tout et remplace seulement id', () {
      final a = AdhesionFamille.entree(
        personneId: 3,
        familleId: 4,
        debut: DateTime(2026, 1, 10),
      );
      final copie = a.copyWith(id: 9);
      expect(copie.id, 9);
      expect(a.copyWith().id, isNull);
      expect(copie.personneId, 3);
      expect(copie.familleId, 4);
      expect(copie.debut, a.debut);
      expect(copie.periode, a.periode);
    });
  });

  group('AdhesionCotisation - gardes et consult', () {
    test('planifiée commençant dans le passé → refus', () {
      expect(
        () => AdhesionCotisation.inscrire(
          familleId: 1,
          sessionId: 1,
          dateDebut: DateTime(2026, 6, 1),
          debutEffet: DateTime(2026, 5, 1),
          statut: StatutAdhesionCotisation.planifiee,
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('couvreLeMois suit la période d\'effet', () {
      final a = AdhesionCotisation.inscrire(
        familleId: 1,
        sessionId: 1,
        dateDebut: DateTime(2026, 1, 10),
        debutEffet: DateTime(2026, 1, 1),
      );
      expect(a.couvreLeMois(DateTime(2026, 1, 1)), isTrue);
      expect(a.couvreLeMois(DateTime(2025, 12, 1)), isFalse);
    });

    test('terminer une adhésion déjà terminée → refus', () {
      final a = AdhesionCotisation.inscrire(
        familleId: 1,
        sessionId: 1,
        dateDebut: DateTime(2026, 1, 10),
        debutEffet: DateTime(2026, 1, 1),
      ).terminer(StatutAdhesionCotisation.venueATerme);
      expect(
        () => a.terminer(StatutAdhesionCotisation.resilee),
        throwsA(isA<IllegalTransitionError>()),
      );
    });

    test('copyWith conserve tout et remplace seulement id', () {
      final a = AdhesionCotisation.inscrire(
        familleId: 2,
        sessionId: 3,
        dateDebut: DateTime(2026, 1, 10),
        debutEffet: DateTime(2026, 1, 1),
      );
      final copie = a.copyWith(id: 7);
      expect(copie.id, 7);
      expect(a.copyWith().id, isNull);
      expect(copie.familleId, 2);
      expect(copie.sessionId, 3);
      expect(copie.periode, a.periode);
      expect(copie.statutAdhesion, a.statutAdhesion);
    });
  });
}
