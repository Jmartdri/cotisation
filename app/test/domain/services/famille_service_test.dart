import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'famille_service_fakes.dart';

DateTime _maintenant() => DateTime(2026, 1, 15);

void main() {
  late FakeSessionRepository sessions;
  late FakeFamilleRepository familles;
  late FamilleService service;

  setUp(() {
    sessions = FakeSessionRepository(1, StatutSession.active);
    familles = FakeFamilleRepository();
    service = FamilleService(sessions, familles, horloge: _maintenant);
  });

  Future<int> personne({required String nom, String? prenom}) =>
      service.creerPersonne(nom: nom, prenom: prenom);

  group('CreatePersonne — une Personne est indépendante', () {
    test('crée une personne et lui donne un identifiant', () async {
      final id = await personne(nom: 'Rakoto', prenom: 'Jean');
      expect(id, greaterThan(0));
      final trouvees = await service.searchPersonnes('Rakoto');
      expect(trouvees.map((p) => p.id), [id]);
      expect(trouvees.single.nomComplet, 'Jean Rakoto');
    });

    test('nom vide → refus', () {
      expect(
        () => service.creerPersonne(nom: '   '),
        throwsA(isA<ValidationError>()),
      );
    });

    test('une personne peut exister sans aucune adhésion (DoD)', () async {
      final id = await personne(nom: 'Solo');
      final membres = await familles.membresDeFamille(1);
      expect(membres, isEmpty);
      expect(familles.annuaire.single.id, id);
    });

    test(
      'searchPersonnes est insensible à la casse et cherche le prénom',
      () async {
        await personne(nom: 'RAKOTO', prenom: 'Marie');
        await personne(nom: 'Rasoa');

        expect(await service.searchPersonnes('rakoto'), hasLength(1));
        expect(await service.searchPersonnes('mar'), hasLength(1));
        expect(await service.searchPersonnes('ras'), hasLength(1));
      },
    );
  });

  group('CreateFamille — inscription à la session active', () {
    test('aucun membre initial → famille active sans effectif', () async {
      final f = await service.creerFamille(nom: 'Famille X', membres: const []);
      expect(f.famille.statut, StatutFamille.active);
      expect(familles.membres, isEmpty);
    });

    test('nom de famille vide → refus', () {
      expect(
        () => service.creerFamille(nom: ' ', membres: const []),
        throwsA(isA<ValidationError>()),
      );
    });

    test(
      'crée Famille + AdhesionCotisation + une AdhesionFamille par membre',
      () async {
        final jeanne = await personne(nom: 'Jeanne');
        final marie = await personne(nom: 'Marie');

        final f = await service.creerFamille(
          nom: 'Famille Y',
          membres: [jeanne, marie],
          dateEntree: DateTime(2026, 1, 10),
        );

        expect(familles.familles, hasLength(1));
        expect(familles.adhesions, hasLength(1));
        expect(familles.membres, hasLength(2));

        final adhesion = familles.adhesions.values.single;
        expect(adhesion.familleId, f.famille.id);
        expect(adhesion.sessionId, 1);
        expect(adhesion.estActive, isTrue);
        // 6.7 (règle 4 neuve) : l'effet court dès le 1ᵉʳ du mois de l'entrée.
        expect(adhesion.periode.debutEffet, DateTime(2026, 1, 1));
      },
    );

    test(
      'effet des membres dès le mois de l\'entrée (règle 5 neuve 6.7)',
      () async {
        final p = await personne(nom: 'Jean');
        await service.creerFamille(
          nom: 'F',
          membres: [p],
          dateEntree: DateTime(2026, 1, 10),
        );

        final membre = familles.membres.values.single;
        expect(membre.debut, DateTime(2026, 1, 10));
        expect(membre.compteAu(DateTime(2025, 12, 1)), isFalse);
        expect(membre.compteAu(DateTime(2026, 1, 1)), isTrue);
      },
    );

    test('la dateEntree doit être dans la session (règle 3)', () async {
      await expectLater(
        service.creerFamille(
          nom: 'F',
          membres: const [],
          dateEntree: DateTime(2025, 6, 1),
        ),
        throwsA(isA<ValidationError>()),
      );
      expect(familles.familles, isEmpty, reason: 'rien écrit si refus');
    });

    test('refus si aucune session active', () async {
      final brouillon = FakeSessionRepository(1, StatutSession.brouillon);
      final horsService = FamilleService(
        brouillon,
        familles,
        horloge: _maintenant,
      );
      await expectLater(
        horsService.creerFamille(nom: 'F', membres: const []),
        throwsA(isA<ValidationError>()),
      );
    });

    test('deuxième adhésion active même famille → refus (DoD, D10)', () async {
      final f = await service.creerFamille(nom: 'F', membres: const []);
      await expectLater(
        service.inscrireFamilleDansSession(
          familleId: f.famille.id!,
          sessionId: 1,
          dateEntree: DateTime(2026, 2, 1),
        ),
        throwsA(isA<OverlapError>()),
      );
    });

    test(
      'sessionId explicite pointant une session non active → refus',
      () async {
        final brouillon = FakeSessionRepository(5, StatutSession.brouillon);
        final horsService = FamilleService(
          brouillon,
          familles,
          horloge: _maintenant,
        );
        await expectLater(
          horsService.creerFamille(nom: 'F', membres: const [], sessionId: 5),
          throwsA(isA<ValidationError>()),
        );
      },
    );

    test(
      'inscrireFamilleDansSession sans adhésion active → succès (règle 4)',
      () async {
        final creee = await service.creerFamille(nom: 'F', membres: const []);
        // Sans adhésion active (on la retire du fake) : l'inscription aboutit.
        familles.adhesions.clear();
        final nouvelle = await service.inscrireFamilleDansSession(
          familleId: creee.famille.id!,
          sessionId: 1,
          dateEntree: DateTime(2026, 2, 1),
        );
        expect(nouvelle.estActive, isTrue);
        // 6.7 (règle 4 neuve) : entrée au 01/02 → effet au 01/02 — le mois de
        // l'entrée compte (l'ancienne règle 6.6 le faisait partir au mois suivant).
        expect(nouvelle.periode.debutEffet, DateTime(2026, 2, 1));
      },
    );
  });

  group('Renommage tracé (règle 31)', () {
    test('changerNomFamille journalise avant/après/auteur', () async {
      final f = await service.creerFamille(nom: 'Rakoto', membres: const []);
      await service.changerNomFamille(
        familleId: f.famille.id!,
        nouveauNom: 'Rasoa',
        auteur: 1,
        date: DateTime(2026, 3, 4),
      );

      expect(familles.familles[f.famille.id!]!.nom, 'Rasoa');
      final trace = familles.journal;
      expect(trace, hasLength(1));
      expect(trace.single.objet, 'Famille');
      expect(trace.single.objetId, f.famille.id);
      expect(trace.single.champ, 'nom');
      expect(trace.single.valeurAvant, 'Rakoto');
      expect(trace.single.valeurApres, 'Rasoa');
      expect(trace.single.auteur, 1);
    });

    test('renommage identique → aucune ligne de journal', () async {
      final f = await service.creerFamille(nom: 'Rakoto', membres: const []);
      await service.changerNomFamille(
        familleId: f.famille.id!,
        nouveauNom: 'Rakoto',
        auteur: 1,
        date: DateTime(2026, 3, 4),
      );
      expect(familles.journal, isEmpty);
    });

    test('nouveau nom vide → refus', () async {
      final f = await service.creerFamille(nom: 'Rakoto', membres: const []);
      await expectLater(
        service.changerNomFamille(
          familleId: f.famille.id!,
          nouveauNom: '  ',
          auteur: 1,
          date: DateTime(2026, 3, 4),
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('famille inconnue → erreur explicite', () async {
      await expectLater(
        service.changerNomFamille(
          familleId: 999,
          nouveauNom: 'X',
          auteur: 1,
          date: DateTime(2026, 3, 4),
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test(
      'changerNomPersonne journalise avant/après/auteur (règle 31)',
      () async {
        final id = await personne(nom: 'Rakoto', prenom: 'Jean');
        await service.changerNomPersonne(
          personneId: id,
          nouveauNom: 'Rasoa',
          nouveauPrenom: 'Marie',
          auteur: 1,
          date: DateTime(2026, 3, 4),
        );

        final trouvee = (await service.searchPersonnes('Rasoa')).single;
        expect(trouvee.nomComplet, 'Marie Rasoa');
        final traces = familles.journal.where((j) => j.objet == 'Personne');
        expect(traces, hasLength(2));
        expect(
          traces.map((j) => '${j.champ}:${j.valeurAvant}->${j.valeurApres}'),
          containsAll(['nom:Rakoto->Rasoa', 'prenom:Jean->Marie']),
        );
        expect(traces.every((j) => j.auteur == 1), isTrue);
      },
    );

    test('changerNomPersonne sans changement → aucune écriture', () async {
      final id = await personne(nom: 'Rakoto', prenom: 'Jean');
      await service.changerNomPersonne(
        personneId: id,
        nouveauNom: ' Rakoto ',
        nouveauPrenom: 'Jean',
        auteur: 1,
        date: DateTime(2026, 3, 4),
      );
      expect(familles.journal.where((j) => j.objet == 'Personne'), isEmpty);
    });

    test('changerNomPersonne nom vide → refus', () async {
      final id = await personne(nom: 'Rakoto');
      await expectLater(
        service.changerNomPersonne(
          personneId: id,
          nouveauNom: '  ',
          auteur: 1,
          date: DateTime(2026, 3, 4),
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('changerNomPersonne inconnue → erreur explicite', () async {
      await expectLater(
        service.changerNomPersonne(
          personneId: 999,
          nouveauNom: 'X',
          auteur: 1,
          date: DateTime(2026, 3, 4),
        ),
        throwsA(isA<ValidationError>()),
      );
    });
  });

  group('Coordonnées tracées (S24, règle 31)', () {
    test(
      'modifierCoordonnees écrit, relit et journalise avant/après/auteur',
      () async {
        final id = await personne(nom: 'Rakoto');
        final maj = await service.modifierCoordonnees(
          id,
          ' 0320000000 ',
          auteur: 1,
          date: DateTime(2026, 3, 4),
        );

        expect(maj.coordonnees, '0320000000', reason: 'valeur trimmed');
        expect((await familles.personneParId(id))!.coordonnees, '0320000000');
        final trace = familles.journal;
        expect(trace, hasLength(1));
        expect(trace.single.objet, 'Personne');
        expect(trace.single.objetId, id);
        expect(trace.single.champ, 'coordonnees');
        expect(
          trace.single.valeurAvant,
          isNull,
          reason: 'premier posage : rien avant',
        );
        expect(trace.single.valeurApres, '0320000000');
        expect(trace.single.auteur, 1);
      },
    );

    test(
      'changement de valeur : résumé « coordonnées : avant → après »',
      () async {
        final id = await personne(nom: 'Rakoto');
        await service.modifierCoordonnees(
          id,
          '0320000000',
          auteur: 1,
          date: DateTime(2026, 3, 4),
        );
        await service.modifierCoordonnees(
          id,
          '0340000000',
          auteur: 1,
          date: DateTime(2026, 3, 5),
        );

        final trace = familles.journal.last;
        expect(trace.champ, 'coordonnees');
        expect(trace.valeurAvant, '0320000000');
        expect(trace.valeurApres, '0340000000');
      },
    );

    test(
      'valeur inchangée → no-op silencieux (ni écriture, ni ligne)',
      () async {
        final id = await personne(nom: 'Rakoto');
        await service.modifierCoordonnees(
          id,
          '0320000000',
          auteur: 1,
          date: DateTime(2026, 3, 4),
        );
        familles.majCoordonneesAppels = 0;

        final maj = await service.modifierCoordonnees(
          id,
          ' 0320000000 ',
          auteur: 1,
          date: DateTime(2026, 3, 5),
        );
        expect(maj.coordonnees, '0320000000');
        expect(familles.journal, hasLength(1), reason: 'aucune nouvelle ligne');
        expect(familles.majCoordonneesAppels, 0, reason: 'aucune écriture');
      },
    );

    test('rien à rien (null → null) → aucune écriture', () async {
      final id = await personne(nom: 'Rakoto');
      await service.modifierCoordonnees(
        id,
        null,
        auteur: 1,
        date: DateTime(2026, 3, 4),
      );
      expect(familles.journal, isEmpty);
      expect(familles.majCoordonneesAppels, 0);
    });

    test('personne inconnue → erreur explicite', () async {
      await expectLater(
        service.modifierCoordonnees(
          999,
          'x',
          auteur: 1,
          date: DateTime(2026, 3, 4),
        ),
        throwsA(isA<ValidationError>()),
      );
    });
  });

  group('Consultation éternelle (D19, règle 30)', () {
    test('famille sortie reste consultable avec tout son historique', () async {
      final p = await personne(nom: 'Jean');
      final f = await service.creerFamille(
        nom: 'F',
        membres: [p],
        dateEntree: DateTime(2026, 1, 5),
      );
      await service.marquerFamilleSortie(f.famille.id!);

      final detail = await service.watchFamille(f.famille.id!).first;
      expect(detail.famille.statut, StatutFamille.sortie);
      expect(detail.adhesionsCotisation, hasLength(1));
      expect(detail.membres, hasLength(1));
      // Aucune suppression physique : la ligne est toujours là.
      expect(familles.familles, hasLength(1));
    });

    test(
      'motif transmis → porté par la ligne d\'audit (S12, règle 31)',
      () async {
        final f = await service.creerFamille(nom: 'F', membres: const []);
        await service.marquerFamilleSortie(f.famille.id!, motif: 'Décès');

        final ligne = familles.journal
            .where((l) => l.objet == 'Famille' && l.objetId == f.famille.id)
            .single;
        expect(ligne.champ, 'statut');
        expect(ligne.valeurApres, StatutFamille.sortie.name);
        expect(ligne.motif, 'Décès');
      },
    );

    test(
      'motif absent → motif par défaut §4.6 (comportement inchangé)',
      () async {
        final f = await service.creerFamille(nom: 'F', membres: const []);
        await service.marquerFamilleSortie(f.famille.id!);

        final ligne = familles.journal
            .where((l) => l.objet == 'Famille' && l.objetId == f.famille.id)
            .single;
        expect(ligne.motif, 'Départ du dernier membre');
      },
    );

    test(
      'marquer sortie une famille déjà sortie → transition illégale',
      () async {
        final f = await service.creerFamille(nom: 'F', membres: const []);
        await service.marquerFamilleSortie(f.famille.id!);
        expect(
          () => service.marquerFamilleSortie(f.famille.id!),
          throwsA(isA<IllegalTransitionError>()),
        );
      },
    );

    test('watchFamilles ne liste que les familles de la session', () async {
      final dansSession = await service.creerFamille(
        nom: 'Dedans',
        membres: const [],
      );

      final vues = await service.watchFamilles(1).first;
      expect(vues.map((f) => f.nom), ['Dedans']);
      // Autre session, aucune adhésion → vide.
      expect(await service.watchFamilles(999).first, isEmpty);
      expect(dansSession.famille.nom, 'Dedans');
    });
  });

  group('Sortie de famille solde ses adhésions (B1, revue 6.5)', () {
    test(
      'famille à 2 têtes : sortie ferme les 2 adhésions, UNE ligne d\'audit',
      () async {
        final jeanne = await personne(nom: 'Jeanne');
        final marie = await personne(nom: 'Marie');
        final f = await service.creerFamille(
          nom: 'F',
          membres: [jeanne, marie],
          dateEntree: DateTime(2026, 1, 5),
        );

        await service.marquerFamilleSortie(f.famille.id!, motif: 'Décès');

        expect(familles.familles[f.famille.id!]!.statut, StatutFamille.sortie);
        final adhesions = familles.membres.values.toList();
        expect(adhesions, hasLength(2));
        for (final a in adhesions) {
          expect(a.periode.finEffet, isNotNull, reason: 'fin d\'effet posée');
          // 6.7 : entrée 05/01 à effet 01/01, sortie 15/01 → janvier est son
          // (unique) mois compté — clôture normale au motif choisi.
          expect(a.motifFin, MotifFinAdhesion.retrait);
          expect(a.periode.finEffet, DateTime(2026, 1, 1));
          expect(a.estEnCours, isFalse);
        }
        // L'événement est unique : une ligne « Famille », pas une par adhésion.
        final lignes = familles.journal
            .where((l) => l.objet == 'Famille')
            .toList();
        expect(lignes, hasLength(1));
        expect(lignes.single.motif, contains('Décès'));
        expect(
          lignes.single.motif,
          contains('2 adhésion(s) clôturée(s)'),
          reason: 'le résumé de la ligne unique porte le compte des clôtures',
        );
      },
    );

    test(
      'crash après la ligne d\'audit → tout roule : famille active, adhésions '
      'ouvertes, aucune ligne',
      () async {
        final p = await personne(nom: 'Jean');
        final f = await service.creerFamille(
          nom: 'F',
          membres: [p],
          dateEntree: DateTime(2026, 1, 5),
        );
        familles.lacherApresJournaliser = true;

        await expectLater(
          service.marquerFamilleSortie(f.famille.id!),
          throwsA(isA<StateError>()),
        );
        expect(
          familles.familles[f.famille.id!]!.statut,
          StatutFamille.active,
          reason: 'le statut n\'a pas survécu au rollback',
        );
        expect(
          familles.membres.values.every((a) => a.estEnCours),
          isTrue,
          reason: 'aucune adhésion clôturée isolément',
        );
        expect(familles.journal, isEmpty);
      },
    );

    test('la personne libérée par la sortie peut rejoindre une autre famille '
        '(index unique « en cours » dégagé)', () async {
      final p = await personne(nom: 'Jean');
      final a = await service.creerFamille(nom: 'A', membres: [p]);
      await service.marquerFamilleSortie(a.famille.id!);

      // Avant le correctif : OverlapError définitif (fin_effet resté NULL).
      final b = await service.creerFamille(nom: 'B', membres: [p]);
      expect(b.famille.statut, StatutFamille.active);
    });

    test('famille sans adhésion ouverte → aucune clôture, motif sans résumé '
        '(régression du chemin S01 crédits-sorties)', () async {
      final f = await service.creerFamille(nom: 'Vide', membres: const []);
      await service.marquerFamilleSortie(f.famille.id!);

      expect(familles.membres, isEmpty);
      final ligne = familles.journal.where((l) => l.objet == 'Famille').single;
      expect(ligne.motif, 'Départ du dernier membre');
    });
  });

  group('Garde de date entrée', () {
    test('membre déjà dans une famille en cours → refus (règle 10)', () async {
      final p = await personne(nom: 'Jean');
      await service.creerFamille(nom: 'A', membres: [p]);

      await expectLater(
        service.creerFamille(nom: 'B', membres: [p]),
        throwsA(isA<OverlapError>()),
      );
      expect(familles.familles, hasLength(1), reason: 'rien écrit');
    });
  });

  group('Création atomique (tout ou rien)', () {
    test(
      'une adhesion famille refusée annule famille et adhesion session',
      () async {
        final p = await personne(nom: 'Jean');
        await service.creerFamille(nom: 'A', membres: [p]);

        await expectLater(
          service.creerFamille(nom: 'B', membres: [p]),
          throwsA(isA<OverlapError>()),
        );
        final annuaire = await service.searchPersonnes('Jean');
        expect(annuaire, hasLength(1));
      },
    );
  });
}
