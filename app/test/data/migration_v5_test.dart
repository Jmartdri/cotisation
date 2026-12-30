import 'dart:io';

import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/statuts.dart';
// `isNull` de drift (SQL) masqué au profit du matcher de flutter_test.
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

/// 6.4 — migration v4 → v5 sur données réelles (le scénario de l'incident du
/// téléphone du partenaire) : la colonne `personnes.coordonnees` s'ajoute sans
/// rien perdre des personnes, familles, adhésions et versements déjà posés.
void main() {
  late File fichier;

  /// Base v4 posée **par la voie normale** : la classe courante la crée et la
  /// remplit, puis on la fige à cru en v4 (`DROP COLUMN coordonnees` si elle
  /// existe déjà + `PRAGMA user_version = 4`). Le fichier rouvert est donc
  /// identique à un vrai fichier v4 d'appareil — pas de DDL recopié à la main
  /// qui divergerait du schéma réel (choix tracé dans le rapport).
  Future<void> creerV4() async {
    final db = AppDatabase.forTesting(NativeDatabase(fichier));
    try {
      final personneId = await db
          .into(db.personnes)
          .insert(
            PersonnesCompanion.insert(
              nom: 'Rakoto',
              prenom: const Value('Jean'),
            ),
          );
      final familleId = await db
          .into(db.familles)
          .insert(
            FamillesCompanion.insert(
              nom: 'Famille Rakoto',
              dateCreation: DateTime(2026, 1, 1),
              statut: StatutFamille.active,
            ),
          );
      await db
          .into(db.adhesionFamilles)
          .insert(
            AdhesionFamillesCompanion.insert(
              personneId: personneId,
              familleId: familleId,
              debut: DateTime(2026, 1, 10),
              debutEffet: DateTime(2026, 2, 1),
            ),
          );
      final sessionId = await db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              libelle: 'Session 2026',
              dateDebut: DateTime(2026, 1, 1),
              dateFin: DateTime(2026, 12, 31),
              nbMois: 12,
              statut: StatutSession.brouillon,
            ),
          );
      // Une adhésion `planifiee` (effaçable, S23) et une `active` (D19) : la
      // decoche sur appareil migré doit distinguer les deux après upgrade.
      await db
          .into(db.adhesionCotisations)
          .insert(
            AdhesionCotisationsCompanion.insert(
              familleId: familleId,
              sessionId: sessionId,
              dateDebut: DateTime(2026, 1, 1),
              debutEffet: DateTime(2026, 1, 1),
              statut: StatutAdhesionCotisation.planifiee,
            ),
          );
      await db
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
      await db
          .into(db.versements)
          .insert(
            VersementsCompanion.insert(
              familleId: familleId,
              payeurPersonneId: personneId,
              montant: 500,
              date: DateTime(2026, 2, 1),
              encaissePar: 1,
              statut: StatutEcriture.valide,
            ),
          );
    } finally {
      await db.close().timeout(const Duration(seconds: 5));
    }
    // Figeage à cru : Drift refuse de rouvrir un exécuteur qu'il a fermé.
    final base = sql.sqlite3.open(fichier.path);
    final colonneDejaLa =
        base
                .select(
                  "SELECT COUNT(*) AS n FROM pragma_table_info('personnes') "
                  "WHERE name = 'coordonnees'",
                )
                .single['n']
            as int;
    if (colonneDejaLa > 0) {
      base.execute('ALTER TABLE personnes DROP COLUMN coordonnees');
    }
    base.execute('PRAGMA user_version = 4');
    base.dispose();
  }

  setUp(() async {
    // Fichier temporaire : une base en mémoire Drift ne se rouvre jamais,
    // or cette migration se joue en deux ouvertures (v4 puis v5).
    fichier = File(
      '${Directory.systemTemp.path}\\mig_v5_'
      '${DateTime.now().microsecondsSinceEpoch}.db',
    );
    await creerV4();
  });

  tearDown(() {
    try {
      if (fichier.existsSync()) fichier.deleteSync();
    } on FileSystemException {
      // Windows peut garder l'anse un instant : le temp s'en débarrassera.
    }
  });

  test(
    'v4 → v5 : coordonnees NULL sur les lignes existantes, données intactes, '
    'version courant (6), insertion v5 avec coordonnées OK',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase(fichier));
      addTearDown(() => db.close().timeout(const Duration(seconds: 5)));

      // Version migrée : Drift lit et écrit la version dans user_version.
      // 6.7 : la classe courante migre jusqu'en v6 — l'étape v4→v5 (colonne
      // ajoutée) reste vérifiée intégralement ci-dessous, puis le bloc v6
      // s'exécute sur ces tables déjà présentes (gardées par existence).
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 6);

      // Colonne ajoutée aux lignes d'avant : présente et NULL (personne
      // « n'a pas encore de coordonnées » — c'est exactement le sens voulu).
      final personne = await db
          .customSelect('SELECT * FROM personnes')
          .getSingle();
      expect(personne.read<String?>('coordonnees'), isNull);
      expect(personne.read<String>('nom'), 'Rakoto');
      expect(personne.read<String?>('prenom'), 'Jean');

      // Toutes les données v4 sont intactes.
      final famille = await db
          .customSelect('SELECT * FROM familles')
          .getSingle();
      expect(famille.read<String>('nom'), 'Famille Rakoto');
      final adhesions = await db
          .customSelect('SELECT * FROM adhesion_familles')
          .get();
      expect(adhesions, hasLength(1));
      final versement = await db
          .customSelect('SELECT * FROM versements')
          .getSingle();
      expect(versement.read<int>('montant'), 500);

      // Les vues existantes ne sont pas touchées par la colonne ajoutée :
      // `solde_famille` rend toujours le crédit d'avant (500 encaissés).
      final solde = await db
          .customSelect('SELECT credit FROM solde_famille')
          .getSingle();
      expect(solde.read<int>('credit'), 500);

      // Écriture v5 : une personne avec coordonnées passe par la colonne.
      await db.customStatement(
        "INSERT INTO personnes (nom, prenom, coordonnees) "
        "VALUES ('Rasoa', NULL, '0320000000')",
      );
      final nouvelle = await db
          .customSelect("SELECT coordonnees FROM personnes WHERE nom = 'Rasoa'")
          .getSingle();
      expect(nouvelle.read<String?>('coordonnees'), '0320000000');
    },
  );

  test(
    'v4 → v5 : l\'ancien trigger inconditionnel d\'adhesion_cotisations est '
    'recréé conditionnel — delete « planifiee » OK, « active » refusé',
    () async {
      // Fidélité appareil : la 1.2.0 portait l'ANCIEN trigger inconditionnel
      // (avant la decoche S23). On le pose à cru sur le fichier v4 figé.
      final base = sql.sqlite3.open(fichier.path);
      base.execute('DROP TRIGGER trg_adhesion_cotisations_pas_de_delete');
      base.execute('''
        CREATE TRIGGER trg_adhesion_cotisations_pas_de_delete
        BEFORE DELETE ON adhesion_cotisations
        BEGIN
          SELECT RAISE(ABORT, 'suppression physique interdite (D19)');
        END
      ''');
      base.dispose();

      // Réouverture avec la classe courante : déclenche onUpgrade v4 → v5.
      final db = AppDatabase.forTesting(NativeDatabase(fichier));
      addTearDown(() => db.close().timeout(const Duration(seconds: 5)));

      // (a) Annuler une coche en brouillon doit passer APRÈS l'upgrade.
      await db.customStatement(
        "DELETE FROM adhesion_cotisations WHERE statut = 'planifiee'",
      );
      final restePlanifiees = await db
          .customSelect(
            "SELECT * FROM adhesion_cotisations WHERE statut = 'planifiee'",
          )
          .get();
      expect(restePlanifiees, isEmpty);

      // (b) Une adhésion active reste sous D19 absolu.
      await expectLater(
        db.customStatement(
          "DELETE FROM adhesion_cotisations WHERE statut = 'active'",
        ),
        throwsA(isA<sql.SqliteException>()),
      );
    },
  );
}
