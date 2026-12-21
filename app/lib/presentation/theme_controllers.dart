import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'preferences_store.dart';

/// Thème choisi dans S26, lu par `MaterialApp.router` (main.dart) : une
/// préférence, pas un état serveur. « système » par défaut, les deux autres
/// modes forcent le clair ou le sombre.
const String themeSysteme = 'systeme';
const String themeClair = 'clair';
const String themeSombre = 'sombre';

class ControleurTheme extends Notifier<String> {
  @override
  String build() => PreferencesStore.lireString(cleThemeMode) ?? themeSysteme;

  Future<void> choisir(String mode) async {
    state = mode;
    await PreferencesStore.ecrireString(cleThemeMode, mode);
  }
}

final controleurThemeProvider = NotifierProvider<ControleurTheme, String>(
  ControleurTheme.new,
);
