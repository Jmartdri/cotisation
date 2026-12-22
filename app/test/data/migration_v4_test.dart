import 'dart:io';

import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

/// 5.2 — migration v3 → v4 sur données réelles : la refonte de
/// `versements`/`decaissements` (FK auteur) ne perd aucune écriture, ne
/// casse aucune garde (D28/D19), et le compte gestionnaire est seedé.
void main() {
  late File fichier;

  /// Schéma v3 brut (avant l'identité) : les deux tables de caisse portent
  /// un entier d'auteur libre, sans FK ni compte correspondant. Posé en
  /// sqlite3 pur : Drift refuse de rouvrir un exécuteur qu'il a fermé.
  void creerV3() {
    final base = sql.sqlite3.open(fichier.path);
    base.execute('''
      CREATE TABLE sessions (
        id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
        libelle TEXT NOT NULL,
        date_debut INTEGER NOT NULL,
        date_fin INTEGER NOT NULL,
        nb_mois INTEGER NOT NULL,
        statut TEXT NOT NULL
      )
    ''');
    base.execute('''
      CREATE TABLE baremes (
        id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
        session_id INTEGER NOT NULL REFERENCES sessions (id),
        montant INTEGER NOT NULL,
        actif INTEGER NOT NULL DEFAULT 1
      )
    ''');
    base.execute(
      'CREATE TABLE familles (id INTEGER NOT NULL PRIMARY KEY '
      'AUTOINCREMENT, nom TEXT NOT NULL)',
    );
    base.execute(
      'CREATE TABLE personnes (id INTEGER NOT NULL PRIMARY KEY '
      'AUTOINCREMENT, nom TEXT NOT NULL)',
    );
    base.execute('''
      CREATE TABLE versements (
        id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
        famille_id INTEGER NOT NULL,
        payeur_personne_id INTEGER NOT NULL,
        montant INTEGER NOT NULL,
        date INTEGER NOT NULL,
        transaction_ref TEXT,
        encaisse_par INTEGER NOT NULL,
        statut TEXT NOT NULL,
        remplace_id INTEGER
      )
    ''');
    base.execute('''
      CREATE TABLE decaissements (
        id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
        session_id INTEGER NOT NULL,
        famille_id INTEGER NOT NULL,
        montant INTEGER NOT NULL,
        motif TEXT NOT NULL,
        date INTEGER NOT NULL,
        traite_par INTEGER NOT NULL,
        statut TEXT NOT NULL,
        note TEXT,
        remplace_id INTEGER
      )
    ''');
    base.execute('''
      CREATE TABLE adhesion_cotisations (
        id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
        famille_id INTEGER NOT NULL,
        session_id INTEGER NOT NULL,
        date_debut INTEGER NOT NULL,
        debut_effet INTEGER NOT NULL,
        date_fin INTEGER,
        fin_effet INTEGER,
        statut TEXT NOT NULL
      )
    ''');
    // Gardes v1 : recréées par la migration, elles doivent survivre.
    for (final table in ['versements', 'decaissements']) {
      base.execute('''
        CREATE TRIGGER trg_${table}_montant_immuable
        BEFORE UPDATE OF montant ON $table
        FOR EACH ROW
        WHEN NEW.montant IS NOT OLD.montant
        BEGIN
          SELECT RAISE(ABORT, 'montant immuable (D28)');
        END
      ''');
      base.execute('''
        CREATE TRIGGER trg_${table}_pas_de_delete
        BEFORE DELETE ON $table
        BEGIN
          SELECT RAISE(ABORT, 'suppression physique interdite (D19)');
        END
      ''');
    }
    // Écritures anciennes : auteur = 1, l'entier codé en dur de l'époque O1.
    base.execute("INSERT INTO familles (id, nom) VALUES (1, 'Rakoto')");
    base.execute("INSERT INTO personnes (id, nom) VALUES (1, 'Awa')");
    base.execute(
      "INSERT INTO sessions (id, libelle, date_debut, date_fin, nb_mois, "
      "statut) VALUES (1, 'S1', 1735689600, 1798761600, 12, 'active')",
    );
    base.execute(
      'INSERT INTO versements (id, famille_id, payeur_personne_id, montant, '
      'date, transaction_ref, encaisse_par, statut, remplace_id) '
      "VALUES (7, 1, 1, 500, 1736640000, 'REF-7', 1, 'valide', NULL)",
    );
    base.execute(
      'INSERT INTO decaissements (id, session_id, famille_id, montant, motif, '
      'date, traite_par, statut, note, remplace_id) '
      "VALUES (3, 1, 1, 200, 'secours', 1736640000, 1, 'valide', NULL, NULL)",
    );
    base.execute('PRAGMA user_version = 3');
    base.dispose();
  }

  setUp(() {
    // Fichier temporaire : une base en mémoire Drift ne se rouvre jamais,
    // or cette migration se joue en deux ouvertures (v3 puis v4).
    fichier = File(
      '${Directory.systemTemp.path}\\mig_v4_'
      '${DateTime.now().microsecondsSinceEpoch}.db',
    );
    creerV3();
  });

  tearDown(() {
    try {
      if (fichier.existsSync()) fichier.deleteSync();
    } on FileSystemException {
      // Windows peut garder l'anse un instant : le temp s'en débarrassera.
    }
  });

  Matcher throwsDbErrorContaining(String fragment) => throwsA(
    predicate<Object>(
      (e) => '$e'.toLowerCase().contains(fragment.toLowerCase()),
    ),
  );

  test(
    'v3 → v4 : écritures conservées, gestionnaire seedé, gardes vivantes',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase(fichier));
      addTearDown(db.close);

      // Données d'avant : intactes, id et montants compris.
      final versement = await db
          .customSelect('SELECT * FROM versements WHERE id = 7')
          .getSingle();
      expect(versement.read<int>('montant'), 500);
      expect(versement.read<String>('transaction_ref'), 'REF-7');
      final decaissement = await db
          .customSelect('SELECT * FROM decaissements WHERE id = 3')
          .getSingle();
      expect(decaissement.read<int>('montant'), 200);

      // Compte gestionnaire seedé, et les anciens `= 1` pointent dessus.
      final comptes = await db.customSelect('SELECT * FROM utilisateurs').get();
      expect(comptes, hasLength(1));
      expect(comptes.single.read<String>('nom'), 'Opérateur');
      expect(comptes.single.read<String>('role'), 'gestionnaire');
      expect(comptes.single.read<String?>('pin_stock'), isNull);

      // FK auteur en place : un auteur inconnu est refusé.
      await expectLater(
        db
            .into(db.versements)
            .insert(
              VersementsCompanion.insert(
                familleId: 1,
                payeurPersonneId: 1,
                montant: 100,
                date: DateTime(2026, 2, 1),
                encaissePar: 42,
                statut: StatutEcriture.valide,
              ),
            ),
        throwsDbErrorContaining('foreign key'),
      );

      // AUTOINCREMENT : la suite reprend après l'id 7, pas de collision.
      final nouvelId = await db
          .into(db.versements)
          .insert(
            VersementsCompanion.insert(
              familleId: 1,
              payeurPersonneId: 1,
              montant: 100,
              date: DateTime(2026, 2, 1),
              encaissePar: 1,
              statut: StatutEcriture.valide,
            ),
          );
      expect(nouvelId, greaterThan(7));

      // Gardes D28/D19 recréées sur les tables neuves.
      await expectLater(
        db.customUpdate('UPDATE versements SET montant = 999 WHERE id = 7'),
        throwsDbErrorContaining('immuable'),
      );
      await expectLater(
        db.customStatement('DELETE FROM decaissements WHERE id = 3'),
        throwsDbErrorContaining('interdite'),
      );
    },
  );
}
