import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/bareme.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Bareme janvier({Montant? m}) => Bareme.creer(
    sessionId: 1,
    montant: m ?? Montant.positif(10),
    dateDebut: DateTime(2026, 1, 1),
  );

  group('Bareme — entité versionnée (D9)', () {
    test('création : actif, sans dateFin, 1er de mois exigé', () {
      final b = janvier();
      expect(b.actif, isTrue);
      expect(b.dateFin, isNull);
      expect(
        () => Bareme.creer(
          sessionId: 1,
          montant: Montant.positif(10),
          dateDebut: DateTime(2026, 1, 2),
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('sappliqueAu : borné par dateFin inclusive', () {
      final b = janvier().clore(dateFin: DateTime(2026, 2, 28));
      expect(b.sappliqueAu(DateTime(2025, 12, 1)), isFalse);
      expect(b.sappliqueAu(DateTime(2026, 1, 1)), isTrue);
      expect(b.sappliqueAu(DateTime(2026, 2, 28)), isTrue);
      expect(b.sappliqueAu(DateTime(2026, 3, 1)), isFalse);
    });

    test('clore : seul changement admis, montant conservé, id conservé', () {
      final b = janvier();
      final clos = b.clore(dateFin: DateTime(2026, 2, 28));
      expect(clos.actif, isFalse);
      expect(clos.montant, b.montant);
      expect(clos.dateDebut, b.dateDebut);
    });

    test('clore deux fois → transition illégale', () {
      final clos = janvier().clore(dateFin: DateTime(2026, 2, 28));
      expect(
        () => clos.clore(dateFin: DateTime(2026, 5, 31)),
        throwsA(isA<IllegalTransitionError>()),
      );
    });

    test('clore avec dateFin <= dateDebut → refus', () {
      expect(
        () => janvier().clore(dateFin: DateTime(2025, 12, 31)),
        throwsA(isA<ValidationError>()),
      );
    });

    test('copyWith : id/montant/dateDebut sur place, reste fiddèle sinon', () {
      final b = janvier();
      final c = b.copyWith(id: 9, montant: Montant.positif(12));
      expect(c.id, 9);
      expect(c.montant.value, 12);
      expect(c.dateDebut, b.dateDebut);
      expect(c.dateFin, isNull);
      expect(c.actif, isTrue);
    });
  });
}
