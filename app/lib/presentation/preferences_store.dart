import 'package:shared_preferences/shared_preferences.dart';

/// Préférence locale de l'opérateur (O1 provisoire — 5.2 branchera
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
}
