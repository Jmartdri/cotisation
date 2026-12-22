import 'dart:async';

import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/repositories/ajustement_repository_impl.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/decaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/encaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/journal_audit_ecriture_impl.dart';
import 'package:cotisation/data/repositories/obligation_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/decaissement.dart';
import 'package:cotisation/domain/models/journal_audit.dart';
import 'package:cotisation/domain/models/utilisateur.dart';
import 'package:cotisation/domain/repositories/decaissement_repository.dart';
import 'package:cotisation/domain/repositories/journal_audit_ecriture.dart';
import 'package:cotisation/domain/services/auth/authorisateur.dart';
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

import '../fake_journal_writer.dart';

/// S07 (6.5, tâche 4) — `corrigerMois` : baisse seule (O6), remboursement
/// `rembourse_cotisation` dans la MÊME transaction que l'ajustement, sans
/// rejeu FIFO (O7), rollback complet (ajustement + décaissement + audit) et
/// deux lignes d'audit (règle 31 + engagement M2).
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
  late AjustementRepositoryImpl ajustements;

  var maintenant = DateTime(2026, 1, 12);

  VersementService encaissements() => VersementService(
    encaissements: caisse,
    horloge: () => maintenant,
    journal: journal,
  );

  AdjustmentService regies({
    DecaissementRepository? decaissements,
    Authorisateur? auteurs,
    JournalAuditWriter? ecrivain,
  }) => AdjustmentService(
    ajustements: ajustements,
    caisse: caisse,
    decaissements: decaissements ?? sorties,
    horloge: () => maintenant,
    journal: ecrivain ?? journal,
    auteurs: auteurs,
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
    journal = FakeJournalAuditWriter();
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
      montantBareme: Montant.positif(10000),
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

  Future<DoDuMoisS07> duDuMois(int familleId, DateTime premierDuMois) async {
    final rows = await db.customSelect('SELECT * FROM obligation_detail').get();
    final row = rows.firstWhere(
      (r) =>
          r.read<int>('famille_id') == familleId &&
          r.read<DateTime>('mois_debut') == premierDuMois,
    );
    return DoDuMoisS07(row);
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

  Future<DecaissementRow?> decaissementUnique() async {
    final lignes = await db.select(db.decaissements).get();
    return lignes.isEmpty ? null : lignes.single;
  }

  Future<void> encaisser(
    int familleId,
    int payeur,
    int montant,
    DateTime date,
  ) => encaissements().encaisser(
    familleId: familleId,
    payeurPersonneId: payeur,
    montant: Montant.positif(montant),
    date: date,
    encaissePar: 1,
  );

  /// Départ marbre S07 (même squelette que le §5.3) : 4 têtes × 10 000,
  /// 150 000 versés → janv./févr./mars soldés 40 000 chacun, crédit 30 000.
  Future<(int, int)> contexteMarbre() async {
    await sessionValideeAvecBareme();
    final (famille, p) = await familleAvecNommes(['A', 'B', 'C', 'D']);
    await automate().openMonth(); // janvier 40 000
    await encaisser(famille, p['A']!, 150000, DateTime(2026, 1, 12));
    maintenant = DateTime(2026, 2, 1);
    await automate().openMonth(); // février 40 000 sur crédit
    maintenant = DateTime(2026, 3, 1);
    await automate().openMonth(); // mars 40 000 sur crédit → crédit 30 000
    maintenant = DateTime(2026, 3, 10);
    return (famille, p['A']!);
  }

  /// 2 têtes (20 000/mois), 30 000 versés : janvier soldé, février 10 000/
  /// 20 000 partiel, crédit 0 (arriéré ordinaire, garde C2).
  Future<(int, int)> contexteAvecArriere() async {
    await sessionValideeAvecBareme();
    final (famille, p) = await familleAvecNommes(['A', 'B']);
    await automate().openMonth();
    await encaisser(famille, p['A']!, 30000, DateTime(2026, 1, 12));
    maintenant = DateTime(2026, 2, 1);
    await automate().openMonth();
    return (famille, p['A']!);
  }

  group('corrigerMois — baisse simple (interrupteur éteint)', () {
    test(
      'dû net 40 000 → 25 000, excédent 15 000 libéré vers le crédit',
      () async {
        final (famille, _) = await contexteMarbre();
        final fevrier = await obligationId(famille, DateTime(2026, 2, 1));

        final r = await regies().corrigerMois(
          obligationId: fevrier,
          montantRetire: Montant.positif(15000),
          motif: 'Erreur de tarif',
          rembourser: false,
          auteur: 1,
          date: DateTime(2026, 2, 15),
        );

        expect(r.decaissement, isNull);
        expect(r.ajustement.montant.value, 15000);
        final apres = await duDuMois(famille, DateTime(2026, 2, 1));
        expect(
          apres.row.read<int>('montant_due'),
          40000,
        ); // dû figé intact (D31)
        expect(apres.duNet, 25000);
        expect(apres.paye, 25000); // 15 000 libérés du lettrage
        expect(await caisse.soldeFamille(famille), 45000); // 30 000 + 15 000
        expect(await db.select(db.decaissements).get(), isEmpty);
      },
    );

    test(
      'montant = dû net → le mois est soldé par annulation implicite',
      () async {
        final (famille, _) = await contexteMarbre();
        final fevrier = await obligationId(famille, DateTime(2026, 2, 1));

        await regies().corrigerMois(
          obligationId: fevrier,
          montantRetire: Montant.positif(40000),
          motif: 'Geste commercial',
          rembourser: false,
          auteur: 1,
          date: DateTime(2026, 2, 15),
        );

        final apres = await duDuMois(famille, DateTime(2026, 2, 1));
        expect((apres.duNet, apres.paye, apres.statut), (0, 0, 'annulee'));
        expect(await caisse.soldeFamille(famille), 70000); // 30 000 + 40 000
      },
    );

    test('hausse, montant nul ou motif vide refusés (O6, règle 25)', () async {
      final (famille, _) = await contexteMarbre();
      final fevrier = await obligationId(famille, DateTime(2026, 2, 1));
      // Refus avec les MONTANTS en cause dans le message.
      await expectLater(
        regies().corrigerMois(
          obligationId: fevrier,
          montantRetire: Montant.positif(40001),
          motif: 'trop',
          rembourser: false,
          auteur: 1,
          date: DateTime(2026, 2, 15),
        ),
        throwsA(
          isA<ValidationError>()
              .having((e) => e.message, 'message', contains('40001'))
              .having((e) => e.message, 'message', contains('40000')),
        ),
      );
      await expectLater(
        regies().corrigerMois(
          obligationId: fevrier,
          montantRetire: Montant.derive(0),
          motif: 'rien',
          rembourser: false,
          auteur: 1,
          date: DateTime(2026, 2, 15),
        ),
        throwsA(isA<ValidationError>()),
      );
      await expectLater(
        regies().corrigerMois(
          obligationId: fevrier,
          montantRetire: Montant.positif(10000),
          motif: '   ',
          rembourser: false,
          auteur: 1,
          date: DateTime(2026, 2, 15),
        ),
        throwsA(isA<ValidationError>()),
      );
      expect(await db.select(db.ajustementsObligations).get(), isEmpty);
    });

    test(
      'mois annulé → refus typé ; obligation inconnue → refus typé',
      () async {
        final (famille, _) = await contexteMarbre();
        final fevrier = await obligationId(famille, DateTime(2026, 2, 1));
        await regies().corrigerMois(
          obligationId: fevrier,
          montantRetire: Montant.positif(40000),
          motif: 'Geste commercial',
          rembourser: false,
          auteur: 1,
          date: DateTime(2026, 2, 15),
        );
        await expectLater(
          regies().corrigerMois(
            obligationId: fevrier,
            montantRetire: Montant.positif(1),
            motif: 'encore',
            rembourser: false,
            auteur: 1,
            date: DateTime(2026, 2, 16),
          ),
          throwsA(isA<IllegalTransitionError>()),
        );
        await expectLater(
          regies().corrigerMois(
            obligationId: 999,
            montantRetire: Montant.positif(1),
            motif: 'x',
            rembourser: false,
            auteur: 1,
            date: DateTime(2026, 2, 16),
          ),
          throwsA(isA<ValidationError>()),
        );
      },
    );
  });

  group('corrigerMois — avec remboursement (transaction, O6/O7)', () {
    test(
      'marbre : net 25 000, décaissement 15 000 valide, crédit net inchangé',
      () async {
        final (famille, _) = await contexteMarbre();
        final fevrier = await obligationId(famille, DateTime(2026, 2, 1));
        expect(await caisse.soldeFamille(famille), 30000);

        final r = await regies().corrigerMois(
          obligationId: fevrier,
          montantRetire: Montant.positif(15000),
          motif: 'Erreur de tarif',
          rembourser: true,
          auteur: 1,
          date: DateTime(2026, 2, 15),
        );

        final apres = await duDuMois(famille, DateTime(2026, 2, 1));
        expect(
          (apres.duNet, apres.paye, apres.statut),
          (25000, 25000, 'solde'),
        );
        final d = await decaissementUnique();
        expect(d, isNotNull);
        expect(d!.motif, MotifDecaissement.rembourseCotisation);
        expect(d.montant, 15000);
        expect(d.familleId, famille); // bénéficiaire = la famille
        expect(d.statut, StatutEcriture.valide);
        expect(r.decaissement?.id, d.id);
        expect(await caisse.soldeFamille(famille), 30000); // 45 − 15
        // Lien dans les deux sens (patron règle 26).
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
      'aucun rejeu FIFO : l’arriéré d’à côté n’est pas épongé (O7)',
      () async {
        // janvier soldé 20 000, février 10 000/20 000 partiel, crédit 0.
        final (famille, _) = await contexteAvecArriere();
        final janvier = await obligationId(famille, DateTime(2026, 1, 1));

        await regies().corrigerMois(
          obligationId: janvier,
          montantRetire: Montant.positif(15000),
          motif: 'Erreur d’effectif',
          rembourser: true,
          auteur: 1,
          date: DateTime(2026, 2, 15),
        );

        final janv = await duDuMois(famille, DateTime(2026, 1, 1));
        expect((janv.duNet, janv.paye, janv.statut), (5000, 5000, 'solde'));
        final fevr = await duDuMois(famille, DateTime(2026, 2, 1));
        expect((fevr.paye, fevr.statut), (10000, 'partiel')); // pas 20 000 !
        expect(
          await totalImputationsValides(),
          15000,
        ); // 20 000 − reprise 5 000
        expect(await caisse.soldeFamille(famille), 0); // 15 000 sortis
      },
    );

    test(
      'remboursement = dû net → mois annulé et sortie de la totalité payée',
      () async {
        final (famille, _) = await contexteMarbre();
        final fevrier = await obligationId(famille, DateTime(2026, 2, 1));

        await regies().corrigerMois(
          obligationId: fevrier,
          montantRetire: Montant.positif(40000),
          motif: 'Erreur d’effectif',
          rembourser: true,
          auteur: 1,
          date: DateTime(2026, 2, 15),
        );

        final apres = await duDuMois(famille, DateTime(2026, 2, 1));
        expect(apres.statut, 'annulee');
        final d = await decaissementUnique();
        expect(d!.montant, 40000);
        expect(await caisse.soldeFamille(famille), 30000); // 70 000 − 40 000
      },
    );

    test(
      'crédit après libération < montant → refus typé, rien n’est écrit',
      () async {
        // février 10 000/20 000 : retirer 15 000 ne libère rien (payé 10 000 <
        // nouveau dû 5 000 ? non : 10 000 − 5 000 = 5 000 libérés, 5 000 < 15 000).
        final (famille, _) = await contexteAvecArriere();
        final fevrier = await obligationId(famille, DateTime(2026, 2, 1));

        await expectLater(
          regies().corrigerMois(
            obligationId: fevrier,
            montantRetire: Montant.positif(15000),
            motif: 'Erreur de tarif',
            rembourser: true,
            auteur: 1,
            date: DateTime(2026, 2, 15),
          ),
          throwsA(
            isA<InsufficientCreditError>()
                .having(
                  (e) => e.message,
                  'message',
                  contains('Crédit insuffisant'),
                )
                .having((e) => e.plafond, 'plafond', 5000),
          ),
        );
        expect(await db.select(db.ajustementsObligations).get(), isEmpty);
        expect(await db.select(db.decaissements).get(), isEmpty);
        // Le semis a déjà tracé ses ouvertures de mois : aucune ligne S07.
        final traces =
            await (db.select(db.journalAudits)..where(
                  (t) => t.objet.isIn(const ['Ajustement', 'Decaissement']),
                ))
                .get();
        expect(traces, isEmpty);
      },
    );

    test('remboursement réservé au gestionnaire (garde de rôle 5.2)', () async {
      final (famille, _) = await contexteMarbre();
      final fevrier = await obligationId(famille, DateTime(2026, 2, 1));
      final operatrice = _Auteur(
        Utilisateur(
          id: 2,
          nom: 'Opératrice',
          role: RoleUtilisateur.operateur,
          createdAt: DateTime(2026, 1, 1),
        ),
      );

      await expectLater(
        regies(auteurs: operatrice).corrigerMois(
          obligationId: fevrier,
          montantRetire: Montant.positif(15000),
          motif: 'Erreur de tarif',
          rembourser: true,
          auteur: 2,
          date: DateTime(2026, 2, 15),
        ),
        throwsA(isA<RoleInsuffisantError>()),
      );
      expect(await db.select(db.ajustementsObligations).get(), isEmpty);
      // La baisse SANS remboursement reste ouverte à l'opérateur : la garde
      // ne porte que sur la sortie d'argent.
      await regies(auteurs: operatrice).corrigerMois(
        obligationId: fevrier,
        montantRetire: Montant.positif(15000),
        motif: 'Erreur de tarif',
        rembourser: false,
        auteur: 2,
        date: DateTime(2026, 2, 15),
      );
      final apres = await duDuMois(famille, DateTime(2026, 2, 1));
      expect(apres.duNet, 25000);
    });

    test('rollback : décaissement impossible → ni ajustement, ni décaissement, '
        'ni ligne d’audit en base', () async {
      final (famille, _) = await contexteMarbre();
      final fevrier = await obligationId(famille, DateTime(2026, 2, 1));

      await expectLater(
        regies(
          decaissements: _DecaissementsQuiLachent(sorties),
          ecrivain: JournalAuditWriterDrift(db), // audit RÉEL : relisable
        ).corrigerMois(
          obligationId: fevrier,
          montantRetire: Montant.positif(15000),
          motif: 'Erreur de tarif',
          rembourser: true,
          auteur: 1,
          date: DateTime(2026, 2, 15),
        ),
        throwsA(isA<StateError>()),
      );
      expect(await db.select(db.ajustementsObligations).get(), isEmpty);
      expect(await db.select(db.decaissements).get(), isEmpty);
      // Le semis a déjà tracé ses ouvertures de mois : aucune ligne S07.
      final traces =
          await (db.select(db.journalAudits)..where(
                (t) => t.objet.isIn(const ['Ajustement', 'Decaissement']),
              ))
              .get();
      expect(traces, isEmpty);
      // Rien n'a bougé du côté du lettrage ni du crédit.
      expect(await totalImputationsValides(), 120000);
      expect(await caisse.soldeFamille(famille), 30000);
    });
  });

  group('corrigerMois — audit dans la transaction (règle 31 + M2)', () {
    test(
      'baisse simple : une ligne Ajustement « du net » avant → après',
      () async {
        final (famille, _) = await contexteMarbre();
        final fevrier = await obligationId(famille, DateTime(2026, 2, 1));
        final avant = journal.journal.length;

        await regies().corrigerMois(
          obligationId: fevrier,
          montantRetire: Montant.positif(15000),
          motif: 'Erreur de tarif',
          rembourser: false,
          auteur: 3,
          date: DateTime(2026, 2, 15),
        );

        final ligne = journal.journal.sublist(avant).single;
        expect(ligne.objet, 'Ajustement');
        expect(ligne.objetId, fevrier);
        expect(ligne.operation, OperationAudit.modification);
        expect(ligne.champ, 'du net');
        expect(ligne.valeurAvant, '40000 Ar');
        expect(ligne.valeurApres, '25000 Ar');
        expect(ligne.auteur, 3);
        expect(ligne.motif, 'Erreur de tarif');
      },
    );

    test(
      'avec remboursement : deux lignes — Ajustement puis Decaissement',
      () async {
        final (famille, _) = await contexteMarbre();
        final fevrier = await obligationId(famille, DateTime(2026, 2, 1));
        final avant = journal.journal.length;

        final r = await regies().corrigerMois(
          obligationId: fevrier,
          montantRetire: Montant.positif(15000),
          motif: 'Erreur de tarif',
          rembourser: true,
          auteur: 1,
          date: DateTime(2026, 2, 15),
        );

        final lignes = journal.journal.sublist(avant);
        expect(lignes, hasLength(2));
        expect(lignes[0].objet, 'Ajustement');
        expect(lignes[0].objetId, fevrier);
        expect(lignes[0].operation, OperationAudit.modification);
        expect(lignes[1].objet, 'Decaissement');
        expect(lignes[1].objetId, r.decaissement!.id);
        expect(lignes[1].operation, OperationAudit.creation);
        expect(lignes[1].auteur, 1);
        expect(lignes[1].motif, contains('15000 Ar'));
      },
    );
  });
}

/// Auteur injectable pour la garde de rôle (pas de session réelle ici).
class _Auteur implements Authorisateur {
  _Auteur(this._utilisateur);

  final Utilisateur _utilisateur;

  @override
  FutureOr<Utilisateur?> get courant => _utilisateur;
}

/// Décorateur qui échoue à l'écriture du décaissement (atomicité S07).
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
class DoDuMoisS07 {
  DoDuMoisS07(this.row)
    : duNet = row.read<int>('montant_due') - row.read<int>('total_ajustements'),
      paye = row.read<int>('montant_paye'),
      statut = row.read<String>('statut');

  final QueryRow row;
  final int duNet;
  final int paye;
  final String statut;
}
