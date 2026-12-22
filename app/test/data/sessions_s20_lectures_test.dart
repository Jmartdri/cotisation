import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lectures drift de la carte S20 (tâche 6.4) : effectif inscrit de la session,
/// dû mensuel (effectif × barème en vigueur au mois ouvert le plus récent) et
/// couple reconduites/total du brouillon de reconduction.
void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close().timeout(const Duration(seconds: 5)));

  Future<int> insertionSession({
    StatutSession statut = StatutSession.active,
    DateTime? debut,
  }) => db
      .into(db.sessions)
      .insert(
        SessionsCompanion.insert(
          libelle: 'S-2026',
          dateDebut: debut ?? DateTime(2026, 1, 1),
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

  Future<int> insertionAdhesionCotisation(
    int familleId,
    int sessionId, {
    StatutAdhesionCotisation statut = StatutAdhesionCotisation.active,
    DateTime? debutEffet,
  }) => db
      .into(db.adhesionCotisations)
      .insert(
        AdhesionCotisationsCompanion.insert(
          familleId: familleId,
          sessionId: sessionId,
          dateDebut: debutEffet ?? DateTime(2026, 1, 1),
          debutEffet: debutEffet ?? DateTime(2026, 1, 1),
          statut: statut,
        ),
      );

  Future<void> insertionTete(
    int familleId, {
    DateTime? debutEffet,
    DateTime? finEffet,
  }) async => db
      .into(db.adhesionFamilles)
      .insert(
        AdhesionFamillesCompanion.insert(
          personneId: await insertionPersonne(),
          familleId: familleId,
          debut: debutEffet ?? DateTime(2026, 1, 1),
          debutEffet: debutEffet ?? DateTime(2026, 1, 1),
          finEffet: Value(finEffet),
        ),
      );

  Future<void> insertionBareme(
    int sessionId,
    int montant, {
    DateTime? dateDebut,
    DateTime? dateFin,
    bool actif = true,
  }) => db
      .into(db.baremes)
      .insert(
        BaremesCompanion.insert(
          sessionId: sessionId,
          montant: montant,
          dateDebut: dateDebut ?? DateTime(2026, 1, 1),
          dateFin: Value(dateFin),
          actif: Value(actif),
        ),
      );

  // --- watchEffectifInscrit ---------------------------------------------------

  group('watchEffectifInscrit', () {
    test('têtes couvertes au mois ouvert le plus récent, adhésions actives '
        'de la session seules', () async {
      final s = await insertionSession();
      await insertionMois(s, 10, DateTime(2026, 10, 1));
      await insertionMois(s, 11, DateTime(2026, 11, 1));
      await insertionMois(
        s,
        12,
        DateTime(2026, 12, 1),
        statut: StatutSessionMois.aVenir,
      );

      // F1 : 4 têtes dont une sortie le 15/10 → ne couvre plus le 1er nov.
      final f1 = await insertionFamille(nom: 'F1');
      await insertionAdhesionCotisation(f1, s);
      for (var i = 0; i < 3; i++) {
        await insertionTete(f1);
      }
      await insertionTete(f1, finEffet: DateTime(2026, 10, 15));

      // F2 : 2 têtes → total 5 (l'effectif est la population « têtes »,
      // définition D2 du moteur d'ouverture — pas le nombre de familles).
      final f2 = await insertionFamille(nom: 'F2');
      await insertionAdhesionCotisation(f2, s);
      await insertionTete(f2);
      await insertionTete(f2);

      // F3 : adhésion résiliée → ses 3 têtes ne comptent pas.
      final f3 = await insertionFamille(nom: 'F3');
      await insertionAdhesionCotisation(
        f3,
        s,
        statut: StatutAdhesionCotisation.resilee,
      );
      await insertionTete(f3);
      await insertionTete(f3);
      await insertionTete(f3);

      expect(await db.watchEffectifInscrit(s).first, 5);
    });

    test('session sans mois ouvert : effectif 0', () async {
      final s = await insertionSession();
      final f = await insertionFamille();
      await insertionAdhesionCotisation(f, s);
      await insertionTete(f);
      expect(await db.watchEffectifInscrit(s).first, 0);
    });
  });

  // --- watchDuMensuel ---------------------------------------------------------

  group('watchDuMensuel', () {
    test(
      'effectif × barème en vigueur au mois ouvert le plus récent',
      () async {
        final s = await insertionSession();
        await insertionMois(s, 10, DateTime(2026, 10, 1));
        await insertionMois(s, 11, DateTime(2026, 11, 1));
        final f = await insertionFamille();
        await insertionAdhesionCotisation(f, s);
        for (var i = 0; i < 5; i++) {
          await insertionTete(f);
        }
        // Témoin : 12 000 jusqu'au 30/04, 16 000 depuis le 01/05 → novembre
        // est tarifié 16 000 → 5 × 16 000 = 80 000.
        await insertionBareme(
          s,
          12000,
          dateFin: DateTime(2026, 4, 30),
          actif: false,
        );
        await insertionBareme(s, 16000, dateDebut: DateTime(2026, 5, 1));

        expect(await db.watchDuMensuel(s).first, 80000);
      },
    );

    test(
      'le barème retenu est celui en vigueur AU mois, pas le courant',
      () async {
        final s = await insertionSession();
        await insertionMois(s, 3, DateTime(2026, 3, 1));
        final f = await insertionFamille();
        await insertionAdhesionCotisation(f, s);
        await insertionTete(f);
        await insertionTete(f);
        await insertionBareme(
          s,
          12000,
          dateFin: DateTime(2026, 4, 30),
          actif: false,
        );
        await insertionBareme(s, 20000, dateDebut: DateTime(2026, 5, 1));

        // 2 têtes × 12 000 (mars couvert par l'ancien barème) = 24 000.
        expect(await db.watchDuMensuel(s).first, 24000);
      },
    );

    test('aucun barème : dû 0 (COALESCE, jamais null)', () async {
      final s = await insertionSession();
      await insertionMois(s, 3, DateTime(2026, 3, 1));
      final f = await insertionFamille();
      await insertionAdhesionCotisation(f, s);
      await insertionTete(f);
      await insertionTete(f);
      await insertionTete(f);

      expect(await db.watchDuMensuel(s).first, 0);
    });
  });

  // --- watchReconduitesBrouillon -----------------------------------------------

  group('watchReconduitesBrouillon', () {
    test(
      'planifiées du brouillon sur familles actives de la précédente',
      () async {
        final precedente = await insertionSession();
        final brouillon = await insertionSession(
          statut: StatutSession.brouillon,
          debut: DateTime(2027, 1, 1),
        );

        final a = await insertionFamille(nom: 'A');
        final b = await insertionFamille(nom: 'B');
        final c = await insertionFamille(nom: 'C');
        for (final f in [a, b, c]) {
          await insertionAdhesionCotisation(f, precedente);
        }
        // Famille sortie : exclue du total (même population que
        // watchFamillesActives du service de reconduction).
        final sortie = await insertionFamille(
          nom: 'Sortie',
          statut: StatutFamille.sortie,
        );
        await insertionAdhesionCotisation(sortie, precedente);

        await insertionAdhesionCotisation(
          a,
          brouillon,
          statut: StatutAdhesionCotisation.planifiee,
          debutEffet: DateTime(2027, 1, 1),
        );
        await insertionAdhesionCotisation(
          b,
          brouillon,
          statut: StatutAdhesionCotisation.planifiee,
          debutEffet: DateTime(2027, 1, 1),
        );

        expect(
          await db.watchReconduitesBrouillon(brouillon, precedente).first,
          (reconduites: 2, total: 3),
        );
      },
    );
  });

  // --- tarifAppliqueAu (I3, revue 6.5) -------------------------------------------

  group('tarifAppliqueAu', () {
    test(
      'passage de témoin : la version EN VIGUEUR à la date, pas la courante',
      () async {
        final s = await insertionSession();
        await insertionBareme(
          s,
          10000,
          dateFin: DateTime(2026, 3, 31),
          actif: false,
        );
        await insertionBareme(s, 12000, dateDebut: DateTime(2026, 4, 1));

        expect(await db.tarifAppliqueAu(s, DateTime(2026, 3, 15)), 10000);
        expect(await db.tarifAppliqueAu(s, DateTime(2026, 4, 1)), 12000);
        // Programmé à venir, date_fin NULL : couvre tout à partir de son effet.
        expect(await db.tarifAppliqueAu(s, DateTime(2026, 9, 1)), 12000);
      },
    );

    test(
      'date antérieure à tout barème → null (absent, jamais un faux 0)',
      () async {
        final s = await insertionSession();
        await insertionBareme(s, 12000, dateDebut: DateTime(2026, 4, 1));
        expect(await db.tarifAppliqueAu(s, DateTime(2026, 3, 1)), isNull);
      },
    );
  });
}
