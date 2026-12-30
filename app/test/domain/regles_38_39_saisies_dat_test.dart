import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/encaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/obligation_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/adhesion_cotisation.dart';
import 'package:cotisation/domain/models/adhesion_famille.dart';
import 'package:cotisation/domain/models/famille.dart';
import 'package:cotisation/domain/models/personne.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/financial/versement_service.dart';
import 'package:cotisation/domain/services/membership_service.dart';
import 'package:cotisation/domain/services/ouverture_mois_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/periode_effet.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'services/fake_journal_writer.dart';
import 'services/famille_service_fakes.dart';

/// Retour R12 (règles 38-39, D43/D44) : l'inscription est bornée à la fenêtre
/// de session (défaut = max(naissance famille, début session)) ; le retrait et
/// le transfert se DATENT et se NOTENT — date passée acceptée, planchers =
/// entrée du membre et famille d'accueil existante.
void main() {
  // --- Règle 38 — fenêtre d'inscription (base réelle, automate ouvert) -----

  group('règle 38 — inscription bornée à la fenêtre de session', () {
    late AppDatabase db;
    late SessionRepositoryImpl sessionRepo;
    late FamilleRepositoryImpl familles;
    late BaremeRepositoryImpl baremes;
    late EncaissementRepositoryImpl cash;
    late FakeJournalAuditWriter journal;
    late SessionService sessions;
    late FamilleService annuaire;

    final maintenant = DateTime(2026, 12, 30);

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
      sessions = SessionService(
        sessionRepo,
        baremes: baremes,
        journal: journal,
      );
      annuaire = FamilleService(
        sessionRepo,
        familles,
        horloge: () => maintenant,
        db: db,
      );
    });
    tearDown(() => db.close());

    /// Session « 2025-2026 » du scénario R12 : 01/07/25 → 30/06/26, finie
    /// mais NON clôturée, tous ses mois ouverts.
    Future<int> sessionFinieOuverte() async {
      final s = (await sessions.creerSession(
        libelle: '2025-2026',
        dateDebut: DateTime(2025, 7, 1),
        dateFin: DateTime(2026, 6, 30),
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
      return s;
    }

    Future<int> horsSessionNeleeLe(DateTime naissance) async =>
        (await annuaire.creerFamilleHorsSession(
          nom: 'Famille-${naissance.year}-${naissance.month}',
          membres: const [],
          dateEntree: naissance,
        )).id!;

    test(
      'défaut sans saisie = max(naissance famille, 1ᵉʳ jour de session)',
      () async {
        final s = await sessionFinieOuverte();
        final neeApres = await horsSessionNeleeLe(DateTime(2025, 10, 1));
        final a = await annuaire.inscrireFamilleDansSession(
          familleId: neeApres,
          sessionId: s,
        );
        expect(a.dateDebut, DateTime(2025, 10, 1));
        expect(a.periode.debutEffet, DateTime(2025, 10, 1));

        final neeAvant = await horsSessionNeleeLe(DateTime(2025, 3, 1));
        final b = await annuaire.inscrireFamilleDansSession(
          familleId: neeAvant,
          sessionId: s,
        );
        expect(b.dateDebut, DateTime(2025, 7, 1));
      },
    );

    test('saisie avant le début de session refusée, les deux bornes nommées, '
        'rien écrit (la tolérance 6.7 T9 est supersédée)', () async {
      final s = await sessionFinieOuverte();
      final f = await horsSessionNeleeLe(DateTime(2025, 10, 1));
      await expectLater(
        annuaire.inscrireFamilleDansSession(
          familleId: f,
          sessionId: s,
          dateEntree: DateTime(2025, 6, 15),
        ),
        throwsA(
          isA<EntreeHorsFenetreError>().having(
            (e) => e.message,
            'message',
            allOf(contains('01/07/2025'), contains('30/06/2026')),
          ),
        ),
      );
      expect(await familles.adhesionActive(f), isNull);
    });

    test(
      'saisie après le terme refusée — session FINIE non clôturée reste '
      'bornée (le reproche R12 : 01/12/2026 proposé sur juin 2026)',
      () async {
        final s = await sessionFinieOuverte();
        final f = await horsSessionNeleeLe(DateTime(2025, 10, 1));
        await expectLater(
          annuaire.inscrireFamilleDansSession(
            familleId: f,
            sessionId: s,
            dateEntree: DateTime(2026, 12, 1),
          ),
          throwsA(
            isA<EntreeHorsFenetreError>().having(
              (e) => e.message,
              'message',
              contains('30/06/2026'),
            ),
          ),
        );
        expect(await familles.adhesionActive(f), isNull);
      },
    );

    test('saisie DANS la fenêtre acceptée (saisie retardataire préservée), '
        'effet au mois saisi', () async {
      final s = await sessionFinieOuverte();
      final f = await horsSessionNeleeLe(DateTime(2025, 10, 1));
      final a = await annuaire.inscrireFamilleDansSession(
        familleId: f,
        sessionId: s,
        dateEntree: DateTime(2026, 3, 15),
      );
      expect(a.estActive, isTrue);
      expect(a.periode.debutEffet, DateTime(2026, 3, 1));
    });
  });

  // --- Règle 39 — retrait et transfert datés et notés (doubles domaine) -----

  group('règle 39 — retrait daté et noté, planchers', () {
    late FakeFamilleRepository familles;
    late MembershipService mouvements;

    final maintenant = DateTime(2026, 6, 15);

    setUp(() {
      familles = FakeFamilleRepository();
      familles.familles[10] = Famille(
        id: 10,
        nom: 'F',
        dateCreation: DateTime(2026, 1, 1),
        statut: StatutFamille.active,
      );
      familles.familles[11] = Famille(
        id: 11,
        nom: 'G',
        dateCreation: DateTime(2026, 1, 1),
        statut: StatutFamille.active,
      );
      familles.adhesions[1] = AdhesionCotisation.inscrire(
        familleId: 10,
        sessionId: 1,
        dateDebut: DateTime(2026, 1, 1),
        debutEffet: DateTime(2026, 1, 1),
      ).copyWith(id: 1);
      familles.membres[20] = AdhesionFamille(
        id: null,
        personneId: 20,
        familleId: 10,
        debut: DateTime(2026, 3, 5),
        periode: PeriodeEffet(debutEffet: DateTime(2026, 3, 1)),
      ).copyWith(id: 20);
      familles.annuaire.addAll([Personne(id: 20, nom: 'Rana')]);
      mouvements = MembershipService(
        familles,
        FakeSessionRepository(1, StatutSession.active),
        horloge: () => maintenant,
      );
    });

    test(
      'sortie datée AVANT l\'entrée du membre ⇒ refus nommé, rien écrit',
      () async {
        await expectLater(
          mouvements.retirerMembre(
            adhesionId: 20,
            motifFin: MotifFinAdhesion.retrait,
            dateReelle: DateTime(2026, 2, 10),
            auteur: 1,
            date: maintenant,
          ),
          throwsA(
            isA<ValidationError>().having(
              (e) => e.message,
              'message',
              allOf(contains('05/03/2026'), contains('10/02/2026')),
            ),
          ),
        );
        expect(familles.membres[20]!.estEnCours, isTrue);
      },
    );

    test('sortie datée dans la fenêtre acceptée ; la note rejoint la ligne '
        'd\'audit (règle 31, même transaction)', () async {
      await mouvements.retirerMembre(
        adhesionId: 20,
        motifFin: MotifFinAdhesion.retrait,
        dateReelle: DateTime(2026, 5, 20),
        note: 'départ pour la ville',
        auteur: 1,
        date: maintenant,
      );
      expect(familles.membres[20]!.estEnCours, isFalse);
      final motif = familles.journal
          .where((j) => j.objet == 'Adhesion')
          .last
          .motif!;
      expect(motif, contains('départ pour la ville'));
    });
  });

  group('règle 39 — transfert daté, la garde « mois passé » est remplacée', () {
    late FakeFamilleRepository familles;
    late MembershipService mouvements;

    final maintenant = DateTime(2026, 6, 15);

    setUp(() {
      familles = FakeFamilleRepository();
      familles.familles[10] = Famille(
        id: 10,
        nom: 'F',
        dateCreation: DateTime(2026, 1, 1),
        statut: StatutFamille.active,
      );
      familles.familles[11] = Famille(
        id: 11,
        nom: 'G',
        dateCreation: DateTime(2026, 4, 1),
        statut: StatutFamille.active,
      );
      familles.adhesions[1] = AdhesionCotisation.inscrire(
        familleId: 10,
        sessionId: 1,
        dateDebut: DateTime(2026, 1, 1),
        debutEffet: DateTime(2026, 1, 1),
      ).copyWith(id: 1);
      familles.membres[20] = AdhesionFamille(
        id: null,
        personneId: 20,
        familleId: 10,
        debut: DateTime(2026, 1, 1),
        periode: PeriodeEffet(debutEffet: DateTime(2026, 1, 1)),
      ).copyWith(id: 20);
      familles.annuaire.addAll([Personne(id: 20, nom: 'Rana')]);
      mouvements = MembershipService(
        familles,
        FakeSessionRepository(1, StatutSession.active),
        horloge: () => maintenant,
      );
    });

    test(
      'transfert daté du mois passé ACCEPTÉ (règle 39) : effet chez G au '
      'mois de la date, F close au mois précédent — ni trou ni double tête',
      () async {
        final r = await mouvements.transfererMembre(
          personneId: 20,
          familleDeId: 10,
          familleVersId: 11,
          dateReelle: DateTime(2026, 5, 20),
          auteur: 1,
          date: maintenant,
        );
        expect(r.debutChezG.periode.debutEffet, DateTime(2026, 5, 1));
        expect(r.finChezF.periode.finEffet, DateTime(2026, 4, 1));
        expect(await mouvements.effectifAu(10, DateTime(2026, 5, 1)), 0);
        expect(await mouvements.effectifAu(11, DateTime(2026, 5, 1)), 1);
      },
    );

    test('transfert AVANT l\'entrée du membre chez F ⇒ refus nommé', () async {
      familles.familles[11] = Famille(
        id: 11,
        nom: 'G',
        dateCreation: DateTime(2026, 1, 1),
        statut: StatutFamille.active,
      );
      familles.membres[20] = AdhesionFamille(
        id: 20,
        personneId: 20,
        familleId: 10,
        debut: DateTime(2026, 3, 1),
        periode: PeriodeEffet(debutEffet: DateTime(2026, 3, 1)),
      );
      await expectLater(
        mouvements.transfererMembre(
          personneId: 20,
          familleDeId: 10,
          familleVersId: 11,
          dateReelle: DateTime(2026, 2, 10),
          auteur: 1,
          date: maintenant,
        ),
        throwsA(
          isA<ValidationError>().having(
            (e) => e.message,
            'message',
            allOf(contains('01/03/2026'), contains('10/02/2026')),
          ),
        ),
      );
      expect(familles.membres[20]!.estEnCours, isTrue);
    });

    test('transfert avant la NAISSANCE de G ⇒ refus nommé (G doit exister à '
        'la date du geste)', () async {
      await expectLater(
        mouvements.transfererMembre(
          personneId: 20,
          familleDeId: 10,
          familleVersId: 11,
          dateReelle: DateTime(2026, 3, 10),
          auteur: 1,
          date: maintenant,
        ),
        throwsA(
          isA<ValidationError>().having(
            (e) => e.message,
            'message',
            allOf(contains('n\'existe pas encore'), contains('01/04/2026')),
          ),
        ),
      );
      expect(familles.membres, hasLength(1));
    });

    test('la note du transfert rejoint la ligne d\'audit', () async {
      await mouvements.transfererMembre(
        personneId: 20,
        familleDeId: 10,
        familleVersId: 11,
        dateReelle: DateTime(2026, 5, 20),
        note: 'réattribution après contrôle',
        auteur: 1,
        date: maintenant,
      );
      final motif = familles.journal
          .where((j) => j.objet == 'Adhesion')
          .last
          .motif!;
      expect(motif, contains('réattribution après contrôle'));
    });
  });
}
