import 'package:cotisation/data/datasources/database.dart';
import '../domain/services/fake_journal_writer.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/models/session.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Flux complet service → dépôt → SQLite (schéma 5.1 + logique 1.1).
void main() {
  /// Journal de test (règle 31) : les assertions relisent ici.
  late FakeJournalAuditWriter journal;

  late AppDatabase db;
  late SessionRepositoryImpl repo;
  late SessionService service;

  setUp(() {
    journal = FakeJournalAuditWriter();

    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = SessionRepositoryImpl(db);
    service = SessionService(
      repo,
      baremes: BaremeRepositoryImpl(db),
      journal: journal,
    );
  });
  tearDown(() => db.close());

  Future<int> creerEtValider2026() async {
    final s = await service.creerSession(
      libelle: 'S1 2026',
      dateDebut: DateTime(2026, 1, 1),
      dateFin: DateTime(2026, 12, 31),
      nbMois: 12,
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    await service.validerSession(
      s.id!,
      montantBareme: Montant.positif(10),
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    return s.id!;
  }

  test('échéancier persisté : JANV → DECEMBRE, séquences 1..12', () async {
    final id = await creerEtValider2026();
    final mois = await repo.moisDe(id);
    expect(mois.map((m) => m.mois).toList(), MoisCalendaire.values);
    expect(mois.first.debut, DateTime(2026, 1, 1));
    expect(mois.last.debut, DateTime(2026, 12, 1));
  });

  test(
    'brouillon : raccourcir supprime les mois en surplus (trigger brouillon)',
    () async {
      final s = await service.creerSession(
        libelle: 'S',
        dateDebut: DateTime(2026, 1, 1),
        dateFin: DateTime(2026, 12, 31),
        nbMois: 12,
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      await service.modifierBrouillon(
        s.id!,
        dateFin: DateTime(2026, 6, 30),
        nbMois: 6,
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      expect(await repo.moisDe(s.id!), hasLength(6));
    },
  );

  test('après validation : plus aucun DELETE de mois (D19)', () async {
    final id = await creerEtValider2026();
    await expectLater(
      db.customUpdate('DELETE FROM session_mois WHERE session_id = $id'),
      throwsA(predicate<Object>((e) => '$e'.contains('suppression physique'))),
    );
  });

  test(
    'la garde base refuse aussi le chevauchement (défense en profondeur)',
    () async {
      await creerEtValider2026();
      await expectLater(
        db
            .into(db.sessions)
            .insert(
              SessionsCompanion.insert(
                libelle: 'Chevauchée',
                dateDebut: DateTime(2026, 6, 1),
                dateFin: DateTime(2027, 5, 31),
                nbMois: 12,
                statut: StatutSession.active,
              ),
            ),
        throwsA(predicate<Object>((e) => '$e'.contains('chevauchement'))),
      );
    },
  );

  test('tout() sur base réelle', () async {
    final id = await creerEtValider2026();
    expect(await repo.tout(), hasLength(1));
    expect((await repo.parId(id))!.statut, StatutSession.active);
  });

  test('maj d\'une session non persistée → garde ArgumentError', () async {
    final jamaisInensee = Session.brouillon(
      libelle: 'Jamais insérée',
      dateDebut: DateTime(2026, 1, 1),
      dateFin: DateTime(2026, 12, 31),
      nbMois: 12,
    );
    await expectLater(repo.maj(jamaisInensee), throwsA(isA<ArgumentError>()));
  });

  test('watchTout : flux réactif mappé en entités domaine', () async {
    final emissions = <List<Session>>[];
    final sub = repo.watchTout().listen(emissions.add);

    final s = await service.creerSession(
      libelle: 'S1',
      dateDebut: DateTime(2026, 1, 1),
      dateFin: DateTime(2026, 6, 30),
      nbMois: 6,
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    await service.validerSession(
      s.id!,
      montantBareme: Montant.positif(10),
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    await Future<void>.delayed(Duration.zero);

    // Le dernier état émis reflète la validation (drift peut fusionner des
    // émissions rapprochées — on vérifie l'état final, pas le nombre).
    expect(emissions, isNotEmpty);
    expect(emissions.last, hasLength(1));
    expect(emissions.last.single.statut, StatutSession.active);
    await sub.cancel();
  });

  group('Suppression du brouillon (exception D19)', () {
    test(
      'brouillon avec échéancier et barème : tout part, rien d\'autre',
      () async {
        final garde = await creerEtValider2026();
        final s = await service.creerSession(
          libelle: 'Brouillon à jeter',
          dateDebut: DateTime(2030, 1, 1),
          dateFin: DateTime(2030, 12, 31),
          nbMois: 12,
          montantBareme: Montant.positif(10),
          auteur: 1,
          date: DateTime(2026, 1, 1),
        );
        await service.supprimerBrouillon(
          s.id!,
          auteur: 1,
          date: DateTime(2026, 1, 1),
        );

        expect(await repo.parId(s.id!), isNull);
        expect(await repo.moisDe(s.id!), isEmpty);
        final id = s.id!;
        expect(
          await (db.select(
            db.baremes,
          )..where((t) => t.sessionId.equals(id))).get(),
          isEmpty,
        );
        // La session validée d'à côté est intacte.
        expect(await repo.parId(garde), isNotNull);
        expect(await repo.moisDe(garde), hasLength(12));
      },
    );

    test(
      'garde base : DELETE interdit sur une session validée et son barème',
      () async {
        final id = await creerEtValider2026();
        await expectLater(
          db.customUpdate('DELETE FROM sessions WHERE id = $id'),
          throwsA(
            predicate<Object>((e) => '$e'.contains('suppression physique')),
          ),
        );
        await expectLater(
          db.customUpdate('DELETE FROM baremes WHERE session_id = $id'),
          throwsA(
            predicate<Object>((e) => '$e'.contains('suppression physique')),
          ),
        );
      },
    );
  });
}
