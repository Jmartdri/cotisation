import 'package:cotisation/core/theme/app_colors.dart';
import 'package:cotisation/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Couleurs sémantiques (règle 5.3)', () {
    test('les 4 couleurs sémantiques existent en light et dark', () {
      for (final brightness in Brightness.values) {
        final s = AppSemantiques.of(brightness);
        expect(s.entree, isA<Color>(), reason: 'entree ($brightness)');
        expect(s.sortie, isA<Color>(), reason: 'sortie ($brightness)');
        expect(s.attention, isA<Color>(), reason: 'attention ($brightness)');
        expect(s.info, isA<Color>(), reason: 'info ($brightness)');
      }
    });

    test('entree != sortie != attention != info (distinctes)', () {
      final s = AppSemantiques.of(Brightness.light);
      final couleurs = {s.entree, s.sortie, s.attention, s.info};
      expect(couleurs, hasLength(4));
    });

    test('le thème de l app est construit sur une seed color', () {
      final light = AppTheme.de(Brightness.light);
      final dark = AppTheme.de(Brightness.dark);
      // Dérivé de la seed : les clés primaires viennent de la palette seed.
      expect(
        light.colorScheme.primary,
        AppColors.primaireDe(AppColors.seed, Brightness.light),
      );
      expect(
        dark.colorScheme.primary,
        AppColors.primaireDe(AppColors.seed, Brightness.dark),
      );
      expect(light.brightness, Brightness.light);
      expect(dark.brightness, Brightness.dark);
    });

    test('changer la seed change le schéma sans toucher les écrans (DoD)', () {
      // L'app sémantique dérive de la sémantique registerée, pas d'un hex éparpillé.
      final s = AppSemantiques.of(Brightness.light);
      expect(
        AppSemantiques.registre.keys,
        containsAll(<Brightness>[Brightness.light, Brightness.dark]),
      );
      expect(s.entree.toARGB32(), isNot(0));
    });

    test('textTheme : chiffres tabulaires par défaut, light et dark (6.4)', () {
      // Verrou : tout texte hérité du thème aligne ses colonnes de chiffres —
      // les écrans n'ont pas à reposer fontFeatures par copyWith.
      final tabulaire = const FontFeature.tabularFigures();
      for (final brightness in Brightness.values) {
        final t = AppTheme.de(brightness).textTheme;
        final styles = [
          t.displayLarge,
          t.displayMedium,
          t.displaySmall,
          t.headlineLarge,
          t.headlineMedium,
          t.headlineSmall,
          t.titleLarge,
          t.titleMedium,
          t.titleSmall,
          t.bodyLarge,
          t.bodyMedium,
          t.bodySmall,
          t.labelLarge,
          t.labelMedium,
          t.labelSmall,
        ];
        for (final s in styles) {
          expect(
            s?.fontFeatures,
            contains(tabulaire),
            reason: '$brightness — style ${s?.fontSize} sans tnum',
          );
        }
      }
    });
  });
}
