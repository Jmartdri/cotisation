import 'package:cotisation/data/datasources/database.dart';
import '../../../domain/services/fake_journal_writer.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/encaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/obligation_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/journal_audit.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/financial/versement_service.dart';
import 'package:cotisation/domain/services/membership_service.dart';
import 'package:cotisation/domain/services/ouverture_mois_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/roles.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/drift.dart' show QueryRow, Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

Montant m(int v) => Montant.derive(v);

/// État lu sur la vue `obligation_detail` : ce que l'écran afficherait.
class DoDuMois {
  DoDuMois(this.row)
    : effectif = row.read<int>('effectif'),
      duNet = row.read<int>('montant_due') - row.read<int>('total_ajustements'),
      paye = row.read<int>('montant_paye'),
      statut = row.read<String>('statut');

  final QueryRow row;
  final int effectif;
  final int duNet;
  final int paye;
  final String statut;
}

/// Encaissements sur SQLite réel : le FIFO lettre vraiment (lignes
/// `imputations`, statuts d'obligation, vue `solde_famille`) et le
/// déclencheur b (règle 18) joue dans l'ouverture de mois.
void main() {
  /// Journal de test (règle 31) : les assertions relisent ici.
  late FakeJournalAuditWriter journal = FakeJournalAuditWriter();

  late AppDatabase db;
  late SessionService sessions;
  late FamilleService annuaire;
  late FamilleRepositoryImpl familles;
  late SessionRepositoryImpl sessionRepo;
  late BaremeRepositoryImpl baremes;
  late EncaissementRepositoryImpl cash;

  /// Horloge mobile : les scénarios la repositionnent avant chaque scène.
  var maintenant = DateTime(2026, 1, 1);

  VersementService caisse() => VersementService(
    encaissements: cash,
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
    onMoisOuvert: (_, _) => caisse().imputerCredit(),
  );

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    sessionRepo = SessionRepositoryImpl(db);
    familles = FamilleRepositoryImpl(db);
    baremes = BaremeRepositoryImpl(db);
    cash = EncaissementRepositoryImpl(db);
    sessions = SessionService(sessionRepo, baremes: baremes, journal: journal);
    annuaire = FamilleService(sessionRepo, familles, horloge: () => maintenant);
    maintenant = DateTime(2026, 1, 1);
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

  Future<(int familleId, Map<String, int> personnes)> familleAvecNommes(
    List<String> noms, {
    DateTime? entree,
  }) async {
    final ids = {for (final n in noms) n: await annuaire.creerPersonne(nom: n)};
    final creee = await annuaire.creerFamille(
      nom: 'Rakoto',
      membres: ids.values.toList(),
      dateEntree: entree ?? DateTime(2025, 12, 5),
    );
    return (creee.famille.id!, ids);
  }

  Future<DoDuMois> duDuMois(int familleId, DateTime premierDuMois) async {
    final rows = await db.customSelect('SELECT * FROM obligation_detail').get();
    final row = rows.firstWhere(
      (r) =>
          r.read<int>('famille_id') == familleId &&
          r.read<DateTime>('mois_debut') == premierDuMois,
    );
    return DoDuMois(row);
  }

  Future<void> annulerVersement(int versementId) =>
      (db.update(db.versements)..where((t) => t.id.equals(versementId))).write(
        const VersementsCompanion(statut: Value(StatutEcriture.annule)),
      );

  test(
    'encaisser lettre le mois ouvert : partiel, soldé, puis crédit',
    () async {
      await sessionValideeAvecBareme();
      final (famille, p) = await familleAvecNommes(['Awa', 'B', 'C', 'D']);
      await automate().openMonth(); // janvier : 4 × 10 = 40

      maintenant = DateTime(2026, 1, 12);
      final premier = await caisse().encaisser(
        familleId: famille,
        payeurPersonneId: p['Awa']!,
        montant: Montant.positif(25),
        date: DateTime(2026, 1, 12),
        encaissePar: 1,
      );
      expect(premier.lettres.single.montant, m(25));
      expect(premier.reliquat, Montant.zero);
      var janvier = await duDuMois(famille, DateTime(2026, 1));
      expect(janvier.statut, 'partiel');
      expect(janvier.paye, 25);
      expect(await cash.soldeFamille(famille), 0);

      maintenant = DateTime(2026, 1, 20);
      final second = await caisse().encaisser(
        familleId: famille,
        payeurPersonneId: p['Awa']!,
        montant: Montant.positif(35),
        date: DateTime(2026, 1, 20),
        encaissePar: 1,
      );
      janvier = await duDuMois(famille, DateTime(2026, 1));
      expect(janvier.statut, 'solde');
      expect(second.lettres.single.montant, m(15));
      expect(second.reliquat, m(20));
      expect(await cash.soldeFamille(famille), 20);
    },
  );

  test(
    '§5.1 Rakoto : 95 le 12/01, départ Jean le 20/01, février/mars soldés par crédit',
    () async {
      await sessionValideeAvecBareme();
      final (famille, p) = await familleAvecNommes(['Awa', 'B', 'C', 'Jean']);
      await automate().openMonth(); // janvier : 4 têtes = 40

      maintenant = DateTime(2026, 1, 12);
      await caisse().encaisser(
        familleId: famille,
        payeurPersonneId: p['Awa']!,
        montant: Montant.positif(95),
        date: DateTime(2026, 1, 12),
        encaissePar: 1,
      );
      expect((await duDuMois(famille, DateTime(2026, 1))).statut, 'solde');
      expect(await cash.soldeFamille(famille), 55);

      maintenant = DateTime(2026, 1, 20);
      final membres = await familles.membresDeFamille(famille);
      final jean = membres.firstWhere((a) => a.personneId == p['Jean']);
      await MembershipService(
        familles,
        sessionRepo,
        horloge: () => maintenant,
      ).retirerMembre(
        adhesionId: jean.id!,
        motifFin: MotifFinAdhesion.retrait,
        dateReelle: DateTime(2026, 1, 20),
        auteur: 1,
        date: DateTime(2026, 1, 20),
      );

      maintenant = DateTime(2026, 2, 1);
      await automate().openMonth(); // février : 3 têtes = 30, soldé par crédit
      final fevrier = await duDuMois(famille, DateTime(2026, 2));
      expect(fevrier.effectif, 3);
      expect(fevrier.statut, 'solde');
      expect(await cash.soldeFamille(famille), 25);

      maintenant = DateTime(2026, 3, 1);
      await automate().openMonth(); // mars : 30, crédit 25 → partiel −5
      final mars = await duDuMois(famille, DateTime(2026, 3));
      expect(mars.statut, 'partiel');
      expect(mars.paye, 25);
      expect(await cash.soldeFamille(famille), 0);

      // Imputations du versement : 40 + 30 + 25 = 95, seq_fifo 1, 2, 3.
      final lignes = await db.select(db.imputations).get();
      expect(lignes.map((l) => l.montant), [40, 30, 25]);
      expect(lignes.map((l) => l.seqFifo), [1, 2, 3]);
    },
  );

  test(
    'déclencheur b : une ouverture éponge l’arriéré puis le nouveau mois',
    () async {
      await sessionValideeAvecBareme();
      final (famille, p) = await familleAvecNommes(['Awa']);
      await automate().openMonth(); // janvier : 10

      maintenant = DateTime(2026, 2, 15);
      await caisse().encaisser(
        familleId: famille,
        payeurPersonneId: p['Awa']!,
        montant: Montant.positif(25),
        date: maintenant,
        encaissePar: 1,
      );
      expect(await cash.soldeFamille(famille), 15);

      maintenant = DateTime(2026, 4, 1);
      await automate().openMonth(); // février ET mars ouverts, payés sur crédit
      expect((await duDuMois(famille, DateTime(2026, 2))).statut, 'solde');
      final mars = await duDuMois(famille, DateTime(2026, 3));
      expect(mars.statut, 'partiel');
      expect(mars.paye, 5);
      expect(await cash.soldeFamille(famille), 0);
    },
  );

  test(
    'rejeu après contre-passation du dernier versement : rien d’autre ne bouge',
    () async {
      await sessionValideeAvecBareme();
      final (famille, p) = await familleAvecNommes(['Awa']);
      await automate().openMonth(); // janvier : 10
      maintenant = DateTime(2026, 2, 1);
      await automate().openMonth(); // février : 10

      await caisse().encaisser(
        familleId: famille,
        payeurPersonneId: p['Awa']!,
        montant: Montant.positif(10),
        date: DateTime(2026, 1, 5),
        encaissePar: 1,
      );
      final v2 = await caisse().encaisser(
        familleId: famille,
        payeurPersonneId: p['Awa']!,
        montant: Montant.positif(10),
        date: DateTime(2026, 1, 20),
        encaissePar: 1,
      );

      await annulerVersement(v2.versement.id!);
      await caisse().replayFifo(famille);

      expect((await duDuMois(famille, DateTime(2026, 1))).statut, 'solde');
      expect((await duDuMois(famille, DateTime(2026, 2))).statut, 'enAttente');
      expect(await cash.soldeFamille(famille), 0);
      // Les lignes annulées subsistent (D28) : le rejeu a réécrit V1 (une
      // lettre annulée + une lettre valide) et annulé la lettre de V2.
      final lignes = await db.select(db.imputations).get();
      expect(
        lignes.where((l) => l.statut == StatutImputation.valide),
        hasLength(1),
      );
      expect(
        lignes.where((l) => l.statut == StatutImputation.annulee),
        hasLength(2),
      );
    },
  );

  test(
    'rejeu : annuler le premier versement fait remonter le second sur janvier',
    () async {
      await sessionValideeAvecBareme();
      final (famille, p) = await familleAvecNommes(['Awa']);
      await automate().openMonth(); // janvier : 10
      maintenant = DateTime(2026, 2, 1);
      await automate().openMonth(); // février : 10

      final v1 = await caisse().encaisser(
        familleId: famille,
        payeurPersonneId: p['Awa']!,
        montant: Montant.positif(10),
        date: DateTime(2026, 1, 5),
        encaissePar: 1,
      );
      await caisse().encaisser(
        familleId: famille,
        payeurPersonneId: p['Awa']!,
        montant: Montant.positif(10),
        date: DateTime(2026, 1, 20),
        encaissePar: 1,
      );

      await annulerVersement(v1.versement.id!);
      await caisse().replayFifo(famille);

      // V2 (20/01) déborde sur janvier, le plus ancien ; février repart à zéro.
      expect((await duDuMois(famille, DateTime(2026, 1))).statut, 'solde');
      final fevrier = await duDuMois(famille, DateTime(2026, 2));
      expect(fevrier.paye, 0);
      expect(fevrier.statut, 'enAttente');
      expect(await cash.soldeFamille(famille), 0);
    },
  );

  test(
    'règle 14 : un montant non positif est refusé avant toute écriture',
    () async {
      await sessionValideeAvecBareme();
      final (famille, p) = await familleAvecNommes(['Awa']);
      await expectLater(
        caisse().encaisser(
          familleId: famille,
          payeurPersonneId: p['Awa']!,
          montant: Montant.zero,
          date: DateTime(2026, 1, 12),
          encaissePar: 1,
        ),
        throwsA(isA<DomainError>()),
      );
      expect(await db.select(db.versements).get(), isEmpty);
    },
  );

  test(
    'D38 : une date de versement future est refusée avant toute écriture',
    () async {
      await sessionValideeAvecBareme();
      final (famille, p) = await familleAvecNommes(['Awa']);
      maintenant = DateTime(2026, 1, 10);
      await expectLater(
        caisse().encaisser(
          familleId: famille,
          payeurPersonneId: p['Awa']!,
          montant: Montant.positif(10),
          date: DateTime(2026, 1, 11),
          encaissePar: 1,
        ),
        throwsA(isA<DomainError>()),
      );
      // La veille et le jour même passent (backfill des encaissements passés).
      await caisse().encaisser(
        familleId: famille,
        payeurPersonneId: p['Awa']!,
        montant: Montant.positif(10),
        date: DateTime(2026, 1, 10, 23, 59),
        encaissePar: 1,
      );
      expect(await db.select(db.versements).get(), hasLength(1));
    },
  );

  group('Trace journal (règle 31, 6.4)', () {
    test(
      'encaisser : une ligne Versement création signée par encaisse_par',
      () async {
        await sessionValideeAvecBareme();
        final (famille, p) = await familleAvecNommes(['Awa']);
        await automate().openMonth();
        // encaisse_par est une FK : l'encaisseur est un compte réel.
        final caissier = await db
            .into(db.utilisateurs)
            .insert(
              UtilisateursCompanion.insert(
                nom: 'Gaëlle',
                role: RoleUtilisateur.operateur,
                dateCreation: DateTime(2026, 1, 1),
              ),
            );
        final avant = journal.journal.length;
        final r = await caisse().encaisser(
          familleId: famille,
          payeurPersonneId: p['Awa']!,
          montant: Montant.positif(10),
          date: DateTime(2026, 1, 1),
          encaissePar: caissier,
        );
        final ligne = journal.journal.sublist(avant).single;
        expect(ligne.objet, 'Versement');
        expect(ligne.auteur, caissier); // encaisse_par signe, pas l'automate
        expect(ligne.objetId, r.versement.id);
        expect(ligne.operation, OperationAudit.creation);
        expect(ligne.motif, contains('10 Ar'));
      },
    );
  });
}
