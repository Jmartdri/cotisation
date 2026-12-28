import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/adhesion_cotisation.dart';
import 'package:cotisation/domain/models/famille.dart';
import 'package:cotisation/domain/models/journal_audit.dart';
import 'package:cotisation/domain/models/session.dart';
import 'package:cotisation/domain/services/reconduction_service.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'famille_service_fakes.dart';

void main() {
  late FakeFamilleRepository familles;
  late FakeSessionRepository sessions;
  late ReconductionService service;

  DateTime horloge() => DateTime(2026, 12, 20);

  setUp(() {
    familles = FakeFamilleRepository();
    // Session 1 : S1 2026 (active). Session 2 : S2 2027 (brouillon).
    sessions = FakeSessionRepository(1, StatutSession.active);
    sessions.sessions[2] = Session(
      id: 2,
      libelle: 'S2 2027',
      dateDebut: DateTime(2027, 1, 1),
      dateFin: DateTime(2027, 12, 31),
      nbMois: 12,
      statut: StatutSession.brouillon,
    );
    // Trois familles actives avec adhesion active dans S1 (effet 01/01/2026).
    for (final id in [10, 11, 12]) {
      familles.familles[id] = Famille(
        id: id,
        nom: 'F$id',
        dateCreation: DateTime(2026, 1, 1),
        statut: StatutFamille.active,
      );
      familles.adhesions[id] = AdhesionCotisation.inscrire(
        familleId: id,
        sessionId: 1,
        dateDebut: DateTime(2026, 1, 1),
        debutEffet: DateTime(2026, 1, 1),
      ).copyWith(id: id);
    }
    service = ReconductionService(familles, sessions, horloge: horloge);
  });

  AdhesionCotisation? planifieeDe(int familleId) => familles.adhesions.values
      .where(
        (a) =>
            a.familleId == familleId &&
            a.statutAdhesion == StatutAdhesionCotisation.planifiee,
      )
      .firstOrNull;

  group('ReconduireFamille (regle 4, D8, O4 provisoire)', () {
    test(
      'nouvelle adhesion planifiee, effet au 1er mois de la session',
      () async {
        final a = await service.reconduireFamille(
          familleId: 10,
          nouvelleSessionId: 2,
        );
        expect(a.statutAdhesion, StatutAdhesionCotisation.planifiee);
        expect(a.periode.debutEffet, DateTime(2027, 1, 1));
        expect(a.sessionId, 2);
        // L adhesion de l ancienne session reste active (bascule = 3.1).
        expect(familles.adhesions[10]!.estActive, isTrue);
      },
    );

    test('famille sortie -> erreur explicite O3', () async {
      familles.familles[10] = familles.familles[10]!.marquerSortie();
      await expectLater(
        service.reconduireFamille(familleId: 10, nouvelleSessionId: 2),
        throwsA(
          isA<IllegalTransitionError>().having(
            (e) => e.message,
            'message',
            contains('O3'),
          ),
        ),
      );
    });

    test('session cible avant l adhesion active -> refus explicite', () async {
      sessions.sessions[3] = Session(
        id: 3,
        libelle: 'S0 2025',
        dateDebut: DateTime(2025, 1, 1),
        dateFin: DateTime(2025, 12, 31),
        nbMois: 12,
        statut: StatutSession.brouillon,
      );
      await expectLater(
        service.reconduireFamille(familleId: 10, nouvelleSessionId: 3),
        throwsA(isA<ValidationError>()),
      );
    });

    test('sans adhesion active -> refus', () async {
      familles.adhesions.remove(10);
      await expectLater(
        service.reconduireFamille(familleId: 10, nouvelleSessionId: 2),
        throwsA(isA<ValidationError>()),
      );
    });

    test('objets inconnus ou cible deja occupee -> refus explicites', () async {
      await expectLater(
        service.reconduireFamille(familleId: 10, nouvelleSessionId: 99),
        throwsA(isA<ValidationError>()),
      );
      await expectLater(
        service.reconduireFamille(familleId: 99, nouvelleSessionId: 2),
        throwsA(isA<ValidationError>()),
      );
      // Famille deja inscrite dans la session cible : l adhesion planifiee
      // est activee, et une seconde reconduite vers la meme session est refusee.
      await service.reconduireFamille(familleId: 10, nouvelleSessionId: 2);
      await service.activerAdhesionsPlanifiees(2);
      await expectLater(
        service.reconduireFamille(familleId: 10, nouvelleSessionId: 2),
        throwsA(isA<ValidationError>()),
      );
      // Session cloturee : plus de reconduction (le garde de statut passe
      // avant celui de chevauchement, cf. _reconduire).
      sessions.sessions[4] = Session(
        id: 4,
        libelle: 'S vieille',
        dateDebut: DateTime(2025, 1, 1),
        dateFin: DateTime(2025, 12, 31),
        nbMois: 12,
        statut: StatutSession.cloturee,
      );
      await expectLater(
        service.reconduireFamille(familleId: 10, nouvelleSessionId: 4),
        throwsA(isA<ValidationError>()),
      );
    });
  });

  group('ReconduireEnBloc (4.5.4, atomique)', () {
    test('10 familles -> 10 adhesions planifiee, effet 1er janvier', () async {
      for (final id in [13, 14, 15, 16, 17, 18, 19]) {
        familles.familles[id] = Famille(
          id: id,
          nom: 'F$id',
          dateCreation: DateTime(2026, 1, 1),
          statut: StatutFamille.active,
        );
        familles.adhesions[id] = AdhesionCotisation.inscrire(
          familleId: id,
          sessionId: 1,
          dateDebut: DateTime(2026, 1, 1),
          debutEffet: DateTime(2026, 1, 1),
        ).copyWith(id: id);
      }
      final creees = await service.reconduireEnBloc(
        nouvelleSessionId: 2,
        familleIds: List.generate(10, (i) => 10 + i),
      );
      expect(creees, hasLength(10));
      expect(
        creees.every(
          (a) =>
              a.statutAdhesion == StatutAdhesionCotisation.planifiee &&
              a.periode.debutEffet == DateTime(2027, 1, 1),
        ),
        isTrue,
      );
    });

    test('une famille refusee annule TOUT le bloc (transaction)', () async {
      familles.familles[11] = familles.familles[11]!.marquerSortie();
      await expectLater(
        service.reconduireEnBloc(
          nouvelleSessionId: 2,
          familleIds: [10, 11, 12],
        ),
        throwsA(isA<IllegalTransitionError>()),
      );
      expect(
        familles.adhesions.values.where(
          (a) => a.statutAdhesion == StatutAdhesionCotisation.planifiee,
        ),
        isEmpty,
      );
    });
  });

  group('Bascule d ouverture (3.1 au 1er mois)', () {
    test(
      'ancienne venue_a_terme, nouvelle active -> jamais deux active (D10)',
      () async {
        await service.reconduireFamille(familleId: 10, nouvelleSessionId: 2);
        // Pas encore le 1er janvier 2027 : rien ne bascule.
        await service.activerAdhesionsPlanifiees(2);
        expect(planifieeDe(10), isNotNull);

        sessions.premierMoisDe = {2: DateTime(2027, 1, 1)};
        final service2 = ReconductionService(
          familles,
          sessions,
          horloge: () => DateTime(2027, 1, 1),
        );
        await service2.activerAdhesionsPlanifiees(2);

        expect(planifieeDe(10), isNull);
        final active = await familles.adhesionActive(10);
        expect(active!.sessionId, 2);
        expect(active.periode.debutEffet, DateTime(2027, 1, 1));
        final ancienne = familles.adhesions[10]!;
        expect(ancienne.statutAdhesion, StatutAdhesionCotisation.venueATerme);
        // 6.7 : fin inclusive — décembre dernier mois compté, janvier à la
        // nouvelle session (aucun trou, aucun doublon).
        expect(ancienne.periode.finEffet, DateTime(2026, 12, 1));
      },
    );
  });

  group('watchFamillesActives (4.5.2)', () {
    test('ne liste que les familles actives de la session', () async {
      familles.familles[11] = familles.familles[11]!.marquerSortie();
      final listees = await service.watchFamillesActives(1).first;
      expect(listees.map((f) => f.id), [10, 12]);
    });
  });

  group('AnnulerReconduction (décoche S23, 6.4)', () {
    Future<void> annuler(int familleId, int sessionId) =>
        service.annulerReconduction(
          familleId: familleId,
          sessionId: sessionId,
          auteur: service.auteur,
          date: horloge(),
        );

    test(
      'cocher → annuler : plus aucune planifiée, ancienne adhésion intacte',
      () async {
        await service.reconduireFamille(familleId: 10, nouvelleSessionId: 2);
        expect(planifieeDe(10), isNotNull);
        await annuler(10, 2);
        expect(planifieeDe(10), isNull);
        expect(
          familles.adhesions.values.where((a) => a.sessionId == 2),
          isEmpty,
          reason: 'aucune adhésion orpheline ne survit à la décoche (S23)',
        );
        // La coche n'avait rien touché dans l'ancienne session : elle y reste.
        expect(familles.adhesions[10]!.estActive, isTrue);
      },
    );

    test(
      'annuler deux fois → erreur typée « aucune reconduction en attente »',
      () async {
        await service.reconduireFamille(familleId: 10, nouvelleSessionId: 2);
        await annuler(10, 2);
        await expectLater(
          annuler(10, 2),
          throwsA(
            isA<ValidationError>().having(
              (e) => e.message,
              'message',
              contains('reconduction en attente'),
            ),
          ),
        );
      },
    );

    test('annuler sur adhésion active → refus et rien de supprimé', () async {
      // La session 1 porte l'adhésion ACTIVE de la famille : jamais
      // annulable, même par erreur — l'annulation ne vise que le brouillon.
      await expectLater(annuler(10, 1), throwsA(isA<IllegalTransitionError>()));
      expect(familles.adhesions[10], isNotNull);
      expect(familles.journal, isEmpty);
    });

    test('annuler sur adhésion passée (venue à terme) → refus', () async {
      await service.reconduireFamille(familleId: 10, nouvelleSessionId: 2);
      sessions.premierMoisDe = {2: DateTime(2027, 1, 1)};
      final serviceJanvier = ReconductionService(
        familles,
        sessions,
        horloge: () => DateTime(2027, 1, 1),
      );
      await serviceJanvier.activerAdhesionsPlanifiees(2);
      final ancienne = familles.adhesions[10]!;
      expect(ancienne.statutAdhesion, StatutAdhesionCotisation.venueATerme);
      await expectLater(annuler(10, 1), throwsA(isA<IllegalTransitionError>()));
      expect(familles.adhesions[10], isNotNull);
    });

    test('les deux gestes tracent leur ligne (règle 31)', () async {
      await service.reconduireFamille(familleId: 10, nouvelleSessionId: 2);
      await annuler(10, 2);
      final traces = familles.journal.where((j) => j.objet == 'Adhesion');
      expect(traces, hasLength(2));
      expect(traces.map((j) => j.operation), [
        OperationAudit.creation,
        OperationAudit.annulation,
      ]);
      final annulation = traces.last;
      expect(annulation.motif, contains('F10'));
      expect(annulation.motif, contains('S2 2027'));
      expect(annulation.auteur, service.auteur);
    });
  });

  group('Trace journal (règle 31, 6.4)', () {
    test('reconduireFamille : une ligne Adhesion creation nommant famille '
        'et session', () async {
      await service.reconduireFamille(familleId: 10, nouvelleSessionId: 2);
      final ligne = familles.journal.singleWhere((j) => j.objet == 'Adhesion');
      expect(ligne.operation, OperationAudit.creation);
      expect(ligne.auteur, service.auteur);
      expect(ligne.motif, contains('F10'));
      expect(ligne.motif, contains('S2 2027'));
    });

    test('reconduireEnBloc : une ligne par famille reconduite', () async {
      await service.reconduireEnBloc(
        nouvelleSessionId: 2,
        familleIds: [10, 11, 12],
      );
      final lignes = familles.journal.where((j) => j.objet == 'Adhesion');
      expect(lignes, hasLength(3));
    });

    test(
      'activerAdhesionsPlanifiees : ligne statut planifiee → active',
      () async {
        await service.reconduireFamille(familleId: 10, nouvelleSessionId: 2);
        sessions.premierMoisDe = {2: DateTime(2027, 1, 1)};
        final service2 = ReconductionService(
          familles,
          sessions,
          horloge: () => DateTime(2027, 1, 1),
        );
        await service2.activerAdhesionsPlanifiees(2);
        final ligne = familles.journal.singleWhere(
          (j) => j.champ == 'statut' && j.valeurApres == 'active',
        );
        expect(ligne.objet, 'Adhesion');
        expect(ligne.valeurAvant, 'planifiee');
      },
    );
  });
}
