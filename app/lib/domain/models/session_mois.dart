import '../errors.dart';
import '../values/date_effects.dart';
import '../values/mois_calendaire.dart';
import '../values/statuts.dart';

/// Un mois de l'échéancier d'une session (README §2).
class SessionMois {
  const SessionMois({
    required this.id,
    required this.sessionId,
    required this.sequence,
    required this.mois,
    required this.debut,
    required this.fin,
    required this.statut,
    this.ouvertLe,
  });

  factory SessionMois.creer({
    required int sessionId,
    required int sequence,
    required DateTime debut,
  }) {
    if (sequence < 1) {
      throw ValidationError('sequence doit être >= 1 (reçu: $sequence).');
    }
    if (!estPremierDuMois(debut)) {
      throw ValidationError('debut doit être un 1er de mois: $debut.');
    }
    return SessionMois(
      id: null,
      sessionId: sessionId,
      sequence: sequence,
      mois: MoisCalendaire.fromDateTime(debut),
      debut: debut,
      fin: moisSuivant(debut).subtract(const Duration(days: 1)),
      statut: StatutSessionMois.aVenir,
    );
  }

  final int? id;
  final int sessionId;

  /// Rang du mois dans la session (1..nb_mois) ; UNIQUE(session_id, sequence).
  final int sequence;
  final MoisCalendaire mois;
  final DateTime debut;
  final DateTime fin;
  final StatutSessionMois statut;

  /// Horodatage de l'ouverture (renseigné par l'automate, tache 3.1).
  final DateTime? ouvertLe;

  bool get estOuvert => statut == StatutSessionMois.ouvert;

  /// a_venir → ouvert, idempotent (D31).
  SessionMois ouvrir({required DateTime le}) {
    if (estOuvert) return this;
    return copyWith(statut: StatutSessionMois.ouvert, ouvertLe: le);
  }

  SessionMois copyWith({
    int? id,
    int? sessionId,
    int? sequence,
    MoisCalendaire? mois,
    DateTime? debut,
    DateTime? fin,
    StatutSessionMois? statut,
    DateTime? ouvertLe,
  }) {
    return SessionMois(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      sequence: sequence ?? this.sequence,
      mois: mois ?? this.mois,
      debut: debut ?? this.debut,
      fin: fin ?? this.fin,
      statut: statut ?? this.statut,
      ouvertLe: ouvertLe ?? this.ouvertLe,
    );
  }
}
