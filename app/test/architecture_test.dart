import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Le domaine doit rester pur : ni Flutter, ni Drift (test d'architecture).
void main() {
  test('lib/domain n\'importe ni flutter ni drift', () {
    final fichiers = Directory('lib/domain')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    expect(fichiers, isNotEmpty);

    for (final f in fichiers) {
      final contenu = f.readAsStringSync();
      expect(
        contenu,
        isNot(contains("import 'package:flutter/")),
        reason: '${f.path} importe flutter',
      );
      expect(
        contenu,
        isNot(contains("import 'package:drift/")),
        reason: '${f.path} importe drift',
      );
    }
  });

  test(
    'aucune valeur hardcodée de type DateTime.now() hors horloge injectée',
    () {
      final fichiers = Directory('lib/domain')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));
      for (final f in fichiers) {
        expect(
          f.readAsStringSync(),
          isNot(contains('DateTime.now()')),
          reason: '${f.path} appelle DateTime.now() — horloge à injecter',
        );
      }
    },
  );
}
