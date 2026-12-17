import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/obligation_mensuelle.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ObligationMensuelle janvier() => ObligationMensuelle.facturer(
    adhesionCotisationId: 1,
    sessionMoisId: 1,
    baremeId: 1,
    effectif: 4,
    montantBareme: Montant.positif(10),
  );

  group('ObligationMensuelle (dû figé, dû net par ajustement)', () {
    test('ouverture : 4 membres × 10 Ar → dû 40, en_attente', () {
      final o = janvier();
      expect(o.montantDue, Montant.positif(40));
      expect(o.montantDuNet, Montant.positif(40));
      expect(o.statut, StatutObligation.enAttente);
    });

    test('paiement total → solde ; partiel → partiel', () {
      final o = janvier();
      final partiel = o.avecPaiement(Montant.positif(25));
      expect(partiel.statut, StatutObligation.partiel);
      expect(partiel.resteDu, Montant.positif(15));
      expect(
        partiel.avecPaiement(Montant.positif(15)).statut,
        StatutObligation.solde,
      );
    });

    test('paiement > dû net → refus (règle 20)', () {
      expect(
        () => janvier().avecPaiement(Montant.positif(41)),
        throwsA(isA<ValidationError>()),
      );
    });

    test(
      'ajustement à la baisse : dû net recalcule, dû d\'origine intact (D34)',
      () {
        final o = janvier().avecAjustement(Montant.positif(15));
        expect(
          o.montantDue,
          Montant.positif(40),
          reason: 'montant_due jamais modifié',
        );
        expect(o.montantDuNet, Montant.positif(25));
        expect(o.statut, StatutObligation.enAttente);
      },
    );

    test('ajustement > dû net → refus (règle 25)', () {
      expect(
        () => janvier().avecAjustement(Montant.positif(41)),
        throwsA(isA<ValidationError>()),
      );
    });

    test('ajustement = dû net → annulee ; plus de paiement possible', () {
      final o = janvier().avecAjustement(Montant.positif(40));
      expect(o.statut, StatutObligation.annulee);
      expect(o.montantDuNet.isZero, isTrue);
      expect(
        () => o.avecPaiement(Montant.positif(1)),
        throwsA(isA<IllegalTransitionError>()),
      );
    });

    test(
      'excédent payé libéré : paiement 40 puis ajustement 15 → solde, net 25 (§5.3)',
      () {
        final payee = janvier().avecPaiement(Montant.positif(40));
        final ajustee = payee.avecAjustement(Montant.positif(15));
        expect(ajustee.montantDuNet, Montant.positif(25));
        expect(
          ajustee.statut,
          StatutObligation.solde,
          reason: 'payé 40 ≥ net 25 → solde',
        );
        // L'excédent (15) est libéré vers le crédit — géré par le service 4.3.
        expect(ajustee.montantPaye - ajustee.montantDuNet, Montant.positif(15));
      },
    );
  });
}
