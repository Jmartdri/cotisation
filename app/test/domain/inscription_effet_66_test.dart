import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/session.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'services/famille_service_fakes.dart';

/// Lot 6.6 (Tâche 3, R5/D1/D1bis) retraduit 6.7 (règle 4 neuve) : l'effet
/// d'une inscription court dès le **1ᵉʳ du mois de la date saisie** — le mois
/// de l'entrée compte. Le garde refuse la session **clôturée** (erreur typée,
/// message qui nomme la reconduction) mais **accepte** une session active
/// dont le terme est dépassé (arbitrage utilisateur 26/12 : « active tant que
/// non clôturée »).
void main() {
  late FakeSessionRepository sessions;
  late FakeFamilleRepository familles;
  late FamilleService service;

  // Session de l'opérateur : active, 01/07/2025 → 30/06/2026 (terme dépassé
  // au 26/12/2026 — pourtant inscriptible tant que non clôturée).
  Session seance(StatutSession statut) => Session(
    id: 1,
    libelle: 'S1 2025',
    dateDebut: DateTime(2025, 7, 1),
    dateFin: DateTime(2026, 6, 30),
    nbMois: 12,
    statut: statut,
  );

  setUp(() {
    sessions = FakeSessionRepository(1, StatutSession.active);
    sessions.sessions[1] = seance(StatutSession.active);
    familles = FakeFamilleRepository();
    service = FamilleService(
      sessions,
      familles,
      horloge: () => DateTime(2026, 12, 26),
    );
  });

  group(
    'Effet d\'inscription au 1er du mois de la date (règle 4 neuve 6.7)',
    () {
      test('création « aujourd\'hui » (26/12/2026) dans la session active 2025-'
          '2026 → effet 01/12/2026, le mois courant compte', () async {
        final creee = await service.creerFamille(
          nom: 'Famille Rabe',
          membres: const [],
        );

        expect(creee.adhesion.periode.debutEffet, DateTime(2026, 12, 1));
        expect(
          familles.adhesions.values.single.periode.debutEffet,
          DateTime(2026, 12, 1),
          reason: 'c est bien la adhesion ecrite qui porte l effet',
        );
      });

      test('entrée datée au 1er du mois (01/11/2026) → effet 01/11/2026 '
          '(même formule, pas de cas particulier)', () async {
        final creee = await service.creerFamille(
          nom: 'Famille Vojo',
          membres: const [],
          dateEntree: DateTime(2026, 11, 1),
        );

        expect(creee.adhesion.periode.debutEffet, DateTime(2026, 11, 1));
      });

      test(
        'session active au terme dépassé (30/06/2026) → refus règle 38 : saisie '
        'hors fenêtre bornée (du 01/07/2025 au 30/06/2026), rien écrit',
        () async {
          final hors = await service.creerFamilleHorsSession(
            nom: 'Famille Herinirina',
            membres: const [],
          );
          await expectLater(
            service.inscrireFamilleDansSession(
              familleId: hors.id!,
              sessionId: 1,
              dateEntree: DateTime(2026, 12, 26),
            ),
            throwsA(
              isA<EntreeHorsFenetreError>().having(
                (e) => e.message,
                'message',
                contains('du 01/07/2025 au 30/06/2026'),
              ),
            ),
          );
          expect(familles.adhesions, isEmpty, reason: 'rien écrit si refus');
        },
      );

      test(
        'session finie non clôturée reste inscriptible DANS sa fenêtre → effet '
        'au 1er du mois saisi (règle 38, D43)',
        () async {
          final hors = await service.creerFamilleHorsSession(
            nom: 'Famille Ravelo',
            membres: const [],
          );
          final adhesion = await service.inscrireFamilleDansSession(
            familleId: hors.id!,
            sessionId: 1,
            dateEntree: DateTime(2026, 6, 15),
          );

          expect(adhesion.estActive, isTrue);
          expect(adhesion.periode.debutEffet, DateTime(2026, 6, 1));
        },
      );
    },
  );

  group('Refus si session clôturée (D1bis)', () {
    test('inscrireFamilleDansSession vers une session clôturée → '
        'SessionTermineeError, message qui nomme la reconduction', () async {
      final hors = await service.creerFamilleHorsSession(
        nom: 'Famille Njarasoa',
        membres: const [],
      );
      sessions.sessions[1] = seance(StatutSession.cloturee);

      await expectLater(
        service.inscrireFamilleDansSession(
          familleId: hors.id!,
          sessionId: 1,
          dateEntree: DateTime(2026, 12, 26),
        ),
        throwsA(
          isA<SessionTermineeError>().having(
            (e) => e.message,
            'message',
            'La session S1 2025 est clôturée — inscrivez la famille lors de '
                'la reconduction.',
          ),
        ),
      );
      expect(familles.adhesions, isEmpty, reason: 'rien écrit si refus');
    });
  });
}
