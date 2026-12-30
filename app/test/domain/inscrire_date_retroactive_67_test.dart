import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/encaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/obligation_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/financial/versement_service.dart';
import 'package:cotisation/domain/services/membership_service.dart';
import 'package:cotisation/domain/services/ouverture_mois_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'services/fake_journal_writer.dart';

/// Lot 6.7 T10 (terrain 29/12, arbitrage utilisateur) : une date saisie est
/// une saisie d histoire — la date de création de la famille ET la date
/// d inclusion de chaque membre se SAISISSENT ; le rattrapage s écrit à
/// partir d elles, jamais de dates devinées par le moteur.
void main() {
  late FakeJournalAuditWriter journal;
  late AppDatabase db;
  late SessionRepositoryImpl sessionRepo;
  late FamilleRepositoryImpl familles;
  late BaremeRepositoryImpl baremes;
  late EncaissementRepositoryImpl cash;
  late SessionService sessions;
  late FamilleService annuaire;
  late MembershipService mouvements;

  final maintenant = DateTime(2026, 12, 26);

  OuvertureMoisService automate() => OuvertureMoisService(
    sessions: sessionRepo,
    familles: familles,
    baremes: baremes,
    obligations: ObligationRepositoryImpl(db),
    horloge: () => maintenant,
    onMoisOuvert: (_, _) => VersementService(
      encaissements: cash,
      horloge: () => maintenant,
      journal: journal,
    ).imputerCredit(),
  );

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
    mouvements = MembershipService(
      familles,
      sessionRepo,
      horloge: () => maintenant,
      db: db,
    );
  });
  tearDown(() => db.close());

  Future<void> sessionOuverte() async {
    final s = (await sessions.creerSession(
      libelle: 'Session 2025',
      dateDebut: DateTime(2025, 6, 1),
      dateFin: DateTime(2026, 5, 31),
      nbMois: 12,
      auteur: 1,
      date: maintenant,
    )).id!;
    await sessions.validerSession(
      s,
      montantBareme: Montant.positif(5000),
      auteur: 1,
      date: maintenant,
    );
    await automate().openMonth();
  }

  Future<List<int>> lignesDuMois(int familleId, DateTime premier) => db
      .customSelect(
        '''SELECT l.id FROM obligation_lignes l
         JOIN obligation_mensuelles o ON o.id = l.obligation_id
         JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
         JOIN session_mois sm ON sm.id = o.session_mois_id
         WHERE ac.famille_id = ? AND sm.debut = ? AND l.statut = 'active' ''',
        variables: [Variable<int>(familleId), Variable<DateTime>(premier)],
      )
      .get()
      .then((rows) => [for (final r in rows) r.read<int>('id')]);

  Future<List<DateTime>> moisOuverts(int sessionId, DateTime depuis) async {
    final rows = await db
        .customSelect(
          '''SELECT debut FROM session_mois
           WHERE session_id = ? AND statut = 'ouvert' AND debut >= ?
           ORDER BY debut''',
          variables: [Variable<int>(sessionId), Variable<DateTime>(depuis)],
        )
        .get();
    return [for (final r in rows) r.read<DateTime>('debut')];
  }

  Future<List<int>> troisPersonnes() async {
    final ids = <int>[];
    for (final nom in ['Be', 'Ka', 'Mi']) {
      ids.add(await annuaire.creerPersonne(nom: nom));
    }
    return ids;
  }

  Future<int> laSession() async {
    await sessionOuverte();
    final rows = await db.customSelect('SELECT id FROM sessions').get();
    return rows.single.read<int>('id');
  }

  test('T10 — dates explicites à la création hors session : inscrire facture '
      'chaque mois ouvert avec les 3 têtes dès le mois saisi', () async {
    final s = await laSession();
    final ids = await troisPersonnes();
    final entree = DateTime(2025, 9, 15);
    final f = (await annuaire.creerFamilleHorsSession(
      nom: 'Rabe',
      membres: ids,
      dateEntree: entree,
      membreEntrees: {for (final id in ids) id: entree},
    )).id!;

    await annuaire.inscrireFamilleDansSession(
      familleId: f,
      sessionId: s,
      dateEntree: entree,
    );

    final adhesion = (await familles.adhesionsDeFamille(f)).single;
    expect(adhesion.periode.debutEffet, DateTime(2025, 9, 1));

    final mois = await moisOuverts(s, DateTime(2025, 9, 1));
    expect(mois.length, 9, reason: 'septembre 2025 -> mai 2026');
    for (final debut in mois) {
      expect(
        await lignesDuMois(f, debut),
        hasLength(3),
        reason: 'trois têtes facturées au $debut',
      );
    }
    final total = await db
        .customSelect(
          '''SELECT COALESCE(SUM(l.montant),0) AS s FROM obligation_lignes l
           JOIN obligation_mensuelles o ON o.id = l.obligation_id
           JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
           WHERE ac.famille_id = ? AND l.statut = 'active' ''',
          variables: [Variable<int>(f)],
        )
        .get();
    expect(total.single.read<int>('s'), 9 * 3 * 5000);
  });

  test(
    'T10 rattrapage terrain — famille née en décembre, dates d inclusion '
    'ressaisies à septembre puis inscription : le rattrapage s écrit',
    () async {
      final s = await laSession();
      final ids = await troisPersonnes();
      final f = (await annuaire.creerFamilleHorsSession(
        nom: 'Rabe',
        membres: ids,
      )).id!;
      final membres = await familles.membresDeFamille(f);
      expect(membres.first.periode.debutEffet, DateTime(2026, 12, 1));

      for (final a in membres) {
        await mouvements.changerDateMembre(
          adhesionId: a.id!,
          dateRejoindre: DateTime(2025, 9, 15),
          auteur: 1,
          date: maintenant,
        );
      }
      await annuaire.inscrireFamilleDansSession(
        familleId: f,
        sessionId: s,
        dateEntree: DateTime(2025, 9, 15),
      );

      final mois = await moisOuverts(s, DateTime(2025, 9, 1));
      for (final debut in mois) {
        expect(await lignesDuMois(f, debut), hasLength(3));
      }
      final audits = await db
          .customSelect(
            "SELECT COUNT(*) AS n FROM journal_audits "
            "WHERE champ = 'debutEffet'",
          )
          .get();
      expect(audits.single.read<int>('n'), 3, reason: 'une ligne par membre');
    },
  );

  test(
    'T10 gardes — date future refusée, période clôturée intouchable',
    () async {
      final s = await laSession();
      final ids = await troisPersonnes();
      final f = (await annuaire.creerFamille(
        nom: 'Rabe',
        membres: ids,
        dateEntree: DateTime(2025, 9, 15),
        sessionId: s,
      )).famille.id!;

      await expectLater(
        mouvements.changerDateMembre(
          adhesionId: (await familles.membresDeFamille(f)).first.id!,
          dateRejoindre: DateTime(2027, 1, 5),
          auteur: 1,
          date: maintenant,
        ),
        throwsA(isA<ValidationError>()),
      );

      final deux = await familles.membresDeFamille(f);
      await mouvements.retirerMembre(
        adhesionId: deux.last.id!,
        motifFin: MotifFinAdhesion.retrait,
        dateReelle: DateTime(2026, 11, 10),
        auteur: 1,
        date: maintenant,
      );
      final cloturee = (await familles.membresDeFamille(
        f,
      )).lastWhere((a) => !a.estEnCours);
      await expectLater(
        mouvements.changerDateMembre(
          adhesionId: cloturee.id!,
          dateRejoindre: DateTime(2025, 9, 15),
          auteur: 1,
          date: maintenant,
        ),
        throwsA(isA<IllegalTransitionError>()),
      );
    },
  );
}
