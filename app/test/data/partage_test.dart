import 'dart:io';

import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/datasources/partage.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// A24 — partager un reçu ou un CSV est un **pur lecteur** : la mise en
/// forme et l'écriture du fichier ne touchent jamais les comptes. On le
/// prouve en interceptant chaque statement d'écriture de la connexion.
class _CompteurEcritures extends QueryInterceptor {
  int ecritures = 0;

  @override
  Future<int> runInsert(QueryExecutor e, String s, List<Object?> a) {
    ecritures++;
    return super.runInsert(e, s, a);
  }

  @override
  Future<int> runUpdate(QueryExecutor e, String s, List<Object?> a) {
    ecritures++;
    return super.runUpdate(e, s, a);
  }

  @override
  Future<int> runDelete(QueryExecutor e, String s, List<Object?> a) {
    ecritures++;
    return super.runDelete(e, s, a);
  }
}

void main() {
  late Directory repertoire;

  setUp(() => repertoire = Directory.systemTemp.createTempSync('partage_test'));
  tearDown(() {
    try {
      repertoire.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows garde une anse : le temp fera le ménage.
    }
  });

  AppDatabase baseComptee(_CompteurEcritures compteur) {
    final base = NativeDatabase.memory();
    return AppDatabase.forTesting(base.interceptWith(compteur));
  }

  test('partager un reçu : aucun INSERT, UPDATE ou DELETE en base', () async {
    final compteur = _CompteurEcritures();
    final db = baseComptee(compteur);
    addTearDown(db.close);

    await Partage.formulerRecuDans(
      repertoire,
      numero: 42,
      familleNom: 'Rakoto',
      payeurNom: 'Awa',
      montant: 60000,
      date: DateTime(2026, 3, 10),
      reference: 'MOOV-1',
      ventilation: const [('janvier', 20000), ('février', 20000)],
      credit: 20000,
    );

    expect(compteur.ecritures, 0);
    final fichier = File('${repertoire.path}\\recu-42.txt');
    expect(await fichier.exists(), isTrue);
    expect(await fichier.readAsString(), contains('Reçu n° 42'));
  });

  test(
    'écrire un CSV de caisse : aucun INSERT, UPDATE ou DELETE en base',
    () async {
      final compteur = _CompteurEcritures();
      final db = baseComptee(compteur);
      addTearDown(db.close);

      await Partage.formulerCsvDans(
        repertoire,
        date: DateTime(2026, 3, 10),
        entetes: const ['Date', 'Famille', 'Montant'],
        lignes: const [
          ['10/03/2026', 'Rakoto', '60 000'],
          ['09/03/2026', 'Rana', '40 000'],
        ],
      );

      expect(compteur.ecritures, 0);
      final csv = File('${repertoire.path}\\caisse-2026-03-10.csv');
      expect(await csv.exists(), isTrue);
      final contenu = await csv.readAsString();
      // A24 : séparateur `;` et décimal FR.
      expect(contenu, contains('Date;Famille;Montant'));
      expect(contenu, contains('Rakoto'));
    },
  );
}
