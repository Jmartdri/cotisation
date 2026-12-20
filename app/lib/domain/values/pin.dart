import '../errors.dart';

/// PIN de déverrouillage (S27, 5.2) : 4 à 6 chiffres, jamais affiché en
/// clair — `toString` est délibérément opaque.
class Pin {
  Pin._(this.chiffres);

  factory Pin.saisi(String brut) {
    if (!RegExp(r'^\d{4,6}$').hasMatch(brut)) {
      throw ValidationError('Un PIN compte 4 à 6 chiffres.');
    }
    return Pin._(brut);
  }

  final String chiffres;

  @override
  String toString() => 'Pin(••••)';
}
