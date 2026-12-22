import 'package:cotisation/data/datasources/database.dart';
import '../../../domain/services/fake_journal_writer.dart';
import 'package:cotisation/data/repositories/ajustement_repository_impl.dart';
import 'package:cotisation/data/repositories/auth_repository_impl.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/decaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/encaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/utilisateur.dart';
import 'package:cotisation/domain/repositories/depot_utilisateurs.dart';
import 'package:cotisation/domain/services/auth/authorisateur.dart';
import 'package:cotisation/domain/services/auth/pin_hasher.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/financial/adjustment_service.dart';
import 'package:cotisation/domain/services/financial/decaissement_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/roles.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// 5.2 — la garde de rôle branche le moteur réel : mêmes Commands, rôles
/// différents, issues différentes. SQLite réel : la garde précède toute
/// écriture, et la FK auteur fait le reste.
void main() {
  /// Journal de test (règle 31) : les assertions relisent ici.
  late FakeJournalAuditWriter journal;

  late AppDatabase db;
  late SessionRepositoryImpl sessionRepo;
  late BaremeRepositoryImpl baremes;
  late DepotUtilisateurs comptes;

  final maintenant = DateTime(2026, 1, 12);

  setUp(() {
    journal = FakeJournalAuditWriter();

    db = AppDatabase.forTesting(NativeDatabase.memory());
    sessionRepo = SessionRepositoryImpl(db);
    baremes = BaremeRepositoryImpl(db);
    comptes = DriftDepotUtilisateurs(db, PinHasher(iterations: 200));
  });
  tearDown(() => db.close());

  /// Compte réellement en base : la FK `traite_par` exige un id existant.
  Future<Utilisateur> creerCompte(String nom, RoleUtilisateur role) =>
      comptes.creer(nom: nom, role: role);

  SessionService serviceAvec(Utilisateur? auteur) => SessionService(
    sessionRepo,
    baremes: baremes,
    auteurs: AuteurPonctuel(auteur),
    journal: journal,
  );

  DecaissementService sortiesAvec(Utilisateur? auteur) => DecaissementService(
    decaissements: DecaissementRepositoryImpl(db),
    caisse: EncaissementRepositoryImpl(db),
    sessions: sessionRepo,
    horloge: () => maintenant,
    auteurs: AuteurPonctuel(auteur),
    journal: journal,
  );

  AdjustmentService ajustementsAvec(Utilisateur? auteur) => AdjustmentService(
    ajustements: AjustementRepositoryImpl(db),
    caisse: EncaissementRepositoryImpl(db),
    decaissements: DecaissementRepositoryImpl(db),
    horloge: () => maintenant,
    auteurs: AuteurPonctuel(auteur),
    journal: journal,
  );

  /// Session valide couvrant la date du test (prérequis des deux Commands).
  Future<void> sessionValidee() async {
    final horsGarde = SessionService(
      sessionRepo,
      baremes: baremes,
      journal: journal,
    );
    final s = await horsGarde.creerSession(
      libelle: 'S1 2025-2026',
      dateDebut: DateTime(2025, 10, 1),
      dateFin: DateTime(2026, 9, 30),
      nbMois: 12,
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    await horsGarde.validerSession(
      s.id!,
      montantBareme: Montant.positif(10),
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
  }

  test('validerSession : opérateur refusé, gestionnaire accepté', () async {
    final operateur = await creerCompte('Odile', RoleUtilisateur.operateur);
    final gestionnaire = await creerCompte(
      'Germain',
      RoleUtilisateur.gestionnaire,
    );

    final brouillon = await serviceAvec(operateur).creerSession(
      libelle: 'S2',
      dateDebut: DateTime(2027, 1, 1),
      dateFin: DateTime(2027, 12, 31),
      nbMois: 12,
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    await expectLater(
      serviceAvec(
        operateur,
      ).validerSession(brouillon.id!, auteur: 1, date: DateTime(2026, 1, 1)),
      throwsA(isA<RoleInsuffisantError>()),
    );
    // La session est restée brouillon : la garde précède toute écriture.
    final toutes = await sessionRepo.tout();
    expect(
      toutes.firstWhere((s) => s.id == brouillon.id!).statut.name,
      'brouillon',
    );

    final validee = await serviceAvec(gestionnaire).validerSession(
      brouillon.id!,
      montantBareme: Montant.positif(10),
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    expect(validee.statut.name, 'active');
  });

  test(
    'décaissement rembourseCredit : opérateur refusé, secours autorisé',
    () async {
      await sessionValidee();
      final operateur = await creerCompte('Odile', RoleUtilisateur.operateur);
      final annuaire = FamilleService(
        sessionRepo,
        FamilleRepositoryImpl(db),
        horloge: () => maintenant,
      );
      final personne = await annuaire.creerPersonne(nom: 'A');
      final famille = await annuaire.creerFamille(
        nom: 'R',
        membres: [personne],
        dateEntree: DateTime(2025, 12, 5),
      );

      await expectLater(
        sortiesAvec(operateur).decaisser(
          familleId: famille.famille.id!,
          montant: Montant.positif(10),
          motif: MotifDecaissement.rembourseCredit,
          date: maintenant,
          traitePar: operateur.id!,
        ),
        throwsA(isA<RoleInsuffisantError>()),
      );

      // Motif non plafonné : la saisie courante reste ouverte à l'opérateur.
      final d = await sortiesAvec(operateur).decaisser(
        familleId: famille.famille.id!,
        montant: Montant.positif(10),
        motif: MotifDecaissement.secours,
        date: maintenant,
        traitePar: operateur.id!,
      );
      expect(d.id, isNotNull);
    },
  );

  test('rembourserCotisation : réservé au gestionnaire', () async {
    final operateur = await creerCompte('Odile', RoleUtilisateur.operateur);
    final gestionnaire = await creerCompte(
      'Germain',
      RoleUtilisateur.gestionnaire,
    );
    // La garde précède la lecture de l'obligation : un id inconnu suffit à
    // prouver que l'opérateur est éconduit avant toute écriture.
    await expectLater(
      ajustementsAvec(operateur).rembourserCotisation(
        obligationId: 1,
        montant: Montant.positif(10),
        traitePar: operateur.id!,
      ),
      throwsA(isA<RoleInsuffisantError>()),
    );
    await expectLater(
      ajustementsAvec(gestionnaire).rembourserCotisation(
        obligationId: 1,
        montant: Montant.positif(10),
        traitePar: gestionnaire.id!,
      ),
      throwsA(isA<ValidationError>()),
    );
  });

  test(
    'aucun utilisateur connecté : les Commands sensibles refusent',
    () async {
      await sessionValidee();
      await expectLater(
        sortiesAvec(null).decaisser(
          familleId: 1,
          montant: Montant.positif(10),
          motif: MotifDecaissement.rembourseCredit,
          date: maintenant,
          traitePar: 1,
        ),
        throwsA(isA<RoleInsuffisantError>()),
      );
    },
  );
}
