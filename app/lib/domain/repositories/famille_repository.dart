import '../models/adhesion_cotisation.dart';
import '../models/adhesion_famille.dart';
import '../models/famille.dart';
import '../models/journal_audit.dart';
import '../models/obligation_mensuelle.dart';
import '../models/personne.dart';
import '../models/session_mois.dart';

/// Port de persistance de l'annuaire (Familles, Personnes, adhésions).
///
/// Le `comme(...)` pose l'identité de l'opérateur local pour la traçabilité
/// (règle 31) ; la tâche 5.2 le branchera sur l'identité réelle (O1).
abstract interface class FamilleRepository {
  Future<void> journaliser(JournalAudit audit);

  Future<int> insererFamille(Famille famille);
  Future<void> majFamille(Famille famille);
  Future<Famille?> familleParId(int id);

  Future<int> insererPersonne(Personne personne);
  Future<void> majPersonne(Personne personne);
  Future<Personne?> personneParId(int id);
  Future<List<Personne>> rechercherPersonnes(String terme);

  /// Saisie directe des coordonnées (S24) : écriture brute, non tracée ici —
  /// c'est le service qui journalise (règle 31).
  Future<void> majCoordonnees(int personneId, String? coordonnees);

  Future<int> insererAdhesionCotisation(AdhesionCotisation adhesion);
  Future<void> majAdhesionCotisation(AdhesionCotisation adhesion);
  Future<AdhesionCotisation?> adhesionActive(int familleId);
  Future<List<AdhesionCotisation>> adhesionsDeFamille(int familleId);

  /// Adhésions `planifiee` d'une session (bascule d'ouverture, 2.3/3.1).
  Future<List<AdhesionCotisation>> adhesionsPlanifieesDeSession(int sessionId);

  /// Décoche S23 : supprime l'adhésion cotisation `planifiee` de cette famille
  /// pour cette session. `false` si aucune n'existe — le port ne décide pas,
  /// c'est le service qui qualifie le refus et trace (règle 31).
  Future<bool> supprimerPlanifiee(int familleId, int sessionId);

  /// Adhésions `planifiee` de toutes les sessions (automate 3.1).
  Future<List<AdhesionCotisation>> adhesionsPlanifieesDeToutesSessions();

  /// Adhésions dont la période d'effet couvre le mois [premierDuMois]
  /// (règle 12 : début inclus, fin exclusive) — l'automate de facturation 3.1.
  Future<List<AdhesionCotisation>> adhesionsCouvrantMois(
    DateTime premierDuMois,
  );

  /// Le mois est-il déjà `ouvert` ? — lecture directe de l'**état persisté**,
  /// garde d'idempotence de l'automate (3.1) : deux exécutions = un seul effet.
  Future<bool> moisEstOuvert(int sessionMoisId);

  Future<int> insererAdhesionFamille(AdhesionFamille adhesion);
  Future<void> majAdhesionFamille(AdhesionFamille adhesion);
  Future<AdhesionFamille?> adhesionFamilleParId(int id);
  Future<List<AdhesionFamille>> membresDeFamille(int familleId);

  /// Requêtes : flux réactif de toutes les adhésions (passées et en cours)
  /// d'une famille.
  Stream<List<AdhesionFamille>> watchMembresDeFamille(int familleId);

  /// Mêmes adhésions, appariées à leur personne : le JOIN se fait en SQL.
  /// (Un `asyncMap` côté présentation peut se mettre en pause à la
  /// démontage de l'écran et ne jamais reprendre — la jointure SQL, elle,
  /// se met en pause et reprend proprement.)
  Stream<List<(AdhesionFamille, Personne)>> watchMembresDeFamilleAvecNom(
    int familleId,
  );

  Stream<List<AdhesionCotisation>> watchAdhesionsDeSession(int sessionId);

  /// Familles `active` **sans** adhésion cotisation ouverte (`fin_effet IS
  /// NULL`) — les familles « hors session » (6.6, R2). État global : aucune
  /// session en paramètre, une famille hors session ne disparaît plus.
  Stream<List<Famille>> watchFamillesHorsSession();

  /// Le membre [personneId] a-t-il déjà une adhésion famille en cours ?
  /// (règle 10 : une seule famille à la fois)
  Future<AdhesionFamille?> adhesionFamilleEnCours(int personneId);

  /// Fiche S24 : toutes les adhésions famille de la personne, toutes périodes
  /// confondues (closes incluses, avec `motifFin`), triées par `debutEffet`
  /// croissant — la succession des familles telles qu'elle a été vécue.
  Future<List<AdhesionFamille>> adhesionsSuccessivesDePersonne(int personneId);

  /// Famille actuelle de la personne (fiche S24) : celle dont la période
  /// d'effet couvre [maintenant] (début inclus, fin exclusive — règle 12).
  /// `null` = sans famille. L'horodatage est injecté : la donnée ne lit
  /// jamais l'heure seule.
  Future<Famille?> familleActuelleDePersonne(
    int personneId,
    DateTime maintenant,
  );

  /// Exécute [action] dans une transaction : tout ou rien.
  Future<T> transaction<T>(Future<T> Function() action);

  /// Ouverture de mois (3.1) : transaction **interne** — la base est ouverte en
  /// mode `READ UNCOMMITTED` (cf. database.dart), les transactions imbriquées
  /// drift y sont interdites. L'automate passe donc par cette méthode, qui
  /// écrit les obligations **et** l'ouverture du mois dans **une seule**
  /// transaction (tout ou rien, par mois).
  Future<void> ouvrirMois({
    required SessionMois mois,
    required List<ObligationMensuelle> obligations,
    required DateTime ouvertLe,
  });
}
