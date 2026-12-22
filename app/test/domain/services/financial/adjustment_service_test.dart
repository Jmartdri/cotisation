import 'package:cotisation/data/datasources/database.dart';
import '../../../domain/services/fake_journal_writer.dart';
import 'package:cotisation/data/repositories/ajustement_repository_impl.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/decaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/encaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/obligation_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/decaissement.dart';
import 'package:cotisation/domain/models/journal_audit.dart';
import 'package:cotisation/domain/models/versement.dart';
import 'package:cotisation/domain/repositories/decaissement_repository.dart';
import 'package:cotisation/domain/services/financial/adjustment_service.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/financial/versement_service.dart';
import 'package:cotisation/domain/services/ouverture_mois_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/roles.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/drift.dart' show QueryRow, Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Moteur d'ajustement (tâche 4.3) sur SQLite réel : reproduction exacte du
/// tableau README §5.3, atomicité (règle 26) et refus O6.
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
  late AjustementRepositoryImpl ajustements;

  var maintenant = DateTime(2026, 1, 12);

  VersementService encaissements() => VersementService(
    encaissements: caisse,
    horloge: () => maintenant,
    journal: journal,
  );

  AdjustmentService regies({
    RemboursementAvecArriere avecArriere =
        RemboursementAvecArriere.autoriseArriereDu,
    DecaissementRepository? decaissements,
  }) => AdjustmentService(
    ajustements: ajustements,
    caisse: caisse,
    decaissements: decaissements ?? sorties,
    horloge: () => maintenant,
    avecArriere: avecArriere,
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
    ajustements = AjustementRepositoryImpl(db);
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

  Future<DoDuMois> duDuMois(int familleId, DateTime premierDuMois) async {
    final rows = await db.customSelect('SELECT * FROM obligation_detail').get();
    final row = rows.firstWhere(
      (r) =>
          r.read<int>('famille_id') == familleId &&
          r.read<DateTime>('mois_debut') == premierDuMois,
    );
    return DoDuMois(row);
  }

  Future<int> obligationId(int familleId, DateTime premierDuMois) async {
    final rows = await db
        .customSelect(
          'SELECT id, famille_id, mois_debut FROM obligation_detail',
        )
        .get();
    return rows
        .firstWhere(
          (r) =>
              r.read<int>('famille_id') == familleId &&
              r.read<DateTime>('mois_debut') == premierDuMois,
        )
        .read<int>('id');
  }

  Future<int> totalImputationsValides() async {
    final row = await db
        .customSelect(
          "SELECT COALESCE(SUM(montant), 0) AS n FROM imputations WHERE statut = 'valide'",
        )
        .getSingle();
    return row.read<int>('n');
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

  /// Départ §5.3 : famille de 4, 10 Ar/tête, 150 versés → janv./févr./mars
  /// soldés (40 chacun), crédit 30, Σ imputations 120.
  Future<(int, int)> contexte53() async {
    await sessionValideeAvecBareme();
    final (famille, p) = await familleAvecNommes(['A', 'B', 'C', 'D']);
    await automate().openMonth(); // janvier 40
    await encaisser(famille, p['A']!, 150, DateTime(2026, 1, 12));
    maintenant = DateTime(2026, 2, 1);
    await automate().openMonth(); // février 40 sur crédit
    maintenant = DateTime(2026, 3, 1);
    await automate().openMonth(); // mars 40 sur crédit → crédit 30
    return (famille, p['A']!);
  }

  /// 2 têtes, 20/mois, 30 versés : janvier 20/20 solde, février 10/20
  /// partiel, crédit 0 (arriéré ordinaire).
  Future<(int, int)> contexteAvecArriere() async {
    await sessionValideeAvecBareme();
    final (famille, p) = await familleAvecNommes(['A', 'B']);
    await automate().openMonth(); // janvier 20
    await encaisser(famille, p['A']!, 30, DateTime(2026, 1, 12));
    maintenant = DateTime(2026, 2, 1);
    await automate().openMonth(); // février 10/20, crédit 0
    return (famille, p['A']!);
  }

  group('regulariser — ajustement simple (règle 7)', () {
    test('baisse le dû net, jamais le dû d origine (D34)', () async {
      final (famille, _) = await contexte53();
      final fevrier = await obligationId(famille, DateTime(2026, 2, 1));

      await regies().regulariser(
        obligationId: fevrier,
        montant: Montant.positif(15),
        motif: 'erreur de barème',
        auteur: 1,
      );

      final apres = await duDuMois(famille, DateTime(2026, 2, 1));
      expect(apres.row.read<int>('montant_due'), 40); // dû d'origine intact
      expect(apres.duNet, 25);
      expect(apres.paye, 25); // 15 libérés
      expect(await totalImputationsValides(), 105);
      expect(await caisse.soldeFamille(famille), 45); // 30 + 15 conservés
    });

    test('hausse, montant nul ou motif vide refusés (O6, règle 25)', () async {
      final (famille, _) = await contexte53();
      final fevrier = await obligationId(famille, DateTime(2026, 2, 1));
      await expectLater(
        regies().regulariser(
          obligationId: fevrier,
          montant: Montant.positif(41),
          motif: 'trop',
          auteur: 1,
        ),
        throwsA(isA<ValidationError>()),
      );
      await expectLater(
        regies().regulariser(
          obligationId: fevrier,
          montant: Montant.derive(0),
          motif: 'rien',
          auteur: 1,
        ),
        throwsA(isA<ValidationError>()),
      );
      await expectLater(
        regies().regulariser(
          obligationId: fevrier,
          montant: Montant.positif(10),
          motif: '   ',
          auteur: 1,
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('ajustement égal au dû net → obligation annulee', () async {
      final (famille, _) = await contexte53();
      final fevrier = await obligationId(famille, DateTime(2026, 2, 1));

      await regies().regulariser(
        obligationId: fevrier,
        montant: Montant.positif(40),
        motif: 'mois facture a tort',
        auteur: 1,
      );

      final apres = await duDuMois(famille, DateTime(2026, 2, 1));
      expect(apres.duNet, 0);
      expect(apres.paye, 0);
      expect(apres.statut, 'annulee');
      expect(await caisse.soldeFamille(famille), 70); // 30 + 40 libérés
    });

    test('pas de libération quand le payé reste sous le nouveau dû', () async {
      await sessionValideeAvecBareme();
      final (famille, _) = await familleAvecNommes(['A']);
      await automate().openMonth(); // janvier : 10
      final janvier = await obligationId(famille, DateTime(2026, 1, 1));

      await regies().regulariser(
        obligationId: janvier,
        montant: Montant.positif(6),
        motif: 'tete partie avant',
        auteur: 1,
      );

      final apres = await duDuMois(famille, DateTime(2026, 1, 1));
      expect((apres.duNet, apres.paye, apres.statut), (4, 0, 'enAttente'));
    });

    test('obligation inconnue ou déjà annulée : refus sans écriture', () async {
      await expectLater(
        regies().regulariser(
          obligationId: 999,
          montant: Montant.positif(1),
          motif: 'x',
          auteur: 1,
        ),
        throwsA(isA<ValidationError>()),
      );
      final (famille, _) = await contexte53();
      final fevrier = await obligationId(famille, DateTime(2026, 2, 1));
      await regies().regulariser(
        obligationId: fevrier,
        montant: Montant.positif(40),
        motif: 'mois facture a tort',
        auteur: 1,
      ); // → annulee
      await expectLater(
        regies().regulariser(
          obligationId: fevrier,
          montant: Montant.positif(1),
          motif: 'encore',
          auteur: 1,
        ),
        throwsA(isA<IllegalTransitionError>()),
      );
    });
  });

  group('rembourserCotisation — règle 26, README §5.3', () {
    test(
      'tableau §5.3 : (1) 25/25 crédit 45, (2) crédit 30, sortie 15',
      () async {
        final (famille, _) = await contexte53();
        final fevrier = await obligationId(famille, DateTime(2026, 2, 1));
        expect(await totalImputationsValides(), 120); // départ : 3 × 40
        expect(await caisse.soldeFamille(famille), 30);

        final simulation = await regies().simulerRemboursementCotisation(
          obligationId: fevrier,
          montant: Montant.positif(15),
        );
        expect(simulation.creditAvant, 30);
        expect(simulation.creditApresLiberation, 45);
        expect(simulation.creditApresRemboursement, 30);

        final d = await regies().rembourserCotisation(
          obligationId: fevrier,
          montant: Montant.positif(15),
          traitePar: 1,
        );

        final apres = await duDuMois(famille, DateTime(2026, 2, 1));
        expect((apres.duNet, apres.paye, apres.statut), (25, 25, 'solde'));
        expect(await totalImputationsValides(), 105);
        expect(await caisse.soldeFamille(famille), 30); // 150 − 105 − 15
        expect(d.motif, MotifDecaissement.rembourseCotisation);
        expect(d.montant.value, 15);

        // Lien dans les deux sens : l'ajustement porte le décaissement.
        final lien = await db
            .customSelect(
              'SELECT decaissement_id FROM ajustements_obligations WHERE statut = ?',
              variables: [Variable<String>(StatutEcriture.valide.name)],
            )
            .getSingle();
        expect(lien.read<int>('decaissement_id'), d.id);
      },
    );

    test(
      'remboursement total → obligation annulee, crédit 70 puis 30',
      () async {
        final (famille, _) = await contexte53();
        final fevrier = await obligationId(famille, DateTime(2026, 2, 1));

        final d = await regies().rembourserCotisation(
          obligationId: fevrier,
          montant: Montant.positif(40),
          traitePar: 1,
        );

        final apres = await duDuMois(famille, DateTime(2026, 2, 1));
        expect(apres.statut, 'annulee');
        expect(await caisse.soldeFamille(famille), 30); // 70 − 40
        expect(d.montant.value, 40);
      },
    );

    test('refus si le crédit après libération est inférieur à X', () async {
      // février 10/20 : rembourser 10 ne libère que 5 → refus, rien écrit.
      final (famille, _) = await contexteAvecArriere();
      final fevrier = await obligationId(famille, DateTime(2026, 2, 1));

      await expectLater(
        regies().rembourserCotisation(
          obligationId: fevrier,
          montant: Montant.positif(10),
          traitePar: 1,
        ),
        throwsA(isA<InsufficientCreditError>()),
      );
      expect(await db.select(db.ajustementsObligations).get(), isEmpty);
      expect(await db.select(db.decaissements).get(), isEmpty);
    });

    test(
      'aucun repassage FIFO entre libération et remboursement (O7)',
      () async {
        // janvier 20/20, février 10/20 : la libération de 15 ne doit PAS être
        // absorbée par février avant le décaissement.
        final (famille, _) = await contexteAvecArriere();
        final janvier = await obligationId(famille, DateTime(2026, 1, 1));

        await regies().rembourserCotisation(
          obligationId: janvier,
          montant: Montant.positif(15),
          traitePar: 1,
        );

        final janv = await duDuMois(famille, DateTime(2026, 1, 1));
        expect((janv.duNet, janv.paye, janv.statut), (5, 5, 'solde'));
        final fevr = await duDuMois(famille, DateTime(2026, 2, 1));
        expect((fevr.paye, fevr.statut), (10, 'partiel')); // pas 20 !
        expect(await caisse.soldeFamille(famille), 0); // 15 libérés, 15 sortis
      },
    );

    test('arriéré ailleurs : autorisé par défaut (C2 option b)', () async {
      final (famille, _) = await contexteAvecArriere();
      final janvier = await obligationId(famille, DateTime(2026, 1, 1));

      final d = await regies().rembourserCotisation(
        obligationId: janvier,
        montant: Montant.positif(10),
        traitePar: 1,
      );
      expect(d.statut, StatutEcriture.valide);
    });

    test('strategy (a) interdit le remboursement avec arriérés', () async {
      final (famille, _) = await contexteAvecArriere();
      final janvier = await obligationId(famille, DateTime(2026, 1, 1));

      await expectLater(
        regies(
          avecArriere: RemboursementAvecArriere.interdit,
        ).rembourserCotisation(
          obligationId: janvier,
          montant: Montant.positif(10),
          traitePar: 1,
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('si le décaissement échoue, l ajustement est rollback', () async {
      final (famille, _) = await contexte53();
      final fevrier = await obligationId(famille, DateTime(2026, 2, 1));

      await expectLater(
        regies(
          decaissements: _DecaissementsQuiLachent(sorties),
        ).rembourserCotisation(
          obligationId: fevrier,
          montant: Montant.positif(15),
          traitePar: 1,
        ),
        throwsA(isA<StateError>()),
      );
      // L'ajustement et les libérations sont annulés par le rollback.
      expect(await db.select(db.ajustementsObligations).get(), isEmpty);
      expect(await totalImputationsValides(), 120);
      expect(await caisse.soldeFamille(famille), 30);
    });

    test('motif personnalisé tracé sur l ajustement (sinon défaut)', () async {
      final (famille, _) = await contexte53();
      final fevrier = await obligationId(famille, DateTime(2026, 2, 1));

      await regies().rembourserCotisation(
        obligationId: fevrier,
        montant: Montant.positif(15),
        traitePar: 1,
        motif: '  erreur de saisie  ',
      );
      expect(
        (await db.select(db.ajustementsObligations).getSingle()).motif,
        'erreur de saisie',
      );
    });
  });

  group('Trace journal (règle 31, 6.4)', () {
    test('régularisation : ligne Ajustement du net avant → après', () async {
      await sessionValideeAvecBareme();
      final (famille, _) = await familleAvecNommes(['A']);
      await automate().openMonth(); // janvier : 10
      final janvier = await obligationId(famille, DateTime(2026, 1, 1));
      final avant = journal.journal.length;
      await regies().regulariser(
        obligationId: janvier,
        montant: Montant.positif(6),
        motif: 'tete partie avant',
        auteur: 3,
      );
      final ligne = journal.journal.sublist(avant).single;
      expect(ligne.objet, 'Ajustement'); // inconnu du filtre → « autre »
      expect(ligne.objetId, janvier);
      expect(ligne.operation, OperationAudit.modification);
      expect(ligne.champ, 'du net');
      expect(ligne.valeurAvant, '10 Ar');
      expect(ligne.valeurApres, '4 Ar');
      expect(ligne.auteur, 3);
      expect(ligne.motif, 'tete partie avant');
    });

    test(
      'remboursement de cotisation : une ligne Decaissement création',
      () async {
        final (famille, _) = await contexte53();
        final fevrier = await obligationId(famille, DateTime(2026, 2, 1));
        // traite_par est une FK : le compte qui rembourse doit exister.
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
        final d = await regies().rembourserCotisation(
          obligationId: fevrier,
          montant: Montant.positif(15),
          traitePar: caissier,
        );
        final ligne = journal.journal.sublist(avant).single;
        expect(ligne.objet, 'Decaissement');
        expect(ligne.objetId, d.id);
        expect(ligne.operation, OperationAudit.creation);
        expect(ligne.auteur, caissier);
        expect(ligne.motif, contains('15 Ar'));
      },
    );
  });
}

/// Décorateur qui échoue à l'écriture du décaissement (test d'atomicité).
class _DecaissementsQuiLachent implements DecaissementRepository {
  _DecaissementsQuiLachent(DecaissementRepository interne);

  @override
  Future<Decaissement> inserer(
    Decaissement d, {
    List<int> beneficiaires = const [],
  }) async => throw StateError('panne d écriture');

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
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
