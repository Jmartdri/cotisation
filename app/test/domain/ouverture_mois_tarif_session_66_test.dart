import 'package:cotisation/domain/models/adhesion_cotisation.dart';
import 'package:cotisation/domain/models/adhesion_famille.dart';
import 'package:cotisation/domain/models/bareme.dart';
import 'package:cotisation/domain/models/famille.dart';
import 'package:cotisation/domain/models/session.dart';
import 'package:cotisation/domain/models/session_mois.dart';
import 'package:cotisation/domain/services/ouverture_mois_service.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/periode_effet.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'services/bareme_service_test.dart' show FakeBaremeRepository;
import 'services/famille_service_fakes.dart';
import 'services/ouverture_mois_service_test.dart'
    show FakeObligationRepository;

/// Lot 6.6 — Tâche 2 (R9-b/c, D3) : le mois d'une session validée ne reste
/// jamais bloqué faute de barème couvrant son 1er — l'automate ouvre au tarif
/// **actif** de la session. S'il n'y a aucun tarif du tout (données corrompues),
/// le mois reste `aVenir` mais la cause est **rapportée** (`moisSansTarif`),
/// plus jamais avalée par un `continue` silencieux.
void main() {
  late FakeSessionRepository sessions;
  late FakeFamilleRepository familles;
  late FakeBaremeRepository baremes;
  late FakeObligationRepository obligations;

  // Session de l'opérateur, validée « à l'ancienne » : 01/07/2025 → 30/06/2026.
  final seance = Session(
    id: 1,
    libelle: 'S1 2025',
    dateDebut: DateTime(2025, 7, 1),
    dateFin: DateTime(2026, 6, 30),
    nbMois: 12,
    statut: StatutSession.active,
  );
  List<SessionMois> echeancier() => List.generate(12, (i) {
    final debut = DateTime(2025, 7 + i, 1);
    return SessionMois(
      id: 100 + i,
      sessionId: 1,
      sequence: i + 1,
      mois: MoisCalendaire.fromDateTime(debut),
      debut: debut,
      fin: DateTime(2025, 7 + i + 1, 1).subtract(const Duration(days: 1)),
      statut: StatutSessionMois.aVenir,
    );
  });

  /// Tous les 1ers échus au 27/12/2026, dans l'ordre chronologique.
  final echus = List.generate(12, (i) => DateTime(2025, 7 + i, 1));

  OuvertureMoisService service(DateTime maintenant) => OuvertureMoisService(
    sessions: sessions,
    familles: familles,
    baremes: baremes,
    obligations: obligations,
    horloge: () => maintenant,
  );

  setUp(() {
    sessions = FakeSessionRepository(1, StatutSession.active);
    sessions.sessions[1] = seance;
    sessions.moisParSession[1] = echeancier();
    familles = FakeFamilleRepository();
    baremes = FakeBaremeRepository();
    obligations = FakeObligationRepository();
    familles.obligationsDuPort = obligations;
    // Famille 10 : 2 membres depuis avant le premier mois de la session,
    // adhesion active des 01/07/2025 → facturable chaque mois.
    familles.familles[10] = Famille(
      id: 10,
      nom: 'R',
      dateCreation: DateTime(2025, 6, 1),
      statut: StatutFamille.active,
    );
    familles.adhesions[1] = AdhesionCotisation(
      id: 1,
      familleId: 10,
      sessionId: 1,
      dateDebut: DateTime(2025, 7, 1),
      periode: PeriodeEffet(debutEffet: DateTime(2025, 7, 1)),
    );
    for (final id in [20, 21]) {
      familles.membres[id] = AdhesionFamille(
        id: id,
        personneId: id,
        familleId: 10,
        debut: DateTime(2025, 6, 1),
        periode: PeriodeEffet(debutEffet: DateTime(2025, 6, 1)),
      );
    }
  });

  group('Ouverture garantie par le tarif de session (D3)', () {
    test(
      'session active validee a l ancienne (tarif date apres les mois) : les '
      '12 mois echus s ouvrent au montant du tarif actif, rien ne reste bloque',
      () async {
        // Tarif « saisi tard » : 5 000 Ar au 01/12/2026 — aucun 1er de mois
        // 2025-2026 n'est couvert par sa date debut.
        baremes.lignes[7] = Bareme(
          id: 7,
          sessionId: 1,
          montant: Montant.positif(5000),
          dateDebut: DateTime(2026, 12, 1),
          actif: true,
        );

        final r = await service(DateTime(2026, 12, 27)).openMonth();

        expect(
          r.moisOuverts.map((m) => m.$2),
          echus,
          reason:
              'les 12 mois doivent se rattraper, dans l ordre chronologique',
        );
        expect(r.moisSansTarif, isEmpty);
        expect(r.obligations, hasLength(12));
        for (final creee in r.obligations) {
          expect(
            creee.obligation.montantDue.value,
            2 * 5000,
            reason: '2 tetes × le tarif actif de la session',
          );
          expect(
            creee.obligation.baremeId,
            7,
            reason: 'l obligation fige le tarif actif (precision D3 26/12)',
          );
        }
        expect(familles.moisOuverts, hasLength(12));
      },
    );

    test(
      'session active sans AUCUN tarif (corrompu) : rien ne s ouvre, mais '
      'chaque 1er echu est rapporte dans moisSansTarif, chronologique',
      () async {
        // Aucun barème sur la session — cas impossible après validation,
        // corrompu s'il survient : le blocage doit être nommé, pas avalé.
        final r = await service(DateTime(2026, 12, 27)).openMonth();

        expect(r.moisOuverts, isEmpty);
        expect(r.rienAFaire, isTrue);
        expect(r.obligations, isEmpty);
        expect(familles.moisOuverts, isEmpty);
        expect(
          r.moisSansTarif,
          echus,
          reason: 'les 12 1ers echus sont signales a l accueil (R9-c)',
        );
      },
    );

    test(
      'session brouillon avec mois echus : rien n ouvre et rien n est signale '
      '(pin de non-regression du filtre statut != active)',
      () async {
        // La brouillon n'est pas facturable : son tarif tardif ne doit pas la
        // faire sortir du silence — et ses mois ne sont pas « bloques », ils
        // ne sont pas encore dus a la facturation.
        sessions.sessions[1] = seance.copyWith(statut: StatutSession.brouillon);
        baremes.lignes[7] = Bareme(
          id: 7,
          sessionId: 1,
          montant: Montant.positif(5000),
          dateDebut: DateTime(2026, 12, 1),
          actif: true,
        );

        final r = await service(DateTime(2026, 12, 27)).openMonth();

        expect(r.rienAFaire, isTrue);
        expect(r.moisOuverts, isEmpty);
        expect(r.obligations, isEmpty);
        expect(r.moisSansTarif, isEmpty);
        expect(familles.moisOuverts, isEmpty);
      },
    );
  });
}
