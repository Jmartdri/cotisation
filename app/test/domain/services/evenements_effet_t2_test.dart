import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/adhesion_cotisation.dart';
import 'package:cotisation/domain/models/adhesion_famille.dart';
import 'package:cotisation/domain/models/famille.dart';
import 'package:cotisation/domain/models/personne.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/membership_service.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/periode_effet.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'famille_service_fakes.dart';

/// Contrat 6.7 T2 — dates d'effet explicites : l'effet est le mois de la date
/// saisie, inclusif dans les deux sens ; la réentrée ne peut pas chevaucher
/// une période déjà portée. Transfert : règle 39 (R12) — datable dans le
/// passé, planchers = entrée du membre et existence de la famille d'accueil.
void main() {
  late FakeFamilleRepository familles;
  late FakeSessionRepository sessions;
  late MembershipService service;

  final maintenant = DateTime(2026, 6, 15);

  /// Famille 10 active (2 têtes 20/21 dès le 01/01), famille 11 vide, session 1
  /// sans mois matériel (l'effet ne glisse donc jamais — règle 7 testée ailleurs).
  MembershipService setUpFamille() {
    familles = FakeFamilleRepository();
    familles.familles[10] = Famille(
      id: 10,
      nom: 'F',
      dateCreation: DateTime(2026, 1, 1),
      statut: StatutFamille.active,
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
      periode: PeriodeEffet(debutEffet: DateTime(2026, 1, 1)),
    ).copyWith(id: 20);
    familles.membres[21] = AdhesionFamille(
      id: null,
      personneId: 21,
      familleId: 10,
      debut: DateTime(2026, 1, 1),
      periode: PeriodeEffet(debutEffet: DateTime(2026, 1, 1)),
    ).copyWith(id: 21);
    familles.annuaire.addAll([
      Personne(id: 20, nom: 'N20'),
      Personne(id: 21, nom: 'N21'),
      Personne(id: 22, nom: 'N22'),
    ]);
    sessions = FakeSessionRepository(1, StatutSession.active);
    service = MembershipService(familles, sessions, horloge: () => maintenant);
    return service;
  }

  group('Effet = mois de la date saisie (règles 4-5 neuves)', () {
    test('famille inscrite le 15/07/2026 ⇒ cotisation et membres comptent dès '
        'juillet 2026', () async {
      final familleService = FamilleService(
        sessions = FakeSessionRepository(1, StatutSession.active),
        familles = FakeFamilleRepository(),
        horloge: () => DateTime(2026, 7, 15),
      );
      final creee = await familleService.creerFamille(
        nom: 'F',
        membres: const [],
        dateEntree: DateTime(2026, 7, 15),
      );
      expect(creee.adhesion.periode.debutEffet, DateTime(2026, 7, 1));

      final fondateur = await familleService.creerPersonne(nom: 'Vojo');
      final avecMembre = await familleService.creerFamille(
        nom: 'G',
        membres: [fondateur],
        dateEntree: DateTime(2026, 7, 15),
      );
      expect(avecMembre.adhesion.periode.debutEffet, DateTime(2026, 7, 1));
      final tete = familles.membres.values.single;
      expect(tete.compteAu(DateTime(2026, 7, 1)), isTrue);
      expect(tete.compteAu(DateTime(2026, 6, 1)), isFalse);
    });

    test(
      'membre ajouté le 15/03/2026 (dateRejoindre) ⇒ compte dès mars',
      () async {
        setUpFamille();
        final a = await service.ajouterMembre(
          familleId: 10,
          personneId: 22,
          dateRejoindre: DateTime(2026, 3, 15),
          auteur: 1,
          date: maintenant,
        );
        expect(a.periode.debutEffet, DateTime(2026, 3, 1));
        expect(a.compteAu(DateTime(2026, 2, 1)), isFalse);
        expect(a.compteAu(DateTime(2026, 3, 1)), isTrue);
      },
    );

    test('entrée 05/03 + sortie 25/03 ⇒ une tête en mars, plus rien en avril, '
        'motif retrait conservé (règle 9 abrogée)', () async {
      setUpFamille();
      final ajout = await service.ajouterMembre(
        familleId: 10,
        personneId: 22,
        dateRejoindre: DateTime(2026, 3, 5),
        auteur: 1,
        date: maintenant,
      );
      expect(await service.effectifAu(10, DateTime(2026, 3, 1)), 3);
      await service.retirerMembre(
        adhesionId: ajout.id!,
        motifFin: MotifFinAdhesion.retrait,
        dateReelle: DateTime(2026, 3, 25),
        auteur: 1,
        date: maintenant,
      );
      final soldee = familles.membres[ajout.id!]!;
      expect(soldee.motifFin, MotifFinAdhesion.retrait);
      expect(soldee.compteAu(DateTime(2026, 3, 1)), isTrue);
      expect(soldee.compteAu(DateTime(2026, 4, 1)), isFalse);
      expect(await service.effectifAu(10, DateTime(2026, 3, 1)), 3);
      expect(await service.effectifAu(10, DateTime(2026, 4, 1)), 2);
    });
  });

  group('Réentrée : pas de mois déjà porté par la même personne (6.7)', () {
    /// Rana sort le 20/04 → son ancien effet [01/01..04/01] compte avril.
    Future<void> sortieEnAvril() async {
      setUpFamille();
      await service.retirerMembre(
        adhesionId: 20,
        motifFin: MotifFinAdhesion.retrait,
        dateReelle: DateTime(2026, 4, 20),
        auteur: 1,
        date: maintenant,
      );
      expect(familles.membres[20]!.periode.finEffet, DateTime(2026, 4, 1));
    }

    test('réentrée en mars, mois déjà porté ⇒ refus nommant le mois', () async {
      await sortieEnAvril();
      await expectLater(
        service.ajouterMembre(
          familleId: 10,
          personneId: 20,
          dateRejoindre: DateTime(2026, 3, 10),
          auteur: 1,
          date: maintenant,
        ),
        throwsA(
          isA<ReentreeChevauchementError>().having(
            (e) => e.message,
            'message',
            allOf(contains('2026'), contains('mars')),
          ),
        ),
      );
      expect(familles.membres, hasLength(2));
    });

    test(
      'réentrée en mai, période close en avril ⇒ acceptée, sans trou ni doublon',
      () async {
        await sortieEnAvril();
        final reprise = await service.ajouterMembre(
          familleId: 10,
          personneId: 20,
          dateRejoindre: DateTime(2026, 5, 10),
          auteur: 1,
          date: maintenant,
        );
        expect(reprise.periode.debutEffet, DateTime(2026, 5, 1));
        // Avril n'est compté qu'une fois (par l'ancienne période), mai par la nouvelle.
        expect(await service.effectifAu(10, DateTime(2026, 4, 1)), 2);
        expect(await service.effectifAu(10, DateTime(2026, 5, 1)), 2);
      },
    );
  });

  group('Transfert daté — règle 39 (remplace l\'arbitrage 28/12)', () {
    test('transfert daté du mois passé ⇒ ACCEPTÉ, effet au mois de la date, '
        'F close au mois précédent (ni trou ni double tête)', () async {
      setUpFamille();
      final r = await service.transfererMembre(
        personneId: 20,
        familleDeId: 10,
        familleVersId: 11,
        dateReelle: DateTime(2026, 5, 20),
        auteur: 1,
        date: maintenant,
      );
      expect(r.debutChezG.periode.debutEffet, DateTime(2026, 5, 1));
      expect(r.finChezF.periode.finEffet, DateTime(2026, 4, 1));
      expect(await service.effectifAu(10, DateTime(2026, 5, 1)), 1);
      expect(await service.effectifAu(11, DateTime(2026, 5, 1)), 1);
      expect(await service.effectifAu(10, DateTime(2026, 4, 1)), 2);
    });

    test('transfert antérieur à l\'entrée du membre ⇒ refus nommé (plancher '
        'règle 39), rien écrit', () async {
      setUpFamille();
      await expectLater(
        service.transfererMembre(
          personneId: 20,
          familleDeId: 10,
          familleVersId: 11,
          dateReelle: DateTime(2025, 12, 20),
          auteur: 1,
          date: maintenant,
        ),
        throwsA(
          isA<ValidationError>().having(
            (e) => e.message,
            'message',
            contains('01/01/2026'),
          ),
        ),
      );
      expect(familles.membres[20]!.estEnCours, isTrue);
    });

    test(
      'horloge en mars : transfert 10/03 ⇒ une tête en mars seulement chez G',
      () async {
        setUpFamille();
        service = MembershipService(
          familles,
          sessions,
          horloge: () => DateTime(2026, 3, 10),
        );
        final r = await service.transfererMembre(
          personneId: 20,
          familleDeId: 10,
          familleVersId: 11,
          dateReelle: DateTime(2026, 3, 10),
          auteur: 1,
          date: DateTime(2026, 3, 10),
        );
        expect(r.finChezF.periode.finEffet, DateTime(2026, 2, 1));
        expect(r.debutChezG.periode.debutEffet, DateTime(2026, 3, 1));
        // F ne compte plus la personne en mars ; oui en février.
        expect(await service.effectifAu(10, DateTime(2026, 2, 1)), 2);
        expect(await service.effectifAu(10, DateTime(2026, 3, 1)), 1);
        expect(await service.effectifAu(11, DateTime(2026, 3, 1)), 1);
      },
    );
  });
}
