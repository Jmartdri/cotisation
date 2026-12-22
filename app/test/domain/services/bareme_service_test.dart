import 'package:cotisation/domain/errors.dart';
import '../../domain/services/fake_journal_writer.dart';
import 'package:cotisation/domain/models/bareme.dart';
import 'package:cotisation/domain/models/journal_audit.dart';
import 'package:cotisation/domain/models/session.dart';
import 'package:cotisation/domain/models/session_mois.dart';
import 'package:cotisation/domain/repositories/bareme_repository.dart';
import 'package:cotisation/domain/repositories/session_repository.dart';
import 'package:cotisation/domain/services/bareme_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeSessionRepository implements SessionRepository {
  final Map<int, Session> sessions = {};
  int _prochainId = 1;

  int session(StatutSession statut) {
    final id = _prochainId++;
    sessions[id] = Session.brouillon(
      libelle: 'S$id',
      dateDebut: DateTime(2026, 1, 1),
      dateFin: DateTime(2026, 12, 31),
      nbMois: 12,
    ).copyWith(id: id, statut: statut);
    return id;
  }

  @override
  Future<int> inserer(Session session) async {
    final id = session.id ?? _prochainId++;
    sessions[id] = session.copyWith(id: id);
    return id;
  }

  @override
  Future<void> maj(Session session) async => sessions[session.id!] = session;

  @override
  Future<Session?> parId(int id) async => sessions[id];

  @override
  Future<int> nbAdhesionsDe(int sessionId) async => 0;

  @override
  Future<T> transaction<T>(Future<T> Function() action) => action();

  @override
  Future<void> supprimerBrouillon(int sessionId) async =>
      sessions.remove(sessionId);

  @override
  Future<List<Session>> chevauchant(
    DateTime debut,
    DateTime fin, {
    int? excludeId,
  }) async => [];

  @override
  Future<void> syncEcheancier(
    int sessionId,
    DateTime dateDebut,
    int nbMois,
  ) async {}

  @override
  Future<List<SessionMois>> moisDe(int sessionId) async => [];

  @override
  Stream<List<SessionMois>> watchMoisDe(int sessionId) =>
      Stream.value(const []);

  @override
  Future<List<Session>> tout() async => sessions.values.toList();

  @override
  Stream<List<Session>> watchTout() => Stream.value(sessions.values.toList());

  @override
  Stream<List<SessionMois>> watchMoisEnRetard() => Stream.value(const []);

  @override
  Future<void> majMois(SessionMois mois) async {}
}

class FakeBaremeRepository implements BaremeRepository {
  final Map<int, Bareme> lignes = {};
  final Map<int, int> facturesParSession = {};
  int _prochainId = 1;
  int temoinAppels = 0;

  @override
  Future<int> inserer(Bareme bareme) async {
    final id = _prochainId++;
    lignes[id] = bareme.copyWith(id: id);
    return id;
  }

  @override
  Future<void> maj(Bareme bareme) async {
    lignes[bareme.id!] = bareme;
  }

  @override
  Future<int> temoin({required Bareme ancien, required Bareme nouveau}) async {
    temoinAppels++;
    lignes[ancien.id!] = ancien;
    return inserer(nouveau);
  }

  @override
  Future<Bareme?> actif(int sessionId) async =>
      _premier(lignes.values.where((b) => b.sessionId == sessionId && b.actif));

  @override
  Future<Bareme?> appliquantAu(int sessionId, DateTime premierDuMois) async =>
      _premier(
        lignes.values.where(
          (b) => b.sessionId == sessionId && b.sappliqueAu(premierDuMois),
        ),
      );

  @override
  Future<List<Bareme>> historique(int sessionId) async =>
      lignes.values.where((b) => b.sessionId == sessionId).toList()
        ..sort((a, b) => a.dateDebut.compareTo(b.dateDebut));

  @override
  Stream<List<Bareme>> watchHistorique(int sessionId) =>
      Stream.fromFuture(historique(sessionId));

  @override
  Stream<List<Bareme>> watchHistoriqueUtilise(int sessionId) =>
      Stream.fromFuture(historique(sessionId));

  @override
  Future<int> nbObligationsFacturees(int sessionId) async =>
      facturesParSession[sessionId] ?? 0;
}

Bareme? _premier(Iterable<Bareme> lignes) =>
    lignes.isEmpty ? null : lignes.first;

void main() {
  /// Journal de test (règle 31) : les assertions relisent ici.
  late FakeJournalAuditWriter journal;

  late FakeSessionRepository sessions;
  late FakeBaremeRepository baremes;
  late BaremeService service;

  setUp(() {
    journal = FakeJournalAuditWriter();

    sessions = FakeSessionRepository();
    baremes = FakeBaremeRepository();
    service = BaremeService(sessions, baremes, journal: journal);
  });

  final dix = Montant.positif(10);
  final douze = Montant.positif(12);

  Future<int> sessionActiveAvecBareme() async {
    final id = sessions.session(StatutSession.brouillon);
    await service.definirBaremeBrouillon(
      id,
      montant: dix,
      dateDebut: DateTime(2026, 1, 1),
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    // Validation de la session : le barème, lui, ne bouge plus (D9).
    sessions.sessions[id] = sessions.sessions[id]!.valider();
    return id;
  }

  group('definirBaremeBrouillon (règle 2 : un seul enregistrement)', () {
    test('session inconnue → erreur explicite', () {
      expect(
        () => service.definirBaremeBrouillon(
          999,
          montant: dix,
          dateDebut: DateTime(2026, 1, 1),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('session non brouillon → renvoyé vers changerMontant', () {
      final id = sessions.session(StatutSession.active);
      expect(
        () => service.definirBaremeBrouillon(
          id,
          montant: dix,
          dateDebut: DateTime(2026, 1, 1),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        ),
        throwsA(isA<IllegalTransitionError>()),
      );
    });

    test('dateDebut hors période de la session → refus', () {
      final id = sessions.session(StatutSession.brouillon);
      expect(
        () => service.definirBaremeBrouillon(
          id,
          montant: dix,
          dateDebut: DateTime(2027, 3, 1),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('15 du mois → refus (dateDebut = 1er de mois)', () {
      final id = sessions.session(StatutSession.brouillon);
      expect(
        () => service.definirBaremeBrouillon(
          id,
          montant: dix,
          dateDebut: DateTime(2026, 1, 15),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test(
      'créer puis corriger : toujours UNE seule ligne, montant corrigé',
      () async {
        final id = sessions.session(StatutSession.brouillon);
        final premier = await service.definirBaremeBrouillon(
          id,
          montant: dix,
          dateDebut: DateTime(2026, 1, 1),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        );
        expect(premier.id, isNotNull);
        expect(premier.montant, dix);

        final corrige = await service.definirBaremeBrouillon(
          id,
          montant: douze,
          dateDebut: DateTime(2026, 1, 1),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        );
        expect(
          baremes.lignes,
          hasLength(1),
          reason: 'jamais de doublon en brouillon',
        );
        expect(corrige.id, premier.id, reason: 'corrigé sur place, même ligne');
        expect(corrige.montant, douze);
      },
    );
  });

  group('changerMontant — passage de témoin (D9)', () {
    test('brouillon → refus (passer par definirBaremeBrouillon)', () {
      final id = sessions.session(StatutSession.brouillon);
      expect(
        () => service.changerMontant(
          id,
          montant: dix,
          dateDebut: DateTime(2026, 2, 1),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        ),
        throwsA(isA<IllegalTransitionError>()),
      );
    });

    test('session clôturée → refus (le passé est clos)', () async {
      final id = await sessionActiveAvecBareme();
      sessions.sessions[id] = sessions.sessions[id]!.cloturer();
      expect(
        () => service.changerMontant(
          id,
          montant: douze,
          dateDebut: DateTime(2026, 3, 1),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        ),
        throwsA(isA<IllegalTransitionError>()),
      );
    });

    test('aucun barème actif → refus', () {
      final id = sessions.session(StatutSession.active);
      expect(
        () => service.changerMontant(
          id,
          montant: douze,
          dateDebut: DateTime(2026, 3, 1),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('saisie à l’identique du montant courant → on reprend l’existant, '
        'aucune nouvelle version', () async {
      final id = await sessionActiveAvecBareme();
      final avant = await baremes.actif(id);
      final resultat = await service.changerMontant(
        id,
        montant: dix,
        dateDebut: DateTime(2026, 3, 1),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      expect(resultat.id, avant!.id);
      expect(await baremes.historique(id), hasLength(1));
      expect(baremes.temoinAppels, 0, reason: 'aucun passage de témoin');
    });

    test(
      'nouveau barème qui ne suit pas le moment actif → refus (règle 2)',
      () async {
        final id = await sessionActiveAvecBareme();
        // Même 1er que l'actif → chevauchement ; hors session → borne invalide.
        await expectLater(
          service.changerMontant(
            id,
            montant: douze,
            dateDebut: DateTime(2026, 1, 1),
            auteur: 1,
            date: DateTime(2026, 1, 1),
          ),
          throwsA(isA<OverlapError>()),
        );
        await expectLater(
          service.changerMontant(
            id,
            montant: douze,
            dateDebut: DateTime(2025, 6, 1),
            auteur: 1,
            date: DateTime(2026, 1, 1),
          ),
          throwsA(isA<ValidationError>()),
        );
        expect(baremes.temoinAppels, 0, reason: 'refusé avant toute écriture');
      },
    );

    test(
      'changement au 01/03 : ancien clos au 28/02, nouveau actif (DoD)',
      () async {
        final id = await sessionActiveAvecBareme();
        final nouveau = await service.changerMontant(
          id,
          montant: douze,
          dateDebut: DateTime(2026, 3, 1),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        );

        final historique = await service.historique(id);
        expect(historique, hasLength(2));

        final ancien = historique.first;
        expect(
          ancien.montant,
          dix,
          reason: 'le montant d origine reste intact',
        );
        expect(ancien.actif, isFalse);
        expect(ancien.dateFin, DateTime(2026, 2, 28));
        expect(nouveau.actif, isTrue);
        expect(baremes.temoinAppels, 1, reason: 'une seule écriture atomique');
      },
    );

    test('baremeAppliqueAu(01/02) = ancien, (01/03) = nouveau (DoD)', () async {
      final id = await sessionActiveAvecBareme();
      await service.changerMontant(
        id,
        montant: douze,
        dateDebut: DateTime(2026, 3, 1),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );

      expect(
        (await service.baremeAppliqueAu(id, DateTime(2026, 2, 1)))!.montant,
        dix,
      );
      expect(
        (await service.baremeAppliqueAu(id, DateTime(2026, 3, 1)))!.montant,
        douze,
      );
      expect(
        (await service.baremeAppliqueAu(id, DateTime(2027, 1, 1)))!.montant,
        douze,
        reason:
            'le dernier témoin est actif sans dateFin : toujours en vigueur',
      );
    });

    test(
      'historique : les montants passés restent consultables (règle 2)',
      () async {
        final id = await sessionActiveAvecBareme();
        await service.changerMontant(
          id,
          montant: douze,
          dateDebut: DateTime(2026, 3, 1),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        );
        await service.changerMontant(
          id,
          montant: Montant.positif(15),
          dateDebut: DateTime(2026, 7, 1),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        );

        final historique = await service.historique(id);
        expect(historique.map((b) => b.montant.value), [10, 12, 15]);
        expect(historique.map((b) => b.dateDebut.month), [1, 3, 7]);
        expect(historique.last.actif, isTrue);
        expect(historique.take(2).every((b) => !b.actif), isTrue);
      },
    );

    test('watchHistoriqueBaremes expose la liste courante', () async {
      final id = await sessionActiveAvecBareme();
      final histo = await service.watchHistoriqueBaremes(id).first;
      expect(histo, hasLength(1));
      expect(histo.single.montant, dix);
    });
  });

  group('Queries exposées', () {
    test('baremeActif null avant toute définition', () async {
      final id = sessions.session(StatutSession.active);
      expect(await service.baremeActif(id), isNull);
    });
  });

  group('Trace journal (règle 31, 6.4)', () {
    test('première définition : création tracée, tarif lisible', () async {
      final id = sessions.session(StatutSession.brouillon);
      await service.definirBaremeBrouillon(
        id,
        montant: dix,
        dateDebut: DateTime(2026, 1, 1),
        auteur: 3,
        date: DateTime(2026, 1, 2),
      );
      final ligne = journal.journal.single;
      expect(ligne.objet, 'Bareme');
      expect(ligne.operation, OperationAudit.creation);
      expect(ligne.auteur, 3);
      expect(ligne.motif, contains('10 Ar'));
    });

    test('correction du brouillon : ligne montant avant → après', () async {
      final id = sessions.session(StatutSession.brouillon);
      await service.definirBaremeBrouillon(
        id,
        montant: dix,
        dateDebut: DateTime(2026, 1, 1),
        auteur: 1,
        date: DateTime(2026, 1, 2),
      );
      journal.journal.clear();
      await service.definirBaremeBrouillon(
        id,
        montant: douze,
        dateDebut: DateTime(2026, 1, 1),
        auteur: 1,
        date: DateTime(2026, 1, 3),
      );
      final ligne = journal.journal.single;
      expect(ligne.operation, OperationAudit.modification);
      expect(ligne.champ, 'montant');
      expect(ligne.valeurAvant, '10 Ar');
      expect(ligne.valeurApres, '12 Ar');
    });

    test('passage de témoin en session active : montant tracé, date d’effet '
        'au motif', () async {
      final id = await sessionActiveAvecBareme();
      journal.journal.clear();
      await service.changerMontant(
        id,
        montant: douze,
        dateDebut: DateTime(2026, 7, 1),
        auteur: 4,
        date: DateTime(2026, 6, 20),
      );
      final ligne = journal.journal.single;
      expect(ligne.objet, 'Bareme');
      expect(ligne.operation, OperationAudit.modification);
      expect(ligne.champ, 'montant');
      expect(ligne.valeurAvant, '10 Ar');
      expect(ligne.valeurApres, '12 Ar');
      expect(ligne.motif, contains('juillet 2026'));
      expect(ligne.auteur, 4);
    });
  });
}
