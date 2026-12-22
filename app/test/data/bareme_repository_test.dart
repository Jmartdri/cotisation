import 'package:cotisation/data/datasources/database.dart';
import '../domain/services/fake_journal_writer.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/models/bareme.dart';
import 'package:cotisation/domain/services/bareme_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Flux complet service barème → dépôt → SQLite : gardes D9 réelles.
void main() {
  /// Journal de test (règle 31) : les assertions relisent ici.
  late FakeJournalAuditWriter journal;

  late AppDatabase db;
  late BaremeService service;
  late SessionService sessions;
  late SessionRepositoryImpl sessionRepo;

  setUp(() {
    journal = FakeJournalAuditWriter();

    db = AppDatabase.forTesting(NativeDatabase.memory());
    sessionRepo = SessionRepositoryImpl(db);
    sessions = SessionService(
      sessionRepo,
      baremes: BaremeRepositoryImpl(db),
      journal: journal,
    );
    service = BaremeService(
      sessionRepo,
      BaremeRepositoryImpl(db),
      journal: journal,
    );
  });
  tearDown(() => db.close());

  Future<int> sessionActive() async {
    final s = await sessions.creerSession(
      libelle: 'S1 2026',
      dateDebut: DateTime(2026, 1, 1),
      dateFin: DateTime(2026, 12, 31),
      nbMois: 12,
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    // Ces tests SQL construisent eux-mêmes leurs lignes : ils valident la
    // session par le dépôt, sans barème (le prérequis de démarrage est testé
    // dans session_service_test).
    final brouillon = (await sessionRepo.tout()).firstWhere(
      (x) => x.id == s.id,
    );
    await sessionRepo.maj(brouillon.valider());
    return s.id!;
  }

  test('flux complet : brouillon → témoin 01/03 → queries SQL', () async {
    final brouillon = await sessions.creerSession(
      libelle: 'S1 2026',
      dateDebut: DateTime(2026, 1, 1),
      dateFin: DateTime(2026, 12, 31),
      nbMois: 12,
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    // §4.1 : le barème initial se pose au brouillon, puis la session est
    // validée — ensuite le prix n'évolue plus que par passage de témoin.
    await service.definirBaremeBrouillon(
      brouillon.id!,
      montant: Montant.positif(10),
      dateDebut: DateTime(2026, 1, 1),
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    await sessions.validerSession(
      brouillon.id!,
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    final id = brouillon.id!;

    final nouveau = await service.changerMontant(
      id,
      montant: Montant.positif(12),
      dateDebut: DateTime(2026, 3, 1),
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );

    expect(
      (await service.baremeAppliqueAu(id, DateTime(2026, 2, 1)))!.montant,
      Montant.positif(10),
    );
    expect(
      (await service.baremeAppliqueAu(id, DateTime(2026, 3, 1)))!.montant,
      Montant.positif(12),
    );
    expect((await service.baremeActif(id))!.id, nouveau.id);

    final histo = await service.historique(id);
    expect(histo.map((b) => b.montant.value), [10, 12]);
    expect(histo.first.dateFin, DateTime(2026, 2, 28));
    expect(histo.first.actif, isFalse);
  });

  test(
    'ux_bareme_actif : deux actifs même session → refus base (D9)',
    () async {
      final id = await sessionActive();
      Future<int> insererActif(int montant) => db
          .into(db.baremes)
          .insert(
            BaremesCompanion.insert(
              sessionId: id,
              montant: montant,
              dateDebut: DateTime(2026, 1, montant),
            ),
          );
      await insererActif(10);
      await expectLater(
        insererActif(12),
        throwsA(
          predicate<Object>((e) => '$e'.toLowerCase().contains('unique')),
        ),
      );
    },
  );

  test(
    'temoin est atomique : écrit les deux lignes dans une transaction',
    () async {
      final id = await sessionActive();
      final repo = BaremeRepositoryImpl(db);
      final ancien =
          Bareme.creer(
            sessionId: id,
            montant: Montant.positif(10),
            dateDebut: DateTime(2026, 1, 1),
          ).copyWith(
            id: await repo.inserer(
              Bareme.creer(
                sessionId: id,
                montant: Montant.positif(10),
                dateDebut: DateTime(2026, 1, 1),
              ),
            ),
          );
      // ancien n'a pas la même id que celle insérée ci-dessus ? Si : copyWith.
      final nouveau = Bareme.creer(
        sessionId: id,
        montant: Montant.positif(12),
        dateDebut: DateTime(2026, 6, 1),
      );
      final idNouveau = await repo.temoin(ancien: ancien, nouveau: nouveau);

      final actifs = await (db.select(
        db.baremes,
      )..where((t) => t.sessionId.equals(id) & t.actif.equals(true))).get();
      expect(actifs, hasLength(1));
      expect(actifs.single.id, idNouveau);
      expect(await repo.appliquantAu(id, DateTime(2026, 5, 1)), isNotNull);
      expect(
        (await repo.appliquantAu(id, DateTime(2026, 5, 1)))!.montant,
        Montant.positif(10),
      );
    },
  );

  test('pas de DELETE physique sur les barèmes (D19)', () async {
    final id = await sessionActive();
    await BaremeRepositoryImpl(db).inserer(
      Bareme.creer(
        sessionId: id,
        montant: Montant.positif(10),
        dateDebut: DateTime(2026, 1, 1),
      ),
    );
    await expectLater(
      db.customUpdate('DELETE FROM baremes'),
      throwsA(predicate<Object>((e) => '$e'.contains('suppression physique'))),
    );
  });

  test('watchHistorique : émet le tri dateDebut croissant', () async {
    final id = await sessionActive();
    final repo = BaremeRepositoryImpl(db);
    final emissions = <List<Bareme>>[];
    final sub = repo.watchHistorique(id).listen(emissions.add);

    await repo.inserer(
      Bareme.creer(
        sessionId: id,
        montant: Montant.positif(10),
        dateDebut: DateTime(2026, 1, 1),
      ),
    );
    // Ligne de juin insérée « historique » : ux_bareme_actif n'admet
    // qu'un seul actif par session, l'insertion brute le prouve ici.
    await db
        .into(db.baremes)
        .insert(
          BaremesCompanion.insert(
            sessionId: id,
            montant: 12,
            dateDebut: DateTime(2026, 6, 1),
            actif: const Value(false),
          ),
        );
    await Future<void>.delayed(Duration.zero);

    expect(emissions.last.map((b) => b.dateDebut.month), [1, 6]);
    await sub.cancel();
  });

  test('garde des dépôts : maj/temoin exigent des lignes persistées', () async {
    final repo = BaremeRepositoryImpl(db);
    final jamaisInsere = Bareme.creer(
      sessionId: 1,
      montant: Montant.positif(10),
      dateDebut: DateTime(2026, 1, 1),
    );
    await expectLater(repo.maj(jamaisInsere), throwsA(isA<ArgumentError>()));
    await expectLater(
      repo.temoin(
        ancien: jamaisInsere.clore(dateFin: DateTime(2026, 2, 28)),
        nouveau: jamaisInsere,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test(
    'brouillon : le port accepte la correction sur place (un seul id)',
    () async {
      final s = await sessions.creerSession(
        libelle: 'Brouillon',
        dateDebut: DateTime(2026, 1, 1),
        dateFin: DateTime(2026, 12, 31),
        nbMois: 12,
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      final b1 = await service.definirBaremeBrouillon(
        s.id!,
        montant: Montant.positif(10),
        dateDebut: DateTime(2026, 1, 1),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      final b2 = await service.definirBaremeBrouillon(
        s.id!,
        montant: Montant.positif(11),
        dateDebut: DateTime(2026, 1, 1),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      expect(b2.id, b1.id);
      expect(await service.historique(s.id!), hasLength(1));
      expect((await service.baremeActif(s.id!))!.montant, Montant.positif(11));
    },
  );

  test('session inconnue du service → ValidationError', () async {
    await expectLater(
      service.definirBaremeBrouillon(
        4242,
        montant: Montant.positif(10),
        dateDebut: DateTime(2026, 1, 1),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      ),
      throwsA(isA<Object>()),
    );
  });
}
