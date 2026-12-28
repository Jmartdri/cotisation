import 'package:drift/drift.dart' show Value, Variable;

/// Variables pour `AppDatabase.customSelect` et le `Value` des companions —
/// le domaine passe par ici au lieu d'importer drift directement (test
/// d'architecture : lib/domain ne connaît ni flutter ni drift).
abstract final class DriftVariable {
  static Variable<int> sqlInt(int value) => Variable<int>(value);
  static Variable<String> sqlString(String value) => Variable<String>(value);
  static Variable<DateTime> sqlDateTime(DateTime value) =>
      Variable<DateTime>(value);
  static Value<T> val<T extends Object>(T value) => Value<T>(value);
}
