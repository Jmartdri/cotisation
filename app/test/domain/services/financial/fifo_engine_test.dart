import 'package:cotisation/domain/services/financial/fifo_engine.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:flutter_test/flutter_test.dart';

Montant m(int v) => Montant.derive(v);

CibleFifo cible({
  required int id,
  required DateTime mois,
  required int duNet,
  int paye = 0,
  bool ouvert = true,
}) => CibleFifo(
  obligationId: id,
  moisDebut: mois,
  duNet: m(duNet),
  paye: m(paye),
  moisOuvert: ouvert,
);

/// Algorithme de lettrage **pur** (règles 16–19) : aucune base de données,
/// seulement des cibles et un montant disponible.
void main() {
  group('planFifo — un versement sur les cibles', () {
    test('§5.1 : 95 sur janvier 40 + février 30 → 40, 30, reliquat 25', () {
      final plan = planFifo(
        cibles: [
          cible(id: 1, mois: DateTime(2026, 1), duNet: 40),
          cible(id: 2, mois: DateTime(2026, 2), duNet: 30),
        ],
        disponible: m(95),
      );
      expect(plan.lettres.map((l) => l.montant.value), [40, 30]);
      expect(plan.lettres.map((l) => l.seqFifo), [1, 2]);
      expect(plan.lettres.map((l) => l.obligationId), [1, 2]);
      expect(plan.reliquat, m(25));
    });

    test(
      'règle 17 : ordre = mois le plus ancien d’abord, quel que soit l’ordre reçu',
      () {
        final plan = planFifo(
          cibles: [
            cible(id: 3, mois: DateTime(2026, 3), duNet: 30),
            cible(id: 1, mois: DateTime(2026, 1), duNet: 40),
            cible(id: 2, mois: DateTime(2026, 2), duNet: 30),
          ],
          disponible: m(50),
        );
        expect(plan.lettres.map((l) => l.obligationId), [1, 2]);
        expect(plan.lettres.map((l) => l.montant.value), [40, 10]);
      },
    );

    test('règle 16 : les mois non ouverts ne sont jamais lettrés', () {
      final plan = planFifo(
        cibles: [
          cible(id: 1, mois: DateTime(2026, 1), duNet: 40, ouvert: false),
        ],
        disponible: m(100),
      );
      expect(plan.lettres, isEmpty);
      expect(plan.reliquat, m(100));
    });

    test('les obligations déjà soldées (paye == dû net) sont ignorées', () {
      final plan = planFifo(
        cibles: [
          cible(id: 1, mois: DateTime(2026, 1), duNet: 40, paye: 40),
          cible(id: 2, mois: DateTime(2026, 2), duNet: 30),
        ],
        disponible: m(30),
      );
      expect(plan.lettres.map((l) => l.obligationId), [2]);
    });

    test(
      'règle 19 : min(disponible, dû net − payé) — partiel sans dépasser',
      () {
        final plan = planFifo(
          cibles: [cible(id: 1, mois: DateTime(2026, 1), duNet: 40, paye: 25)],
          disponible: m(20),
        );
        expect(plan.lettres.single.montant, m(15));
        expect(plan.reliquat, m(5));
      },
    );

    test('versement exact : reliquat nul, dernière lettre soldée', () {
      final plan = planFifo(
        cibles: [
          cible(id: 1, mois: DateTime(2026, 1), duNet: 40),
          cible(id: 2, mois: DateTime(2026, 2), duNet: 30),
        ],
        disponible: m(70),
      );
      expect(plan.lettres.map((l) => l.montant.value), [40, 30]);
      expect(plan.reliquat, Montant.zero);
    });

    test('aucune cible → tout est reliquat (crédit famille)', () {
      final plan = planFifo(cibles: const [], disponible: m(95));
      expect(plan.lettres, isEmpty);
      expect(plan.reliquat, m(95));
    });

    test('disponible nul → aucune lettre', () {
      final plan = planFifo(
        cibles: [cible(id: 1, mois: DateTime(2026, 1), duNet: 40)],
        disponible: Montant.zero,
      );
      expect(plan.lettres, isEmpty);
      expect(plan.reliquat, Montant.zero);
    });

    test(
      'seqDepart : la numérotation reprend après les lettres déjà posées',
      () {
        final plan = planFifo(
          cibles: [
            cible(id: 2, mois: DateTime(2026, 2), duNet: 30),
            cible(id: 3, mois: DateTime(2026, 3), duNet: 30),
          ],
          disponible: m(55),
          seqDepart: 2,
        );
        expect(plan.lettres.map((l) => l.seqFifo), [2, 3]);
      },
    );

    test('conservation : Σ lettres + reliquat == disponible', () {
      final plan = planFifo(
        cibles: [
          cible(id: 1, mois: DateTime(2026, 1), duNet: 40, paye: 10),
          cible(id: 2, mois: DateTime(2026, 2), duNet: 30, ouvert: false),
          cible(id: 3, mois: DateTime(2026, 3), duNet: 25),
        ],
        disponible: m(80),
      );
      final somme = plan.lettres.fold(0, (acc, l) => acc + l.montant.value);
      expect(somme + plan.reliquat.value, 80);
    });
  });

  group('lettrerFamille — plusieurs versements, les plus anciens d’abord', () {
    VersementFifo v({
      required int id,
      required DateTime date,
      required int restant,
      int seqCourant = 0,
    }) => VersementFifo(
      versementId: id,
      date: date,
      restant: m(restant),
      seqCourant: seqCourant,
    );

    test('V ancien épuisé d’abord, le suivant complète la même obligation', () {
      final r = lettrerFamille(
        versements: [
          v(id: 2, date: DateTime(2026, 1, 20), restant: 30),
          v(id: 1, date: DateTime(2026, 1, 12), restant: 40),
        ],
        cibles: [cible(id: 10, mois: DateTime(2026, 1), duNet: 60)],
      );
      expect(r.lettresParVersement[1]!.single.montant, m(40));
      expect(r.lettresParVersement[2]!.single.montant, m(20));
      expect(r.lettresParVersement[1]!.single.seqFifo, 1);
      expect(r.lettresParVersement[2]!.single.seqFifo, 1);
      expect(r.ciblesMaj.single.paye, m(60));
    });

    test('seqCourant : chaque versement reprend son propre compteur', () {
      final r = lettrerFamille(
        versements: [
          v(id: 1, date: DateTime(2026, 1, 12), restant: 55, seqCourant: 1),
        ],
        cibles: [
          cible(id: 10, mois: DateTime(2026, 2), duNet: 30),
          cible(id: 11, mois: DateTime(2026, 3), duNet: 30),
        ],
      );
      // §5.1 déclencheur b : février 30 (seq 2), mars 25 (seq 3).
      expect(r.lettresParVersement[1]!.map((l) => l.seqFifo), [2, 3]);
      expect(r.lettresParVersement[1]!.map((l) => l.montant.value), [30, 25]);
    });

    test('maximum : plus de crédit que de dû → toutes les cibles soldées', () {
      final r = lettrerFamille(
        versements: [v(id: 1, date: DateTime(2026, 1, 1), restant: 100)],
        cibles: [
          cible(id: 10, mois: DateTime(2026, 1), duNet: 40),
          cible(id: 11, mois: DateTime(2026, 2), duNet: 30),
        ],
      );
      expect(r.ciblesMaj.every((c) => c.resteDu.isZero), isTrue);
    });

    test('les cibles non ouvertes survivent intactes', () {
      final r = lettrerFamille(
        versements: [v(id: 1, date: DateTime(2026, 1, 1), restant: 100)],
        cibles: [
          cible(id: 10, mois: DateTime(2026, 1), duNet: 40),
          cible(id: 11, mois: DateTime(2026, 2), duNet: 30, ouvert: false),
        ],
      );
      final fevrier = r.ciblesMaj.firstWhere((c) => c.obligationId == 11);
      expect(fevrier.paye, Montant.zero);
    });
  });
}
