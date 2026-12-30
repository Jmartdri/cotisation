import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/encaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/obligation_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/financial/versement_service.dart';
import 'package:cotisation/domain/services/ouverture_mois_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'services/fake_journal_writer.dart';

/// Lot 6.7 T13 (terrain 29/12, arbitrage utilisateur) : une famille peut
/// tenir PLUSIEURS sessions — la session en cours ET une session à venir ;
/// l'adhésion à venir naît `planifiee` (le geste du jour, l'effet plus tard)
/// et s'éveille par l'automate (bascule O4) à son 1ᵉʳ du mois. La session
/// n'existe que si elle existe : sans session, rien ne se propose.
void main() {
  late FakeJournalAuditWriter journal;
  late AppDatabase db;
  late SessionRepositoryImpl sessionRepo;
  late FamilleRepositoryImpl familles;
  late BaremeRepositoryImpl baremes;
  late EncaissementRepositoryImpl cash;
  late SessionService sessions;
  late FamilleService annuaire;

  final maintenant = DateTime(2025, 10, 10);

  OuvertureMoisService automate([DateTime? horloge]) {
    final maintenantLocal = horloge ?? maintenant;
    return OuvertureMoisService(
      sessions: sessionRepo,
      familles: familles,
      baremes: baremes,
      obligations: ObligationRepositoryImpl(db),
      horloge: () => maintenantLocal,
      onMoisOuvert: (_, _) => VersementService(
        encaissements: cash,
        horloge: () => maintenantLocal,
        journal: journal,
      ).imputerCredit(),
    );
  }

  setUp(() async {
    journal = FakeJournalAuditWriter();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    sessionRepo = SessionRepositoryImpl(db);
    familles = FamilleRepositoryImpl(db);
    baremes = BaremeRepositoryImpl(db);
    cash = EncaissementRepositoryImpl(db);
    sessions = SessionService(sessionRepo, baremes: baremes, journal: journal);
    annuaire = FamilleService(
      sessionRepo,
      familles,
      horloge: () => maintenant,
      db: db,
    );
  });
  tearDown(() => db.close());

  Future<int> session({
    required String libelle,
    required DateTime debut,
    required DateTime fin,
  }) async {
    final s = (await sessions.creerSession(
      libelle: libelle,
      dateDebut: debut,
      dateFin: fin,
      nbMois: 3,
      auteur: 1,
      date: maintenant,
    )).id!;
    await sessions.validerSession(
      s,
      montantBareme: Montant.positif(5000),
      auteur: 1,
      date: maintenant,
    );
    return s;
  }

  test('T13 — inscrire à une session à venir : la cotisation naît planifiée, '
      'son effet au 1er du mois de début de session, l’automate ne facture rien '
      'd’avance et l’éveille à son heure', () async {
    final enCours = await session(
      libelle: 'Session en cours',
      debut: DateTime(2025, 7, 1),
      fin: DateTime(2025, 9, 30),
    );
    final aVenir = await session(
      libelle: 'Session à venir',
      debut: DateTime(2025, 12, 1),
      fin: DateTime(2026, 2, 28),
    );
    final personne = await annuaire.creerPersonne(nom: 'Be');
    final f = (await annuaire.creerFamille(
      nom: 'Rabe',
      membres: [personne],
      dateEntree: DateTime(2025, 7, 5),
      sessionId: enCours,
    )).famille.id!;

    await annuaire.inscrireFamilleDansSession(familleId: f, sessionId: aVenir);

    final adesions = await familles.adhesionsDeFamille(f);
    expect(adesions, hasLength(2), reason: 'une par session tenue');
    final plan = adesions.firstWhere(
      (a) => a.statutAdhesion == StatutAdhesionCotisation.planifiee,
    );
    expect(plan.sessionId, aVenir);
    expect(plan.periode.debutEffet, DateTime(2025, 12, 1));

    // L'automate d'octobre ne facture QUE la session en cours (déc. pas due).
    await automate().openMonth();
    final duesDec = await db.customSelect(
      '''SELECT COUNT(*) AS n FROM obligation_lignes l
             JOIN obligation_mensuelles o ON o.id = l.obligation_id
             JOIN session_mois sm ON sm.id = o.session_mois_id
             JOIN sessions se ON se.id = sm.session_id
             WHERE se.libelle = 'Session à venir' AND l.statut = 'active' ''',
    ).get();
    expect(duesDec.single.read<int>('n'), 0, reason: 'rien d’avance');

    // Le geste du jour ne paie que l'actuelle ; l'automate rejoué en
    // décembre passe le relais (bascule O4 + mois de la nouvelle session).
    final dec = DateTime(2025, 12, 10);
    await automate(dec).openMonth();
    final eveillee = await familles.adhesionsDeFamille(f);
    final active = eveillee.firstWhere(
      (a) => a.statutAdhesion == StatutAdhesionCotisation.active,
    );
    expect(active.sessionId, aVenir, reason: 'la planifiée s’est éveillée');
    final ancienne = eveillee.firstWhere((a) => a.sessionId == enCours);
    expect(
      ancienne.statutAdhesion,
      StatutAdhesionCotisation.venueATerme,
      reason: 'la session en cours a fini à son terme',
    );
  });

  test(
    'T13 — deux adhésions ouvertes sur la MÊME session se refusent : '
    'la session tenue est unique, une autre session se prend en plus',
    () async {
      final s = await session(
        libelle: 'Session en cours',
        debut: DateTime(2025, 7, 1),
        fin: DateTime(2025, 9, 30),
      );
      final personne = await annuaire.creerPersonne(nom: 'Be');
      final f = (await annuaire.creerFamille(
        nom: 'Rabe',
        membres: [personne],
        dateEntree: DateTime(2025, 7, 5),
        sessionId: s,
      )).famille.id!;

      expect(
        () => annuaire.inscrireFamilleDansSession(familleId: f, sessionId: s),
        throwsA(isA<OverlapError>()),
      );
    },
  );
}
