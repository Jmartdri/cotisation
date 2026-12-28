import '../errors.dart';
import '../values/date_effects.dart';
import '../values/motifs.dart';
import '../values/periode_effet.dart';

/// Adhésion Personne → Famille (README §2).
/// `debut`/`fin` = dates réelles (information) ; la [periode] d'effet pilote
/// l'effectif (D2). Périodes d'effet non chevauchantes par personne.
class AdhesionFamille {
  const AdhesionFamille({
    required this.id,
    required this.personneId,
    required this.familleId,
    required this.debut,
    required this.periode,
    this.fin,
    this.motifFin,
  });

  /// Le membre compte à partir du **mois de [debut]** (règle 5 neuve, 6.7 :
  /// la date de rejoindre compte, inclusive). [debutEffet] permet au service
  /// de poser un effet glissé (règle 7 : premier mois non ouvert) sans que le
  /// modèle connaisse les mois de session.
  factory AdhesionFamille.entree({
    required int personneId,
    required int familleId,
    required DateTime debut,
    DateTime? debutEffet,
  }) {
    final reelle = dateOnly(debut);
    return AdhesionFamille(
      id: null,
      personneId: personneId,
      familleId: familleId,
      debut: reelle,
      periode: PeriodeEffet(debutEffet: debutEffet ?? premierDuMois(reelle)),
    );
  }

  final int? id;
  final int personneId;
  final int familleId;

  /// Date réelle d'entrée (information).
  final DateTime debut;
  final PeriodeEffet periode;

  /// Date réelle de sortie (information).
  final DateTime? fin;
  final MotifFinAdhesion? motifFin;

  bool get estEnCours => periode.finEffet == null;

  /// Change la période d'effet (cas règle 7 : l'entrée glisse au premier mois
  /// non ouvert). Les dates réelles, elles, ne bougent pas.
  AdhesionFamille copyWithPeriode(PeriodeEffet nouvelle) => AdhesionFamille(
    id: id,
    personneId: personneId,
    familleId: familleId,
    debut: debut,
    periode: nouvelle,
    fin: fin,
    motifFin: motifFin,
  );

  /// Le membre compte-t-il pour le mois dont le 1er est [premierDuMois] ? (D2)
  /// Les périodes marquées `jamaisCompte` (règle 9 d'avant, migration v6) ne
  /// comptent jamais, quelles que soient leurs dates.
  bool compteAu(DateTime premierDuMois) =>
      motifFin != MotifFinAdhesion.jamaisCompte &&
      periode.couvre(premierDuMois);

  /// Clôture l'adhésion : le membre compte encore tout le mois du départ (règle 6).
  AdhesionFamille cloturer({
    required DateTime finReelle,
    required MotifFinAdhesion motif,
  }) {
    if (!estEnCours) {
      throw IllegalTransitionError(
        'Adhésion déjà clôturée (fin_effet: ${periode.finEffet}).',
      );
    }
    final reelle = dateOnly(finReelle);
    if (reelle.isBefore(debut)) {
      throw ValidationError('fin ($reelle) antérieure à debut ($debut).');
    }
    // Le départ précède le mois d'effet : la période n'a jamais été
    // effective — marquée « jamais compté », miroir de la migration v6.
    if (premierDuMois(reelle).isBefore(periode.debutEffet)) {
      return AdhesionFamille(
        id: id,
        personneId: personneId,
        familleId: familleId,
        debut: debut,
        periode: PeriodeEffet(
          debutEffet: periode.debutEffet,
          finEffet: periode.debutEffet,
        ),
        fin: reelle,
        motifFin: MotifFinAdhesion.jamaisCompte,
      );
    }
    return AdhesionFamille(
      id: id,
      personneId: personneId,
      familleId: familleId,
      debut: debut,
      periode: periode.cloturerA(reelle),
      fin: reelle,
      motifFin: motif,
    );
  }

  /// Clôture par transfert (règle 8 neuve, 6.7) : **le mois du transfert est
  /// payé par la nouvelle famille** — F compte jusqu'au mois précédant
  /// l'effet chez G, sans trou ni double décompte. Si F n'a jamais compte
  /// cette tête (transfert dès le mois d'effet), la période est marquée
  /// « jamais compté », miroir de la migration v6.
  AdhesionFamille cloturerParTransfert({
    required DateTime finReelle,
    required DateTime effetChezG,
  }) {
    if (!estEnCours) {
      throw IllegalTransitionError(
        'Adhésion déjà clôturée (fin_effet: ${periode.finEffet}).',
      );
    }
    final reelle = dateOnly(finReelle);
    if (reelle.isBefore(debut)) {
      throw ValidationError('fin ($reelle) antérieure à debut ($debut).');
    }
    final dernierMoisChezF = premierDuMois(
      premierDuMois(effetChezG).subtract(const Duration(days: 1)),
    );
    if (dernierMoisChezF.isBefore(periode.debutEffet)) {
      return AdhesionFamille(
        id: id,
        personneId: personneId,
        familleId: familleId,
        debut: debut,
        periode: PeriodeEffet(
          debutEffet: periode.debutEffet,
          finEffet: periode.debutEffet,
        ),
        fin: reelle,
        motifFin: MotifFinAdhesion.jamaisCompte,
      );
    }
    return AdhesionFamille(
      id: id,
      personneId: personneId,
      familleId: familleId,
      debut: debut,
      periode: PeriodeEffet.valide(
        debutEffet: periode.debutEffet,
        finEffet: dernierMoisChezF,
      ),
      fin: reelle,
      motifFin: MotifFinAdhesion.transfert,
    );
  }

  AdhesionFamille copyWith({int? id}) => AdhesionFamille(
    id: id ?? this.id,
    personneId: personneId,
    familleId: familleId,
    debut: debut,
    periode: periode,
    fin: fin,
    motifFin: motifFin,
  );
}
