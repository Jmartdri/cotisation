import 'package:cotisation/domain/errors.dart';
import '../../domain/services/fake_journal_writer.dart';
import 'package:cotisation/domain/models/bareme.dart';
import 'package:cotisation/domain/models/journal_audit.dart';
import 'package:cotisation/domain/models/session.dart';
import 'package:cotisation/domain/models/session_mois.dart';
import 'package:cotisation/domain/repositories/session_repository.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'bareme_service_test.dart' show FakeBaremeRepository;

/// Double de test 100 % domaine : le service se teste sans base (stratégie
/// « unit tests domaine/logique uniquement »).
class FakeSessionRepository implements SessionRepository {
  final Map<int, Session> sessions = {};
  final Map<int, List<SessionMois>> echeanciers = {};
  final Map<int, int> nbAdhesionsParSession = {};
  int _prochainId = 1;

  @override
  Future<int> inserer(Session session) async {
    final id = _prochainId++;
    sessions[id] = session.copyWith(id: id);
    return id;
  }

  @override
  Future<void> maj(Session session) async {
    sessions[session.id!] = session;
  }

  @override
  Future<Session?> parId(int id) async => sessions[id];

  @override
  Future<List<Session>> chevauchant(
    DateTime debut,
    DateTime fin, {
    int? excludeId,
  }) async => sessions.values
      .where(
        (s) =>
            s.statut != StatutSession.brouillon &&
            s.id != excludeId &&
            !s.dateDebut.isAfter(fin) &&
            !s.dateFin.isBefore(debut),
      )
      .toList();

  @override
  Future<void> syncEcheancier(
    int sessionId,
    DateTime dateDebut,
    int nbMois,
  ) async {
    echeanciers[sessionId] = [
      for (var seq = 1; seq <= nbMois; seq++)
        SessionMois.creer(
          sessionId: sessionId,
          sequence: seq,
          debut: DateTime(dateDebut.year, dateDebut.month + seq - 1),
        ),
    ];
  }

  @override
  Future<List<SessionMois>> moisDe(int sessionId) async =>
      echeanciers[sessionId] ?? const [];

  @override
  Stream<List<SessionMois>> watchMoisDe(int sessionId) =>
      Stream.value(echeanciers[sessionId] ?? const []);

  @override
  Future<List<Session>> tout() async => sessions.values.toList();

  @override
  Stream<List<Session>> watchTout() => Stream.value(sessions.values.toList());

  @override
  Future<int> nbAdhesionsDe(int sessionId) async =>
      nbAdhesionsParSession[sessionId] ?? 0;

  /// Passe-part : les tests de rollback vécus sont dans
  /// `audit_transactionnel_m2_test.dart`, sur SQLite réel.
  @override
  Future<T> transaction<T>(Future<T> Function() action) => action();

  @override
  Future<void> supprimerBrouillon(int sessionId) async {
    sessions.remove(sessionId);
    echeanciers.remove(sessionId);
  }

  @override
  Stream<List<SessionMois>> watchMoisEnRetard() => Stream.value(const []);

  @override
  Future<void> majMois(SessionMois mois) async {
    final liste = echeanciers[mois.sessionId] ??= [];
    liste.removeWhere((m) => m.id == mois.id);
    liste.add(mois);
  }
}

void main() {
  /// Journal de test (règle 31) : les assertions relisent ici.
  late FakeJournalAuditWriter journal;

  late FakeSessionRepository repo;
  late FakeBaremeRepository baremes;
  late SessionService service;

  setUp(() {
    journal = FakeJournalAuditWriter();

    repo = FakeSessionRepository();
    baremes = FakeBaremeRepository();
    service = SessionService(repo, baremes: baremes, journal: journal);
  });

  Future<int> creerSession2026() async => (await service.creerSession(
    libelle: 'S1 2026',
    dateDebut: DateTime(2026, 1, 1),
    dateFin: DateTime(2026, 12, 31),
    nbMois: 12,
    auteur: 1,
    date: DateTime(2026, 1, 1),
  )).id!;

  Montant m(int v) => Montant.positif(v);

  group('CreateSession (règle 1, §4.1)', () {
    test('brouillon + échéancier 12 mois séquentés', () async {
      final id = await creerSession2026();
      final session = repo.sessions[id]!;
      expect(session.statut, StatutSession.brouillon);

      final mois = await service.echeancier(id);
      expect(mois, hasLength(12));
      expect(mois.first.sequence, 1);
      expect(mois.first.debut, DateTime(2026, 1, 1));
      expect(mois.last.sequence, 12);
      expect(mois.last.debut, DateTime(2026, 12, 1));
      expect(mois.last.fin, DateTime(2026, 12, 31));
      expect(mois.every((m) => !m.estOuvert), isTrue);
    });

    test('dates/nb_mois incohérents → refus avant toute écriture', () async {
      await expectLater(
        service.creerSession(
          libelle: 'X',
          dateDebut: DateTime(2026, 1, 1),
          dateFin: DateTime(2026, 12, 31),
          nbMois: 6,
          auteur: 1,
          date: DateTime(2026, 1, 1),
        ),
        throwsA(isA<ValidationError>()),
      );
      expect(repo.sessions, isEmpty);
    });
  });

  group('UpdateSessionDraft (règle 1 : brouillon seulement)', () {
    test('raccourcir un brouillon recale l\'échéancier', () async {
      final id = await creerSession2026();
      await service.modifierBrouillon(
        id,
        dateFin: DateTime(2026, 6, 30),
        nbMois: 6,
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      final mois = await service.echeancier(id);
      expect(mois, hasLength(6));
      expect(mois.last.debut, DateTime(2026, 6, 1));
    });

    test('dates figées hors brouillon → refus', () async {
      final id = await creerSession2026();
      await service.validerSession(
        id,
        montantBareme: m(10000),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      expect(
        () => service.modifierBrouillon(
          id,
          libelle: 'triché',
          auteur: 1,
          date: DateTime(2026, 1, 1),
        ),
        throwsA(isA<IllegalTransitionError>()),
      );
    });
  });

  group('ValidateSession + règle 3 (chevauchement)', () {
    test('brouillon → active', () async {
      final id = await creerSession2026();
      final validee = await service.validerSession(
        id,
        montantBareme: m(10000),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      expect(validee.statut, StatutSession.active);
    });

    test(
      'S2 [06/2026..05/2027] chevauche S1 [01/2026..12/2026] → refus',
      () async {
        await creerSession2026();
        await service.validerSession(
          1,
          montantBareme: m(10000),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        );

        final s2 = await service.creerSession(
          libelle: 'S2',
          dateDebut: DateTime(2026, 6, 1),
          dateFin: DateTime(2027, 5, 31),
          nbMois: 12,
          auteur: 1,
          date: DateTime(2026, 1, 1),
        );
        await expectLater(
          service.validerSession(
            s2.id!,
            montantBareme: m(10000),
            auteur: 1,
            date: DateTime(2026, 1, 1),
          ),
          throwsA(isA<OverlapError>()),
        );
        expect(
          repo.sessions[s2.id!]!.statut,
          StatutSession.brouillon,
          reason: 'le refus laisse le brouillon intact',
        );
      },
    );

    test('sessions adjacentes sans recoupement → OK', () async {
      await creerSession2026();
      await service.validerSession(
        1,
        montantBareme: m(10000),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      final s2 = await service.creerSession(
        libelle: 'S2 2027',
        dateDebut: DateTime(2027, 1, 1),
        dateFin: DateTime(2027, 12, 31),
        nbMois: 12,
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      expect(
        (await service.validerSession(
          s2.id!,
          montantBareme: m(10000),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        )).statut,
        StatutSession.active,
      );
    });

    test('double validation → transition illégale', () async {
      final id = await creerSession2026();
      await service.validerSession(
        id,
        montantBareme: m(10000),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      expect(
        () => service.validerSession(
          id,
          montantBareme: m(10000),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        ),
        throwsA(isA<IllegalTransitionError>()),
      );
    });
  });

  group('Démarrer une session : barème prérequis et reprise à l’identique', () {
    test(
      'aucun barème nulle part → refus explicite, session laissée en brouillon',
      () async {
        final id = await creerSession2026();
        await expectLater(
          service.validerSession(id, auteur: 1, date: DateTime(2026, 1, 1)),
          throwsA(isA<ValidationError>()),
        );
        expect(repo.sessions[id]!.statut, StatutSession.brouillon);
      },
    );

    test(
      'démarrer avec un montant crée le barème au 1er de la session',
      () async {
        final id = await creerSession2026();
        await service.validerSession(
          id,
          montantBareme: m(12000),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        );
        final actif = await baremes.actif(id);
        expect(actif!.montant, m(12000));
        expect(actif.dateDebut, DateTime(2026, 1, 1));
        expect(await baremes.historique(id), hasLength(1));
      },
    );

    test('montant identique au barème existant → on reprend l’existant, '
        'aucune nouvelle version', () async {
      final id = await creerSession2026();
      await baremes.inserer(
        Bareme.creer(
          sessionId: id,
          montant: m(10000),
          dateDebut: DateTime(2026, 1, 1),
        ),
      );
      await service.validerSession(
        id,
        montantBareme: m(10000),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      final historique = await baremes.historique(id);
      expect(historique, hasLength(1));
      expect(historique.single.montant, m(10000));
    });

    test('montant différent sur un brouillon → l’enregistrement unique est '
        'corrigé sur place', () async {
      final id = await creerSession2026();
      await baremes.inserer(
        Bareme.creer(
          sessionId: id,
          montant: m(10000),
          dateDebut: DateTime(2026, 1, 1),
        ),
      );
      await service.validerSession(
        id,
        montantBareme: m(15000),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      final historique = await baremes.historique(id);
      expect(historique, hasLength(1));
      expect(historique.single.montant, m(15000));
    });

    test('saisie sur le formulaire (création et correction de brouillon) : '
        'le barème suit le montant demandé, sans doublon', () async {
      final s = await service.creerSession(
        libelle: 'S1 2026',
        dateDebut: DateTime(2026, 1, 1),
        dateFin: DateTime(2026, 12, 31),
        nbMois: 12,
        montantBareme: m(9000),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      expect((await baremes.actif(s.id!))!.montant, m(9000));
      await service.modifierBrouillon(
        s.id!,
        montantBareme: m(9000),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      expect(await baremes.historique(s.id!), hasLength(1));
      await service.modifierBrouillon(
        s.id!,
        montantBareme: m(11000),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      final historique = await baremes.historique(s.id!);
      expect(historique, hasLength(1));
      expect(historique.single.montant, m(11000));
    });

    test('chevauchement détecté avant toute écriture de barème', () async {
      await creerSession2026();
      await service.validerSession(
        1,
        montantBareme: m(10000),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      final s2 = await service.creerSession(
        libelle: 'S2',
        dateDebut: DateTime(2026, 6, 1),
        dateFin: DateTime(2027, 5, 31),
        nbMois: 12,
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      await expectLater(
        service.validerSession(
          s2.id!,
          montantBareme: m(5000),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        ),
        throwsA(isA<OverlapError>()),
      );
      expect(await baremes.historique(s2.id!), isEmpty);
    });
  });

  group('Supprimer un brouillon (D19 : seul le brouillon disparaît)', () {
    test('session active → refus, elle reste en base', () async {
      final id = await creerSession2026();
      await service.validerSession(
        id,
        montantBareme: m(10000),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      await expectLater(
        service.supprimerBrouillon(id, auteur: 1, date: DateTime(2026, 1, 1)),
        throwsA(isA<IllegalTransitionError>()),
      );
      expect(repo.sessions[id]!.statut, StatutSession.active);
    });

    test('session clôturée → refus', () async {
      final id = await creerSession2026();
      await service.validerSession(
        id,
        montantBareme: m(10000),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      await service.cloturerSession(id, auteur: 1, date: DateTime(2026, 1, 1));
      await expectLater(
        service.supprimerBrouillon(id, auteur: 1, date: DateTime(2026, 1, 1)),
        throwsA(isA<IllegalTransitionError>()),
      );
      expect(repo.sessions.containsKey(id), isTrue);
    });

    test('brouillon → disparaît de la base (session + échéancier)', () async {
      final id = await creerSession2026();
      await service.supprimerBrouillon(
        id,
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      expect(repo.sessions.containsKey(id), isFalse);
      expect(repo.echeanciers.containsKey(id), isFalse);
    });

    test(
      'brouillon avec familles rattachées → refus explicite, rien ne part',
      () async {
        final id = await creerSession2026();
        repo.nbAdhesionsParSession[id] = 2;
        await expectLater(
          service.supprimerBrouillon(id, auteur: 1, date: DateTime(2026, 1, 1)),
          throwsA(isA<ValidationError>()),
        );
        expect(repo.sessions.containsKey(id), isTrue);
      },
    );

    test(
      'brouillon dont le barème a déjà facturé → refus (barème utilisé)',
      () async {
        final id = await creerSession2026();
        baremes.facturesParSession[id] = 3;
        await expectLater(
          service.supprimerBrouillon(id, auteur: 1, date: DateTime(2026, 1, 1)),
          throwsA(isA<ValidationError>()),
        );
        expect(repo.sessions.containsKey(id), isTrue);
      },
    );

    test('session inconnue → erreur explicite', () {
      expect(
        () => service.supprimerBrouillon(
          99,
          auteur: 1,
          date: DateTime(2026, 1, 1),
        ),
        throwsA(isA<ValidationError>()),
      );
    });
  });

  group('CloseSession (§4.1, idempotent)', () {
    test('active → cloturee ; reclôture sans effet', () async {
      final id = await creerSession2026();
      await service.validerSession(
        id,
        montantBareme: m(10000),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      expect(
        (await service.cloturerSession(
          id,
          auteur: 1,
          date: DateTime(2026, 1, 1),
        ))!.statut,
        StatutSession.cloturee,
      );
      expect(
        (await service.cloturerSession(
          id,
          auteur: 1,
          date: DateTime(2026, 1, 1),
        ))!.statut,
        StatutSession.cloturee,
      );
    });

    test('la clôture reste manuelle : dateFin passée ne clôture rien '
        '(arbitrage 19/12/2026)', () async {
      final id = await creerSession2026();
      await service.validerSession(
        id,
        montantBareme: m(10000),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      await service.creerSession(
        libelle: 'Vieux brouillon',
        dateDebut: DateTime(2025, 1, 1),
        dateFin: DateTime(2025, 12, 31),
        nbMois: 12,
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );

      // Rien dans le domaine ne clôture « par le temps » : seule
      // cloturerSession (bouton) fait passer active → cloturee.
      expect(
        repo.sessions[id]!.statut,
        StatutSession.active,
        reason: 'aucun service ne clôture automatiquement',
      );
      expect(
        repo.sessions.values.where((s) => s.statut == StatutSession.cloturee),
        isEmpty,
      );
    });

    test('session inconnue → erreur explicite', () async {
      expect(
        () =>
            service.cloturerSession(999, auteur: 1, date: DateTime(2026, 1, 1)),
        throwsA(isA<ValidationError>()),
      );
    });
  });

  group('Gardes exposées à la couche UI', () {
    test('watchSessions : flux des sessions (début croissant)', () async {
      final s = await service.creerSession(
        libelle: 'S1',
        dateDebut: DateTime(2026, 1, 1),
        dateFin: DateTime(2026, 6, 30),
        nbMois: 6,
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      final sessions = await service.watchSessions().first;
      expect(sessions.map((x) => x.id), contains(s.id));
    });

    test(
      'verifierChevauchement : avertit avant même de créer (règle 3)',
      () async {
        await creerSession2026();
        await service.validerSession(
          1,
          montantBareme: m(10000),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        );

        await expectLater(
          service.verifierChevauchement(
            DateTime(2026, 6, 15),
            DateTime(2027, 6, 14),
          ),
          throwsA(isA<OverlapError>()),
        );
        // période libre → aucune erreur
        await service.verifierChevauchement(
          DateTime(2027, 1, 1),
          DateTime(2027, 12, 31),
        );
      },
    );
  });

  group('Trace journal (règle 31, 6.4)', () {
    test(
      'création : une ligne Session avec l’auteur et la date de commande',
      () async {
        await service.creerSession(
          libelle: 'S1 2026',
          dateDebut: DateTime(2026, 1, 1),
          dateFin: DateTime(2026, 12, 31),
          nbMois: 12,
          auteur: 7,
          date: DateTime(2026, 2, 3, 14, 5),
        );
        final ligne = journal.journal.singleWhere((j) => j.objet == 'Session');
        expect(ligne.operation, OperationAudit.creation);
        expect(ligne.auteur, 7);
        expect(ligne.date, DateTime(2026, 2, 3)); // normalisée au jour civil
        expect(ligne.motif, contains('S1 2026'));
      },
    );

    test(
      'tarif porté à la création : le barème initial se trace aussi',
      () async {
        await service.creerSession(
          libelle: 'S1 2026',
          dateDebut: DateTime(2026, 1, 1),
          dateFin: DateTime(2026, 12, 31),
          nbMois: 12,
          montantBareme: m(10000),
          auteur: 7,
          date: DateTime(2026, 1, 1),
        );
        final ligne = journal.journal.singleWhere((j) => j.objet == 'Bareme');
        expect(ligne.operation, OperationAudit.creation);
        expect(ligne.motif, contains('10000 Ar'));
      },
    );

    test(
      'validation : une ligne modification statut brouillon → active',
      () async {
        final id = await creerSession2026();
        journal.journal.clear();
        await service.validerSession(
          id,
          montantBareme: m(10000),
          auteur: 2,
          date: DateTime(2026, 1, 2),
        );
        final ligne = journal.journal.singleWhere((j) => j.objet == 'Session');
        expect(ligne.operation, OperationAudit.modification);
        expect(ligne.champ, 'statut');
        expect(ligne.valeurAvant, 'brouillon');
        expect(ligne.valeurApres, 'active');
        expect(ligne.auteur, 2);
      },
    );

    test('correction de brouillon : une ligne par champ changé, aucune si '
        'rien ne bouge', () async {
      final id = await creerSession2026();
      journal.journal.clear();
      await service.modifierBrouillon(
        id,
        libelle: 'S1 2026 bis',
        auteur: 1,
        date: DateTime(2026, 1, 2),
      );
      final ligne = journal.journal.single;
      expect(ligne.objet, 'Session');
      expect(ligne.champ, 'libelle');
      expect(ligne.valeurAvant, 'S1 2026');
      expect(ligne.valeurApres, 'S1 2026 bis');

      journal.journal.clear();
      await service.modifierBrouillon(
        id,
        libelle: 'S1 2026 bis',
        auteur: 1,
        date: DateTime(2026, 1, 3),
      );
      expect(journal.journal, isEmpty);
    });

    test('suppression d’un brouillon : annulation tracée', () async {
      final id = await creerSession2026();
      journal.journal.clear();
      await service.supprimerBrouillon(
        id,
        auteur: 1,
        date: DateTime(2026, 1, 2),
      );
      final ligne = journal.journal.single;
      expect(ligne.objet, 'Session');
      expect(ligne.operation, OperationAudit.annulation);
      expect(ligne.motif, contains('supprimé'));
    });

    test(
      'clôture : ligne statut active → cloturee, jamais deux fois',
      () async {
        final id = await creerSession2026();
        await service.validerSession(
          id,
          montantBareme: m(10000),
          auteur: 1,
          date: DateTime(2026, 1, 2),
        );
        journal.journal.clear();
        await service.cloturerSession(
          id,
          auteur: 1,
          date: DateTime(2026, 6, 1),
        );
        final ligne = journal.journal.single;
        expect(ligne.objet, 'Session');
        expect(ligne.champ, 'statut');
        expect(ligne.valeurAvant, 'active');
        expect(ligne.valeurApres, 'cloturee');
        await service.cloturerSession(
          id,
          auteur: 1,
          date: DateTime(2026, 6, 2),
        );
        expect(journal.journal, hasLength(1));
      },
    );
  });
}
