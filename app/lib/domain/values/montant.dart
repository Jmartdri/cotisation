import '../errors.dart';

/// Montant en ariary : entier strict, **jamais de flottant** (D27).
class Montant implements Comparable<Montant> {
  const Montant._(this.value);

  /// Montant **saisi** : strictement positif (règle README §2).
  factory Montant.positif(int value) {
    if (value <= 0) {
      throw ValidationError('Un montant saisi doit être > 0 (reçu: $value).');
    }
    return Montant._(value);
  }

  /// Montant **dérivé** (solde, crédit, payé) : entier >= 0, jamais négatif (D29).
  factory Montant.derive(int value) {
    if (value < 0) {
      throw ValidationError(
        'Un montant dérivé ne peut pas être négatif (reçu: $value).',
      );
    }
    return Montant._(value);
  }

  static const Montant zero = Montant._(0);

  final int value;

  bool get isZero => value == 0;
  bool get isPositive => value > 0;

  Montant operator +(Montant other) => Montant._(value + other.value);
  Montant operator -(Montant other) => Montant.derive(value - other.value);

  bool operator <(Montant other) => value < other.value;
  bool operator <=(Montant other) => value <= other.value;
  bool operator >(Montant other) => value > other.value;
  bool operator >=(Montant other) => value >= other.value;

  @override
  int compareTo(Montant other) => value.compareTo(other.value);

  @override
  bool operator ==(Object other) => other is Montant && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => '$value';
}
