// Noms de mois en capitales, repris du README §2 (JANV..DECEMBRE).
// ignore_for_file: constant_identifier_names

import '../errors.dart';

/// Un mois calendaire (README §2, enum de SessionMois.mois).
enum MoisCalendaire {
  JANV(1),
  FEVR(2),
  MARS(3),
  AVRIL(4),
  MAI(5),
  JUIN(6),
  JUILLET(7),
  AOUT(8),
  SEPTEMBRE(9),
  OCTOBRE(10),
  NOVEMBRE(11),
  DECEMBRE(12);

  const MoisCalendaire(this.numero);

  /// Rang dans l'année (1..12).
  final int numero;

  static MoisCalendaire fromDateTime(DateTime date) =>
      MoisCalendaire.values[date.month - 1];

  static MoisCalendaire fromNumero(int numero) {
    if (numero < 1 || numero > 12) {
      throw ValidationError('Numéro de mois invalide: $numero.');
    }
    return MoisCalendaire.values[numero - 1];
  }

  MoisCalendaire get suivant => MoisCalendaire.values[numero % 12];
}
