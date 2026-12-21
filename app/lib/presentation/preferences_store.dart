import 'package:shared_preferences/shared_preferences.dart';

/// Clé de la préférence de thème (S26 → `MaterialApp.router`).
const String cleThemeMode = 'theme_mode';

/// Clé du délai de verrouillage (6.3 → S26), codé par
/// `domain/verrou/verrouillage.dart`.
const String cleDelaiVerrou = 'delai_verrou';

/// Clé de l'opt-in biométrie (6.3 → S26/S27).
const String cleBiometrie = 'biometrie';

/// Préférence locale de l'opérateur (O1 provisoire — 5.2 branche
/// l'identité réelle). Une préférence perdue n'est jamais une donnée métier.
abstract final class PreferencesStore {
  static SharedPreferences? _prefs;

  static Future<void> initialiser() async {
    _prefs = await SharedPreferences.getInstance();
  }

  static int? lireInt(String cle) => _prefs?.getInt(cle);

  static Future<void> ecrireInt(String cle, int? valeur) async {
    final prefs = _prefs;
    if (prefs == null) return;
    if (valeur == null) {
      await prefs.remove(cle);
    } else {
      await prefs.setInt(cle, valeur);
    }
  }

  static String? lireString(String cle) => _prefs?.getString(cle);

  static bool? lireBool(String cle) => _prefs?.getBool(cle);

  static Future<void> ecrireBool(String cle, bool? valeur) async {
    final prefs = _prefs;
    if (prefs == null) return;
    if (valeur == null) {
      await prefs.remove(cle);
    } else {
      await prefs.setBool(cle, valeur);
    }
  }

  static Future<void> ecrireString(String cle, String? valeur) async {
    final prefs = _prefs;
    if (prefs == null) return;
    if (valeur == null) {
      await prefs.remove(cle);
    } else {
      await prefs.setString(cle, valeur);
    }
  }
}
