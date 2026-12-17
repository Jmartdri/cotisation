import '../errors.dart';
import '../values/date_effects.dart';
import '../values/montant.dart';

/// Prix de la cotisation par tête et par mois, versionné (README §2, D9).
/// Un enregistrement passé n'est jamais modifié (seul `actif`/`dateFin`
/// bougent lors du passage de témoin).
class Bareme {
  const Bareme({
    required this.id,
    required this.sessionId,
    required this.montant,
    required this.dateDebut,
    this.dateFin,
    required this.actif,
  });

  factory Bareme.creer({
    required int sessionId,
    required Montant montant,
    required DateTime dateDebut,
  }) {
    if (!estPremierDuMois(dateDebut)) {
      throw ValidationError(
        'date_debut du barème doit être un 1er de mois: $dateDebut.',
      );
    }
    return Bareme(
      id: null,
      sessionId: sessionId,
      montant: montant,
      dateDebut: dateDebut,
      actif: true,
    );
  }

  final int? id;
  final int sessionId;
  final Montant montant;
  final DateTime dateDebut;

  /// null = toujours en vigueur.
  final DateTime? dateFin;
  final bool actif;

  /// Le barème s'applique-t-il au 1er du mois [premier] ?
  bool sappliqueAu(DateTime premier) {
    if (premier.isBefore(dateDebut)) return false;
    if (dateFin == null) return true;
    return !premier.isAfter(dateFin!);
  }

  /// Passage de témoin : l'ancien enregistrement borne sa dateFin et
  /// devient inactif — c'est la seule modification admise (D9).
  Bareme clore({required DateTime dateFin}) {
    if (!actif) {
      throw IllegalTransitionError('Barème déjà inactif.');
    }
    if (!dateFin.isAfter(dateDebut)) {
      throw ValidationError(
        'date_fin doit suivre date_debut: $dateDebut → $dateFin.',
      );
    }
    return Bareme(
      id: id,
      sessionId: sessionId,
      montant: montant,
      dateDebut: dateDebut,
      dateFin: dateFin,
      actif: false,
    );
  }

  Bareme copyWith({int? id, Montant? montant, DateTime? dateDebut}) => Bareme(
    id: id ?? this.id,
    sessionId: sessionId,
    montant: montant ?? this.montant,
    dateDebut: dateDebut ?? this.dateDebut,
    dateFin: dateFin,
    actif: actif,
  );
}
