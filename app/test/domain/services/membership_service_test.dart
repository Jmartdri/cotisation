import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/adhesion_cotisation.dart';
import 'package:cotisation/domain/models/adhesion_famille.dart';
import 'package:cotisation/domain/models/famille.dart';
import 'package:cotisation/domain/models/personne.dart';
import 'package:cotisation/domain/models/session_mois.dart';
import 'package:cotisation/domain/services/membership_service.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/periode_effet.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'famille_service_fakes.dart';

SessionMois _mois(int annee, int numero, StatutSessionMois statut) =>
    SessionMois(
      id: annee * 100 + numero,
      sessionId: 1,
      sequence: numero,
      mois: MoisCalendaire.fromNumero(numero),
      debut: DateTime(annee, numero),
      fin: DateTime(annee, numero + 1),
      statut: statut,
    );

Personne _personne(int id) => Personne(id: id, nom: 'N$id');

/// Effet des membres fondateurs : dès le 1er janvier de la session.
final _effetFamille = DateTime(2026, 1, 1);

void main() {
  late FakeFamilleRepository familles;
  late MembershipService service;

  /// Famille 10 active, adhésion session 1 (2026, 12 mois), 2 membres (20/21)
  /// inscrits avec la famille → effet dès le 01/01 (règle 4).
  void setUpFamille({
    StatutFamille statutFamille = StatutFamille.active,
    List<SessionMois> mois = const [],
  }) {
    familles = FakeFamilleRepository();
    familles.familles[10] = Famille(
      id: 10,
      nom: 'F',
      dateCreation: DateTime(2026, 1, 1),
      statut: statutFamille,
    );
    familles.familles[11] = Famille(
      id: 11,
      nom: 'G',
      dateCreation: DateTime(2026, 1, 1),
      statut: StatutFamille.active,
    );
    familles.adhesions[1] = AdhesionCotisation.inscrire(
      familleId: 10,
      sessionId: 1,
      dateDebut: DateTime(2026, 1, 1),
      debutEffet: DateTime(2026, 1, 1),
    ).copyWith(id: 1);
    familles.membres[20] = AdhesionFamille(
      id: null,
      personneId: 20,
      familleId: 10,
      debut: DateTime(2026, 1, 1),
      periode: PeriodeEffet(debutEffet: _effetFamille),
    ).copyWith(id: 20);
    familles.membres[21] = AdhesionFamille(
      id: null,
      personneId: 21,
      familleId: 10,
      debut: DateTime(2026, 1, 1),
      periode: PeriodeEffet(debutEffet: _effetFamille),
    ).copyWith(id: 21);
    familles.annuaire.addAll([_personne(20), _personne(21), _personne(22)]);
    final sessions = FakeSessionRepository(1, StatutSession.active, mois: mois);
    service = MembershipService(
      familles,
      sessions,
      horloge: () => DateTime(2026, 6, 15),
    );
  }

  group('AddMember (regle 5)', () {
    test('entree 15/03 -> effet 01/04, compte des avril uniquement', () async {
      setUpFamille();
      final a = await service.ajouterMembre(
        familleId: 10,
        personneId: 22,
        dateReelle: DateTime(2026, 3, 15),
      );
      expect(a.periode.debutEffet, DateTime(2026, 4, 1));
      expect(a.compteAu(DateTime(2026, 3, 1)), isFalse);
      expect(a.compteAu(DateTime(2026, 4, 1)), isTrue);
    });

    test('double adhesion active d\'une meme personne -> refus', () async {
      setUpFamille();
      await expectLater(
        service.ajouterMembre(
          familleId: 11,
          personneId: 20,
          dateReelle: DateTime(2026, 3, 15),
        ),
        throwsA(isA<OverlapError>()),
      );
      expect(familles.membres.length, 2);
    });

    test('famille sortie -> erreur explicite O3, rien n\'est ecrit', () async {
      setUpFamille(statutFamille: StatutFamille.sortie);
      await expectLater(
        service.ajouterMembre(familleId: 10, personneId: 22),
        throwsA(
          isA<IllegalTransitionError>().having(
            (e) => e.message,
            'message',
            contains('O3'),
          ),
        ),
      );
    });

    test(
      'regle 7 : effet saisi apres ouverture -> 1er mois non ouvert',
      () async {
        // Evenement du 15/01 alors que janv. ET fevr. sont deja ouverts.
        setUpFamille(
          mois: [
            _mois(2026, 1, StatutSessionMois.ouvert),
            _mois(2026, 2, StatutSessionMois.ouvert),
            _mois(2026, 3, StatutSessionMois.aVenir),
          ],
        );
        final a = await service.ajouterMembre(
          familleId: 10,
          personneId: 22,
          dateReelle: DateTime(2026, 1, 15),
        );
        // max(01/02, 01/03) = 01/03 — aucun mois ouvert n'est reecrit.
        expect(a.periode.debutEffet, DateTime(2026, 3, 1));
        expect(a.debut, DateTime(2026, 1, 15));
      },
    );
  });

  group('RemoveMember (regle 6)', () {
    test('sortie 20/01 -> compte encore en janvier, plus en fevrier', () async {
      setUpFamille();
      final r = await service.retirerMembre(
        adhesionId: 20,
        motifFin: MotifFinAdhesion.retrait,
        dateReelle: DateTime(2026, 1, 20),
      );
      expect(r.familleSortie, isFalse);
      final a = familles.membres[20]!;
      expect(a.periode.finEffet, DateTime(2026, 2, 1));
      expect(a.compteAu(DateTime(2026, 1, 1)), isTrue);
      expect(a.compteAu(DateTime(2026, 2, 1)), isFalse);
    });

    test(
      'entree 05/03 + sortie 25/03 -> n\'a jamais compte (regle 9)',
      () async {
        setUpFamille();
        final entree = await service.ajouterMembre(
          familleId: 10,
          personneId: 22,
          dateReelle: DateTime(2026, 3, 5),
        );
        await service.retirerMembre(
          adhesionId: entree.id!,
          motifFin: MotifFinAdhesion.retrait,
          dateReelle: DateTime(2026, 3, 25),
        );
        final a = familles.membres[entree.id!]!;
        expect(a.periode.finEffet, a.periode.debutEffet);
        expect(a.compteAu(DateTime(2026, 3, 1)), isFalse);
        expect(a.compteAu(DateTime(2026, 4, 1)), isFalse);
      },
    );

    test('depart du dernier membre -> famille sortie a la date d\'effet, '
        'credit en attente expose (4.6)', () async {
      setUpFamille();
      await service.retirerMembre(
        adhesionId: 20,
        motifFin: MotifFinAdhesion.retrait,
        dateReelle: DateTime(2026, 1, 20),
      );
      final r = await service.retirerMembre(
        adhesionId: 21,
        motifFin: MotifFinAdhesion.retrait,
        dateReelle: DateTime(2026, 1, 25),
      );
      expect(r.familleSortie, isTrue);
      expect(r.creditEnAttente, isTrue);
      expect(familles.familles[10]!.statut, StatutFamille.sortie);
      final ac = familles.adhesions[1]!;
      expect(ac.statutAdhesion, StatutAdhesionCotisation.sortieFamille);
      expect(ac.periode.finEffet, DateTime(2026, 2, 1));
      expect(ac.dateFin, DateTime(2026, 1, 25));
    });
  });

  group('TransferMember (regle 8, exemple 5.2)', () {
    test(
      'transfert 15/03 : fin F = debut G = 01/04, zero ecriture argent',
      () async {
        setUpFamille();
        final r = await service.transfererMembre(
          personneId: 20,
          familleDeId: 10,
          familleVersId: 11,
          dateReelle: DateTime(2026, 3, 15),
        );
        expect(r.finChezF.periode.finEffet, DateTime(2026, 4, 1));
        expect(r.debutChezG.periode.debutEffet, DateTime(2026, 4, 1));
        expect(r.finChezF.motifFin, MotifFinAdhesion.transfert);
        // Mars chez F, avril chez G — ni trou, ni double.
        final chezF = familles.membres[r.finChezF.id!]!;
        final chezG = familles.membres[r.debutChezG.id!]!;
        expect(chezF.compteAu(DateTime(2026, 3, 1)), isTrue);
        expect(chezF.compteAu(DateTime(2026, 4, 1)), isFalse);
        expect(chezG.compteAu(DateTime(2026, 3, 1)), isFalse);
        expect(chezG.compteAu(DateTime(2026, 4, 1)), isTrue);
        // Aucune ecriture financiere : la famille garde son adhesion intacte.
        expect(familles.adhesions[1]!.estActive, isTrue);
        expect(familles.adhesions.length, 1);
      },
    );

    test('la personne n\'est membre d\'aucune famille -> refus', () async {
      setUpFamille();
      await expectLater(
        service.transfererMembre(
          personneId: 22,
          familleDeId: 10,
          familleVersId: 11,
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('dernier membre transfere -> F sort, G reste active', () async {
      setUpFamille();
      await service.retirerMembre(
        adhesionId: 21,
        motifFin: MotifFinAdhesion.retrait,
        dateReelle: DateTime(2026, 2, 10),
      );
      await service.transfererMembre(
        personneId: 20,
        familleDeId: 10,
        familleVersId: 11,
        dateReelle: DateTime(2026, 3, 15),
      );
      expect(familles.familles[10]!.statut, StatutFamille.sortie);
      expect(familles.familles[11]!.statut, StatutFamille.active);
    });

    test(
      'transfert vers la famille ou la personne est deja membre -> refus',
      () async {
        setUpFamille();
        await expectLater(
          service.transfererMembre(
            personneId: 20,
            familleDeId: 11,
            familleVersId: 10,
          ),
          throwsA(isA<ValidationError>()),
        );
        await expectLater(
          service.transfererMembre(
            personneId: 20,
            familleDeId: 10,
            familleVersId: 10,
          ),
          throwsA(isA<ValidationError>()),
        );
      },
    );
  });

  group('Queries et gardes', () {
    test(
      'effectifAu compte les adherents dont l\'effet couvre le 1er (D2)',
      () async {
        setUpFamille();
        // 20 et 21 : effet des 01/01 ; 22 ajoute le 15/03 -> effet 01/04.
        await service.ajouterMembre(
          familleId: 10,
          personneId: 22,
          dateReelle: DateTime(2026, 3, 15),
        );
        expect(await service.effectifAu(10, DateTime(2026, 3, 1)), 2);
        expect(await service.effectifAu(10, DateTime(2026, 4, 1)), 3);
      },
    );

    test(
      'objets inconnus -> erreurs claires; watchMembresActifs emet',
      () async {
        setUpFamille();
        await expectLater(
          service.ajouterMembre(familleId: 999, personneId: 22),
          throwsA(isA<ValidationError>()),
        );
        await expectLater(
          service.ajouterMembre(familleId: 10, personneId: 99),
          throwsA(isA<ValidationError>()),
        );
        await expectLater(
          service.retirerMembre(
            adhesionId: 999,
            motifFin: MotifFinAdhesion.retrait,
          ),
          throwsA(isA<ValidationError>()),
        );
        expect(await service.watchMembresActifs(10).first, hasLength(2));
      },
    );
  });
}
