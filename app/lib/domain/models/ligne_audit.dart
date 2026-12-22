import 'journal_audit.dart';

/// Ligne du journal d'audit enrichie pour l'affichage (6.3) : l'auteur est
/// résolu en nom, jamais en id brut.
class LigneAudit {
  const LigneAudit({
    required this.id,
    required this.date,
    required this.objet,
    required this.objetId,
    required this.operation,
    this.champ,
    this.valeurAvant,
    this.valeurApres,
    required this.auteur,
    required this.auteurNom,
    this.motif,
  });

  final int id;
  final DateTime date;

  /// Nom de l'entité tracée (« Famille », « Personne »…).
  final String objet;
  final int objetId;
  final OperationAudit operation;
  final String? champ;
  final String? valeurAvant;
  final String? valeurApres;
  final int auteur;

  /// Nom de l'auteur en base ; etiquette « utilisateur supprimé » si le
  /// compte n'existe plus.
  final String auteurNom;
  final String? motif;

  /// Résumé pour l'affichage : « champ : avant → après » si le champ et ses
  /// deux valeurs sont là, sinon libellé d'opération seul. N'invente jamais
  /// de valeur (valeurApres null → libellé d'opération).
  String resume() {
    final champ = this.champ;
    final avant = valeurAvant;
    final apres = valeurApres;
    if (champ != null && avant != null && apres != null) {
      return '$champ : $avant → $apres';
    }
    // Ligne d'événement (règle 31, 6.4) : sans champ typé, le motif porte le
    // résumé lisible (« mois de mars 2026 ouvert : 42 cotisations »).
    final motif = this.motif;
    if (champ == null && motif != null) return motif;
    return switch (operation) {
      OperationAudit.creation => 'Création',
      OperationAudit.modification => 'Modification',
      OperationAudit.annulation => 'Annulation',
    };
  }
}

/// Type d'entité tracée, pour le filtre du journal (6.3) ; élargi en 6.4
/// (règle 31) : stockage texte en base, aucune migration de la table.
enum ObjetAudit {
  famille,
  personne,
  session,
  bareme,
  mois,
  versement,
  decaissement,
  adhesion,
  autre,
}

extension ObjetAuditStockage on ObjetAudit {
  /// Nom écrit en base par `journaliser()` ; null pour `autre`, qui désigne
  /// tout nom porté par aucune autre valeur de l'enum.
  String? get libelleStocke => switch (this) {
    ObjetAudit.famille => 'Famille',
    ObjetAudit.personne => 'Personne',
    ObjetAudit.session => 'Session',
    ObjetAudit.bareme => 'Bareme',
    ObjetAudit.mois => 'Mois',
    ObjetAudit.versement => 'Versement',
    ObjetAudit.decaissement => 'Decaissement',
    ObjetAudit.adhesion => 'Adhesion',
    ObjetAudit.autre => null,
  };

  /// Tous les noms connus en base : la liste d'exclusion du filtre « autre ».
  static List<String> get nomsConnues => [
    for (final o in ObjetAudit.values) ?o.libelleStocke,
  ];
}

/// Mapping depuis les valeurs écrites par `journaliser()` ; inconnu → autre.
ObjetAudit objetAuditDepuis(String objet) => ObjetAudit.values.firstWhere(
  (o) => o.libelleStocke == objet,
  orElse: () => ObjetAudit.autre,
);

/// Filtre de lecture du journal : champs null = non filtré ; les trois sont
/// en ET.
class JournalFiltre {
  const JournalFiltre({this.objet, this.periode, this.familleId});

  final ObjetAudit? objet;

  /// Bornes incluses : `(début, fin)`.
  final (DateTime, DateTime)? periode;

  /// Lignes de la famille elle-même **ou** de ses membres, adhésions passées
  /// comprises (règle 30).
  final int? familleId;
}
