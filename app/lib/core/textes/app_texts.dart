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
  static const String cloturer = 'Clôturer';
  static const String sessionIntrouvable =
      'Session introuvable ou déjà validée.';
  static const String sessionPrecedente = 'Session précédente';
  static const String sessionSuivante = 'Session suivante';
  static const String mois = 'mois';
  static const String echeancierFigeAValidation =
      "L'échéancier apparaît à la validation de la session.";
  static const String moisOuvert = 'Mois ouvert';
  static const String moisEnAttente = "En attente d'ouverture";

  // Formulaire session
  static const String libelleSession = 'Libellé de la session';
  static const String dateDebut = 'Date de début';
  static const String choisirDate = 'Choisir…';
  static const String nombreDeMois = 'Nombre de mois';
  static const String aideNombreDeMois = 'Entre 1 et 60.';
  static const String erreurRequis = 'Requis';
  static const String erreurNbMois = 'Entre 1 et 60';
  static const String aideRenseignezDates =
      'Renseignez début et nombre de mois.';

  // Barème
  static const String montantEnVigueur = 'Montant en vigueur';
  static const String montantVide = '—';
  static const String historique = 'Historique';
  static const String definirBareme = 'Définir le barème';
  static const String nouveauMontant = 'Nouveau montant';
  static const String montantDeCotisation = 'Montant de cotisation';
  static const String aideMontantBareme = 'Entier positif, en Ariary.';
  static const String baremeEnregistre = 'Barème enregistré.';
  static const String aPartirDu = 'à partir du';

  // Messages d'action réussie (SnackBar)
  static const String sessionValidee = 'Session validée : échéancier créé.';
  static const String sessionCloturee = 'Session clôturée.';

  // Étiquettes de composition (formate un rendu, jamais de phrase figée)
  static String periodeBareme(String debut, String? fin) =>
      fin == null ? '$aPartirDu $debut' : 'du $debut au $fin';
  static String finDeSession(DateTime d) =>
      'Fin de session : ${d.day}/${d.month}/${d.year}';
  static String nbMois(int n) => '$n mois';
  static String periodeSession(String debut, String fin, int n) =>
      '$debut → $fin · $n mois';

  /// Noms de mois courts (échéancier). Un seul jeu pour toute l'app.
  static const List<String> moisCourt = [
    'janv.',
    'févr.',
    'mars',
    'avr.',
    'mai',
    'juin',
    'juil.',
    'août',
    'sept.',
    'oct.',
    'nov.',
    'déc.',
  ];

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
