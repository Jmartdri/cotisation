import 'dart:math';

import 'package:cotisation/domain/services/financial/fifo_engine.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:flutter_test/flutter_test.dart';

/// Invariants des règles 14–20 vérifiés par balayage aléatoire :
/// 1000 Scenes (et plus si la machine suit), trois fixtures stables
/// (graines figées) pour que l'échec soit reproductible.
void main() {
  Scenarios tirage(int graine) => Scenarios(Random(graine));

  test(' invariant 1 : Σ lettres d’un versement ≤ son reste (1000 Scenes)', () {
    final s = tirage(20260101);
    for (var i = 0; i < 1000; i++) {
      final scene = s.tirer();
      final r = lettrerFamille(
        versements: scene.versements,
        cibles: scene.cibles,
      );
      for (final v in scene.versements) {
        final somme = (r.lettresParVersement[v.versementId] ?? []).fold(
          0,
          (a, l) => a + l.montant.value,
        );
        expect(somme, lessThanOrEqualTo(v.restant.value), reason: 'Scene n°$i');
      }
    }
  });

  test(
    ' invariant 2 : payé final ≤ dû net, jamais de décrue, jamais de saut sur mois fermé',
    () {
      final s = tirage(424242);
      for (var i = 0; i < 1000; i++) {
        final scene = s.tirer();
        final r = lettrerFamille(
          versements: scene.versements,
          cibles: scene.cibles,
        );
        expect(r.ciblesMaj.length, scene.cibles.length, reason: 'Scene n°$i');
        for (final apres in r.ciblesMaj) {
          final avant = scene.cibles.firstWhere(
            (c) => c.obligationId == apres.obligationId,
          );
          expect(apres.paye.value, lessThanOrEqualTo(apres.duNet.value));
          expect(
            apres.paye.value,
            greaterThanOrEqualTo(avant.paye.value),
            reason: 'un payé ne décroît jamais (n°$i)',
          );
          if (!avant.lettrable) {
            expect(apres.paye, avant.paye, reason: 'mois fermé touché (n°$i)');
          }
        }
      }
    },
  );

  test(
    ' invariant 3 : crédit restant ≥ 0 et Σ lettres + crédit = Σ versements',
    () {
      final s = tirage(13579);
      for (var i = 0; i < 1000; i++) {
        final scene = s.tirer();
        final r = lettrerFamille(
          versements: scene.versements,
          cibles: scene.cibles,
        );
        final totalVerse = scene.versements.fold(
          0,
          (a, v) => a + v.restant.value,
        );
        final totalLettres = r.lettresParVersement.values
            .expand((ls) => ls)
            .fold(0, (a, l) => a + l.montant.value);
        final credit = totalVerse - totalLettres;
        expect(
          credit,
          greaterThanOrEqualTo(0),
          reason: 'crédit négatif (n°$i)',
        );

        // FIFO maximal : on lettre tout ce qui est lettrable tant qu'il reste
        // du crédit — la dette ouverte non soldée implique crédit épuisé.
        final doitLettre = min(
          totalVerse,
          scene.cibles
              .where((c) => c.lettrable)
              .fold(0, (a, c) => a + c.resteDu.value),
        );
        expect(totalLettres, doitLettre, reason: 'lettrage non maximal (n°$i)');
      }
    },
  );

  test(' seq_fifo : contigu à partir du compteur de chaque versement', () {
    final s = tirage(987654);
    for (var i = 0; i < 1000; i++) {
      final scene = s.tirer();
      final r = lettrerFamille(
        versements: scene.versements,
        cibles: scene.cibles,
      );
      for (final v in scene.versements) {
        final ls = r.lettresParVersement[v.versementId] ?? [];
        expect(
          ls.map((l) => l.seqFifo).toList(),
          List.generate(ls.length, (k) => v.seqCourant + 1 + k),
          reason: 'seq discontinu (n°$i)',
        );
      }
    }
  });

  test(
    ' FIFO : une cible plus récente lettrée implique les anciennes soldées',
    () {
      final s = tirage(246810);
      for (var i = 0; i < 1000; i++) {
        final scene = s.tirer();
        final r = lettrerFamille(
          versements: scene.versements,
          cibles: scene.cibles,
        );
        final ouvertes = r.ciblesMaj.where((c) => c.moisOuvert).toList()
          ..sort((a, b) {
            final parMois = a.moisDebut.compareTo(b.moisDebut);
            return parMois != 0
                ? parMois
                : a.obligationId.compareTo(b.obligationId);
          });
        for (var k = 0; k < ouvertes.length - 1; k++) {
          if (ouvertes[k + 1].paye.value > _payeAvant(scene, ouvertes[k + 1])) {
            expect(
              ouvertes[k].resteDu.isZero,
              isTrue,
              reason: 'lettrage plus récent avant dette plus ancienne (n°$i)',
            );
          }
        }
      }
    },
  );
}

int _payeAvant(Scene scene, CibleFifo apres) => scene.cibles
    .firstWhere((c) => c.obligationId == apres.obligationId)
    .paye
    .value;

class Scenarios {
  Scenarios(this._rnd);
  final Random _rnd;

  Scene tirer() {
    final nVersements = _rnd.nextInt(6);
    final nCibles = _rnd.nextInt(8);
    // Deux mois maximum distincts pour forcer les collisions d'ordre.
    final mois = List.generate(
      nCibles,
      (_) => DateTime(2026, 1 + _rnd.nextInt(3), 1),
    )..sort();
    final cibles = [
      for (var i = 0; i < nCibles; i++) _cible(id: 10 + i, debut: mois[i]),
    ];
    final versements = [
      for (var i = 0; i < nVersements; i++)
        VersementFifo(
          versementId: 1 + i,
          date: DateTime(2026, 1, 1 + _rnd.nextInt(28)),
          restant: Montant.derive(_rnd.nextInt(201)),
          seqCourant: _rnd.nextInt(4),
        ),
    ];
    return Scene(versements: versements, cibles: cibles);
  }

  CibleFifo _cible({required int id, required DateTime debut}) {
    final duNet = 1 + _rnd.nextInt(100);
    return CibleFifo(
      obligationId: id,
      moisDebut: debut,
      duNet: Montant.derive(duNet),
      paye: Montant.derive(_rnd.nextInt(duNet + 1)),
      moisOuvert: _rnd.nextBool(),
    );
  }
}

class Scene {
  Scene({required this.versements, required this.cibles});
  final List<VersementFifo> versements;
  final List<CibleFifo> cibles;
}
