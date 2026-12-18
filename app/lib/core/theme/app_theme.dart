import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Thème Material 3 de l'app : seed unique + extension sémantique.
abstract final class AppTheme {
  static ThemeData de(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.seed,
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: [AppSemantiques.of(brightness)],
    );
  }
}
