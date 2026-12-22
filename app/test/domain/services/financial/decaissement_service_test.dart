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
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/financial/decaissement_service.dart';
import 'package:cotisation/domain/services/financial/versement_service.dart';
import 'package:cotisation/domain/services/ouverture_mois_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/roles.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/drift.dart' show Value, Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sorties de caisse sur SQLite réel (tâche 4.2) : le plafond s'appuie sur la
/// vue `solde_famille`, les garde-fous d'immuabilité sont ceux de la base.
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

  OuvertureMoisService automate() => OuvertureMoisService(
    sessions: sessionRepo,
    familles: familles,
    baremes: baremes,
    obligations: ObligationRepositoryImpl(db),
    horloge: () => maintenant,
    onMoisOuvert: (_, _) => encaissements().imputerCredit(),
  );

  Matcher throwsDbErrorContaining(String fragment) => throwsA(
    predicate<Object>(
      (e) => '$e'.toLowerCase().contains(fragment.toLowerCase()),
    ),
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
      dateEntree: DateTime(2025, 12, 5),
    );
    return (creee.famille.id!, ids);
  }

  /// Famille endettée côté janvier avec 60 Ar de crédit en caisse.
  Future<(int, Map<String, int>)> contexteAvecCredit() async {
    await sessionValideeAvecBareme();
    final (famille, p) = await familleAvecNommes(['A', 'B', 'C', 'D']);
    await automate().openMonth(); // janvier : 40
    await encaissements().encaisser(
      familleId: famille,
      payeurPersonneId: p['A']!,
      montant: Montant.positif(100),
      date: DateTime(2026, 1, 12),
      encaissePar: 1,
    ); // janvier 40 soldé, crédit 60
    return (famille, p);
  }

  group('decaisser — motifs qui débitent le crédit (plafonnés)', () {
    test(
      'rembourseCredit plafonné passe : écriture valide, crédit débité',
      () async {
        final (famille, _) = await contexteAvecCredit();

        final d = await decaissements().decaisser(
          familleId: famille,
          montant: Montant.positif(60),
          motif: MotifDecaissement.rembourseCredit,
          date: DateTime(2026, 1, 12),
          traitePar: 1,
        );

        expect(d.id, isNotNull);
        expect(d.statut, StatutEcriture.valide);
        expect(await caisse.soldeFamille(famille), 0);
      },
    );

    test(
      'rembourseCredit au-delà du crédit : refus avec plafond affiché',
      () async {
        final (famille, _) = await contexteAvecCredit();

        InsufficientCreditError? erreur;
        try {
          await decaissements().decaisser(
            familleId: famille,
            montant: Montant.positif(61),
            motif: MotifDecaissement.rembourseCredit,
            date: DateTime(2026, 1, 12),
            traitePar: 1,
          );
        } on InsufficientCreditError catch (e) {
          erreur = e;
        }
        expect(erreur, isNotNull);
        expect(erreur!.message, contains('plafond : 60'));
        expect(erreur.plafond, 60);
        expect(await caisse.soldeFamille(famille), 60); // rien n'a bougé
      },
    );

    test('rembourseCotisation ne passe pas par decaisser (flux 4.3)', () async {
      final (famille, _) = await contexteAvecCredit();

      await expectLater(
        decaissements().decaisser(
          familleId: famille,
          montant: Montant.positif(10),
          motif: MotifDecaissement.rembourseCotisation,
          date: DateTime(2026, 1, 12),
          traitePar: 1,
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('session de rattachement = session couvrant la date (O1)', () async {
      final sessionId = await sessionValideeAvecBareme();
      final (famille, _) = await familleAvecNommes(['A']);

      final d = await decaissements().decaisser(
        familleId: famille,
        montant: Montant.positif(5),
        motif: MotifDecaissement.secours,
        date: DateTime(2026, 1, 12),
        traitePar: 1,
      );
      expect(d.sessionId, sessionId);
    });

    test('aucune session ne couvre la date : refus explicite', () async {
      await sessionValideeAvecBareme();
      final (famille, _) = await familleAvecNommes(['A']);

      await expectLater(
        decaissements().decaisser(
          familleId: famille,
          montant: Montant.positif(5),
          motif: MotifDecaissement.secours,
          // Passée (sinon D38 répond avant la garde de session) et hors
          // session (2025-10-01 → 2026-09-30).
          date: DateTime(2024, 6, 1),
          traitePar: 1,
        ),
        throwsA(isA<ValidationError>()),
      );
    });
  });

  group('decaisser — motifs indépendants des versements (D29)', () {
    test('secours du même montant qu un remboursement refusé passe', () async {
      final (famille, _) = await contexteAvecCredit();

      final d = await decaissements().decaisser(
        familleId: famille,
        montant: Montant.positif(61), // > crédit 60 : interdit en remboursement
        motif: MotifDecaissement.secours,
        date: DateTime(2026, 1, 12),
        traitePar: 1,
      );

      expect(d.statut, StatutEcriture.valide);
      expect(await caisse.soldeFamille(famille), 60); // crédit intact
    });

    test(
      'bénéficiaires optionnels tracés, famille sortie autorisée (règle 23)',
      () async {
        final (famille, p) = await contexteAvecCredit();
        await (db.update(
          db.familles,
        )..where((t) => t.id.equals(famille))).write(
          const FamillesCompanion(statut: Value(StatutFamille.sortie)),
        );

        final d = await decaissements().decaisser(
          familleId: famille,
          montant: Montant.positif(500),
          motif: MotifDecaissement.entraide,
          date: DateTime(2026, 1, 12),
          traitePar: 1,
          beneficiaires: [p['B']!, p['C']!],
          note: 'Aide ponctuelle',
        );
        expect(d.id, isNotNull);

        final ben = await db.select(db.decaissementBeneficiaires).get();
        expect(ben.map((r) => r.personneId).toSet(), {p['B'], p['C']});
        final row = await (db.select(
          db.decaissements,
        )..where((t) => t.id.equals(d.id!))).getSingle();
        expect(row.note, 'Aide ponctuelle');
      },
    );
  });

  group('garde-fous globaux (DoD 4.2)', () {
    test('montant ≤ 0 refusé', () async {
      final (famille, _) = await contexteAvecCredit();
      await expectLater(
        decaissements().decaisser(
          familleId: famille,
          montant: Montant.derive(0),
          motif: MotifDecaissement.secours,
          date: maintenant,
          traitePar: 1,
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test(
      'date postérieure à aujourd hui refusée, hier accepté (D38)',
      () async {
        final (famille, _) = await contexteAvecCredit();
        await expectLater(
          decaissements().decaisser(
            familleId: famille,
            montant: Montant.positif(5),
            motif: MotifDecaissement.secours,
            date: DateTime(2026, 1, 13),
            traitePar: 1,
          ),
          throwsA(isA<ValidationError>()),
        );
        final d = await decaissements().decaisser(
          familleId: famille,
          montant: Montant.positif(5),
          motif: MotifDecaissement.secours,
          date: DateTime(2026, 1, 11),
          traitePar: 1,
        );
        expect(d.statut, StatutEcriture.valide);
      },
    );

    test('UPDATE des montants d écriture refusé par la base (D28)', () async {
      final (famille, _) = await contexteAvecCredit();
      final v = await (db.select(db.versements)).getSingle();

      await expectLater(
        db.customUpdate(
          'UPDATE versements SET montant = 1 WHERE id = ?',
          variables: [Variable<int>(v.id)],
        ),
        throwsDbErrorContaining('immuable'),
      );

      final d = await decaissements().decaisser(
        familleId: famille,
        montant: Montant.positif(5),
        motif: MotifDecaissement.secours,
        date: maintenant,
        traitePar: 1,
      );
      await expectLater(
        db.customUpdate(
          'UPDATE decaissements SET montant = 1 WHERE id = ?',
          variables: [Variable<int>(d.id!)],
        ),
        throwsDbErrorContaining('immuable'),
      );
    });
  });

  group('Trace journal (règle 31, 6.4)', () {
    test('décaissement : une ligne création signée par traite_par', () async {
      final (famille, _) = await contexteAvecCredit();
      // traite_par est une FK : le caissier qui exécute est un compte réel.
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
      final d = await decaissements().decaisser(
        familleId: famille,
        montant: Montant.positif(20),
        motif: MotifDecaissement.secours,
        date: DateTime(2026, 1, 12),
        traitePar: caissier,
      );
      final ligne = journal.journal.sublist(avant).single;
      expect(ligne.objet, 'Decaissement');
      expect(ligne.objetId, d.id);
      expect(ligne.operation, OperationAudit.creation);
      expect(ligne.auteur, caissier); // celui qui traite signe, pas le système
      expect(ligne.motif, contains('secours'));
      expect(ligne.motif, contains('20 Ar'));
    });
  });
}
