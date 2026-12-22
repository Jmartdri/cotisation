import 'package:cotisation/data/datasources/database.dart';
import '../domain/services/fake_journal_writer.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/encaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/obligation_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/models/obligation_mensuelle.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/financial/versement_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Horloge qui peut avancer pendant le test (D38 : un payeur ne peut pas
/// dater un encaissement plus tard que « maintenant »).
var _maintenant = DateTime(2026, 1, 1);
DateTime _horloge() => _maintenant;

/// Sémantique SQL du port de caisse, là où l'automate ne sait pas mettre la
/// base : une obligation en mois **non ouvert** ne peut naître que par
/// écriture directe — et ne doit quand même jamais être lettrée (règle 16).
void main() {
  /// Journal de test (règle 31) : les assertions relisent ici.
  late FakeJournalAuditWriter journal = FakeJournalAuditWriter();

  late AppDatabase db;
  late SessionService sessions;
  late BaremeRepositoryImpl baremes;
  late EncaissementRepositoryImpl cash;
  late int sessionId;
  late int familleId;
  late int adhesionCotisationId;

  setUp(() async {
    _maintenant = DateTime(2026, 1, 1);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final sessionRepo = SessionRepositoryImpl(db);
    final familles = FamilleRepositoryImpl(db);
    baremes = BaremeRepositoryImpl(db);
    cash = EncaissementRepositoryImpl(db);
    sessions = SessionService(sessionRepo, baremes: baremes, journal: journal);
    final annuaire = FamilleService(sessionRepo, familles, horloge: _horloge);
    final s = await sessions.creerSession(
      libelle: 'S1',
      dateDebut: DateTime(2025, 10, 1),
      dateFin: DateTime(2026, 3, 31),
      nbMois: 6,
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    await sessions.validerSession(
      s.id!,
      montantBareme: Montant.positif(10),
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    sessionId = s.id!;
    final p = await annuaire.creerPersonne(nom: 'Awa');
    final creee = await annuaire.creerFamille(
      nom: 'R',
      membres: [p],
      dateEntree: DateTime(2025, 12, 5),
    );
    familleId = creee.famille.id!;
    adhesionCotisationId = creee.adhesion.id!;
  });
  tearDown(() => db.close());

  /// Écriture directe d'un mois `ouvert` avec son obligation de 10 — ce que
  /// l'automate ferait, court-circuité pour poser des cas tordus.
  Future<int> moisOuvertAvecDette(DateTime debut) async {
    final mois = await (db.select(
      db.sessionMois,
    )..where((t) => t.debut.equals(debut))).getSingle();
    await (db.update(db.sessionMois)..where((t) => t.id.equals(mois.id))).write(
      const SessionMoisCompanion(statut: Value(StatutSessionMois.ouvert)),
    );
    final bareme = (await baremes.actif(sessionId))!;
    return ObligationRepositoryImpl(db).inserer(
      ObligationMensuelle.facturer(
        adhesionCotisationId: adhesionCotisationId,
        sessionMoisId: mois.id,
        baremeId: bareme.id!,
        effectif: 1,
        montantBareme: Montant.positif(10),
      ),
    );
  }

  Future<int> idDuMois(DateTime debut) async => (await (db.select(
    db.sessionMois,
  )..where((t) => t.debut.equals(debut))).getSingle()).id;

  VersementService caisse() => VersementService(
    encaissements: cash,
    horloge: _horloge,
    journal: journal,
  );

  test('règle 16 SQL : obligation en mois aVenir, jamais lettrée', () async {
    final fevrier = await idDuMois(DateTime(2026, 2, 1));
    final bareme = (await baremes.actif(sessionId))!;
    await ObligationRepositoryImpl(db).inserer(
      ObligationMensuelle.facturer(
        adhesionCotisationId: adhesionCotisationId,
        sessionMoisId: fevrier,
        baremeId: bareme.id!,
        effectif: 1,
        montantBareme: Montant.positif(10),
      ),
    );

    // La dette existe en base, mais son mois n'est pas ouvert : la cible
    // sort marquée non lettrable et le service la laisse tranquille.
    final cibles = await cash.ciblesDeFamille(familleId);
    expect(cibles.single.moisOuvert, isFalse);

    _maintenant = DateTime(2026, 1, 15);
    await caisse().encaisser(
      familleId: familleId,
      payeurPersonneId: 1,
      montant: Montant.positif(20),
      date: DateTime(2026, 1, 15),
      encaissePar: 1,
    );
    expect(await db.select(db.imputations).get(), isEmpty);
    expect(await cash.soldeFamille(familleId), 20);
  });

  test('watchImputations : lettres d’une obligation, ordre FIFO', () async {
    final obligationId = await moisOuvertAvecDette(DateTime(2026, 1, 1));
    _maintenant = DateTime(2026, 1, 20);
    await caisse().encaisser(
      familleId: familleId,
      payeurPersonneId: 1,
      montant: Montant.positif(4),
      date: DateTime(2026, 1, 10),
      encaissePar: 1,
    );
    await caisse().encaisser(
      familleId: familleId,
      payeurPersonneId: 1,
      montant: Montant.positif(6),
      date: DateTime(2026, 1, 20),
      encaissePar: 1,
    );

    final lettres = await cash.watchImputations(obligationId).first;
    expect(lettres.map((l) => l.montant.value), [4, 6]);
    // seq_fifo est le rang DANS chaque versement : chacun porte son 1er.
    expect(lettres.map((l) => l.seqFifo), [1, 1]);
  });

  test(
    'règle 17 multi-sessions : l’arriéré de S1 est épongé avant S2',
    () async {
      // Arriéré dans S1 (février ouvert, non payé), dette neuve dans S2
      // (avril) : le FIFO est **inter-sessions**, ordre = mois le plus ancien.
      final fevrierId = await moisOuvertAvecDette(DateTime(2026, 2, 1));
      await sessions.cloturerSession(
        sessionId,
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      final s2 = await sessions.creerSession(
        libelle: 'S2',
        dateDebut: DateTime(2026, 4, 1),
        dateFin: DateTime(2026, 9, 30),
        nbMois: 6,
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      await sessions.validerSession(
        s2.id!,
        montantBareme: Montant.positif(10),
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );
      final avrilId = await moisOuvertAvecDette(DateTime(2026, 4, 1));

      _maintenant = DateTime(2026, 4, 10);
      await caisse().encaisser(
        familleId: familleId,
        payeurPersonneId: 1,
        montant: Montant.positif(15),
        date: DateTime(2026, 4, 10),
        encaissePar: 1,
      );

      final lettres = await db.select(db.imputations).get();
      expect(lettres.map((l) => l.obligationId), [fevrierId, avrilId]);
      expect(lettres.map((l) => l.montant), [10, 5]);
    },
  );

  test(
    'famillesImputables : crédit vivant ET dette lettrable, sinon rien',
    () async {
      await moisOuvertAvecDette(DateTime(2026, 1, 1));
      expect(await cash.famillesImputables(), isEmpty); // ni l'un ni l'autre

      _maintenant = DateTime(2026, 1, 10);
      await caisse().encaisser(
        familleId: familleId,
        payeurPersonneId: 1,
        montant: Montant.positif(50),
        date: DateTime(2026, 1, 10),
        encaissePar: 1,
      );
      // Janvier soldé, 40 de crédit : du reste à lettrer, plus de dette.
      expect(await cash.famillesImputables(), isEmpty);

      await moisOuvertAvecDette(DateTime(2026, 2, 1));
      expect(await cash.famillesImputables(), {familleId});

      await caisse().imputerCredit();
      expect(await cash.famillesImputables(), isEmpty);
      expect(await cash.soldeFamille(familleId), 30);
    },
  );
}
