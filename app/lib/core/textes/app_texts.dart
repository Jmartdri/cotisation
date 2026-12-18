/// Tous les libellés de l'app vivent ici — aucun écran n'écrit de texte en
/// dur (DoD 5.3). Français d'abord ; une migration ARB i18n se fera en
/// remplaçant le corps par des `Intl.message`, pas en touchant les écrans.
abstract final class AppTexts {
  static const String appName = 'Cotisation Familiale';

  // Navigation & actions générales
  static const String sessions = 'Sessions';
  static const String familles = 'Familles';
  static const String transactions = 'Transactions';
  static const String tableauDeBord = 'Tableau de bord';
  static const String nouvelleSession = 'Nouvelle session';
  static const String modifier = 'Modifier';
  static const String libelle = 'Libellé';
  static const String montant = 'Montant';
  static const String valider = 'Valider';
  static const String annuler = 'Annuler';
  static const String enregistrer = 'Enregistrer';
  static const String supprimer = 'Supprimer';
  static const String recherche = 'Rechercher';

  // Sessions
  static const String aucuneSession = 'Aucune session';
  static const String guiderPremiereSession =
      'Créez votre première session pour commencer à cotiser.';
  static const String echeancier = 'Échéancier';
  static const String bareme = 'Barème';
  static const String confirmerValidationSession =
      'Valider la session ? Les dates et l\'échéancier seront figés.';

  // Statuts (StatusChip)
  static String statutSession(StatutSessionUi s) => switch (s) {
    StatutSessionUi.brouillon => 'Brouillon',
    StatutSessionUi.active => 'Active',
    StatutSessionUi.cloturee => 'Clôturée',
  };

  // Erreurs métier (SnackBar, jamais d'écran rouge)
  static const String erreurChevauchement =
      'Cette période en chevauche une autre : créneaux interdits (règle 3).';
  static const String erreurMontantInvalide =
      'Le montant doit être un entier strictement positif.';
  static const String erreurGenerique =
      'Opération impossible : vérifiez la saisie et réessayez.';
  static const String erreurDateHorsSession =
      'La date doit être dans la session.';
  static const String erreurPremierDeMois = 'La date doit être le 1er du mois.';
}

/// Miroir UI des statuts de session (couche présentation, pas d'import
/// domaine ici : les textes sont tout en bas de la pyramide UI).
enum StatutSessionUi { brouillon, active, cloturee }
