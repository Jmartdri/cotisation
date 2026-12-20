import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../../values/pin.dart';

/// Hachage du PIN (5.2, DoD « jamais stocké en clair ») : PBKDF2-HMAC-SHA256,
/// sel aléatoire par PIN, enveloppe auto-descriptive lisible par n'importe
/// quelle version future : `pbkdf2$sha256$<itérations>$<sel>$<hash>`.
class PinHasher {
  PinHasher({this.iterations = 100000, Random? alea})
    : _alea = alea ?? Random.secure();

  final int iterations;
  final Random _alea;

  String hacher(Pin pin) {
    final sel = _selAleatoire();
    final hash = _derive(_utf8(pin.chiffres), sel, iterations);
    return [
      'pbkdf2',
      'sha256',
      '$iterations',
      base64.encode(sel),
      base64.encode(hash),
    ].join(r'$');
  }

  /// Vérification tolérante : une enveloppe mal formée n'est jamais un PIN
  /// valide (et ne fait jamais crasher le login).
  bool verifier(Pin pin, String? enveloppe) {
    if (enveloppe == null) return false;
    final parties = enveloppe.split(r'$');
    if (parties.length != 5 ||
        parties[0] != 'pbkdf2' ||
        parties[1] != 'sha256') {
      return false;
    }
    final iterationsStockees = int.tryParse(parties[2]);
    if (iterationsStockees == null || iterationsStockees <= 0) return false;
    final List<int> sel;
    final List<int> hash;
    try {
      sel = base64.decode(parties[3]);
      hash = base64.decode(parties[4]);
    } on FormatException {
      return false;
    }
    final calcule = _derive(_utf8(pin.chiffres), sel, iterationsStockees);
    return _tempsConstant(calcule, hash);
  }

  List<int> _selAleatoire() {
    final sel = Uint8List(16);
    for (var i = 0; i < sel.length; i++) {
      sel[i] = _alea.nextInt(256);
    }
    return sel;
  }

  /// PBKDF2, sortie d'un seul bloc (32 octets) : DK = U1 ⊕ U2 ⊕ … ⊕ Uc.
  static Uint8List _derive(List<int> mot, List<int> sel, int c) {
    final hmac = Hmac(sha256, mot);
    var u = hmac.convert(sel).bytes;
    final t = Uint8List.fromList(u);
    for (var i = 1; i < c; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < t.length; j++) {
        t[j] ^= u[j];
      }
    }
    return t;
  }

  static List<int> _utf8(String s) => const Utf8Encoder().convert(s);

  /// Comparaison en temps constant : le PIN ne se devine pas à la chrono.
  static bool _tempsConstant(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var ecart = 0;
    for (var i = 0; i < a.length; i++) {
      ecart |= a[i] ^ b[i];
    }
    return ecart == 0;
  }
}
