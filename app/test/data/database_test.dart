import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/models/journal_audit.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Les gardes du schéma (contraintes, triggers) sont la DEUXIÈME ligne de
/// défense après le domaine ; ce test prouve qu'ils tiennent.
void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<int> insertionSession({
    DateTime? debut,
    DateTime? fin,
    StatutSession statut = StatutSession.brouillon,
  }) => db
      .into(db.sessions)
      .insert(
        SessionsCompanion.insert(
          libelle: 'S-${debut?.year ?? 2026}',
          dateDebut: debut ?? DateTime(2026, 1, 1),
          dateFin: fin ?? DateTime(2026, 12, 31),
          nbMois: 12,
          statut: statut,
        ),
      );

  Future<int> insertionFamille({String nom = 'Rakoto'}) => db
      .into(db.familles)
      .insert(
        FamillesCompanion.insert(
          nom: nom,
          dateCreation: DateTime(2026, 1, 1),
          statut: StatutFamille.active,
        ),
      );

  Future<int> insertionPersonne({String nom = 'Jean'}) =>
      db.into(db.personnes).insert(PersonnesCompanion.insert(nom: nom));

  Future<int> insertionVersement({
    required int familleId,
    required int payeurId,
    required int montant,
  }) => db
      .into(db.versements)
      .insert(
        VersementsCompanion.insert(
          familleId: familleId,
          payeurPersonneId: payeurId,
          montant: montant,
          date: DateTime(2026, 1, 12),
          encaissePar: 1,
          statut: StatutEcriture.valide,
        ),
      );

  Matcher throwsDbErrorContaining(String fragment) => throwsA(
    predicate<Object>(
      (e) => '$e'.toLowerCase().contains(fragment.toLowerCase()),
    ),
  );

  group('Schéma — gardes base (deuxième ligne de défense)', () {
    test('migration initiale + vue + triggers créés', () async {
      final tables = await db
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
          .get();
      expect(tables.map((r) => r.read<String>('name')), contains('versements'));
      final vues = await db
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'view'")
          .get();
      expect(
        vues.map((r) => r.read<String>('name')),
        containsAll(['solde_famille', 'obligation_detail']),
      );
    });

    test('une seule adhésion ACTIVE par famille (D10)', () async {
      final famille = await insertionFamille();
      final s1 = await insertionSession();
      final s2 = await insertionSession(
        debut: DateTime(2027, 1, 1),
        fin: DateTime(2027, 12, 31),
      );
      Future<void> inscrire(int session) => db
          .into(db.adhesionCotisations)
          .insert(
            AdhesionCotisationsCompanion.insert(
              familleId: famille,
              sessionId: session,
              dateDebut: DateTime(2026, 1, 5),
              debutEffet: DateTime(2026, 1, 1),
              statut: StatutAdhesionCotisation.active,
            ),
          );
      await inscrire(s1);
      await expectLater(inscrire(s2), throwsDbErrorContaining('UNIQUE'));
    });

    test('deux barèmes actifs même session → refus (D9)', () async {
      final session = await insertionSession();
      Future<void> bareme(int montant) => db
          .into(db.baremes)
          .insert(
            BaremesCompanion.insert(
              sessionId: session,
              montant: montant,
              dateDebut: DateTime(2026, 1, 1),
            ),
          );
      await bareme(10);
      await expectLater(bareme(12), throwsDbErrorContaining('UNIQUE'));
    });

    test('une seule adhesion famille en cours par personne', () async {
      final personne = await insertionPersonne();
      final f1 = await insertionFamille(nom: 'F1');
      final f2 = await insertionFamille(nom: 'F2');
      Future<void> adherer(int famille) => db
          .into(db.adhesionFamilles)
          .insert(
            AdhesionFamillesCompanion.insert(
              personneId: personne,
              familleId: famille,
              debut: DateTime(2026, 1, 10),
              debutEffet: DateTime(2026, 2, 1),
            ),
          );
      await adherer(f1);
      await expectLater(adherer(f2), throwsDbErrorContaining('UNIQUE'));
    });

    test('UPDATE du montant d\'un versement → refus (D28)', () async {
      final famille = await insertionFamille();
      final payeur = await insertionPersonne();
      await insertionVersement(
        familleId: famille,
        payeurId: payeur,
        montant: 100,
      );
      await expectLater(
        db.customUpdate('UPDATE versements SET montant = 999 WHERE id = 1'),
        throwsDbErrorContaining('immuable'),
      );
    });

    test('DELETE physique interdit partout (D19, règle 30)', () async {
      await insertionFamille();
      await expectLater(
        db.customUpdate('DELETE FROM familles'),
        throwsDbErrorContaining('suppression physique'),
      );
    });

    test('chevauchement de sessions actives → refus base (règle 3)', () async {
      await insertionSession(statut: StatutSession.active);
      await expectLater(
        insertionSession(
          debut: DateTime(2026, 6, 1),
          fin: DateTime(2027, 5, 31),
          statut: StatutSession.active,
        ),
        throwsDbErrorContaining('chevauchement'),
      );
    });

    test('brouillons : le garde base n\'empêche pas l\'édition', () async {
      await insertionSession();
      await insertionSession(debut: DateTime(2026, 1, 1));
    });
  });

  group('Streams réactifs (Drift → Riverpod plus tard)', () {
    test('watchSoldeFamille émet 0 puis suit le versement (crédit)', () async {
      final famille = await insertionFamille();
      final payeur = await insertionPersonne();

      final assertion = expectLater(
        db.watchSoldeFamille(famille),
        emitsInOrder([0, 100]),
      );
      await insertionVersement(
        familleId: famille,
        payeurId: payeur,
        montant: 100,
      );
      await assertion;
    });

    test('crédit = versements − imputations (vue solde_famille)', () async {
      final famille = await insertionFamille();
      final payeur = await insertionPersonne();
      final versement = await insertionVersement(
        familleId: famille,
        payeurId: payeur,
        montant: 95,
      );
      final s = await insertionSession(statut: StatutSession.active);
      final moisId = await db
          .into(db.sessionMois)
          .insert(
            SessionMoisCompanion.insert(
              sessionId: s,
              sequence: 1,
              mois: MoisCalendaire.JANV,
              debut: DateTime(2026, 1, 1),
              fin: DateTime(2026, 1, 31),
              statut: StatutSessionMois.ouvert,
            ),
          );
      final ac = await db
          .into(db.adhesionCotisations)
          .insert(
            AdhesionCotisationsCompanion.insert(
              familleId: famille,
              sessionId: s,
              dateDebut: DateTime(2026, 1, 1),
              debutEffet: DateTime(2026, 1, 1),
              statut: StatutAdhesionCotisation.active,
            ),
          );
      final b = await db
          .into(db.baremes)
          .insert(
            BaremesCompanion.insert(
              sessionId: s,
              montant: 10,
              dateDebut: DateTime(2026, 1, 1),
            ),
          );
      final ob = await db
          .into(db.obligationMensuelles)
          .insert(
            ObligationMensuellesCompanion.insert(
              adhesionCotisationId: ac,
              sessionMoisId: moisId,
              baremeId: b,
              effectif: 4,
              montantDue: 40,
              statut: StatutObligation.enAttente,
            ),
          );
      await db
          .into(db.imputations)
          .insert(
            ImputationsCompanion.insert(
              versementId: versement,
              obligationId: ob,
              montant: 40,
              seqFifo: 1,
              date: DateTime(2026, 1, 12),
              statut: StatutImputation.valide,
            ),
          );

      expect(await db.watchSoldeFamille(famille).first, 55);
    });

    test('watchEffectifAu compte les adhésions couvrant le 1er (D2)', () async {
      final famille = await insertionFamille();
      final p1 = await insertionPersonne(nom: 'A');
      final p2 = await insertionPersonne(nom: 'B');
      Future<void> adherer(int personne) => db
          .into(db.adhesionFamilles)
          .insert(
            AdhesionFamillesCompanion.insert(
              personneId: personne,
              familleId: famille,
              debut: DateTime(2026, 1, 5),
              debutEffet: DateTime(2026, 2, 1),
            ),
          );
      await adherer(p1);
      await adherer(p2);

      expect(await db.watchEffectifAu(famille, DateTime(2026, 1, 1)).first, 0);
      expect(await db.watchEffectifAu(famille, DateTime(2026, 2, 1)).first, 2);
    });

    test(
      'watchObligationsByFamille : ordre FIFO du mois et dû net calculé',
      () async {
        final famille = await insertionFamille();
        final s = await insertionSession(statut: StatutSession.active);
        final m1 = await db
            .into(db.sessionMois)
            .insert(
              SessionMoisCompanion.insert(
                sessionId: s,
                sequence: 1,
                mois: MoisCalendaire.JANV,
                debut: DateTime(2026, 1, 1),
                fin: DateTime(2026, 1, 31),
                statut: StatutSessionMois.ouvert,
              ),
            );
        final m2 = await db
            .into(db.sessionMois)
            .insert(
              SessionMoisCompanion.insert(
                sessionId: s,
                sequence: 2,
                mois: MoisCalendaire.FEVR,
                debut: DateTime(2026, 2, 1),
                fin: DateTime(2026, 2, 28),
                statut: StatutSessionMois.ouvert,
              ),
            );
        final ac = await db
            .into(db.adhesionCotisations)
            .insert(
              AdhesionCotisationsCompanion.insert(
                familleId: famille,
                sessionId: s,
                dateDebut: DateTime(2026, 1, 1),
                debutEffet: DateTime(2026, 1, 1),
                statut: StatutAdhesionCotisation.active,
              ),
            );
        final b = await db
            .into(db.baremes)
            .insert(
              BaremesCompanion.insert(
                sessionId: s,
                montant: 10,
                dateDebut: DateTime(2026, 1, 1),
              ),
            );
        // Insertion dans le désordre (février avant janvier) : le stream trie.
        Future<int> obliger(int moisId, int due) => db
            .into(db.obligationMensuelles)
            .insert(
              ObligationMensuellesCompanion.insert(
                adhesionCotisationId: ac,
                sessionMoisId: moisId,
                baremeId: b,
                effectif: 4,
                montantDue: due,
                statut: StatutObligation.enAttente,
              ),
            );
        final fevrier = await obliger(m2, 40);
        final janvier = await obliger(m1, 40);
        await db
            .into(db.ajustementsObligations)
            .insert(
              AjustementsObligationsCompanion.insert(
                obligationId: janvier,
                montant: 15,
                motif: 'trop-perçu',
                date: DateTime(2026, 2, 3),
                auteur: 1,
                statut: StatutEcriture.valide,
              ),
            );

        final obligations = await db.watchObligationsByFamille(famille).first;
        expect(obligations.map((o) => o.obligation.id), [janvier, fevrier]);
        expect(obligations.first.obligation.montantDuNet.value, 25);
        expect(obligations.last.obligation.montantDuNet.value, 40);
      },
    );
  });

  test('JournalAudit : helper de traçabilité (règle 31)', () async {
    await db.journaliser(
      JournalAudit.tracer(
        objet: 'Famille',
        objetId: 1,
        operation: OperationAudit.modification,
        champ: 'nom',
        valeurAvant: 'Rakoto',
        valeurApres: 'Rasoa',
        auteur: 1,
        date: DateTime(2026, 1, 15),
      ),
    );
    final lignes = await db.select(db.journalAudits).get();
    expect(lignes, hasLength(1));
    expect(lignes.single.champ, 'nom');
  });
}
