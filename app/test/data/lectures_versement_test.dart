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

DateTime _horloge() => DateTime(2026, 1, 10);

/// Lectures ajoutées pour S13 (README_UI : raccourcis Récentes/En retard,
/// payeur par défaut, alerte doublon non bloquante).
void main() {
  /// Journal de test (règle 31) : les assertions relisent ici.
  late FakeJournalAuditWriter journal = FakeJournalAuditWriter();

  late AppDatabase db;
  late FamilleService annuaire;
  late EncaissementRepositoryImpl cash;
  late VersementService caisse;
  late BaremeRepositoryImpl baremes;
  late SessionService sessions;
  late int sessionId;
  late int familleId;
  late int adhesionCotisationId;
  late int personne1;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final sessionRepo = SessionRepositoryImpl(db);
    final familles = FamilleRepositoryImpl(db);
    baremes = BaremeRepositoryImpl(db);
    cash = EncaissementRepositoryImpl(db);
    sessions = SessionService(sessionRepo, baremes: baremes, journal: journal);
    annuaire = FamilleService(sessionRepo, familles, horloge: _horloge);
    caisse = VersementService(
      encaissements: cash,
      horloge: _horloge,
      journal: journal,
    );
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
    personne1 = await annuaire.creerPersonne(nom: 'Awa');
    final creee = await annuaire.creerFamille(
      nom: 'Rakoto',
      membres: [personne1],
      dateEntree: DateTime(2025, 12, 5),
    );
    familleId = creee.famille.id!;
    adhesionCotisationId = creee.adhesion.id!;
  });

  tearDown(() => db.close());

  /// Écriture directe d'un mois `ouvert` avec son obligation de 10.
  Future<void> moisOuvertAvecDette(DateTime debut) async {
    final mois = await (db.select(
      db.sessionMois,
    )..where((t) => t.debut.equals(debut))).getSingle();
    await (db.update(db.sessionMois)..where((t) => t.id.equals(mois.id))).write(
      const SessionMoisCompanion(statut: Value(StatutSessionMois.ouvert)),
    );
    final bareme = (await baremes.actif(sessionId))!;
    await ObligationRepositoryImpl(db).inserer(
      ObligationMensuelle.facturer(
        adhesionCotisationId: adhesionCotisationId,
        sessionMoisId: mois.id,
        baremeId: bareme.id!,
        effectif: 1,
        montantBareme: Montant.positif(10),
      ),
    );
  }

  Future<void> encaisser(
    int montant, {
    int? payeur,
    DateTime? date,
    int? famille,
  }) => caisse.encaisser(
    familleId: famille ?? familleId,
    payeurPersonneId: payeur ?? personne1,
    montant: Montant.positif(montant),
    date: date ?? DateTime(2026, 1, 10),
    encaissePar: 1,
  );

  group('watchRetardsFamilles', () {
    test(
      'dette en mois ouvert → retard ; dette en mois à venir ignorée',
      () async {
        await moisOuvertAvecDette(DateTime(2026, 1, 1));
        // Février non ouvert : sa dette ne compte pas encore comme retard.
        final fevrier = await (db.select(
          db.sessionMois,
        )..where((t) => t.debut.equals(DateTime(2026, 2, 1)))).getSingle();
        final bareme = (await baremes.actif(sessionId))!;
        await ObligationRepositoryImpl(db).inserer(
          ObligationMensuelle.facturer(
            adhesionCotisationId: adhesionCotisationId,
            sessionMoisId: fevrier.id,
            baremeId: bareme.id!,
            effectif: 1,
            montantBareme: Montant.positif(10),
          ),
        );

        final retards = await db.watchRetardsFamilles().first;
        expect(retards.single.familleId, familleId);
        expect(retards.single.manque.value, 10);
        expect(retards.single.premierMois, DateTime(2026, 1, 1));
      },
    );

    test(
      'paiement partiel diminue le manque, solde fait disparaître',
      () async {
        await moisOuvertAvecDette(DateTime(2026, 1, 1));
        await encaisser(4);
        var retards = await db.watchRetardsFamilles().first;
        expect(retards.single.manque.value, 6);

        await encaisser(6);
        retards = await db.watchRetardsFamilles().first;
        expect(retards, isEmpty);
      },
    );
  });

  test('watchFamillesRecentes : les plus récents d’abord, plafonné', () async {
    final autre = await annuaire.creerFamille(
      nom: 'Andria',
      membres: [await annuaire.creerPersonne(nom: 'Be')],
      dateEntree: DateTime(2025, 12, 5),
    );
    await encaisser(10, date: DateTime(2026, 1, 2));
    await encaisser(20, date: DateTime(2026, 1, 9), famille: autre.famille.id);

    final recentes = await db.watchFamillesRecentes().first;
    expect(recentes, [autre.famille.id, familleId]);
    expect(await db.watchFamillesRecentes(limite: 1).first, [autre.famille.id]);
  });

  group('dernierPayeurDeFamille', () {
    test('null sans versement, payeur du plus récent sinon', () async {
      expect(await db.dernierPayeurDeFamille(familleId), isNull);

      final autre = await annuaire.creerPersonne(nom: 'Dao');
      await encaisser(10, payeur: personne1, date: DateTime(2026, 1, 3));
      await encaisser(20, payeur: autre, date: DateTime(2026, 1, 8));
      expect(await db.dernierPayeurDeFamille(familleId), autre);
    });
  });

  group('versementDoublonProbable', () {
    test('même famille + montant + jour → vrai ; sinon faux', () async {
      await encaisser(60, date: DateTime(2026, 1, 10, 9));

      expect(
        await db.versementDoublonProbable(
          familleId: familleId,
          montant: 60,
          date: DateTime(2026, 1, 10, 17),
        ),
        isTrue,
        reason: 'même jour civil quelle que soit l’heure',
      );
      expect(
        await db.versementDoublonProbable(
          familleId: familleId,
          montant: 50,
          date: DateTime(2026, 1, 10),
        ),
        isFalse,
      );
      expect(
        await db.versementDoublonProbable(
          familleId: familleId,
          montant: 60,
          date: DateTime(2026, 1, 11),
        ),
        isFalse,
      );
    });
  });
}
