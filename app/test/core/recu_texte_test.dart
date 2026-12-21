import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/recu/recu_texte.dart';
import 'package:flutter_test/flutter_test.dart';

/// A24 — le reçu partagé est un fichier texte **lisible** ; sa fabrication
/// est un pur lecteur (aucune écriture en base, vérifiée ailleurs sur le
/// service de partage).
void main() {
  test('le texte du reçu contient les informations métier lisibles', () {
    final texte = RecuTexte.formater(
      numero: 42,
      familleNom: 'Rakoto',
      payeurNom: 'Awa',
      montant: 60000,
      date: DateTime(2026, 3, 10),
      reference: 'MOOV-1',
      ventilation: const [('janvier', 20000), ('février', 20000)],
      credit: 20000,
    );
    expect(texte, contains('Reçu n° 42'));
    expect(texte, contains('Rakoto'));
    expect(texte, contains('Awa'));
    expect(texte, contains(AppFormats.montant(60000)));
    expect(texte, contains(AppFormats.date(DateTime(2026, 3, 10))));
    expect(texte, contains('MOOV-1'));
    expect(texte, contains('janvier'));
    expect(texte, contains(AppFormats.montant(20000)));
    expect(texte, contains('crédit'));
  });

  test('sans référence ni ventilation, le texte reste complet et propre', () {
    final texte = RecuTexte.formater(
      numero: 7,
      familleNom: 'Rana',
      payeurNom: 'Be',
      montant: 1000,
      date: DateTime(2026, 1, 5),
      reference: null,
      ventilation: const [],
      credit: 0,
    );
    expect(texte, contains('Reçu n° 7'));
    expect(texte, contains('Rana'));
    // Pas de ligne « Référence : null » : l'absence s'affiche proprement.
    expect(texte, isNot(contains('null')));
  });
}
