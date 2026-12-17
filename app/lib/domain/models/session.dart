import '../errors.dart';
import '../values/date_effects.dart';
import '../values/statuts.dart';

/// Session de cotisation (README §2). Cycle : brouillon → active → cloturee.
class Session {
  const Session({
    required this.id,
    required this.libelle,
    required this.dateDebut,
    required this.dateFin,
    required this.nbMois,
    required this.statut,
  });

  /// Nouvelle session en **brouillon** ; dates vérifiées (règle 1).
  factory Session.brouillon({
    required String libelle,
    required DateTime dateDebut,
    required DateTime dateFin,
    required int nbMois,
  }) {
    if (libelle.trim().isEmpty) {
      throw ValidationError('Le libellé de la session est obligatoire.');
    }
    if (!dateFin.isAfter(dateDebut) && dateFin != dateDebut) {
      throw ValidationError(
        'date_fin doit suivre date_debut: $dateDebut → $dateFin.',
      );
    }
    final ecart = ecartMois(dateDebut, dateFin);
    if (ecart != nbMois) {
      throw ValidationError(
        'nb_mois ($nbMois) ≠ écart de mois entre les dates ($ecart).',
      );
    }
    return Session(
      id: null,
      libelle: libelle.trim(),
      dateDebut: dateDebut,
      dateFin: dateFin,
      nbMois: nbMois,
      statut: StatutSession.brouillon,
    );
  }

  final int? id;
  final String libelle;
  final DateTime dateDebut;
  final DateTime dateFin;
  final int nbMois;
  final StatutSession statut;

  bool get estBrouillon => statut == StatutSession.brouillon;

  /// brouillon → active : dates figées (règle 1).
  Session valider() {
    if (!estBrouillon) {
      throw IllegalTransitionError(
        'Seule une session brouillon peut être validée (statut: $statut).',
      );
    }
    return copyWith(statut: StatutSession.active);
  }

  /// active → cloturee (déclenchée par l'automate à dateFin, §4.1).
  Session cloturer() {
    if (statut != StatutSession.active) {
      throw IllegalTransitionError(
        'Seule une session active peut être clôturée (statut: $statut).',
      );
    }
    return copyWith(statut: StatutSession.cloturee);
  }

  /// Corriger un brouillon uniquement ; dates figées sinon (règle 1, §4.1).
  Session modifierBrouillon({
    String? libelle,
    DateTime? dateDebut,
    DateTime? dateFin,
    int? nbMois,
  }) {
    if (!estBrouillon) {
      throw IllegalTransitionError(
        'Seule une session brouillon est modifiable (statut: $statut).',
      );
    }
    final debut = dateDebut ?? this.dateDebut;
    final fin = dateFin ?? this.dateFin;
    final mois = nbMois ?? this.nbMois;
    return Session.brouillon(
      libelle: libelle ?? this.libelle,
      dateDebut: debut,
      dateFin: fin,
      nbMois: mois,
    ).copyWith(id: id);
  }

  Session copyWith({
    int? id,
    String? libelle,
    DateTime? dateDebut,
    DateTime? dateFin,
    int? nbMois,
    StatutSession? statut,
  }) {
    return Session(
      id: id ?? this.id,
      libelle: libelle ?? this.libelle,
      dateDebut: dateDebut ?? this.dateDebut,
      dateFin: dateFin ?? this.dateFin,
      nbMois: nbMois ?? this.nbMois,
      statut: statut ?? this.statut,
    );
  }
}
