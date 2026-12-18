import 'package:cotisation/core/textes/app_texts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppTexts — tous les libellés centralisés (règle 5.3)', () {
    test('les titres de navigation et actions existent', () {
      expect(AppTexts.appName, isNotEmpty);
      expect(AppTexts.sessions, isNotEmpty);
      expect(AppTexts.nouvelleSession, isNotEmpty);
      expect(AppTexts.valider, isNotEmpty);
      expect(AppTexts.annuler, isNotEmpty);
    });

    test('un libellé par statut métier (StatusChip les lit ici)', () {
      expect(AppTexts.statutSession(StatutSessionUi.brouillon), 'Brouillon');
      expect(AppTexts.statutSession(StatutSessionUi.active), 'Active');
      expect(AppTexts.statutSession(StatutSessionUi.cloturee), 'Clôturée');
    });

    test(
      'les messages d\'erreur métier sont des libellés, pas des écrans rouges',
      () {
        expect(AppTexts.erreurChevauchement, contains('chevauch'));
        expect(AppTexts.erreurMontantInvalide, isNotEmpty);
      },
    );
  });
}
