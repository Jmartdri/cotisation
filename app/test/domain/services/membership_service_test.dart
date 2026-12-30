import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/adhesion_cotisation.dart';
import 'package:cotisation/domain/models/adhesion_famille.dart';
import 'package:cotisation/domain/models/famille.dart';
import 'package:cotisation/domain/models/journal_audit.dart';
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

/// Date de la commande (l'écriture se trace à cette date, engagement M1) —
/// l'horloge du service est à l'identique.
final _maintenant = DateTime(2026, 6, 15);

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
    test(
      'entree 15/03 -> effet 01/03, compte des mars (règle 5 neuve 6.7)',
      () async {
        setUpFamille();
        final a = await service.ajouterMembre(
          familleId: 10,
          personneId: 22,
          dateRejoindre: DateTime(2026, 3, 15),
          auteur: 1,
          date: _maintenant,
        );
        expect(a.periode.debutEffet, DateTime(2026, 3, 1));
        expect(a.compteAu(DateTime(2026, 2, 1)), isFalse);
        expect(a.compteAu(DateTime(2026, 3, 1)), isTrue);
      },
    );

    test('double adhesion active d\'une meme personne -> refus', () async {
      setUpFamille();
      await expectLater(
        service.ajouterMembre(
          familleId: 11,
          personneId: 20,
          dateRejoindre: DateTime(2026, 3, 15),
          auteur: 1,
          date: _maintenant,
        ),
        throwsA(isA<OverlapError>()),
      );
      expect(familles.membres.length, 2);
    });

    test('famille sortie -> erreur explicite O3, rien n\'est ecrit', () async {
      setUpFamille(statutFamille: StatutFamille.sortie);
      await expectLater(
        service.ajouterMembre(
          familleId: 10,
          personneId: 22,
          auteur: 1,
          date: _maintenant,
        ),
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
          dateRejoindre: DateTime(2026, 1, 15),
          auteur: 1,
          date: _maintenant,
        );
        // T10 (arbitrage terrain 29/12, utilisateur) : une date EXPLICITE est
        // une saisie d'histoire — effet au 1er du mois saisi, jamais glissé
        // (la glissade inventait un futur que l'aperçu ne promettait pas).
        // La regle 7 ne vaut plus que pour l'ajout SANS date (defaut : aujourd'hui).
        expect(a.periode.debutEffet, DateTime(2026, 1, 1));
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
        auteur: 1,
        date: _maintenant,
      );
      expect(r.familleSortie, isFalse);
      final a = familles.membres[20]!;
      // Convention 6.7 : finEffet = 1er du mois de sortie, inclusif — janvier
      // est le dernier mois compté.
      expect(a.periode.finEffet, DateTime(2026, 1, 1));
      expect(a.compteAu(DateTime(2026, 1, 1)), isTrue);
      expect(a.compteAu(DateTime(2026, 2, 1)), isFalse);
    });

    test(
      'entree 05/03 + sortie 25/03 -> une tete en mars (règle 9 abrogée 6.7)',
      () async {
        setUpFamille();
        final entree = await service.ajouterMembre(
          familleId: 10,
          personneId: 22,
          dateRejoindre: DateTime(2026, 3, 5),
          auteur: 1,
          date: _maintenant,
        );
        await service.retirerMembre(
          adhesionId: entree.id!,
          motifFin: MotifFinAdhesion.retrait,
          dateReelle: DateTime(2026, 3, 25),
          auteur: 1,
          date: _maintenant,
        );
        final a = familles.membres[entree.id!]!;
        expect(a.periode.finEffet, a.periode.debutEffet);
        expect(a.compteAu(DateTime(2026, 3, 1)), isTrue);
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
        auteur: 1,
        date: _maintenant,
      );
      final r = await service.retirerMembre(
        adhesionId: 21,
        motifFin: MotifFinAdhesion.retrait,
        dateReelle: DateTime(2026, 1, 25),
        auteur: 1,
        date: _maintenant,
      );
      expect(r.familleSortie, isTrue);
      expect(r.creditEnAttente, isTrue);
      expect(familles.familles[10]!.statut, StatutFamille.sortie);
      final ac = familles.adhesions[1]!;
      expect(ac.statutAdhesion, StatutAdhesionCotisation.sortieFamille);
      // 6.7 : le mois de sortie compte — janvier est le dernier mois couvert.
      expect(ac.periode.finEffet, DateTime(2026, 1, 1));
      expect(ac.dateFin, DateTime(2026, 1, 25));
    });
  });

  group('TransferMember (regle 8, exemple 5.2)', () {
    test(
      'transfert au pr\u00e9sent 15/06 : juin chez G, F compte jusqu\u2019en mai '
      'inclus, zero ecriture argent (r\u00e8gle 8 neuve 6.7)',
      () async {
        setUpFamille();
        final r = await service.transfererMembre(
          personneId: 20,
          familleDeId: 10,
          familleVersId: 11,
          dateReelle: DateTime(2026, 6, 15),
          auteur: 1,
          date: _maintenant,
        );
        // Arbitrage 28/12 : le mois du transfert est pay\u00e9 par G ; la borne
        // pr\u00e9sent ou avenir (6.7) interdit toute date de mois pass\u00e9.
        expect(r.finChezF.periode.finEffet, DateTime(2026, 5, 1));
        expect(r.debutChezG.periode.debutEffet, DateTime(2026, 6, 1));
        expect(r.finChezF.motifFin, MotifFinAdhesion.transfert);
        // F\u2019est born\u00e9 \u00e0 mai, G d\u00e9marre \u00e0 juin \u2014 ni trou, ni double.
        final chezF = familles.membres[r.finChezF.id!]!;
        final chezG = familles.membres[r.debutChezG.id!]!;
        expect(chezF.compteAu(DateTime(2026, 5, 1)), isTrue);
        expect(chezF.compteAu(DateTime(2026, 6, 1)), isFalse);
        expect(chezG.compteAu(DateTime(2026, 5, 1)), isFalse);
        expect(chezG.compteAu(DateTime(2026, 6, 1)), isTrue);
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
          auteur: 1,
          date: _maintenant,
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
        auteur: 1,
        date: _maintenant,
      );
      await service.transfererMembre(
        personneId: 20,
        familleDeId: 10,
        familleVersId: 11,
        dateReelle: DateTime(2026, 6, 15),
        auteur: 1,
        date: _maintenant,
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
            auteur: 1,
            date: _maintenant,
          ),
          throwsA(isA<ValidationError>()),
        );
        await expectLater(
          service.transfererMembre(
            personneId: 20,
            familleDeId: 10,
            familleVersId: 10,
            auteur: 1,
            date: _maintenant,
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
        // 20 et 21 : effet des 01/01 ; 22 ajouté le 15/03 → effet 01/03 (6.7).
        await service.ajouterMembre(
          familleId: 10,
          personneId: 22,
          dateRejoindre: DateTime(2026, 3, 15),
          auteur: 1,
          date: _maintenant,
        );
        expect(await service.effectifAu(10, DateTime(2026, 2, 1)), 2);
        expect(await service.effectifAu(10, DateTime(2026, 3, 1)), 3);
      },
    );

    test(
      'objets inconnus -> erreurs claires; watchMembresActifs emet',
      () async {
        setUpFamille();
        await expectLater(
          service.ajouterMembre(
            familleId: 999,
            personneId: 22,
            auteur: 1,
            date: _maintenant,
          ),
          throwsA(isA<ValidationError>()),
        );
        await expectLater(
          service.ajouterMembre(
            familleId: 10,
            personneId: 99,
            auteur: 1,
            date: _maintenant,
          ),
          throwsA(isA<ValidationError>()),
        );
        await expectLater(
          service.retirerMembre(
            adhesionId: 999,
            motifFin: MotifFinAdhesion.retrait,
            auteur: 1,
            date: _maintenant,
          ),
          throwsA(isA<ValidationError>()),
        );
        expect(await service.watchMembresActifs(10).first, hasLength(2));
      },
    );
  });

  group('Trace journal des mouvements (engagement M1, règle 31)', () {
    test(
      'ajouter : ligne Adhesion création, résumé avec effet, auteur et date',
      () async {
        setUpFamille();
        await service.ajouterMembre(
          familleId: 10,
          personneId: 22,
          dateRejoindre: DateTime(2026, 3, 15),
          auteur: 7,
          date: _maintenant,
        );
        final ligne = familles.journal.singleWhere(
          (j) => j.objet == 'Adhesion',
        );
        expect(ligne.operation, OperationAudit.creation);
        expect(ligne.motif, 'N22 rejoint F (effet mars 2026)');
        expect(ligne.auteur, 7);
        expect(ligne.date, _maintenant); // normalisée au jour civil
      },
    );

    test(
      'retirer : ligne Adhesion modification, motif et effet dans le résumé',
      () async {
        setUpFamille();
        await service.retirerMembre(
          adhesionId: 20,
          motifFin: MotifFinAdhesion.retrait,
          dateReelle: DateTime(2026, 1, 20),
          auteur: 3,
          date: _maintenant,
        );
        final ligne = familles.journal.singleWhere(
          (j) => j.objet == 'Adhesion',
        );
        expect(ligne.objetId, 20);
        expect(ligne.operation, OperationAudit.modification);
        expect(ligne.motif, 'N20 quitte F (motif retrait, effet janvier 2026)');
        expect(ligne.auteur, 3);
      },
    );

    test('transférer : UNE seule ligne (l\'événement est unique)', () async {
      setUpFamille();
      await service.transfererMembre(
        personneId: 20,
        familleDeId: 10,
        familleVersId: 11,
        dateReelle: DateTime(2026, 6, 15),
        auteur: 1,
        date: _maintenant,
      );
      final ligne = familles.journal.single;
      expect(ligne.objet, 'Adhesion');
      expect(ligne.motif, 'N20 transféré de F vers G (effet juin 2026)');
    });

    test('dernier membre : la ligne adhesion s\'ajoute à la ligne famille '
        '(objets distincts, §4.6 intact — pas de double traçage)', () async {
      setUpFamille();
      await service.retirerMembre(
        adhesionId: 20,
        motifFin: MotifFinAdhesion.retrait,
        dateReelle: DateTime(2026, 1, 20),
        auteur: 1,
        date: _maintenant,
      );
      await service.retirerMembre(
        adhesionId: 21,
        motifFin: MotifFinAdhesion.retrait,
        dateReelle: DateTime(2026, 1, 25),
        auteur: 1,
        date: _maintenant,
      );
      expect(
        familles.journal.where((j) => j.objet == 'Adhesion'),
        hasLength(2),
      );
      final famille = familles.journal
          .where((j) => j.objet == 'Famille')
          .single;
      expect(famille.motif, contains('§4.6'));
    });

    test('crash après le point d\'audit : ni adhesion en base, ni ligne '
        '(l\'audit vit dans la transaction, engagement M1)', () async {
      setUpFamille();
      familles.lacherApresJournaliser = true;
      await expectLater(
        service.ajouterMembre(
          familleId: 10,
          personneId: 22,
          dateRejoindre: DateTime(2026, 3, 15),
          auteur: 1,
          date: _maintenant,
        ),
        throwsA(isA<StateError>()),
      );
      expect(familles.membres, hasLength(2));
      expect(familles.journal, isEmpty);
    });
  });
}
