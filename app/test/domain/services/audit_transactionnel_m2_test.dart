import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/decaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/encaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/journal_audit_ecriture_impl.dart';
import 'package:cotisation/data/repositories/obligation_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/models/journal_audit.dart';
import 'package:cotisation/domain/repositories/journal_audit_ecriture.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/financial/decaissement_service.dart';
import 'package:cotisation/domain/services/financial/versement_service.dart';
import 'package:cotisation/domain/services/ouverture_mois_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_journal_writer.dart';

/// Engagement M2 (6.5) — l'audit vit dans la MÊME transaction que l'écriture,
/// pour `session_service`, `versement_service.encaisser` et
/// `decaissement_service.decaisser` (décaissement + remboursement).
///
/// Preuve par le pire scénario : le process meurt APRÈS le point d'audit
/// (ligne écrite en base puis échec). La transaction doit rouler les deux —
/// ni écriture, ni ligne. Avant le correctif, chaque service laissait la
/// fenêtre de crash ouverte : écriture commise SANS ligne (session, versement,
/// décaissement) ou ligne écrite hors transaction (jamais rattrapable).
void main() {
  late FakeJournalAuditWriter journal;
  late AppDatabase db;
  late SessionService sessions;
  late FamilleService annuaire;
  late FamilleRepositoryImpl familles;
  late SessionRepositoryImpl sessionRepo;
  late BaremeRepositoryImpl baremes;
  late EncaissementRepositoryImpl caisse;
  late DecaissementRepositoryImpl sorties;

  var maintenant = DateTime(2026, 1, 12);

  /// Le service sous test journalise pour de vrai (relisable en base) puis
  /// échoue : exactement la fenêtre de crash visée par M2.
  JournalAuditWriter ecrivainPuisEchec() =>
      _EcritPuisLache(JournalAuditWriterDrift(db));

  SessionService sessionsQuiCassent() => SessionService(
    sessionRepo,
    baremes: baremes,
    journal: ecrivainPuisEchec(),
  );

  VersementService encaissementsQuiCassent() => VersementService(
    encaissements: caisse,
    horloge: () => maintenant,
    journal: ecrivainPuisEchec(),
  );

  DecaissementService decaissementsQuiCassent() => DecaissementService(
    decaissements: sorties,
    caisse: caisse,
    sessions: sessionRepo,
    horloge: () => maintenant,
    journal: ecrivainPuisEchec(),
  );

  VersementService encaissements() => VersementService(
    encaissements: caisse,
    horloge: () => maintenant,
    journal: journal,
  );

  /// Automate branché au déclencheur b, comme dans la composition réelle.
  OuvertureMoisService automate() => OuvertureMoisService(
    sessions: sessionRepo,
    familles: familles,
    baremes: baremes,
    obligations: ObligationRepositoryImpl(db),
    horloge: () => maintenant,
    onMoisOuvert: (_, _) => encaissements().imputerCredit(),
  );

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    journal = FakeJournalAuditWriter();
    sessionRepo = SessionRepositoryImpl(db);
    familles = FamilleRepositoryImpl(db);
    baremes = BaremeRepositoryImpl(db);
    caisse = EncaissementRepositoryImpl(db);
    sorties = DecaissementRepositoryImpl(db);
    // Le semis journalise dans le FAKE : seules les lignes de l'opération
    // sous test peuvent se retrouver en base.
    sessions = SessionService(sessionRepo, baremes: baremes, journal: journal);
    annuaire = FamilleService(sessionRepo, familles, horloge: () => maintenant);
    maintenant = DateTime(2026, 1, 12);
  });
  tearDown(() => db.close());

  Future<int> sessionValideeAvecBareme() async {
    final s = await sessions.creerSession(
      libelle: 'S1 2025-2026',
      dateDebut: DateTime(2025, 10, 1),
      dateFin: DateTime(2026, 9, 30),
      nbMois: 12,
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    await sessions.validerSession(
      s.id!,
      montantBareme: Montant.positif(10),
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    return s.id!;
  }

  Future<(int, Map<String, int>)> familleAvecNommes(List<String> noms) async {
    final ids = {for (final n in noms) n: await annuaire.creerPersonne(nom: n)};
    final creee = await annuaire.creerFamille(
      nom: 'Rakoto',
      membres: ids.values.toList(),
      dateEntree: DateTime(2025, 12, 5),
    );
    return (creee.famille.id!, ids);
  }

  Future<List<String>> motifsEnBase(String objet) async =>
      (await (db.select(
            db.journalAudits,
          )..where((t) => t.objet.equals(objet))).get())
          .map((r) => r.motif ?? '')
          .toList();

  group('SessionService — audit dans la transaction (M2)', () {
    test(
      'création : crash après audit → aucune session, aucune ligne en base',
      () async {
        await expectLater(
          sessionsQuiCassent().creerSession(
            libelle: 'S2 2026',
            dateDebut: DateTime(2026, 10, 1),
            dateFin: DateTime(2027, 9, 30),
            nbMois: 12,
            auteur: 1,
            date: DateTime(2026, 1, 12),
          ),
          throwsA(isA<StateError>()),
        );
        expect(await db.select(db.sessions).get(), isEmpty);
        expect(await db.select(db.sessionMois).get(), isEmpty);
        expect(await motifsEnBase('Session'), isEmpty);
      },
    );

    test('correction de brouillon : crash après audit → libellé inchangé, '
        'aucune ligne', () async {
      await sessionValideeAvecBareme();
      final brouillon = await sessions.creerSession(
        libelle: 'Brouillon 2027',
        dateDebut: DateTime(2027, 1, 1),
        dateFin: DateTime(2027, 12, 31),
        nbMois: 12,
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      await expectLater(
        sessionsQuiCassent().modifierBrouillon(
          brouillon.id!,
          libelle: 'Brouillon 2027 bis',
          auteur: 1,
          date: DateTime(2026, 1, 12),
        ),
        throwsA(isA<StateError>()),
      );
      final relue = await sessionRepo.parId(brouillon.id!);
      expect(relue!.libelle, 'Brouillon 2027');
      expect(await motifsEnBase('Session'), isEmpty);
    });

    test('validation : crash après audit → session restée brouillon, barème '
        'annulé avec la ligne', () async {
      final id = (await sessions.creerSession(
        libelle: 'S1 2026',
        dateDebut: DateTime(2026, 1, 1),
        dateFin: DateTime(2026, 12, 31),
        nbMois: 12,
        auteur: 1,
        date: DateTime(2026, 1, 1),
      )).id!;
      await expectLater(
        sessionsQuiCassent().validerSession(
          id,
          montantBareme: Montant.positif(12000),
          auteur: 1,
          date: DateTime(2026, 1, 12),
        ),
        throwsA(isA<StateError>()),
      );
      expect((await sessionRepo.parId(id))!.statut.name, 'brouillon');
      expect(await db.select(db.baremes).get(), isEmpty);
      expect(await motifsEnBase('Bareme'), isEmpty);
      expect(await motifsEnBase('Session'), isEmpty);
    });

    test(
      'suppression de brouillon : crash après audit → brouillon toujours là, '
      'aucune ligne',
      () async {
        final brouillon = await sessions.creerSession(
          libelle: 'Brouillon 2027',
          dateDebut: DateTime(2027, 1, 1),
          dateFin: DateTime(2027, 12, 31),
          nbMois: 12,
          auteur: 1,
          date: DateTime(2026, 1, 1),
        );
        await expectLater(
          sessionsQuiCassent().supprimerBrouillon(
            brouillon.id!,
            auteur: 1,
            date: DateTime(2026, 1, 12),
          ),
          throwsA(isA<StateError>()),
        );
        expect(await sessionRepo.parId(brouillon.id!), isNotNull);
        expect(await motifsEnBase('Session'), isEmpty);
      },
    );

    test(
      'clôture : crash après audit → session restée active, aucune ligne',
      () async {
        final id = await sessionValideeAvecBareme();
        await expectLater(
          sessionsQuiCassent().cloturerSession(
            id,
            auteur: 1,
            date: DateTime(2026, 1, 12),
          ),
          throwsA(isA<StateError>()),
        );
        expect((await sessionRepo.parId(id))!.statut.name, 'active');
        expect(await motifsEnBase('Session'), isEmpty);
      },
    );
  });

  group('VersementService.encaisser — audit dans la transaction (M2)', () {
    test(
      'crash après audit → ni versement, ni lettrage, ni ligne (solde intact)',
      () async {
        await sessionValideeAvecBareme();
        final (famille, p) = await familleAvecNommes(['Awa', 'B']);
        await automate().openMonth(); // janvier : 2 têtes × 10 = 20

        await expectLater(
          encaissementsQuiCassent().encaisser(
            familleId: famille,
            payeurPersonneId: p['Awa']!,
            montant: Montant.positif(15),
            date: DateTime(2026, 1, 12),
            encaissePar: 1,
          ),
          throwsA(isA<StateError>()),
        );
        expect(await db.select(db.versements).get(), isEmpty);
        expect(await db.select(db.imputations).get(), isEmpty);
        expect(await motifsEnBase('Versement'), isEmpty);
        expect(await caisse.soldeFamille(famille), 0);
      },
    );
  });

  group('DecaissementService — audit dans la transaction (M2)', () {
    test(
      'décaissement de secours : crash après audit → ni écriture, ni ligne',
      () async {
        await sessionValideeAvecBareme();
        final (famille, _) = await familleAvecNommes(['Awa']);

        await expectLater(
          decaissementsQuiCassent().decaisser(
            familleId: famille,
            montant: Montant.positif(5),
            motif: MotifDecaissement.secours,
            date: DateTime(2026, 1, 12),
            traitePar: 1,
          ),
          throwsA(isA<StateError>()),
        );
        expect(await db.select(db.decaissements).get(), isEmpty);
        expect(await motifsEnBase('Decaissement'), isEmpty);
      },
    );

    test(
      'remboursement (motif à crédit) : crash après audit → écriture annulée, '
      'crédit intact, aucune ligne',
      () async {
        await sessionValideeAvecBareme();
        final (famille, p) = await familleAvecNommes(['Awa', 'B']);
        await automate().openMonth(); // janvier : 20 dus
        // Crédit réel de 5 : trop-versé de 25 pour un dû de 20.
        await encaissements().encaisser(
          familleId: famille,
          payeurPersonneId: p['Awa']!,
          montant: Montant.positif(25),
          date: DateTime(2026, 1, 12),
          encaissePar: 1,
        );
        expect(await caisse.soldeFamille(famille), 5);

        await expectLater(
          decaissementsQuiCassent().decaisser(
            familleId: famille,
            montant: Montant.positif(5),
            motif: MotifDecaissement.rembourseCredit,
            date: DateTime(2026, 1, 12),
            traitePar: 1,
          ),
          throwsA(isA<StateError>()),
        );
        expect(await db.select(db.decaissements).get(), isEmpty);
        expect(await caisse.soldeFamille(famille), 5);
        expect(await motifsEnBase('Decaissement'), isEmpty);
      },
    );
  });
}

/// Décorateur : écrit RÉELLEMENT la ligne (dans la transaction courante de
/// l'appelant, même base), puis fait échouer le caller — le rollback doit
/// emporter écriture métier ET ligne (engagement M2).
class _EcritPuisLache implements JournalAuditWriter {
  _EcritPuisLache(this._interne);

  final JournalAuditWriter _interne;

  @override
  Future<void> journaliser(JournalAudit audit) async {
    await _interne.journaliser(audit);
    throw StateError('crash après le point audit');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
