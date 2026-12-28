import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lectures drift de l'accueil S01 (tâche 6.1) : totaux du mois en cours,
/// changements au 1ᵉʳ prochain, crédits de familles sorties, retards nommés.
void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close().timeout(const Duration(seconds: 5)));

  Future<int> insertionSession({StatutSession statut = StatutSession.active}) =>
      db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              libelle: 'S-2026',
              dateDebut: DateTime(2026, 1, 1),
              dateFin: DateTime(2026, 12, 31),
              nbMois: 12,
              statut: statut,
            ),
          );

  Future<int> insertionMois(
    int sessionId,
    int sequence,
    DateTime debut, {
    StatutSessionMois statut = StatutSessionMois.ouvert,
  }) => db
      .into(db.sessionMois)
      .insert(
        SessionMoisCompanion.insert(
          sessionId: sessionId,
          sequence: sequence,
          mois: MoisCalendaire.fromDateTime(debut),
          debut: debut,
          fin: DateTime(debut.year, debut.month + 1, 0),
          statut: statut,
        ),
      );

  Future<int> insertionFamille({
    String nom = 'Rakoto',
    StatutFamille statut = StatutFamille.active,
  }) => db
      .into(db.familles)
      .insert(
        FamillesCompanion.insert(
          nom: nom,
          dateCreation: DateTime(2026, 1, 1),
          statut: statut,
        ),
      );

  Future<int> insertionPersonne({String nom = 'Jean'}) =>
      db.into(db.personnes).insert(PersonnesCompanion.insert(nom: nom));

  Future<int> insertionAdhesionCotisation(int familleId, int sessionId) => db
      .into(db.adhesionCotisations)
      .insert(
        AdhesionCotisationsCompanion.insert(
          familleId: familleId,
          sessionId: sessionId,
          dateDebut: DateTime(2026, 1, 1),
          debutEffet: DateTime(2026, 1, 1),
          statut: StatutAdhesionCotisation.active,
        ),
      );

  Future<int> insertionBareme(int sessionId, int montant) => db
      .into(db.baremes)
      .insert(
        BaremesCompanion.insert(
          sessionId: sessionId,
          montant: montant,
          dateDebut: DateTime(2026, 1, 1),
        ),
      );

  Future<int> insertionObligation({
    required int adhesionCotisationId,
    required int sessionMoisId,
    required int baremeId,
    required int du,
    int paye = 0,
    StatutObligation statut = StatutObligation.enAttente,
  }) => db
      .into(db.obligationMensuelles)
      .insert(
        ObligationMensuellesCompanion.insert(
          adhesionCotisationId: adhesionCotisationId,
          sessionMoisId: sessionMoisId,
          baremeId: baremeId,
          effectif: 1,
          montantDue: du,
          montantPaye: Value(paye),
          statut: statut,
        ),
      );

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

  Future<int> adherer(
    int personneId,
    int familleId, {
    required DateTime debutEffet,
    DateTime? finEffet,
  }) => db
      .into(db.adhesionFamilles)
      .insert(
        AdhesionFamillesCompanion.insert(
          personneId: personneId,
          familleId: familleId,
          debut: debutEffet,
          debutEffet: debutEffet,
          finEffet: Value(finEffet),
        ),
      );

  group('watchTotauxMoisEnCours', () {
    test('mois ouvert le plus récent, obligations annulées ignorées', () async {
      final s = await insertionSession();
      final fevrier = await insertionMois(s, 1, DateTime(2026, 2, 1));
      final mars = await insertionMois(s, 2, DateTime(2026, 3, 1));
      final bareme = await insertionBareme(s, 124000);
      final f1 = await insertionFamille(nom: 'A');
      final f2 = await insertionFamille(nom: 'B');
      final ac1 = await insertionAdhesionCotisation(f1, s);
      final ac2 = await insertionAdhesionCotisation(f2, s);
      // Février (mois ouvert plus ancien) : jamais sommé.
      await insertionObligation(
        adhesionCotisationId: ac1,
        sessionMoisId: fevrier,
        baremeId: bareme,
        du: 50000,
        paye: 50000,
      );
      // Mars : totaux attendus 124 000 dûs / 98 000 encaissés.
      await insertionObligation(
        adhesionCotisationId: ac1,
        sessionMoisId: mars,
        baremeId: bareme,
        du: 100000,
        paye: 80000,
      );
      await insertionObligation(
        adhesionCotisationId: ac2,
        sessionMoisId: mars,
        baremeId: bareme,
        du: 24000,
        paye: 18000,
      );
      // Annulée de mars : ignorée par la somme.
      await insertionObligation(
        adhesionCotisationId: ac2,
        sessionMoisId: mars,
        baremeId: bareme,
        du: 77000,
        statut: StatutObligation.annulee,
      );

      final totaux = await db.watchTotauxMoisEnCours(s).first;
      expect(totaux, isNotNull);
      expect(totaux!.sessionMoisId, mars);
      expect(totaux.debutMois, DateTime(2026, 3, 1));
      expect(totaux.du.value, 124000);
      expect(totaux.encaisse.value, 98000);
      expect(totaux.reste.value, 26000);
    });

    test(
      'session sans mois ouvert → null (jamais de zéro mensonger)',
      () async {
        final s = await insertionSession();
        await insertionMois(
          s,
          1,
          DateTime(2026, 2, 1),
          statut: StatutSessionMois.aVenir,
        );
        expect(await db.watchTotauxMoisEnCours(s).first, isNull);
      },
    );

    test('réactif : UPDATE du montant_paye → nouvelle émission', () async {
      final s = await insertionSession();
      final mars = await insertionMois(s, 1, DateTime(2026, 3, 1));
      final bareme = await insertionBareme(s, 124000);
      final famille = await insertionFamille();
      final ac = await insertionAdhesionCotisation(famille, s);
      final ob = await insertionObligation(
        adhesionCotisationId: ac,
        sessionMoisId: mars,
        baremeId: bareme,
        du: 124000,
      );

      final emissions = <TotauxMoisEnCours?>[];
      final sub = db.watchTotauxMoisEnCours(s).listen(emissions.add);
      await pumpEventQueue();
      expect(emissions, hasLength(1));
      expect(emissions.single!.encaisse.value, 0);

      await (db.update(
        db.obligationMensuelles,
      )..where((t) => t.id.equals(ob))).write(
        const ObligationMensuellesCompanion(montantPaye: Value(98000)),
      );
      await pumpEventQueue();

      expect(emissions, hasLength(2));
      expect(emissions.last!.encaisse.value, 98000);
      expect(emissions.last!.reste.value, 26000);
      await sub.cancel();
    });
  });

  test(
    'watchChangementsAu1erProchain : entrees/sorties + dû projeté',
    () async {
      final s = await insertionSession();
      await insertionBareme(s, 16000);
      final famille = await insertionFamille();
      // Effectif au 01/04 = 8 : 6 stables + 2 entrées du jour.
      for (var i = 0; i < 6; i++) {
        await adherer(
          await insertionPersonne(nom: 'S$i'),
          famille,
          debutEffet: DateTime(2026, 1, 1),
        );
      }
      for (var i = 0; i < 2; i++) {
        await adherer(
          await insertionPersonne(nom: 'E$i'),
          famille,
          debutEffet: DateTime(2026, 4, 1),
        );
      }
      // Sortie prenant effet le 01/04 — le mois de sortie compte (6.7) :
      // P est encore une tête en avril.
      await adherer(
        await insertionPersonne(nom: 'P'),
        famille,
        debutEffet: DateTime(2026, 1, 1),
        finEffet: DateTime(2026, 4, 1),
      );
      // Arrivée au 01/05 : ne compte ni en entrées ni en effectif au 01/04.
      await adherer(
        await insertionPersonne(nom: 'M'),
        famille,
        debutEffet: DateTime(2026, 5, 1),
      );

      final c = await db
          .watchChangementsAu1erProchain(DateTime(2026, 4, 1))
          .first;
      expect(c.entrees, 2);
      expect(c.sorties, 1);
      // Effectif après mouvement = 6 stables + 2 entrées + P (avril compte)
      // = 9 têtes × 16 000 (6.7, lecture inclusive).
      expect(c.duApres.value, 144000);
      expect(c.vide, isFalse);
    },
  );

  test(
    'watchCreditsSorties : familles sorties avec crédit > 0 seulement',
    () async {
      final sortie = await insertionFamille(
        nom: 'Sortie',
        statut: StatutFamille.sortie,
      );
      final active = await insertionFamille(nom: 'Active');
      await insertionFamille(nom: 'SansCredit', statut: StatutFamille.sortie);
      final payeur = await insertionPersonne();
      await insertionVersement(
        familleId: sortie,
        payeurId: payeur,
        montant: 12000,
      );
      await insertionVersement(
        familleId: active,
        payeurId: payeur,
        montant: 5000,
      );

      final credits = await db.watchCreditsSorties().first;
      expect(credits, hasLength(1));
      expect(credits.single.familleId, sortie);
      expect(credits.single.nom, 'Sortie');
      expect(credits.single.credit.value, 12000);
    },
  );

  test(
    'watchRetardsAvecNom : tous les retards, manque décroissant, nom joint',
    () async {
      final s = await insertionSession();
      final mois = await insertionMois(s, 1, DateTime(2026, 1, 1));
      final bareme = await insertionBareme(s, 10000);
      for (final (nom, du) in [
        ('Ana', 30000),
        ('Beti', 20000),
        ('Celo', 10000),
      ]) {
        final famille = await insertionFamille(nom: nom);
        final ac = await insertionAdhesionCotisation(famille, s);
        await insertionObligation(
          adhesionCotisationId: ac,
          sessionMoisId: mois,
          baremeId: bareme,
          du: du,
        );
      }
      // Famille à jour (due intégralement payée) : absente du classement.
      final aJour = await insertionFamille(nom: 'Zeta');
      final acJour = await insertionAdhesionCotisation(aJour, s);
      await insertionObligation(
        adhesionCotisationId: acJour,
        sessionMoisId: mois,
        baremeId: bareme,
        du: 10000,
        paye: 10000,
      );

      final retards = await db.watchRetardsAvecNom().first;
      expect(retards.map((r) => r.nom), ['Ana', 'Beti', 'Celo']);
      expect(retards.first.manque.value, 30000);
    },
  );
}
