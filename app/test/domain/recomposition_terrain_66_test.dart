import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/encaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/obligation_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/financial/versement_service.dart';
import 'package:cotisation/domain/services/ouverture_mois_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:drift/drift.dart' show QueryRow;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'services/fake_journal_writer.dart';

/// Lot 6.6 — Tâche 7 : recomposition **bout en bout** du scénario terrain
/// d'APK 1.4.0+5 (RETOURS R1/R5/R9), horloge figée au 27/12/2026 :
/// session recréée après coup, tarif saisi le 20/12 seulement, rattrapage
/// des 12 mois d'un coup, famille créée « aujourd'hui » qui ne paie rien
/// avant janvier 2027, et versement daté d'août 2025 parti en crédit (R1)
/// que l'ouverture impute FIFO sur juillet-août (déclencheur b, R7).
///
/// Harnais SQLite réel, comme `services/financial/versement_service_test.dart` :
/// les fakes purs du domaine n'ont pas de couche encaissement — le FIFO et le
/// déclencheur b ne vivent que dans la composition réelle.
void main() {
  late FakeJournalAuditWriter journal;

  late AppDatabase db;
  late SessionRepositoryImpl sessionRepo;
  late FamilleRepositoryImpl familles;
  late BaremeRepositoryImpl baremes;
  late EncaissementRepositoryImpl cash;
  late SessionService sessions;
  late FamilleService annuaire;

  /// « Aujourd'hui » du scénario : figé au 27/12/2026 du début à la fin.
  final maintenant = DateTime(2026, 12, 27);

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
    journal = FakeJournalAuditWriter();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    sessionRepo = SessionRepositoryImpl(db);
    familles = FamilleRepositoryImpl(db);
    baremes = BaremeRepositoryImpl(db);
    cash = EncaissementRepositoryImpl(db);
    sessions = SessionService(sessionRepo, baremes: baremes, journal: journal);
    annuaire = FamilleService(sessionRepo, familles, horloge: () => maintenant);
  });
  tearDown(() => db.close());

  Montant m(int v) => Montant.positif(v);

  Future<List<QueryRow>> lignesDuMois() =>
      db.customSelect('SELECT * FROM obligation_detail').get();

  /// Ce que l'écran afficherait pour (famille, mois) sur la vue réelle.
  Future<(String statut, int du, int paye)> duDuMois(
    int familleId,
    DateTime premierDuMois,
  ) async {
    final rows = await lignesDuMois();
    final row = rows.firstWhere(
      (r) =>
          r.read<int>('famille_id') == familleId &&
          r.read<DateTime>('mois_debut') == premierDuMois,
    );
    return (
      row.read<String>('statut'),
      row.read<int>('montant_due') - row.read<int>('total_ajustements'),
      row.read<int>('montant_paye'),
    );
  }

  test(
    'scénario opérateur 27/12/2026 : rattrapage 12 mois au tarif, famille du '
    'jour hors des mois ouverts, crédit d\'août 2025 épongé à l\'ouverture',
    () async {
      // Les 12 1ers échus de la session, chronologiques (juil. 2025 → juin 2026).
      final echus = List.generate(12, (i) => DateTime(2025, 7 + i, 1));

      // — Étape 1 (R9-a) : brouillon 01/07/2025 → 30/06/2026 créé après coup,
      // tarif 5 000 Ar saisi seulement le 20/12/2026, puis validation.
      final s1 = (await sessions.creerSession(
        libelle: 'Cotisation 2025-2026',
        dateDebut: DateTime(2025, 7, 1),
        dateFin: DateTime(2026, 6, 30),
        nbMois: 12,
        auteur: 1,
        date: DateTime(2026, 12, 20),
      )).id!;
      await sessions.validerSession(
        s1,
        montantBareme: m(5000),
        auteur: 1,
        date: DateTime(2026, 12, 20),
      );

      final tarif = await baremes.appliquantAu(s1, DateTime(2025, 7, 1));
      expect(
        tarif,
        isNotNull,
        reason: 'le tarif saisi le 20/12/2026 doit couvrir juillet 2025 (T1)',
      );
      expect(tarif!.montant.value, 5000);

      // — Étape 2 : famille 1 inscrite depuis avant juillet (feuille
      // « Inscrire à la session », T4 : entrée 30/06/2025 → effet 01/07/2025).
      final awa = await annuaire.creerPersonne(nom: 'Awa');
      final beta = await annuaire.creerPersonne(nom: 'Beta');
      final famille1 = await annuaire.creerFamilleHorsSession(
        nom: 'Rakoto',
        membres: [awa, beta],
        dateEntree: DateTime(2025, 6, 30),
      );
      final adhesion1 = await annuaire.inscrireFamilleDansSession(
        familleId: famille1.id!,
        sessionId: s1,
        dateEntree: DateTime(2025, 6, 30),
      );
      expect(adhesion1.estActive, isTrue);
      expect(
        adhesion1.periode.debutEffet,
        DateTime(2025, 6, 1),
        reason:
            '6.7 : inscrite fin juin → effet juin, elle compte dès le '
            'premier mois de la session',
      );

      // — Étape 3 (règle 4 neuve 6.7) : famille créée « aujourd'hui »
      // (27/12/2026) dans la session active au terme dépassé → autorisée
      // (arbitrage 26/12), effet 01/12/2026 — postérieur aux mois de la
      // session (juil. 2025 → juin 2026), donc rien à lui facturer ici.
      final faniry = await annuaire.creerPersonne(nom: 'Faniry');
      final creee2 = await annuaire.creerFamille(
        nom: 'Rasoazara',
        membres: [faniry],
      );
      expect(creee2.adhesion.sessionId, s1);
      expect(creee2.adhesion.estActive, isTrue);
      expect(
        creee2.adhesion.periode.debutEffet,
        DateTime(2026, 12, 1),
        reason: '6.7 : effet dès le 1er du mois de la date saisie',
      );

      // — Étape 4 (R1) : versement famille 1 daté août 2025, saisi alors
      // qu'AUCUN mois n'est encore ouvert → tout part en crédit, rien n'est
      // perdu.
      final versement = await caisse().encaisser(
        familleId: famille1.id!,
        payeurPersonneId: awa,
        montant: m(25000),
        date: DateTime(2025, 8, 15),
        encaissePar: 1,
      );
      expect(versement.lettres, isEmpty, reason: 'aucune dette ouverte (R1)');
      expect(versement.reliquat.value, 25000);
      expect(await cash.soldeFamille(famille1.id!), 25000);
      expect(await lignesDuMois(), isEmpty, reason: 'aucune dette avant 2027');

      // — Étape 5 (R9-b/c) : l'automate rattrape les 12 mois d'un coup, au
      // tarif de la session, sans silence.
      final r = await automate().openMonth();
      expect(
        r.moisOuverts,
        List.generate(12, (i) => (s1, echus[i])),
        reason: 'rattrapage juillet → juin, dans l ordre chronologique',
      );
      expect(r.moisSansTarif, isEmpty);
      expect(r.obligations, hasLength(12));
      expect(
        r.obligations.map((o) => o.familleId).toSet(),
        {famille1.id},
        reason: 'seule la famille dont l effet couvre le mois est facturée',
      );
      for (final creee in r.obligations) {
        expect(creee.obligation.montantDue.value, 2 * 5000);
      }
      expect(
        r.obligations.map((o) => o.obligation.sessionMoisId).toSet(),
        hasLength(12),
        reason: 'la famille inscrite avant juillet est facturée chaque mois',
      );

      // — Étape 6 (R7, déclencheur b) : le crédit d'août 2025 s'est épongé
      // à l'ouverture, FIFO du plus ancien — juillet et août soldés, le
      // résiduel 5 000 part sur septembre, jamais sur une famille neuve.
      expect(await duDuMois(famille1.id!, DateTime(2025, 7, 1)), (
        'solde',
        10000,
        10000,
      ));
      expect(await duDuMois(famille1.id!, DateTime(2025, 8, 1)), (
        'solde',
        10000,
        10000,
      ));
      expect(
        await duDuMois(famille1.id!, DateTime(2025, 9, 1)),
        ('partiel', 10000, 5000),
        reason: 'crédit résiduel consommé aux ouvertures suivantes',
      );
      for (final mois in echus.skip(3)) {
        expect(await duDuMois(famille1.id!, mois), ('enAttente', 10000, 0));
      }
      expect(await cash.soldeFamille(famille1.id!), 0);

      final lettres = await db.select(db.imputations).get();
      expect(lettres.map((l) => l.montant), [10000, 10000, 5000]);
      expect(lettres.map((l) => l.seqFifo), [1, 2, 3]);

      // — Étape 7 (règle 4 neuve 6.7) : la famille du 27/12 n'a AUCUNE ligne
      // — son effet (décembre 2026) ne recouvre aucun des mois ouverts, tous
      // antérieurs (juil. 2025 → juin 2026).
      final lignesF2 = (await lignesDuMois())
          .where((row) => row.read<int>('famille_id') == creee2.famille.id)
          .toList();
      expect(
        lignesF2,
        isEmpty,
        reason:
            'effet 01/12/2026 : aucun mois ouvert de la session ne la '
            'couvre, elle ne paie rien dans ce rattrapage',
      );
    },
  );
}
