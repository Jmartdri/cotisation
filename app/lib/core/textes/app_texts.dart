/// Tous les libellés de l'app vivent ici — aucun écran n'écrit de texte en
/// dur (DoD 5.3). Français d'abord ; une migration ARB i18n se fera en
/// remplaçant le corps par des `Intl.message`, pas en touchant les écrans.
library;

import '../format/app_formats.dart';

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
  static const String parametrages = 'Paramétrages';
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
  static const String confirmerSuppressionBrouillon =
      "Supprimer ce brouillon ? L'échéancier et le barème partent avec lui.";
  static const String brouillonSupprime = 'Brouillon supprimé.';
  static const String aideBaremeSession =
      "Requis : aucune session ne démarre sans barème. Saisie identique au "
      "barème existant → il est repris, aucune nouvelle version.";
  static const String baremeEnregistre = 'Barème enregistré.';
  static const String aPartirDu = 'à partir du';

  // Messages d'action réussie (SnackBar)
  static const String sessionValidee = 'Session validée : échéancier créé.';
  static const String sessionEnregistree = 'Session enregistrée.';
  static const String sessionCloturee = 'Session clôturée.';

  // Étiquettes de composition (formate un rendu, jamais de phrase figée)
  static String periodeBareme(String debut, String? fin) =>
      fin == null ? '$aPartirDu $debut' : 'du $debut au $fin';
  static String finDeSession(DateTime d) =>
      'Fin de session : ${d.day}/${d.month}/${d.year}';
  static String nbMois(int n) => '$n mois';

  static String moisEnRetardUn(DateTime debut) =>
      "Le mois de ${moisCourt[debut.month - 1]} ${debut.year} attend son ouverture.";
  static String moisEnRetardPlusieurs(int n) =>
      '$n mois attendent leur ouverture (rattrapage).';
  static String duMoisPour(int familleId) => 'Due du mois — famille $familleId';
  static String totalDuMoisTotal(String total) => 'Total du mois : $total';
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

  // Ouverture de mois & facturation (F3, tâche 3.2)
  static const String moisEnRetard = "Mois en attente d'ouverture";
  static const String moisEnRetardAucun =
      'Aucun mois en attente : tout est à jour.';
  static const String ouvrirLeMois = 'Ouvrir le mois';

  /// État transitoire du garde de coque (6.3) : le rattrapage A23 court
  /// avant que le premier contenu de branche ne se peigne.
  static const String ouvertureEnCours = 'Ouverture des mois…';
  static const String confirmationOuverture = 'Confirmer l\'ouverture';
  static const String ouvrirMoisConfirmation =
      r'Ouvrir $mois ? Le dû de chaque famille sera créé et figé : '
      'effectif au 1er × barème en vigueur. Cette opération est définitive.';
  static const String ouvertureResume =
      "\$familles famille(s) facturiée(s) dès l'ouverture.";
  static const String ouvertureTerminee = 'Ouverture terminée.';
  static const String moisAucuneObligation =
      'Aucune due ce mois : aucune famille ne compte au 1er.';
  static const String totalDuMois = 'Total du mois';
  static const String moisDetail = 'Détail du mois';
  static String nbTetes(int n) => '$n tete(s)';
  static const String obligationAnnulee = 'Annulée';
  static const String obligationEnAttente = 'En attente';
  static const String obligationPartielle = 'Partielle';
  static const String obligationSoldee = 'Soldée';
  static const String moisEnRetardTitre = 'Mois en attente d\'ouverture';
  static const String moisEnAttenteBareme =
      "Ouverture automatique le 1ᵉʳ du mois. Le mois ci-dessous reste en "
      "attente car aucun barème ne le couvre encore : définissez le montant "
      "dans Barème pour le facturer.";
  static const String moisOuvertsTitre = 'Mois de la session';
  static const String moisAucunOuvert = 'Aucun mois ouvert pour l\'instant.';

  // Statuts dérivés des mois (6.6 T6, D1ter) : « venu à terme » n'est jamais
  // persisté — l'affichage seul dérive un `aVenir` dont le 1ᵉʳ est passé.
  static const String statutMoisOuvert = 'Ouvert';
  static const String statutMoisAVenir = 'À venir';
  static const String statutMoisVenuATerme = 'Venu à terme';

  // Cause du blocage nommée (6.6 T6, R9-c/D0ter) : plus jamais de silence.
  static String moisBloqueSansTarif(String mois) =>
      '$mois attend son ouverture — aucun tarif ne couvre ce mois.';
  static const String lienTarifSession = 'Voir le tarif de la session';
  static const String aucunMoisOuvertMessage =
      'Aucun mois ouvert — l\'ouverture est automatique le 1ᵉʳ du mois.';

  // Familles & Membres (F2, tâche 2.4)
  static const String nouvelleFamille = 'Nouvelle famille';
  static const String annuaire = 'Annuaire';
  static const String annuairePersonnes = 'Annuaire des personnes';
  static const String nouvellePersonne = 'Nouvelle personne';
  static const String nom = 'Nom';
  static const String prenomOptionnel = 'Prénom (facultatif)';
  static const String membres = 'Membres';
  static const String membresFamille = 'Membres de la famille';
  static const String ajouterMembre = 'Ajouter un membre';
  static const String retirer = 'Retirer';
  static const String retirerMembre = 'Retirer ce membre';
  static const String transferer = 'Transférer';
  static const String transfertMembre = 'Transférer vers une autre famille';
  static const String familleVers = 'Famille d\'accueil';
  static const String compteCeMois = 'Compte ce mois';
  static const String compteraAPartirDe = 'Comptera à partir de';
  static const String neComptePlus = 'Ne compte plus';
  static const String motif = 'Motif';
  static const String motifTransfert = 'Transfert';
  static const String motifJamaisCompte = 'Jamais compté';
  static const String motifRetrait = 'Retrait';
  static const String motifAutre = 'Autre';
  static const String dateEntree = 'Date d\'entrée';
  static const String dateEntreeFamille = 'Date de naissance de la famille';
  static const String dateInclusionMembre = 'Date d\'inclusion';
  static const String changerDateInclusion = 'Changer la date d\'inclusion';
  static const String dateInclusionModifiee = 'Date d\'inclusion modifiée.';
  static const String aucuneFamille =
      'Aucune famille dans cette session : créez-en une pour cotiser.';
  static const String aucunePersonne = 'Aucune personne trouvée.';
  static const String familleEnregistree = 'Famille créée.';
  static const String personneEnregistree = 'Personne ajoutée à l\'annuaire.';
  static const String membreAjoute = 'Membre ajouté.';
  static const String membreRetire = 'Membre retiré.';
  static const String membreTransfere = 'Membre transféré.';
  static const String familleSortieMarquee = 'Famille marquée sortie.';
  static const String marquerSortie = 'Marquer sortie';
  static const String confirmerMarquerSortie =
      'Marquer cette famille comme sortie ? Le départ du dernier membre est '
      'définitif ; le crédit éventuel reste en attente (jamais perdu).';
  static const String renommer = 'Renommer';
  static const String renommerFamille = 'Renommer la famille';
  static const String renommerPersonne = 'Renommer la personne';
  static const String confirmationRenommage =
      'Le renommage est tracé dans le journal. Continuer ?';
  static const String nomRenomme = 'Nom mis à jour (tracé au journal).';

  // --- S24 — Fiche personne (6.4) --------------------------------------------

  static const String familleActuelle = 'Famille actuelle';
  static const String sansFamille = 'Sans famille';
  static const String adhesionsSuccessives = 'Familles successives';
  static const String adhesionsAucune = 'Aucune adhésion.';
  static const String periodeEnCours = 'en cours';
  static const String coordonnees = 'Coordonnées';
  static const String coordonneesAucune = 'Non renseignées';
  static const String coordonneesEnregistrees =
      'Coordonnées mises à jour (tracées au journal).';
  static const String personneIntrouvable = 'Personne introuvable.';
  static const String duesDeLaFamille = 'Dues de la famille';
  static const String choisirPersonne = 'Choisir une personne…';
  static const String auMoinUnMembre = 'Choisissez au moins un membre.';
  static String creerPersonnePour(String terme) =>
      'Créer la personne « $terme »';
  static const String credit = 'Crédit';
  static const String reconnaissance = 'Reconduction';
  static const String reconductionTitre = 'Reconduction des familles';
  static const String reconductionAucune =
      'Aucune famille active à reconduire depuis la session précédente.';
  static const String reconductionSansPrecedente =
      'Aucune session précédente : rien à reconduire.';
  static const String reconduireSelection = 'Reconduire la sélection';
  static const String reconductionValidee =
      '\$familles famille(s) reconduite(s) : adhésions planifiées au 1ᵉʳ de la '
      'nouvelle session.';
  static String membreComptera(DateTime d) =>
      'Comptera à partir du 1ᵉʳ ${moisCourt[d.month - 1]} ${d.year}';
  static String membreNeComptePlusLe(DateTime d) =>
      'Ne compte plus depuis le 1ᵉʳ ${moisCourt[d.month - 1]} ${d.year}';

  /// « 1ᵉʳ décembre 2026 » — date d'effet lisible des aperçus d'impact :
  /// mois complet (l'aperçu est une phrase, pas une ligne de liste).
  static String effetLe(DateTime d) => '1ᵉʳ ${AppFormats.mois(d)}';

  static String statutFamille(StatutFamilleUi s) => switch (s) {
    StatutFamilleUi.active => 'Active',
    StatutFamilleUi.sortie => 'Sortie',
  };

  // --- Coque N1 (README_UI §2 : Accueil · Familles · Caisse · Plus) ---
  static const String accueil = 'Accueil';
  static const String caisse = 'Caisse';
  static const String plus = 'Plus';
  static const String sessionsEtTarif = 'Sessions et tarif';
  static const String personnes = 'Personnes';
  static const String journalAudit = "Journal d'audit";

  /// Auteur d'une ligne d'audit dont le compte utilisateur n'existe plus.
  static const String utilisateurSupprime = '(utilisateur supprimé)';

  // --- S25 — Journal d'audit (6.3) -------------------------------------------

  static const String auditFiltreObjet = 'Objet';
  static const String auditFiltrePeriode = 'Période';
  static const String auditFiltreFamille = 'Famille';
  static const String auditObjetFamille = 'Famille';
  static const String auditObjetPersonne = 'Personne';
  static const String auditObjetSession = 'Session';
  static const String auditObjetBareme = 'Barème';
  static const String auditObjetMois = 'Mois';
  static const String auditObjetVersement = 'Versement';
  static const String auditObjetDecaissement = 'Décaissement';
  static const String auditObjetAdhesion = 'Adhésion';
  static const String auditObjetAutre = 'Autre';
  static const String auditDetailTitre = 'Détail de la ligne';
  static const String auditAvant = 'Avant';
  static const String auditApres = 'Après';
  static const String auditMotif = 'Motif';
  static const String auditAuteur = 'Auteur';
  static const String auditDate = 'Date';
  static const String auditAucuneLigne = 'Aucune ligne avec ces filtres.';
  static const String auditLectureSeule = 'Lecture seule — aucune action.';
  static const String auditChoisirFamille = 'Choisir une famille';
  static const String auditFamilleToutes = 'Toutes';
  static const String reglagesSauvegarde = 'Réglages et sauvegarde';
  static const String sessionDuJour = 'Session en cours';
  static const String soldeDeCaisse = 'Solde de caisse';
  static const String aideSoldeCaisse =
      'Solde = versements valides − décaissements valides.';
  static const String ecrituresAucune =
      'Aucun mouvement d’argent pour l’instant.';

  // --- N2 : encaisser (S13/S14, flux F1) ---
  static const String versement = 'Versement';
  static const String nouveauVersement = 'Nouveau versement';
  static const String choisirFamille = 'Choisir la famille';
  static const String recentes = 'Récentes';
  static const String enRetard = 'En retard';
  static const String aJour = 'à jour';
  static const String manqueLabel = 'manque';
  static const String payeur = 'Payeur';
  static const String sansMembrePayeur =
      'La famille n’a pas de membre actif : impossible de choisir un payeur.';
  static const String dateLabel = 'Date';
  static const String aujourdhui = "Aujourd’hui";
  static const String reference = 'Référence (facultatif)';
  static const String dateFutureRefusee =
      'La date du versement ne peut pas être dans le futur.';
  static const String alerteDoublon =
      'Un versement du même montant a déjà été enregistré aujourd’hui pour '
      'cette famille.';
  static const String ventilationTitre = 'Ventilation automatique';
  static const String creditLigne = 'Crédit';
  static const String toutEnCredit =
      'Aucun mois à payer : tout part en crédit.';
  static const String recu = 'Reçu';
  static const String nouveauVersementMemeFamille = 'Nouveau versement';
  static const String retourALaFamille = 'Retour à la famille';
  static String solder(String montant) => 'Solder $montant';
  static String unMois(String montant) => '1 mois $montant';
  static String enregistrerMontant(String montant) => 'Enregistrer $montant';
  static String recuNumero(int numero) => 'Reçu n° $numero';
  static String aLOuvertureDe(String mois) => 'imputé à l’ouverture de $mois';

  // --- F4 sortie : S18 décaissement, S15 détail, S16 refus (4.2/4.3) ------

  static const String nouveauDecaissement = 'Nouveau décaissement';
  static const String decaisser = 'Décaisser';
  static const String decaissement = 'Décaissement';
  static const String motifRembourseCredit = 'Rembourser le crédit';
  static const String motifRembourseCotisation = 'Rembourser une cotisation';
  static const String motifSecours = 'Secours';
  static const String motifEntraide = 'Entraide';
  static const String boutonTout = 'Tout';
  static const String beneficiaires = 'Bénéficiaires (facultatif)';
  static const String beneficiairesTous = 'Tous';
  static const String beneficiairesAucun = 'Aucun';
  static const String noteLabel = 'Note (facultatif)';
  static const String sansEffetCredit = 'Sans effet sur le crédit';
  static const String sessionLectureSeuleTitre = 'Session de rattachement';
  static const String sessionAucune = 'Aucune session ne couvre cette date';
  static const String choisirMoisRembourse = 'Mois à rembourser';
  static const String aucunMoisRemboursable =
      'Aucun mois payé à rembourser pour cette famille.';
  static const String simulationTitre = 'Simulation';
  static const String paye = 'payé';
  static const String plafond = 'Plafond';
  static const String ligneCreditAvant = 'Crédit avant';
  static const String ligneApresLiberation = 'Après libération';
  static const String ligneApresRemboursement = 'Après remboursement';
  static String apercuCredit(String avant, String apres) =>
      'Crédit $avant → $apres';
  static String bandeauArriere(String montant) =>
      'Arriéré : $montant. Cela n’empêche pas l’opération.';
  static String boutonDecaisser(String montant) => 'Décaisser $montant';
  static String decaissementEnregistre(String montant) =>
      'Décaissement de $montant enregistré.';

  static const String mouvementsCaisse = 'Mouvements de caisse';
  static const String aucunMouvement = 'Aucun mouvement pour cette famille.';

  // --- S17 — Caisse (toutes familles) ---------------------------------------

  static const String periodeCeMois = 'Ce mois';
  static const String periodeChoixSession = 'Session';
  static const String periodePersonnalisee = 'Personnalisée';
  static const String filtreTout = 'Tout';
  static const String filtreVersements = 'Versements';
  static const String filtreDecaissements = 'Décaissements';
  static const String exporterPeriodeCsv = 'Exporter la période (CSV)';
  static const String entreesPeriode = 'Entrées de la période';
  static const String sortiesPeriode = 'Sorties de la période';
  static const String aucuneEcriturePeriode =
      'Aucune écriture sur cette période avec ces filtres.';
  static String exportCsvFait(String nom) => 'Export CSV : $nom';
  static const String soldeOrigine = 'depuis l’origine';

  // --- S15 — détail d'une écriture -----------------------------------------

  static const String detailEcriture = 'Détail de l’écriture';
  static const String ecritureValide = 'Enregistrée';
  static const String ecritureAnnulee = 'Annulée';
  static const String encaissePar = 'Encaissé par';
  static const String traitePar = 'Traité par';
  static const String sessionLabel = 'Session';
  static const String remplaceEcriture = 'Remplace l’écriture';
  static const String remplaceePar = 'Remplacée par l’écriture';
  static const String annulerEtRessaisir = 'Annuler et ressaisir';
  static const String confirmerAnnulation = 'Confirmer l’annulation';
  static const String effetsCalcules = 'Effets calculés';
  static const String motifFacultatif = 'Motif (facultatif)';
  static String lettresDefaites(String montant) =>
      'Lettrages à défaire : $montant';
  static String moisTouche(String mois, String montant) =>
      '$mois perdra $montant';
  static String creditProjeteLigne(String avant, String apres) =>
      'Crédit : $avant → $apres';
  static String annuleAussiAjustement(String mois) =>
      'Annule aussi l’ajustement de $mois.';
  static const String ecritureAnnuleeConfirme = 'Écriture annulée.';

  // --- S16 — refus du solde négatif ----------------------------------------

  static const String refusSoldeTitre = 'Correction impossible pour le moment';
  static const String refusVersementsApresCorr = 'Versements après corr.';
  static const String refusImputations = 'Imputations';
  static const String refusRemboursements = 'Remboursements';
  static const String refusCreditObtenu = 'Crédit obtenu';
  static const String fermer = 'Fermer';
  static const String reversementReference =
      'reversement d’un remboursement indu';
  static String boutonReversement(String montant) =>
      'Enregistrer un reversement de $montant';

  // --- S13 mode correction (A3) --------------------------------------------

  static String bandeauCorrection(String date, String montant) =>
      'Correction du versement du $date ($montant)';
  static const String correctionEnregistree =
      'Versement corrigé : ancien annulé, nouveau enregistré.';

  // --- S26 — Réglages et sauvegarde (A25) -----------------------------------

  static const String operateurTitre = 'Opérateur';
  static const String roleGestionnaire = 'Gestionnaire';
  static const String roleOperateur = 'Opérateur';
  static const String connectePrefixe = 'Connecté :';
  static const String aucunConnecte = 'Aucun utilisateur connecté';
  static const String sauvegardeTitre = 'Sauvegarde';
  static const String exporterMaintenant = 'Exporter maintenant';
  static const String aucuneSauvegardeConnue =
      'Aucune sauvegarde connue — exportez aujourd’hui';
  static String sauvegardeIlYA(int jours) => 'Sauvegarde il y a $jours j';
  static const String rappelSauvegardeAncienne =
      'Plus d’une semaine sans sauvegarde : exportez à nouveau.';
  static const String restaurerSauvegarde = 'Restaurer une sauvegarde';
  static const String restaurerConfirmerTitre =
      'Remplace toutes les données actuelles';
  static const String restaurerConfirmerAvertissement =
      'Tout ce qui est sur ce téléphone sera remplacé par le fichier choisi. '
      'Cette opération n’est pas une écriture comptable : elle précède '
      'l’historique.';
  static const String restaurerConfirmerSaisie =
      'Tapez REMPLACER pour confirmer';
  static const String restaurerConfirmerBouton = 'Remplacer toutes les données';
  static const String restaurationTerminee =
      'Sauvegarde restaurée. Redémarrez l’application.';
  static const String restaurationImpossible =
      'Restauration impossible : choisissez un fichier .db exporté depuis '
      'l’app.';
  static const String exportFait = 'Sauvegarde exportée :';
  static const String partageTitre = 'Partager';
  static const String affichageTitre = 'Affichage';
  static const String themeSysteme = 'Système';
  static const String themeClair = 'Clair';
  static const String themeSombre = 'Sombre';
  static const String securiteTitre = 'Sécurité';
  static const String securiteSousTitrePin = 'Changer le PIN d’accès';
  static const String securiteNoteHonnete =
      'Le verrou gêne l’accès ; il ne chiffre pas les données. Un PIN oublié '
      'impose une réinstallation avec restauration de sauvegarde — aucune '
      'réinitialisation possible sans l’ancien PIN.';
  static const String blocTechnique = 'Technique';

  // --- S01 — Accueil complet (6.1) --------------------------------------------

  static const String aEncaisser = 'à encaisser';
  static String encaisseReste(String encaisse, String reste) =>
      'Encaissé $encaisse · Reste $reste';
  static String enRetardCompteur(int n) => '$enRetard ($n)';
  static const String toutVoir = 'Tout voir';
  static const String toutesFamillesAJour = 'Toutes les familles sont à jour.';
  static const String changementsProchainsTitre = 'Changements au 1ᵉʳ prochain';

  /// Mois passé en toutes lettres (`AppFormats.mois` du 1ᵉʳ du mois suivant).
  static String au1erProchain(String mois, int entrees, int sorties) =>
      'Au 1ᵉʳ $mois : +$entrees / −$sorties membres';
  static String projectionDu(String avant, String apres) => '$avant → $apres';
  static const String creditsSortiesTitre = 'Crédits en attente';
  static String creditsSortiesResume(int n, String somme) =>
      '$n famille(s) · $somme — familles sorties avec crédit';
  static const String sauvegardeAFaire = 'Sauvegarde à faire';
  static const String sauvegardeJamais = 'Sauvegarde jamais faite';
  static const String faire = 'Faire';
  static const String continuerReconduction = 'Continuer la reconduction';

  /// Libellés des chips de filtre S02 (6.5) : elles absorbent la puce-filtre
  /// 6.1 — `?etat=` pré-sélectionne la chip, plus de bandeau séparé.
  static const String filtreToutes = 'Toutes';
  static const String filtreAvecCredit = 'Avec crédit';
  static const String filtreSorties = 'Sorties';

  // --- S02 — Liste des familles conforme (6.5) --------------------------------

  /// Compteur de l'AppBar : population de la session, pas la liste filtrée.
  static String compteurFamilles(int n) => '$n familles';
  static String membresEtTarif(int n, String tarif) =>
      '$n ${n == 1 ? 'membre' : 'membres'} · $tarif/mois';
  static String reconduitePour(String libelle) => 'Reconduite pour $libelle';
  static const String triTooltip = 'Trier';
  static const String triNom = 'Nom (A → Z)';
  static const String triResteDuDecroissant = 'Reste dû décroissant';
  static const String aucuneFamilleVide = 'Aucune famille. Créer la première';
  static const String aucuneFamilleRecherche = 'Aucune famille ne correspond.';

  // --- S27 — Verrouillage (6.3) ----------------------------------------------

  static const String verrouTitre = 'Verrouillage';
  static const String verrouSaisiePin = 'Saisissez votre PIN';
  static const String verrouPosePin = 'Choisissez votre PIN';
  static const String verrouConfirmerPin = 'Confirmez le PIN';
  static const String verrouAidePose =
      'Premier lancement : ce PIN de 4 à 6 chiffres ouvrira désormais '
      'l’application. N’oubliez pas — sans lui, rien n’est récupérable.';
  static const String verrouDeverrouiller = 'Déverrouiller';
  static const String verrouConfirmerPose = 'Confirmer';
  static const String verrouBiometrie = 'Biométrie';
  static const String verrouBiometrieAide = 'Déverrouiller avec la biométrie';
  static const String verrouBiometrieRaison = 'Déverrouiller Cotisation';
  static const String verrouErreurBiometrie =
      'Biométrie refusée : saisissez votre PIN.';
  static const String verrouChangerPin = 'Changer le PIN';
  static const String verrouAncienPin = 'Ancien PIN';
  static const String verrouNouveauPin = 'Nouveau PIN';
  static const String verrouConfirmationDifferente =
      'Les deux PIN ne correspondent pas.';
  static const String verrouPinIdentique =
      'Le nouveau PIN doit être différent de l’ancien.';
  static const String verrouPinChange = 'PIN modifié.';
  static const String verrouDelai = 'Délai de verrouillage';
  static const String verrouDelaiImmediat = 'Immédiat';
  static const String verrouDelaiUneMinute = '1 minute';
  static const String verrouDelaiCinqMinutes = '5 minutes';
  static const String verrouDelaiJamais = 'Jamais';
  static const String versionApplication = 'Version de l’application';
  static const String dernierRattrapage = 'Dernier rattrapage d’ouverture';
  static const String aucunRattrapage = 'Aucun mois ouvert pour le moment';
  static String rattrapageDu(String date) => 'Mois ouverts le $date';

  // --- S20 — Sessions et tarif (6.4) ------------------------------------------

  static const String tarifParTete = 'Tarif par tête';
  static String tarifDepuis(String montant, String mois) =>
      '$montant depuis $mois';
  static const String changerTarif = 'Changer le tarif';
  static const String tarifEnCours = 'en cours';
  static String tarifHistoriqueLigne(
    String montant,
    String debut,
    String? fin,
  ) => '$montant · $debut → ${fin ?? tarifEnCours}';

  static String famillesInscrites(int n) => '$n familles inscrites';
  static String duMensuel(String montant) => 'Dû mensuel $montant';

  // Légende de la frise de mois (jamais la seule couleur pour distinguer).
  static const String friseOuvert = 'Ouvert';
  static const String friseAVenir = 'À venir';

  // --- S04 hub famille (6.5) : en-tête, frise famille, onglets, actions ------

  // En-tête à trois chiffres (valeurs lues, jamais ressaisies).
  static const String resteDu = 'Reste dû';
  static const String parMois = 'Par mois';
  static String cotisationSousTitre(int tetes, String tarif) =>
      '$tetes × $tarif';

  // États de la frise des mois d'une famille : chaque pastille porte son
  // texte ET une légende (la couleur ne porte jamais l'information seule).
  static const String friseEtatSolde = '✓ soldée';
  static const String friseEtatPartiel = 'partielle';
  static const String friseEtatEnAttente = '… en attente';
  static const String friseEtatAVenir = '┄ à venir';
  static const String friseEtatAnnule = '✗ annulée';

  // Bandeau des changements à venir (masqué sans mouvement de membres).
  static String bandeauChangementsFamille(
    String mois,
    String delta,
    String montant,
  ) => 'Au 1ᵉʳ $mois : $delta → $montant par mois';
  static String deltaMembres(int entrees, int sorties) {
    String tete(int n) => n == 1 ? 'membre' : 'membres';
    if (entrees > 0 && sorties > 0) {
      return '+$entrees / −$sorties ${tete(entrees + sorties)}';
    }
    if (entrees > 0) return '+$entrees ${tete(entrees)}';
    return '−$sorties ${tete(sorties)}';
  }

  // Barre d'actions fixe et menu ⋯.
  static const String boutonMembre = '+ Membre';
  static const String decaisserUnSecours = 'Décaisser un secours';
  static const String historiqueDeLaFamille = 'Historique de la famille';
  static const String rembourser = 'Rembourser';

  // Onglets de la fiche famille (hub S04).
  static const String ongletMois = 'Mois';
  static const String ongletMembres = 'Membres';
  static const String ongletTransactions = 'Transactions';
  static const String ongletAudit = 'Audit';

  /// État vide de l'onglet Audit de la fiche famille (le journal ne se corrige
  /// pas — lecture seule).
  static const String auditAucuneLigneFamille =
      'Aucun événement d’audit pour cette famille.';

  // Famille sortie (A7 : « Réactiver » n'existe pas, O3 non tranché).
  static String familleSortieLe(String date) => 'Famille sortie le $date';
  static const String familleSortie = 'Famille sortie';
  static String creditEnAttenteBandeau(String montant) =>
      'Crédit $montant en attente';

  // Onglet Mois : mois sans obligation (mois ouvert non facturé).
  static String moisOuvreLe(String mois) => 'Ouvre le 1ᵉʳ $mois';
  static String moisDuEtPaye(String du, String paye) => '$du · payé $paye';
  static String moisManque(String manque) => 'manque $manque';

  // --- S05/S06 fiche des mois d'une famille (6.5) -----------------------------

  // Ligne S05 : sous-titre « {dû net} · {effectif figé} membres » et montant
  // payé (mini-barre proportionnelle à côté).
  static String moisEffectif(String du, int effectif) =>
      '$du · $effectif ${effectif == 1 ? 'membre' : 'membres'}';
  static String moisPaye(String montant) => 'payé $montant';

  // Feuille S06 : trois chiffres, calcul (effectif et tarif figés),
  // ajustements, payé par, bouton correction (branché en S07).
  static const String s06DuNet = 'Dû net';
  static const String s06Paye = 'Payé';
  static const String s06Manque = 'Manque';
  static const String s06Calcul = 'Calcul';
  static const String s06Ajustements = 'Ajustements';
  static const String s06PayePar = 'Payé par';
  static String calculMois(int effectif, String tarif, String du) =>
      '$effectif × $tarif = $du';
  static const String voirRemboursement = 'voir le remboursement';
  static const String corrigerCeMois = 'Corriger ce mois';

  // --- S07 Corriger ou rembourser un mois (6.5) --------------------------------

  // En-tête : « Corriger février » + « Dû net 40 000 Ar · payé 40 000 Ar ».
  static String corrigerMoisTitre(String mois) => 'Corriger $mois';
  static String duNetPaye(String du, String paye) => 'Dû net $du · payé $paye';
  static const String montantARetirer = 'Montant à retirer';
  static const String motifTitre = 'Motif';
  static const String motifErreurEffectif = 'Erreur d’effectif';
  static const String motifErreurTarif = 'Erreur de tarif';
  static const String motifGesteCommercial = 'Geste commercial';
  static const String motifLibreLabel = 'Précisez le motif';
  static const String rembourserLArgent = 'Rembourser l’argent';

  // Aperçu interrupteur éteint (marbre) : une seule phrase, deux effets.
  static String apercuLiberation(
    String duAvant,
    String duApres,
    String excedent,
  ) =>
      'Dû net $duAvant → $duApres. Excédent libéré vers le crédit : $excedent.';
  static const String moisSerAnnule = 'Le mois sera annulé.';

  // SimulationCard (interrupteur allumé) : crédit lu + arithmétique d'affichage.
  static const String ligneCreditActuel = 'Crédit actuel';
  static const String ligneSortieCaisse = 'Sortie de caisse';

  // Garde-fous rendus : O6 (jamais à la hausse) et crédit après libération.
  static String montantDepasseDuNet(String duNet) =>
      'Le montant ne peut pas dépasser le dû net ($duNet) : on corrige '
      'uniquement à la baisse.';
  static String creditInsuffisantApresLiberation(String disponibles) =>
      'Crédit insuffisant après libération : $disponibles disponibles.';

  // Libellé du bouton (patron N2) et snacks de succès.
  static String corrigerBouton(String montant, {bool rembourser = false}) =>
      rembourser ? 'Corriger et rembourser $montant' : 'Corriger $montant';
  static const String moisCorrige = 'Mois corrigé.';
  static const String moisCorrigeRembourse = 'Mois corrigé et remboursé.';

  static String reconduitesResume(String libelle, int reconduites, int total) =>
      '$libelle · $reconduites / $total familles reconduites';
  static const String continuer = 'Continuer';

  static const String sessionsCloturees = 'Sessions clôturées';
  static const String detailSession = 'Détail de la session';

  // Récap de clôture (A22 : acte manuel, les valeurs viennent des lectures).
  static const String cloturerSessionTitre = 'Clôturer la session ?';
  static String clotureRecapMois(int n) => '$n mois ouverts';
  static String clotureRecapArriere(String total) => 'Arriéré total : $total';
  static String clotureRecapCredits(String total) => 'Crédits total : $total';

  // --- S22 — Changer le tarif (6.4) ------------------------------------------

  static const String apercuEffets = 'Aperçu des effets';
  static const String nouveauTarif = 'Nouveau tarif par tête';
  static const String moisCibleTitre = 'À partir de :';
  static const String moisCibleAucun =
      'Aucun mois à venir : tous les mois de la session sont déjà ouverts.';

  /// Mention fixe de la règle : un changement de tarif ne touche jamais un
  /// mois ouvert (la liste cible elle-même ne propose que des mois à venir).
  static const String moisOuvertsNonModifies =
      'Les mois déjà ouverts ne sont pas modifiés.';

  /// Ligne d'aperçu : « Tarif 16 000 → 20 000 Ar à partir de décembre 2026 :
  /// +4 000 Ar × 5 membres = +20 000 Ar par mois ». Arithmétique pure
  /// d'affichage — aucune dette n'est touchée avant l'application.
  static String impactTarif(
    String ancien,
    String nouveau,
    String mois,
    String ecart,
    int effectif,
    String impact,
  ) =>
      'Tarif $ancien → $nouveau Ar à partir de $mois : '
      '$ecart × $effectif membres = $impact par mois';

  static String tarifAppliquer(String mois) => 'Appliquer à partir de $mois';
  static String tarifApplique(String mois) =>
      'Tarif appliqué à partir de $mois';

  // --- S23 — Assistant de reconduction (6.4) ----------------------------------

  static const String etapeSession = 'Session';
  static const String etapeFamilles = 'Familles';
  static const String etapeRecap = 'Récap';
  static const String suivant = 'Suivant';
  static const String precedent = 'Précédent';
  static const String toutCocher = 'Tout cocher';
  static const String toutDecocher = 'Tout décocher';

  /// Repères par famille dans la liste S23 (lectures de solde existantes).
  static String repereArriere(String montant) => 'arriéré $montant';
  static String repereCredit(String montant) => 'crédit $montant';

  static const String ajouterMembrePlus = '+ Ajouter';

  /// Ruling contrôleur 6.4 : le moteur attache l'adhésion membre à la session
  /// **courante** de la famille, pas au brouillon — l'ajout reste dans la fiche.
  static const String membreAjoutBrouillonInterdit =
      'L\'ajout d\'un membre se fait dans la fiche de la famille, une fois la '
      'session ouverte.';

  static const String validerLaSession = 'Valider la session';
  static String recapFamillesReconduites(int n) => '$n familles reconduites';
  static String recapEffectifTotal(int n) => 'Effectif total : $n';
  static String recapDuEstime(String montant) => 'Dû mensuel estimé : $montant';
  static String recapArrieresReportes(String montant) =>
      'Arriérés reportés : $montant';
  static String recapCreditsReportes(String montant) =>
      'Crédits reportés : $montant';

  // --- Polissage 6.4 : ImpactPreview S03/S09/S10/S12 + boutons-résultat -------

  /// Aperçu S03 (6.6, but 4/D1) : le premier mois **facturé**, calculé par la
  /// règle 7 — plus « effet le 1ᵉʳ du mois prochain » peint à la date du jour.
  static String premiereFactureLe(DateTime mois) =>
      'Première facture : ${AppFormats.mois(mois)}';

  /// Aperçu S03 : « Première facture : avril · 3 × 10 = 30 Ar par mois ».
  /// Le mois est celui de la règle 7 (autorité du moteur) ; le total est
  /// têtes × tarif courant — arithmétique pure d'affichage, aucune dette.
  static String impactCreationFamille(
    String premiereFacture,
    int tetes,
    String tarif,
    String total,
  ) => '$premiereFacture · $tetes × $tarif = $total par mois';

  /// 6.7 T4 (E5) : la carte rattrapage lit l'aperçu du moteur — jamais une
  /// estimation peinte par l'écran.
  static String rattrapageApercu(
    int nbMois,
    String premier,
    String dernier,
    String montant,
  ) =>
      'Cette famille devra rattraper $nbMois mois ($premier–$dernier), '
      'total $montant — le crédit existant s\'imputera automatiquement.';

  /// 6.7 T7 : la saisie manuelle « jj/MM/aaaa » remplace (jamais append) ;
  /// une date invalide bloque l'action et nomme sa cause.
  static const String erreurDateInvalide =
      'Date invalide : format attendu jj/MM/aaaa, ex. 01/07/2025.';

  /// 6.7 T4 : hint du champ date (format jour/mois/année, jamais de date
  /// absolue inventée).
  static const String hintDateEntree = 'Ex : 01/07/2025';

  /// Aperçu S09 ajouter (README : « Effet le 1er avril. Cotisation :
  /// 30 → 40 Ar. ») — mois d'effet choisi par le moteur (règles 5 et 7).
  static String impactAjoutMembre(
    String dateEffet,
    String avant,
    String apres,
  ) => 'Effet le $dateEffet. Cotisation : $avant → $apres Ar.';

  /// Aperçu S09 retirer (README : « Compte encore pour mars. Effet le
  /// 1er avril : 40 → 30 Ar. »).
  static String impactRetraitMembre(
    String moisCourant,
    String dateEffet,
    String avant,
    String apres,
  ) =>
      'Compte encore pour $moisCourant. '
      'Effet le $dateEffet : $avant → $apres Ar.';

  /// Cas du dernier membre (README S09) : le retrait résilie la famille.
  static const String impactDernierMembre =
      'Dernier membre : la famille sera résiliée.';

  /// Conséquences S12 (README) calculées en direct depuis les lectures.
  static String sortieDernierMoisDu(String mois) =>
      '$mois (le mois de résiliation est dû en entier)';
  static String sortieArrieres(String total) =>
      'Arriérés : $total — à recouvrer.';
  static String sortieCredit(String total) =>
      'Crédit $total — restera en attente, remboursable plus tard.';
  static const String sortieSansSolde =
      'Aucun arriéré ni crédit : rien à reporter après la sortie.';

  // --- S11/S12 (6.5 T6) : ledger signé et trois cartes ----------------------

  /// Carte 2 de S12 : nombre de mois en retard LUS + manque lu, à recouvrer.
  static String sortieArrieresMois(int mois, String total) =>
      '$mois mois, $total — à recouvrer';
  static const String sortieAucunArriere = 'Aucun arriéré';
  static const String sortieAucunCredit = 'Aucun crédit en attente';
  static const String sortieAucunMoisFacture =
      'Aucun mois facturé pour l’instant';
  static const String titreDernierMoisDu = 'Dernier mois dû';
  static const String titreArrieres = 'Arriérés';

  /// Bouton tonal d'alerte de S12 + récap du ConfirmSheet.
  static const String resilierLaFamille = 'Résilier la famille';

  /// Soudure T5 : le moteur a déjà soldé la famille (transfert qui la vide) —
  /// la feuille figée rend l'acquis, son bouton n'écrit rien.
  static const String resiliationDejaSoldee =
      'La famille est sortie depuis le transfert : rien à réécrire, les '
      'conséquences sont figées.';
  static const String enregistrerResiliation = 'Enregistrer la résiliation';

  /// I1 (revue 6.5) : le rôle de la date S12 est expliqué sous le champ — la
  /// clôture est immédiate, la date ne recule rien, elle estime les
  /// conséquences (dernier mois dû, arriérés, crédit).
  static const String resiliationDateExplication =
      'La clôture prend effet dès aujourd’hui ; cette date estime seulement '
      'les conséquences ci-dessous.';

  /// Motifs de résiliation S12 (chips — informationnels, la sortie du moteur
  /// reste tracée sous son motif §4.6).
  static const String motifResiliationDepart = 'Départ';
  static const String motifResiliationMenage = 'Déménagement';
  static const String motifResiliationDeces = 'Décès';
  static const String motifResiliationFinancier = 'Difficultés financières';

  /// S11 — mention du lien C1 : l'écriture affichée a été ressaisie en
  /// remplacement d'une écriture annulée (date de l'originale, lue).
  static String remplaceVersementDu(String date) =>
      'remplace le versement du $date';
  static String remplaceDecaissementDu(String date) =>
      'remplace le décaissement du $date';

  /// Boutons-résultat (patron N2 là où aucun montant n'est saisi : le geste
  /// engage une personne, le libellé la reprend — comme « Transférer Jean
  /// vers G » de la spec S10).
  static String ajouterMembreNom(String nom) => 'Ajouter $nom';
  static String retirerMembreNom(String nom) => 'Retirer $nom';

  /// S03 : libellé final de la spec (« Créer la famille »). Pas de montant
  /// engagé à ce geste — l'effectif est déjà rendu dans l'aperçu et les
  /// chips, le libellé reste stable (décision consignée au rapport 6.4 T7).
  static const String creerLaFamille = 'Créer la famille';

  // --- S08/S09/S10 membres conformes (6.5 T5) --------------------------------

  /// En-tête S08 : « Effectif actuel 3 · au 1ᵉʳ avril 2026 → 4 » — effectif
  /// actuel lu + effectif projeté au 1ᵉʳ du prochain mois non ouvert (masqué
  /// sans changement, même source que le bandeau S04).
  static String effectifEnTeteS08(int actuel, String mois, int projete) =>
      'Effectif actuel $actuel · au 1ᵉʳ $mois → $projete';

  /// Ligne de membre S08 : « depuis janvier 2026 » (date d'effet lue).
  static String depuisLe(String moisAnnee) => 'depuis $moisAnnee';

  /// Chips d'événement S08 (marbre) : verte à l'arrivée, ambre au départ,
  /// toutes deux au 1ᵉʳ du mois d'effet.
  static String chipMembreArrive(DateTime d) =>
      'arrive le 1ᵉʳ ${AppFormats.moisSansAnnee(d)}';
  static String chipMembreQuitte(DateTime d) =>
      'quitte le 1ᵉʳ ${AppFormats.moisSansAnnee(d)}';

  /// Section repliée S08 : « Anciens membres » (nom, période, motif de départ).
  static const String anciensMembres = 'Anciens membres';
  static String periodeDeAMois(String moisDebut, String moisFin) =>
      'de $moisDebut à $moisFin';

  /// Menu de ligne S08 : la fiche personne (S24) est accessible du membre.
  static const String modifierLaPersonne = 'Modifier la personne';

  /// S09 ajouter : la personne appartient déjà à une autre famille (règle 10
  /// — l'ajout échouerait ; le transfert est le bon geste).
  static String membreDejaDansFamille(String famille) =>
      'Cette personne est déjà membre de la famille $famille. '
      'Proposez un transfert plutôt qu\'un ajout.';
  static const String proposerTransfert = 'Proposer un transfert';

  /// S09 événement tardif (marbre) : « Effet le 1ᵉʳ mai (avril est déjà
  /// ouvert) » — le mois d'effet normal est ouvert, la régularisation se fit
  /// par S07 (lien « Corriger {mois ouvert} »).
  static String impactAjoutMembreTardif(
    String dateEffet,
    String moisOuvert,
    String avant,
    String apres,
  ) =>
      'Effet le $dateEffet ($moisOuvert est déjà ouvert). '
      'Cotisation : $avant → $apres Ar.';

  /// S09 retirer la dernière tête : le bouton mène à la résiliation (A9 —
  /// la bascule engagée en 6.4, livrée ici).
  static const String continuerVersResiliation =
      'Continuer vers la résiliation';

  /// S10 : double aperçu F/G (une ligne par famille) + mention fixe (D15).
  static String apercuTransfertFamille(
    String famille,
    String avant,
    String apres,
    String mois,
  ) => 'Famille $famille : $avant → $apres Ar au 1ᵉʳ $mois';
  static const String mentionTransfertSansArgent =
      'Aucun mouvement d\'argent. Le crédit reste dans chaque famille.';
  static String transfertTitre(String nom) => 'Transférer $nom';
  static String transfererNomVers(String nom, String vers) =>
      'Transférer $nom vers $vers';

  /// S10 dernière tête de F : bandeau + case « Résilier F » cochée par défaut.
  static String bandeauPlusDeMembre(String famille) =>
      '$famille n\'aura plus de membre';
  static String resilierFamilleNom(String famille) => 'Résilier $famille';

  // --- D36 (tranchée 20/12) : interrupteur d'inscription S03 -------------------

  static const String inscrireSessionActive = 'Inscrire à la session active';
  static const String explicationHorsSession =
      'Une famille hors session réintègre par la reconduction.';

  // --- 6.6 T4 (R2/R6) : familles hors session + feuille « Inscrire à la
  // session » ----------------------------------------------------------------

  /// Puce S02 : compteur visible UNIQUEMENT quand la liste est non vide —
  /// jamais de compteur muet (le péché originel combattu par R2).
  static String horsSessionCompteur(int n) => 'Hors session ($n)';

  /// Menu ⋯ de la fiche + titre de la feuille d'inscription.
  static const String inscrireASession = 'Inscrire à la session';

  /// Feuille : session cible (active uniquement, D4bis) + dates bornées.
  static String inscrireSessionCible(String libelle) =>
      'Session visée : $libelle';
  static String inscrireSessionDates(String debut, String fin) =>
      'Du $debut au $fin';

  /// Garde D2 : la feuille explique POURQUOI aucune inscription n'est
  /// possible — session clôturée (la reconduction est le chemin) ou aucune
  /// session active. L'inscription hors session (D36) reste le geste prévu.
  static String inscrireSessionClotureeExplication(String libelle) =>
      'La session $libelle est clôturée — inscrivez la famille lors de la '
      'reconduction.';
  static const String inscrireAucuneSessionExplication =
      'Aucune session active ne peut accueillir la famille — inscrivez-la '
      'hors session, elle réintègrera par la reconduction.';

  /// SnackBar de succès après l'écriture du moteur.
  static const String familleInscriteSession = 'Famille inscrite à la session.';

  // Lot 6.7 T13 — créer ne fait que créer ; l'adhésion à la session est
  // l'étape suivante, et une famille peut tenir plusieurs sessions (en cours
  // et à venir).
  static const String autresSessions = 'Autres sessions';

  /// T13 — chip de la ligne « Autres sessions » pour une session qui n'a pas
  /// encore commencé (le geste du jour y naît planifié).
  static const String sessionAVenir = 'à venir';
  static const String inscrireSansSession =
      'Aucune session : rien à proposer. La famille reste hors session.';

  // Lot 6.7 T12 — quitter la session (hors session, dettes gardées).
  static const String quitterLaSession = 'Quitter la session';
  static String quitterSessionCible(String libelle) =>
      'La famille quitte la session $libelle.';
  static const String quitterSessionEcheances =
      'Les mois déjà dus restent dus ; les échéances futures ne naîtront '
      'jamais. Les membres restent dans la famille.';
  static const String familleQuitteSession = 'Famille sortie de la session.';
  static const String dateSortie = 'Date de sortie';
  static const String boutonQuitterConfirmer = 'Quitter la session';

  // Lot 6.7 T11 — réintégrer une famille sortie (mêmes personnes).
  static const String reintegrerLaFamille = 'Réintégrer la famille';
  static String reintegrerSessionCible(String libelle) =>
      'La famille retrouve la session $libelle.';
  static const String reintegrerMembresInchanges =
      'Les mêmes personnes repartent : aucune personne ajoutée.';
  static const String dateReintegration = 'Date de réintégration';
  static const String familleReintegree = 'Famille réintégrée dans la session.';
  static const String boutonReintegrerConfirmer = 'Réintégrer';

  // --- 6.6 T5 (R3, D4ter) : « Encaisser » sur le détail du mois ---------------

  /// Action d'en-tête du détail du mois : ouvre la liste des familles qui
  /// doivent ce mois (aucune saisie directe depuis l'en-tête).
  static const String encaisser = 'Encaisser';

  /// Titre de la feuille : les redevables du mois, nom + reste dû.
  static String famillesQuiDoivent(String mois) => 'Familles qui doivent $mois';

  /// Jamais de liste vide muette : le mois entièrement encaissé se dit.
  static String toutEstEncaisse(String mois) => 'Tout est encaissé pour $mois';

  // --- S28 (D37/D38) : tableau de contrôle de l'échéancier de session ----------

  /// Vocabulaire unique des statuts d'échéance (règle 32) : légende, rubans et
  /// groupes de la feuille, un seul jeu pour tous les écrans.
  static const String statutEcheanceAVenir = 'À venir';
  static const String statutEcheanceEnAttente = 'En attente';
  static const String statutEcheancePartiel = 'Partiel';
  static const String statutEcheanceSolde = 'Soldé';
  static const String statutEcheanceRecouvrement = 'En recouvrement';
  static const String statutEcheanceAnnulee = 'Annulée';

  // Ligne de mois : les trois montants lus puis les stats familles/têtes.
  static String prevuEcheance(String montant) => 'Prévu $montant';
  static String percuEcheance(String montant) => 'Perçu $montant';
  static String reliquatEcheance(String montant) => 'Reliquat $montant';
  static String tetesFactureesEcheance(int n) =>
      '$n tête${n > 1 ? 's' : ''} facturée${n > 1 ? 's' : ''}';
  static String famillesEcheance(
    int facturees,
    int soldees,
    int partielles,
    int attente,
    int recouvrement,
  ) =>
      '$facturees facturées · $soldees soldées · $partielles partielles · '
      '$attente en attente · $recouvrement en recouvrement';

  /// Titre de la feuille de détail d'une échéance ouverte.
  static String detailEcheance(String mois) => 'Échéance $mois';

  // --- Retour terrain 30/12 bis — accueil + sessions ----------------------------

  /// Carte session : la session active dont la date_fin est passée doit être
  /// clôturée — l'écran le dit, l'automate ne le fait pas (D35).
  static String sessionTermeeDepuis(String date) =>
      'Session terminée depuis le $date — à clôturer';

  /// En-tête « vue d'ensemble » de la carte Mois de la session.
  static const String vueEnsembleSession = 'Vue d\'ensemble';
  static String totalDuEcheancier(String montant) => 'Total dû $montant';
  static String totalPercuEcheancier(String montant) => 'Total perçu $montant';
  static String totalRecouvrementEcheancier(String montant) =>
      'Total en recouvrement $montant';

  // --- Retour terrain R12 — fiche famille (règles 38-39, D43/D44) -----------

  /// Retour explicite de la fiche vers la liste des familles.
  static const String retourFamilles = 'Familles';

  /// Feuille de retrait (règle 39) : la sortie se date et se note.
  static const String dateRetrait = 'Date de départ du membre';
  static const String dateTransfert = 'Date du transfert';
  static String erreurDateAvantEntree(String borne) =>
      'Antérieure à l\'entrée du membre ($borne).';
  static const String erreurDateApresAujourdhui =
      'Choisissez aujourd\'hui ou une date passée.';
  static String erreurEntreeHorsFenetre(String debut, String fin) =>
      'Hors de la fenêtre de la session (du $debut au $fin).';
  static String effetRetraitJusquAu(String mois) =>
      'Le membre compte jusqu\'à $mois, plus après.';

  /// Feuille de transfert (règle 39) : destination choisie dans la feuille,
  ///seules les familles déjà nées à la date du geste sont proposées.
  static String famillePasEncoreNee(String date) =>
      'N\'existe pas encore le $date.';
}

/// Miroir UI des statuts de famille (même logique que StatutSessionUi).
enum StatutFamilleUi { active, sortie }

/// Miroir UI des statuts de session (couche présentation, pas d'import
/// domaine ici : les textes sont tout en bas de la pyramide UI).
enum StatutSessionUi { brouillon, active, cloturee }
