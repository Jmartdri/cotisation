import 'package:cotisation/data/datasources/database.dart';
import '../../../domain/services/fake_journal_writer.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/decaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/encaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/obligation_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/journal_audit.dart';
import 'package:cotisation/domain/models/versement.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/financial/contre_passation_service.dart';
import 'package:cotisation/domain/services/financial/decaissement_service.dart';
import 'package:cotisation/domain/services/financial/versement_service.dart';
import 'package:cotisation/domain/services/ouverture_mois_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/drift.dart' show QueryRow, Value, Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Contre-passation (tâche 4.2) sur SQLite réel : annulations, rejeu FIFO
/// plafonné (D29) et reproduction exacte de l'exemple README §4.9.
void main() {
  /// Journal de test (règle 31) : les assertions relisent ici.
  late FakeJournalAuditWriter journal = FakeJournalAuditWriter();

  late AppDatabase db;
  late SessionService sessions;
  late FamilleService annuaire;
  late FamilleRepositoryImpl familles;
  late SessionRepositoryImpl sessionRepo;
  late BaremeRepositoryImpl baremes;
  late EncaissementRepositoryImpl caisse;
  late DecaissementRepositoryImpl sorties;

  var maintenant = DateTime(2026, 1, 12);

  VersementService encaissements() => VersementService(
    encaissements: caisse,
    horloge: () => maintenant,
    journal: journal,
  );

  DecaissementService decaissements() => DecaissementService(
    decaissements: sorties,
    caisse: caisse,
    sessions: sessionRepo,
    horloge: () => maintenant,
    journal: journal,
  );

  ContrePassationService contrePassation() => ContrePassationService(
    caisse: caisse,
    decaissements: sorties,
    versements: encaissements(),
    journal: journal,
  );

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
    sessionRepo = SessionRepositoryImpl(db);
    familles = FamilleRepositoryImpl(db);
    baremes = BaremeRepositoryImpl(db);
    caisse = EncaissementRepositoryImpl(db);
    sorties = DecaissementRepositoryImpl(db);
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
      dateEntree: DateTime(2026, 1, 1),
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

  Future<Versement> encaisser(
    int familleId,
    int payeur,
    int montant,
    DateTime date,
  ) => encaissements()
      .encaisser(
        familleId: familleId,
        payeurPersonneId: payeur,
        montant: Montant.positif(montant),
        date: date,
        encaissePar: 1,
      )
      .then((r) => r.versement);

  group('annulerVersement — contre-passation simple', () {
    test(
      'annule l écriture et ses lettres, FIFO rejoué, jamais de négatif',
      () async {
        await sessionValideeAvecBareme();
        final (famille, p) = await familleAvecNommes(['A', 'B']);
        await automate().openMonth(); // janvier : 20
        final a = await encaisser(famille, p['A']!, 10, DateTime(2026, 1, 5));
        final b = await encaisser(famille, p['A']!, 10, DateTime(2026, 1, 6));
        expect((await duDuMois(famille, DateTime(2026, 1, 1))).statut, 'solde');

        await contrePassation().annulerVersement(
          versementId: b.id!,
          motif: 'saisie en double',
          auteur: 1,
          date: DateTime(2026, 1, 1),
        );

        final apres = await duDuMois(famille, DateTime(2026, 1, 1));
        expect(apres.paye, 10);
        expect(apres.statut, 'partiel');
        expect(await caisse.soldeFamille(famille), 0);

        final bv = await (db.select(
          db.versements,
        )..where((t) => t.id.equals(b.id!))).getSingle();
        expect(bv.statut, StatutEcriture.annule);
        expect(bv.montant, 10); // l écriture reste, jamais modifiée (D28)
        final lettresB = await (db.select(
          db.imputations,
        )..where((t) => t.versementId.equals(b.id!))).get();
        expect(
          lettresB.map((r) => r.statut),
          everyElement(StatutImputation.annulee),
        );
        final av = await (db.select(
          db.versements,
        )..where((t) => t.id.equals(a.id!))).getSingle();
        expect(av.statut, StatutEcriture.valide);
      },
    );

    test('annuler un remboursement restitue le crédit', () async {
      await sessionValideeAvecBareme();
      final (famille, p) = await familleAvecNommes(['A', 'B', 'C', 'D']);
      await automate().openMonth();
      await encaisser(
        famille,
        p['A']!,
        100,
        DateTime(2026, 1, 12),
      ); // crédit 60
      final d = await decaissements().decaisser(
        familleId: famille,
        montant: Montant.positif(60),
        motif: MotifDecaissement.rembourseCredit,
        date: DateTime(2026, 1, 12),
        traitePar: 1,
      );
      expect(await caisse.soldeFamille(famille), 0);

      await contrePassation().annulerDecaissement(
        decaissementId: d.id!,
        motif: 'remboursement erroné',
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );

      expect(await caisse.soldeFamille(famille), 60);
    });
  });

  group('README §4.9 — versement corrigé des mois après (refus D29)', () {
    test(
      'refusé, reversement de 20, puis annulation-ressaisie de 90 : tableau final',
      () async {
        await sessionValideeAvecBareme();
        final (famille, p) = await familleAvecNommes(['A', 'B', 'C', 'D']);
        await automate().openMonth(); // janvier : 40
        final v100 = await encaisser(
          famille,
          p['A']!,
          100,
          DateTime(2026, 1, 12),
        ); // janv. 40, crédit 60

        maintenant = DateTime(2026, 2, 1);
        await automate().openMonth(); // février 40 soldé sur crédit, crédit 20

        await decaissements().decaisser(
          familleId: famille,
          montant: Montant.positif(20),
          motif: MotifDecaissement.rembourseCredit,
          date: maintenant,
          traitePar: 1,
        ); // crédit 20 remboursé, crédit 0

        // Un membre quitte la famille en mars — février 2026 est son dernier
        // mois compté (6.7 : finEffet inclusif) → dû de mars = 30.
        final adhesionD = await (db.select(
          db.adhesionFamilles,
        )..where((t) => t.personneId.equals(p['D']!))).getSingle();
        await (db.update(
          db.adhesionFamilles,
        )..where((t) => t.id.equals(adhesionD.id))).write(
          AdhesionFamillesCompanion(finEffet: Value(DateTime(2026, 2, 1))),
        );
        maintenant = DateTime(2026, 3, 1);
        await automate().openMonth(); // mars : 30

        maintenant = DateTime(2026, 3, 15);
        // 1) La contre-passation est REFUSÉE : 90 − 80 − 20 = −10.
        InsufficientCreditError? erreur;
        try {
          await contrePassation().annulerEtRessaisirVersement(
            versementId: v100.id!,
            montant: Montant.positif(90),
            payeurPersonneId: p['A']!,
            date: DateTime(2026, 1, 12),
            encaissePar: 1,
            auteur: 1,
          );
        } on InsufficientCreditError catch (e) {
          erreur = e;
        }
        expect(erreur, isNotNull, reason: 'D29 : refus attendu');
        final projete = erreur!.projete!;
        expect(projete.versements, 90);
        expect(projete.imputations, 80);
        expect(projete.remboursements, 20);
        expect(projete.credit, -10);
        // rien n'a bougé : l anomalie ne rentre pas dans les comptes.
        expect(await caisse.soldeFamille(famille), 0);

        // 2) L anomalie est traitée d abord : la famille reverse 20 Ar.
        await encaisser(famille, p['A']!, 20, maintenant);

        // 3) La correction devient possible : annulation + ressaisie 90.
        final nouveau = await contrePassation().annulerEtRessaisirVersement(
          versementId: v100.id!,
          montant: Montant.positif(90),
          payeurPersonneId: p['A']!,
          date: DateTime(2026, 1, 12),
          encaissePar: 1,
          auteur: 1,
        );
        expect(nouveau.remplaceId, v100.id);

        // Tableau final : janv. solde, févr. solde, mars partiel −20, crédit 0.
        final janv = await duDuMois(famille, DateTime(2026, 1, 1));
        final fevr = await duDuMois(famille, DateTime(2026, 2, 1));
        final mars = await duDuMois(famille, DateTime(2026, 3, 1));
        expect((janv.duNet, janv.paye, janv.statut), (40, 40, 'solde'));
        expect((fevr.duNet, fevr.paye, fevr.statut), (40, 40, 'solde'));
        expect((mars.duNet, mars.paye, mars.statut), (30, 10, 'partiel'));
        expect(await caisse.soldeFamille(famille), 0);

        // Écritures : l ancienne annulée reste ; total des lettres = 90.
        final ancienne = await (db.select(
          db.versements,
        )..where((t) => t.id.equals(v100.id!))).getSingle();
        expect(ancienne.statut, StatutEcriture.annule);
        final totalLettres = await db
            .customSelect(
              "SELECT COALESCE(SUM(montant), 0) AS n FROM imputations WHERE statut = 'valide'",
            )
            .getSingle();
        expect(totalLettres.read<int>('n'), 90);
      },
    );
  });

  group('annulerDecaissement — remboursement de cotisation (préparé 4.3)', () {
    test('annule aussi l ajustement lié (règle 31)', () async {
      await sessionValideeAvecBareme();
      final (famille, p) = await familleAvecNommes(['A', 'B']);
      await automate().openMonth();
      final v = await encaisser(famille, p['A']!, 40, DateTime(2026, 1, 12));
      final obligation = await db
          .customSelect(
            'SELECT id FROM obligation_detail WHERE famille_id = ?',
            variables: [Variable<int>(famille)],
          )
          .getSingle();

      // Ajustement + décaissement rembourseCotisation écrits à la main
      // (le flux complet arrive en 4.3) : l'annulation doit défaire les deux.
      final decaissementId = await db
          .into(db.decaissements)
          .insert(
            DecaissementsCompanion.insert(
              sessionId: (await db.select(db.sessions).getSingle()).id,
              familleId: famille,
              montant: 10,
              motif: MotifDecaissement.rembourseCotisation,
              date: maintenant,
              traitePar: 1,
              statut: StatutEcriture.valide,
            ),
          );
      final ajusteId = await db
          .into(db.ajustementsObligations)
          .insert(
            AjustementsObligationsCompanion.insert(
              obligationId: obligation.read<int>('id'),
              montant: 10,
              motif: 'trop-perçu',
              date: maintenant,
              auteur: 1,
              decaissementId: Value(decaissementId),
              statut: StatutEcriture.valide,
            ),
          );

      await contrePassation().annulerDecaissement(
        decaissementId: decaissementId,
        motif: 'erreur',
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );

      final ajuste = await (db.select(
        db.ajustementsObligations,
      )..where((t) => t.id.equals(ajusteId))).getSingle();
      expect(ajuste.statut, StatutEcriture.annule);
      // Le dû net est restauré : la vue ne compte plus que les valides.
      final detail = await db
          .customSelect(
            'SELECT total_ajustements FROM obligation_detail WHERE id = ?',
            variables: [Variable<int>(obligation.read<int>('id'))],
          )
          .getSingle();
      expect(detail.read<int>('total_ajustements'), 0);
      expect(v.statut, StatutEcriture.valide);
    });
  });

  group('plafonnement du rejeu (D29 — le crédit jamais négatif)', () {
    test('déclencheur b ne peut pas imputer au-delà du crédit net', () async {
      await sessionValideeAvecBareme();
      final (famille, p) = await familleAvecNommes(['A', 'B', 'C', 'D']);
      await automate().openMonth(); // janvier 40
      await encaisser(
        famille,
        p['A']!,
        100,
        DateTime(2026, 1, 12),
      ); // crédit 60
      maintenant = DateTime(2026, 2, 1);
      await automate().openMonth(); // février 40 → crédit 20
      await decaissements().decaisser(
        familleId: famille,
        montant: Montant.positif(20),
        motif: MotifDecaissement.rembourseCredit,
        date: maintenant,
        traitePar: 1,
      ); // crédit 0

      maintenant = DateTime(2026, 3, 1);
      await automate().openMonth(); // mars 40, crédit 0 → rien à imputer

      expect(await caisse.soldeFamille(famille), 0); // pas de trou
      final mars = await duDuMois(famille, DateTime(2026, 3, 1));
      expect((mars.paye, mars.statut), (0, 'enAttente'));
    });
  });

  group('gardes des commandes (jamais d’écriture sur refus)', () {
    test('versement inconnu : refus ; double annulation : refus', () async {
      await sessionValideeAvecBareme();
      final (famille, p) = await familleAvecNommes(['A']);
      // Pas d'ouverture de mois : le versement part intégralement en crédit,
      // donc son annulation ne démosse aucun mois (autorisée par D29).
      final v = await encaisser(famille, p['A']!, 40, DateTime(2026, 1, 12));

      await expectLater(
        contrePassation().annulerVersement(
          versementId: 999,
          auteur: 1,
          date: DateTime(2026, 1, 1),
        ),
        throwsA(isA<ValidationError>()),
      );
      await contrePassation().annulerVersement(
        versementId: v.id!,
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      await expectLater(
        contrePassation().annulerVersement(
          versementId: v.id!,
          auteur: 1,
          date: DateTime(2026, 1, 1),
        ),
        throwsA(isA<IllegalTransitionError>()),
      );
      expect(await caisse.soldeFamille(famille), 0);
    });

    test('décaissement inconnu : refus', () async {
      await expectLater(
        contrePassation().annulerDecaissement(
          decaissementId: 999,
          auteur: 1,
          date: DateTime(2026, 1, 1),
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('montant de remplacement ≤ 0 : rien n’est annulé', () async {
      await sessionValideeAvecBareme();
      final (famille, p) = await familleAvecNommes(['A']);
      await automate().openMonth();
      final v = await encaisser(famille, p['A']!, 40, DateTime(2026, 1, 12));

      await expectLater(
        contrePassation().annulerEtRessaisirVersement(
          versementId: v.id!,
          montant: Montant.derive(0),
          payeurPersonneId: p['A']!,
          date: maintenant,
          encaissePar: 1,
          auteur: 1,
        ),
        throwsA(isA<ValidationError>()),
      );
      final apres = await caisse.versementParId(v.id!);
      expect(apres!.statut, StatutEcriture.valide); // l'ancien est intact
    });
  });

  group('Trace journal (règle 31, 6.4)', () {
    test('annulerVersement : ligne annulation statut, signée par le '
        'canceller (pas l’encaisseur)', () async {
      await sessionValideeAvecBareme();
      final (famille, p) = await familleAvecNommes(['A']);
      await automate().openMonth();
      // Deux versements de 10 pour un dû de 10 : annuler le second ne
      // défait aucune lettre, D29 laisse passer (règle D29 conservatif).
      await encaisser(famille, p['A']!, 10, DateTime(2026, 1, 11));
      final v = await encaisser(famille, p['A']!, 10, DateTime(2026, 1, 12));
      final avant = journal.journal.length;
      await contrePassation().annulerVersement(
        versementId: v.id!,
        motif: 'mauvais montant',
        auteur: 5,
        date: DateTime(2026, 2, 1),
      );
      // Le journal est partagé par le fichier : on ne relit que la portion
      // écrite par cette scène.
      final ligne = journal.journal
          .sublist(avant)
          .singleWhere(
            (j) =>
                j.objet == 'Versement' &&
                j.objetId == v.id &&
                j.operation == OperationAudit.annulation,
          );
      expect(ligne.champ, 'statut');
      expect(ligne.valeurAvant, 'valide');
      expect(ligne.valeurApres, 'annule');
      expect(ligne.auteur, 5);
      expect(ligne.motif, 'mauvais montant');
    });

    test('annulerEtRessaisir : deux lignes, annulation de l’ancien puis '
        'création du nouveau', () async {
      await sessionValideeAvecBareme();
      final (famille, p) = await familleAvecNommes(['A']);
      await automate().openMonth();
      // 8 saisis, corrigés en 12 : le remplacement couvre les lettres de
      // l'ancien (D29 conservatif), la correction passe.
      final v = await encaisser(famille, p['A']!, 8, DateTime(2026, 1, 12));
      final avant = journal.journal.length;
      final nv = await contrePassation().annulerEtRessaisirVersement(
        versementId: v.id!,
        montant: Montant.positif(12),
        payeurPersonneId: p['A']!,
        date: maintenant,
        encaissePar: 1,
        auteur: 6,
      );
      final ecrit = journal.journal.sublist(avant);
      final annulation = ecrit.firstWhere(
        (j) =>
            j.objet == 'Versement' &&
            j.objetId == v.id &&
            j.operation == OperationAudit.annulation,
      );
      final creation = ecrit.firstWhere(
        (j) =>
            j.objet == 'Versement' &&
            j.objetId == nv.id &&
            j.operation == OperationAudit.creation,
      );
      expect(creation.auteur, 6);
      expect(creation.motif, contains('Nouvelle saisie'));
      // L’annulation précède la création : le journal se lit en ordre.
      expect(ecrit.indexOf(annulation) < ecrit.indexOf(creation), isTrue);
    });

    test(
      'annulerDecaissement : ligne annulation statut valide → annule',
      () async {
        await sessionValideeAvecBareme();
        final (famille, _) = await familleAvecNommes(['A']);
        final d = await decaissements().decaisser(
          familleId: famille,
          montant: Montant.positif(5),
          motif: MotifDecaissement.secours,
          date: maintenant,
          traitePar: 1,
        );
        final avant = journal.journal.length;
        await contrePassation().annulerDecaissement(
          decaissementId: d.id!,
          auteur: 8,
          date: DateTime(2026, 2, 1),
          motif: 'erreur de caisse',
        );
        final ligne = journal.journal
            .sublist(avant)
            .singleWhere(
              (j) =>
                  j.objet == 'Decaissement' &&
                  j.objetId == d.id &&
                  j.operation == OperationAudit.annulation,
            );
        expect(ligne.objetId, d.id);
        expect(ligne.valeurAvant, 'valide');
        expect(ligne.valeurApres, 'annule');
        expect(ligne.auteur, 8);
        expect(ligne.motif, 'erreur de caisse');
      },
    );
  });
}

/// État lu sur la vue `obligation_detail`.
class DoDuMois {
  DoDuMois(this.row)
    : duNet = row.read<int>('montant_due') - row.read<int>('total_ajustements'),
      paye = row.read<int>('montant_paye'),
      statut = row.read<String>('statut');

  final QueryRow row;
  final int duNet;
  final int paye;
  final String statut;
}
