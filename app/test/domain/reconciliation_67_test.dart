import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/encaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/obligation_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/adhesion_famille.dart';
import 'package:cotisation/domain/services/facturation_famille_service.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/financial/versement_service.dart';
import 'package:cotisation/domain/services/membership_service.dart';
import 'package:cotisation/domain/services/ouverture_mois_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/drift.dart' show QueryRow, Value, Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'services/fake_journal_writer.dart';

/// Lot 6.7 — Tâche 3 : réconciliation des lignes de facture (E2/E3).
///
/// Harnais SQLite réel (comme `recomposition_terrain_66_test`) : la
/// réconciliation est une fonction **nue** branchée dans la transaction des
/// déclencheurs — seules la vraie base et la vraie caisse prouvent
/// l'atomicité, le FIFO et l'idempotence.
void main() {
  late FakeJournalAuditWriter journal;

  late AppDatabase db;
  late SessionRepositoryImpl sessionRepo;
  late FamilleRepositoryImpl familles;
  late BaremeRepositoryImpl baremes;
  late EncaissementRepositoryImpl cash;
  late SessionService sessions;

  /// Fixture « unité » : SANS db → jamais de réconciliation automatique ;
  /// les tests pilotent la réconciliation à la main. Les déclencheurs
  /// câblés sont construits dans leur test, avec db.
  late FamilleService annuaire;

  /// « Aujourd'hui » du lot : le 27/12/2026, comme sur le terrain.
  final maintenant = DateTime(2026, 12, 27);

  VersementService caisse() => VersementService(
    encaissements: cash,
    horloge: () => maintenant,
    journal: journal,
  );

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

  /// Session 2026 (janvier → décembre) validée au tarif 5 000 Ar, puis les
  /// 12 mois ouverts **avant toute famille** : la réconciliation joue donc
  /// en session entièrement ouverte — le cas du rattrapage.
  Future<int> session2026Ouverte() async {
    final s = (await sessions.creerSession(
      libelle: 'Session 2026',
      dateDebut: DateTime(2026, 1, 1),
      dateFin: DateTime(2026, 12, 31),
      nbMois: 12,
      auteur: 1,
      date: maintenant,
    )).id!;
    await sessions.validerSession(
      s,
      montantBareme: m(5000),
      auteur: 1,
      date: maintenant,
    );
    final r = await automate().openMonth();
    expect(r.obligations, isEmpty, reason: 'aucune famille avant l ouverture');
    return s;
  }

  Future<ResultatReconciliation> reconcilier(
    int sessionId,
    int familleId,
    DateTime depuis,
  ) => db.transaction(
    () =>
        reconcilierLignesFamille(db, sessionId, familleId, depuis, maintenant),
  );

  /// Ce que l'écran lirait (statut, dû net, payé) pour (famille, mois).
  Future<(String, int, int)> duDuMois(int familleId, DateTime premier) async {
    final rows = await db
        .customSelect(
          'SELECT * FROM obligation_detail WHERE famille_id = ? AND mois_debut = ?',
          variables: [Variable<int>(familleId), Variable<DateTime>(premier)],
        )
        .get();
    final row = rows.single;
    return (
      row.read<String>('statut'),
      row.read<int>('du_net'),
      row.read<int>('montant_paye'),
    );
  }

  Future<List<QueryRow>> lignesDe(int familleId, DateTime premier) => db
      .customSelect(
        '''SELECT l.* FROM obligation_lignes l
           JOIN obligation_mensuelles o ON o.id = l.obligation_id
           JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
           JOIN session_mois sm ON sm.id = o.session_mois_id
           WHERE ac.famille_id = ? AND sm.debut = ? ORDER BY l.id''',
        variables: [Variable<int>(familleId), Variable<DateTime>(premier)],
      )
      .get();

  Future<int> totalLignesFamille(int familleId) => db
      .customSelect(
        '''SELECT COALESCE(SUM(l.montant), 0) AS s FROM obligation_lignes l
       JOIN obligation_mensuelles o ON o.id = l.obligation_id
       JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
       WHERE ac.famille_id = ? AND l.statut = 'active' ''',
        variables: [Variable<int>(familleId)],
      )
      .get()
      .then((rows) => rows.single.read<int>('s'));

  Future<List<String>> motifsReconciliation() => db
      .customSelect(
        "SELECT motif FROM journal_audits WHERE motif LIKE 'Réconciliation%'",
      )
      .get()
      .then((rows) => [for (final r in rows) r.read<String>('motif')]);

  group('67 — réconciliation des lignes de facture', () {
    test(
      '67 — entrée rétroactive : les mois ouverts sont facturés, idempotence '
      'triple, aperçu égal à la somme relue',
      () async {
        final s = await session2026Ouverte();
        final awa = await annuaire.creerPersonne(nom: 'Awa');
        final creee = await annuaire.creerFamille(
          nom: 'Rakoto',
          membres: [awa],
          dateEntree: DateTime(2026, 10, 1),
        );
        final f = creee.famille.id!;

        // Mode lecture (E5) : annonce exactement le rattrapage, n'écrit rien.
        final ap = await apercuReconciliation(
          db,
          sessionId: s,
          familleId: f,
          depuisMois: DateTime(2026, 10, 1),
          aujourdhui: maintenant,
        );
        expect(
          (ap.nbMois, ap.premier, ap.dernier, ap.totalBrut),
          (3, DateTime(2026, 10, 1), DateTime(2026, 12, 1), 15000),
        );
        expect(await totalLignesFamille(f), 0, reason: 'l aperçu n écrit pas');

        // Écriture : mêmes champs (focus de revue 6 — aperçu = vérité).
        final r1 = await reconcilier(s, f, DateTime(2026, 10, 1));
        expect(
          (r1.nbMois, r1.premier, r1.dernier, r1.totalBrut),
          (3, DateTime(2026, 10, 1), DateTime(2026, 12, 1), 15000),
        );
        expect((r1.lignesCrees, r1.lignesAnnulees), (3, 0));
        expect(await totalLignesFamille(f), 15000, reason: 'relu en base');
        for (final mois in [
          DateTime(2026, 10, 1),
          DateTime(2026, 11, 1),
          DateTime(2026, 12, 1),
        ]) {
          expect(await duDuMois(f, mois), ('enAttente', 5000, 0));
        }

        // Idempotence 1 — rejouée : plus rien ne bouge.
        final r2 = await reconcilier(s, f, DateTime(2026, 10, 1));
        expect((r2.lignesCrees, r2.lignesAnnulees), (0, 0));
        expect(await totalLignesFamille(f), 15000);

        // Idempotence 2 — l'automate repasse : aucun mois, aucune ligne.
        final ouv = await automate().openMonth();
        expect(ouv.moisOuverts, isEmpty);
        expect(await totalLignesFamille(f), 15000);

        // Idempotence 3 — redémarrage : services neufs sur la même base,
        // le crédit n'est jamais consommé deux fois (solde relu).
        final soldeAvant = await cash.soldeFamille(f);
        final r3 = await db.transaction(
          () => reconcilierLignesFamille(
            db,
            s,
            f,
            DateTime(2026, 10, 1),
            DateTime(2026, 12, 27),
          ),
        );
        expect((r3.lignesCrees, r3.lignesAnnulees), (0, 0));
        expect(await totalLignesFamille(f), 15000);
        expect(await cash.soldeFamille(f), soldeAvant);

        // Règle 31 : une seule ligne d'audit, formatée, dans la transaction.
        expect(await motifsReconciliation(), [
          'Réconciliation Rakoto : 3 lignes créées, 0 annulées '
              '(octobre 2026–décembre 2026)',
        ]);
      },
    );

    test('67 — crédit existant 8 000 : la réconciliation l\'impute en FIFO, '
        'rattrapage 3 × 5 000, résiduel dû 7 000', () async {
      final s = await session2026Ouverte();
      final awa = await annuaire.creerPersonne(nom: 'Awa');
      final creee = await annuaire.creerFamille(
        nom: 'Rakoto',
        membres: [awa],
        dateEntree: DateTime(2026, 10, 1),
      );
      final f = creee.famille.id!;
      final v = await caisse().encaisser(
        familleId: f,
        payeurPersonneId: awa,
        montant: m(8000),
        date: maintenant,
        encaissePar: 1,
      );
      expect(v.reliquat.value, 8000, reason: 'aucune dette : tout en crédit');
      expect(await cash.soldeFamille(f), 8000);

      await reconcilier(s, f, DateTime(2026, 10, 1));

      expect(await duDuMois(f, DateTime(2026, 10, 1)), ('solde', 5000, 5000));
      expect(await duDuMois(f, DateTime(2026, 11, 1)), ('partiel', 5000, 3000));
      expect(await duDuMois(f, DateTime(2026, 12, 1)), ('enAttente', 5000, 0));
      expect(await cash.soldeFamille(f), 0);

      // Rejouée : le crédit n'est jamais consommé deux fois.
      await reconcilier(s, f, DateTime(2026, 10, 1));
      expect(await duDuMois(f, DateTime(2026, 11, 1)), ('partiel', 5000, 3000));
      expect(await cash.soldeFamille(f), 0);
    });

    test('67 — résiliée puis réinscrite : ni facture ni ligne dupliquée '
        '(focus de revue 3)', () async {
      final s = await session2026Ouverte();
      final awa = await annuaire.creerPersonne(nom: 'Awa');
      final creee = await annuaire.creerFamille(
        nom: 'Rakoto',
        membres: [awa],
        dateEntree: DateTime(2026, 11, 1),
      );
      final f = creee.famille.id!;
      await reconcilier(s, f, DateTime(2026, 11, 1));
      expect(await totalLignesFamille(f), 10000);

      // Résiliation crue (aucune méthode de service pour ce geste).
      await (db.update(
        db.adhesionCotisations,
      )..where((t) => t.familleId.equals(f))).write(
        const AdhesionCotisationsCompanion(
          statut: Value(StatutAdhesionCotisation.resilee),
        ),
      );
      await annuaire.inscrireFamilleDansSession(
        familleId: f,
        sessionId: s,
        dateEntree: DateTime(2026, 12, 1),
      );

      final r = await reconcilier(s, f, DateTime(2026, 11, 1));
      expect(r.lignesCrees, 0, reason: 'têtes déjà portées, jamais de doublon');
      for (final mois in [DateTime(2026, 11, 1), DateTime(2026, 12, 1)]) {
        final factures = await db
            .customSelect(
              '''SELECT o.id FROM obligation_mensuelles o
               JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
               JOIN session_mois sm ON sm.id = o.session_mois_id
               WHERE ac.famille_id = ? AND sm.debut = ?''',
              variables: [Variable<int>(f), Variable<DateTime>(mois)],
            )
            .get();
        expect(factures, hasLength(1), reason: 'une facture par mois');
        final actives = (await lignesDe(
          f,
          mois,
        )).where((l) => l.read<String>('statut') == 'active');
        expect(actives, hasLength(1), reason: 'une ligne active par tête');
      }
    });

    test('67 — sortie datée annule les lignes, réentrée datée les recrée sans '
        'réécrire la ligne annulée (arbitrage de mars)', () async {
      final s = await session2026Ouverte();
      final awa = await annuaire.creerPersonne(nom: 'Awa');
      final bina = await annuaire.creerPersonne(nom: 'Bina');
      final creee = await annuaire.creerFamille(
        nom: 'Rakoto',
        membres: [awa, bina],
        dateEntree: DateTime(2026, 2, 1),
      );
      final f = creee.famille.id!;
      final r0 = await reconcilier(s, f, DateTime(2026, 2, 1));
      expect(r0.lignesCrees, 22, reason: 'février → décembre, 2 têtes × 11');

      // Awa part le 20/02 : février compte encore (inclusif 6.7),
      // ses lignes de mars → décembre sont annulées.
      final membres = MembershipService(
        familles,
        sessionRepo,
        horloge: () => maintenant,
      );
      final adhesionAwa = (await familles.membresDeFamille(
        f,
      )).firstWhere((a) => a.personneId == awa);
      await membres.retirerMembre(
        adhesionId: adhesionAwa.id!,
        motifFin: MotifFinAdhesion.retrait,
        dateReelle: DateTime(2026, 2, 20),
        auteur: 1,
        date: maintenant,
      );
      final r1 = await reconcilier(s, f, DateTime(2026, 2, 1));
      expect(r1.lignesAnnulees, 10);
      expect(
        await totalLignesFamille(f),
        60000,
        reason: 'les 11 lignes de Bina plus la ligne de février d Awa',
      );
      expect(await duDuMois(f, DateTime(2026, 2, 1)), ('enAttente', 10000, 0));
      expect(await duDuMois(f, DateTime(2026, 3, 1)), ('enAttente', 5000, 0));

      // Réentrée le 1ᵉʳ mars : lignes RECÉÉES (la ligne annulée reste la
      // trace), factures réactivées au statut recalculé.
      await familles.insererAdhesionFamille(
        AdhesionFamille.entree(
          personneId: awa,
          familleId: f,
          debut: DateTime(2026, 3, 1),
        ),
      );
      final r2 = await reconcilier(s, f, DateTime(2026, 3, 1));
      expect(r2.lignesCrees, 10);
      final mars = await lignesDe(f, DateTime(2026, 3, 1));
      expect(mars, hasLength(3), reason: '1 annulée + 2 actives');
      expect(
        mars.where(
          (l) =>
              l.read<int?>('membre_id') == awa &&
              l.read<String>('statut') == 'annulee',
        ),
        hasLength(1),
        reason: 'la ligne annulée survit comme trace',
      );
      expect(await duDuMois(f, DateTime(2026, 3, 1)), ('enAttente', 10000, 0));
    });

    test('67 — mois sans ligne active ni paiement : facture annulée ; paiement '
        'présent : lexcédent repart en crédit (cas 4, règle 25)', () async {
      final s = await session2026Ouverte();
      final cilo = await annuaire.creerPersonne(nom: 'Cilo');
      final creee = await annuaire.creerFamille(
        nom: 'Raso',
        membres: [cilo],
        dateEntree: DateTime(2026, 10, 1),
      );
      final f = creee.famille.id!;
      await reconcilier(s, f, DateTime(2026, 10, 1));
      // Le FIFO solde les plus anciens : octobre et novembre sont payés.
      await caisse().encaisser(
        familleId: f,
        payeurPersonneId: cilo,
        montant: m(10000),
        date: maintenant,
        encaissePar: 1,
      );

      // Départ le 15/10 : novembre et décembre ne comptent plus. Les deux
      // lignes sont annulées, mais novembre est DÉJÀ PAYÉ → pas
      // d'annulation silencieuse : l'ajustement à la baisse ramène le dû
      // au payé (cas 4). Décembre, sans ligne ni paiement, est annulé.
      final membres = MembershipService(
        familles,
        sessionRepo,
        horloge: () => maintenant,
      );
      final adhesion = (await familles.membresDeFamille(f)).single;
      await membres.retirerMembre(
        adhesionId: adhesion.id!,
        motifFin: MotifFinAdhesion.retrait,
        dateReelle: DateTime(2026, 10, 15),
        auteur: 1,
        date: maintenant,
      );
      await reconcilier(s, f, DateTime(2026, 10, 1));

      expect(await duDuMois(f, DateTime(2026, 10, 1)), ('solde', 5000, 5000));
      final nov = await duDuMois(f, DateTime(2026, 11, 1));
      expect(nov.$2, 0, reason: 'la ligne annulée ne doit plus rien');
      expect(
        nov.$3,
        0,
        reason: 'l imputation est reprise, jamais la trace du versement',
      );
      expect(
        await duDuMois(f, DateTime(2026, 12, 1)),
        ('annulee', 0, 0),
        reason: 'mois sans ligne active ni paiement',
      );
      expect(
        await cash.soldeFamille(f),
        5000,
        reason: 'l excédent payé repart en crédit (règle 25)',
      );
      final ajuste =
          (await db
                  .customSelect(
                    "SELECT COUNT(*) AS n FROM ajustements_obligations "
                    "WHERE statut = 'valide'",
                  )
                  .get())
              .single
              .read<int>('n');
      expect(
        ajuste,
        0,
        reason: 'aucun ajustement inventé par la réconciliation',
      );
    });

    test('67 — erreur injectée en pleine réconciliation : rien n est écrit, '
        'la participation est roulée aussi', () async {
      await session2026Ouverte();
      final awa = await annuaire.creerPersonne(nom: 'Awa');
      final creee = await annuaire.creerFamille(
        nom: 'Rakoto',
        membres: [awa],
        dateEntree: DateTime(2026, 10, 1),
      );
      final f = creee.famille.id!;
      final bina = await annuaire.creerPersonne(nom: 'Bina');

      await expectLater(
        db.transaction(() async {
          await familles.insererAdhesionFamille(
            AdhesionFamille.entree(
              personneId: bina,
              familleId: f,
              debut: DateTime(2026, 10, 1),
            ),
          );
          // L erreur est ici : session inconnue du moteur.
          await reconcilierLignesFamille(
            db,
            4242,
            f,
            DateTime(2026, 10, 1),
            maintenant,
          );
        }),
        throwsA(isA<ValidationError>()),
      );

      expect(
        await familles.membresDeFamille(f),
        hasLength(1),
        reason: 'la participation du même geste est roulée aussi',
      );
      expect(await totalLignesFamille(f), 0);
      expect(await motifsReconciliation(), isEmpty);
    });

    test('Règle 38 (R12) : entrée avant le début de session refusée à la '
        'création ET à l\'inscription (fenêtre nommée) — la tolérance 6.7 T9 '
        'est supersédée', () async {
      final s = (await sessions.creerSession(
        libelle: 'Session 2026-2027',
        dateDebut: DateTime(2026, 9, 1),
        dateFin: DateTime(2027, 8, 31),
        nbMois: 12,
        auteur: 1,
        date: maintenant,
      )).id!;
      await sessions.validerSession(
        s,
        montantBareme: m(5000),
        auteur: 1,
        date: maintenant,
      );

      await expectLater(
        annuaire.creerFamille(
          nom: 'Rakoto',
          membres: [],
          dateEntree: DateTime(2026, 8, 15),
          sessionId: s,
        ),
        throwsA(
          isA<EntreeAvantSessionError>().having(
            (e) => e.message,
            'message',
            contains('01/09/2026'),
          ),
        ),
      );
      // Règle 38 : la feuille « Inscrire à la session » est bornée à la
      // fenêtre elle aussi — la saisie retardataire reste libre ENTRE les
      // deux dates de la session, jamais avant la première.
      final horsSession = await annuaire.creerFamilleHorsSession(
        nom: 'Bina',
        membres: [],
      );
      await expectLater(
        annuaire.inscrireFamilleDansSession(
          familleId: horsSession.id!,
          sessionId: s,
          dateEntree: DateTime(2026, 8, 15),
        ),
        throwsA(
          isA<EntreeHorsFenetreError>().having(
            (e) => e.message,
            'message',
            allOf(contains('01/09/2026'), contains('31/08/2027')),
          ),
        ),
      );

      // Date dans la fenêtre : acceptée (le garde ne mord pas ailleurs).
      final retardee = await annuaire.inscrireFamilleDansSession(
        familleId: horsSession.id!,
        sessionId: s,
        dateEntree: DateTime(2026, 9, 15),
      );
      expect(retardee.estActive, isTrue);

      final ok = await annuaire.creerFamille(
        nom: 'Faniry',
        membres: [],
        dateEntree: DateTime(2026, 9, 15),
        sessionId: s,
      );
      expect(ok.adhesion.estActive, isTrue);
    });

    test('67 — déclencheurs câblés : création datée et ajout daté réconcilient '
        'dans leur propre transaction', () async {
      await session2026Ouverte();
      final annuaireReel = FamilleService(
        sessionRepo,
        familles,
        horloge: () => maintenant,
        db: db,
      );
      final membresReels = MembershipService(
        familles,
        sessionRepo,
        horloge: () => maintenant,
        db: db,
      );

      final awa = await annuaireReel.creerPersonne(nom: 'Awa');
      final creee = await annuaireReel.creerFamille(
        nom: 'Rakoto',
        membres: [awa],
        dateEntree: DateTime(2026, 10, 1),
      );
      final f = creee.famille.id!;
      expect(
        await totalLignesFamille(f),
        15000,
        reason: 'la création facture aussitôt les mois ouverts',
      );
      expect(await motifsReconciliation(), hasLength(1));

      final bina = await annuaireReel.creerPersonne(nom: 'Bina');
      await membresReels.ajouterMembre(
        familleId: f,
        personneId: bina,
        dateRejoindre: DateTime(2026, 11, 1),
        auteur: 1,
        date: maintenant,
      );
      expect(
        await duDuMois(f, DateTime(2026, 11, 1)),
        ('enAttente', 10000, 0),
        reason: 'Bina rejoint en novembre : sa ligne naît ce mois ouvert',
      );
      expect(
        await duDuMois(f, DateTime(2026, 10, 1)),
        ('enAttente', 5000, 0),
        reason: 'octobre ignore Bina (arrivée en novembre)',
      );
    });
  });
}
