import '../errors.dart';
import 'date_effects.dart';

/// Période d'effet d'une adhésion : dates du **1er du mois**, `finEffet`
/// **inclusive** — le mois de la sortie compte encore (6.7, règle 6 neuve).
/// `finEffet == null` = période ouverte.
class PeriodeEffet {
  const PeriodeEffet({required this.debutEffet, this.finEffet});

  /// Toujours un 1er de mois.
  final DateTime debutEffet;

  /// Toujours un 1er de mois, **inclusive** ; null tant que l'adhésion court.
  final DateTime? finEffet;

  factory PeriodeEffet.valide({
    required DateTime debutEffet,
    DateTime? finEffet,
  }) {
    if (!estPremierDuMois(debutEffet)) {
      throw ValidationError(
        'debut_effet doit être un 1er de mois: $debutEffet.',
      );
    }
    if (finEffet != null) {
      if (!estPremierDuMois(finEffet)) {
        throw ValidationError('fin_effet doit être un 1er de mois: $finEffet.');
      }
      // Règle 9 neuve (6.7) : finEffet == debutEffet = le membre compte pour
      // CE mois uniquement (entrée et sortie le même mois = une tête).
      if (finEffet.isBefore(debutEffet)) {
        throw ValidationError(
          'fin_effet précède debut_effet: $debutEffet → $finEffet.',
        );
      }
    }
    return PeriodeEffet(debutEffet: debutEffet, finEffet: finEffet);
  }

  /// La période couvre-t-elle le 1er du mois [premier] ? (base de l'effectif,
  /// D2 — comparaison **inclusive** depuis 6.7 : le mois de finEffet compte.)
  bool couvre(DateTime premier) {
    assert(estPremierDuMois(premier), 'couvre() attend un 1er de mois');
    if (premier.isBefore(debutEffet)) return false;
    if (finEffet == null) return true;
    return !premier.isAfter(finEffet!);
  }

  bool chevauche(PeriodeEffet autre) => periodesChevauchent(
    debutEffet,
    finEffet,
    autre.debutEffet,
    autre.finEffet,
  );

  /// Clôture la période au 1er du mois de [dateReelle] (règle 6 neuve, 6.7 :
  /// le mois du départ compte, la comparaison d'effet est inclusive).
  PeriodeEffet cloturerA(DateTime dateReelle) => PeriodeEffet.valide(
    debutEffet: debutEffet,
    finEffet: premierDuMois(dateReelle),
  );

  @override
  bool operator ==(Object other) =>
      other is PeriodeEffet &&
      other.debutEffet == debutEffet &&
      other.finEffet == finEffet;

  @override
  int get hashCode => Object.hash(debutEffet, finEffet);

  @override
  String toString() => '[$debutEffet → ${finEffet ?? '…'}]';
}
