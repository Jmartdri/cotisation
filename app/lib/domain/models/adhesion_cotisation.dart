import '../errors.dart';
import '../values/date_effects.dart';
import '../values/periode_effet.dart';
import '../values/statuts.dart';

/// Adhésion Famille → Session (README §2).
/// Une seule adhésion **active** par famille (règle 3, D10) — garde base + commande.
class AdhesionCotisation {
  const AdhesionCotisation({
    required this.id,
    required this.familleId,
    required this.sessionId,
    required this.dateDebut,
    required this.periode,
    this.dateFin,
    this.statutAdhesion = StatutAdhesionCotisation.active,
  });

  /// Inscription dont l'effet commence au [debutEffet] (1er de mois) :
  /// premier mois couvert de la session, ou 1er mois de la session reconduite (règle 4).
  factory AdhesionCotisation.inscrire({
    required int familleId,
    required int sessionId,
    required DateTime dateDebut,
    required DateTime debutEffet,
    StatutAdhesionCotisation statut = StatutAdhesionCotisation.active,
  }) {
    if (statut == StatutAdhesionCotisation.planifiee &&
        debutEffet.isBefore(premierDuMois(dateDebut))) {
      throw ValidationError(
        'Une adhésion planifiée doit commencer dans le futur.',
      );
    }
    return AdhesionCotisation(
      id: null,
      familleId: familleId,
      sessionId: sessionId,
      dateDebut: dateOnly(dateDebut),
      periode: PeriodeEffet.valide(debutEffet: debutEffet),
      statutAdhesion: statut,
    );
  }

  final int? id;
  final int familleId;
  final int sessionId;

  /// Date réelle d'inscription (information).
  final DateTime dateDebut;
  final PeriodeEffet periode;

  /// Date réelle de fin (information).
  final DateTime? dateFin;
  final StatutAdhesionCotisation statutAdhesion;

  bool get estActive => statutAdhesion == StatutAdhesionCotisation.active;

  /// La famille est-elle couverte pour le mois dont le 1er est [premierDuMois] ? (règle 12)
  bool couvreLeMois(DateTime premierDuMois) => periode.couvre(premierDuMois);

  AdhesionCotisation terminer(
    StatutAdhesionCotisation motif, {
    DateTime? dateReelle,
  }) {
    if (!estActive && statutAdhesion != StatutAdhesionCotisation.planifiee) {
      throw IllegalTransitionError(
        'Adhésion déjà terminée (statut: $statutAdhesion).',
      );
    }
    return AdhesionCotisation(
      id: id,
      familleId: familleId,
      sessionId: sessionId,
      dateDebut: dateDebut,
      periode: dateReelle == null ? periode : periode.cloturerA(dateReelle),
      dateFin: dateReelle == null ? dateFin : dateOnly(dateReelle),
      statutAdhesion: motif,
    );
  }

  AdhesionCotisation copyWith({int? id}) => AdhesionCotisation(
    id: id ?? this.id,
    familleId: familleId,
    sessionId: sessionId,
    dateDebut: dateDebut,
    periode: periode,
    dateFin: dateFin,
    statutAdhesion: statutAdhesion,
  );
}
