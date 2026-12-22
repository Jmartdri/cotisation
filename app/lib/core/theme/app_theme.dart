import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Thème Material 3 de l'app : seed unique + extension sémantique + chiffres
/// tabulaires par défaut (6.4 : Material 3 casse l'alignement des colonnes de
/// montants — le style vient de la racine, les écrans n'ont rien à reposer).
abstract final class AppTheme {
  static ThemeData de(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.seed,
      brightness: brightness,
    );
    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: [AppSemantiques.of(brightness)],
    );
    return theme.copyWith(textTheme: _tabulaire(theme.textTheme));
  }

  /// Chaque style du textTheme avec `FontFeature.tabularFigures()` : tout
  /// texte peint sous ce thème (AmountText sans style propre, lignes
  /// d'ImpactPreview, textes « libellé : montant » des cartes) hérite du
  /// même rendu des chiffres.
  static TextTheme _tabulaire(TextTheme t) {
    TextStyle? f(TextStyle? s) =>
        s?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    return t.copyWith(
      displayLarge: f(t.displayLarge),
      displayMedium: f(t.displayMedium),
      displaySmall: f(t.displaySmall),
      headlineLarge: f(t.headlineLarge),
      headlineMedium: f(t.headlineMedium),
      headlineSmall: f(t.headlineSmall),
      titleLarge: f(t.titleLarge),
      titleMedium: f(t.titleMedium),
      titleSmall: f(t.titleSmall),
      bodyLarge: f(t.bodyLarge),
      bodyMedium: f(t.bodyMedium),
      bodySmall: f(t.bodySmall),
      labelLarge: f(t.labelLarge),
      labelMedium: f(t.labelMedium),
      labelSmall: f(t.labelSmall),
    );
  }
}
