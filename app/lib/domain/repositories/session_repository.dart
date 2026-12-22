import '../models/session.dart';
import '../models/session_mois.dart';

/// Port de persistance des sessions (DDD : le domaine définit, le data implémente).
abstract interface class SessionRepository {
  Future<int> inserer(Session session);
  Future<void> maj(Session session);
  Future<Session?> parId(int id);

  /// Sessions **non brouillon** dont la période [debut, fin] recoupe la période donnée.
  Future<List<Session>> chevauchant(
    DateTime debut,
    DateTime fin, {
    int? excludeId,
  });

  /// Règle l'échéancier d'un **brouillon** : met à jour/insère les séquences
  /// 1..nbMois, supprime les surplus (autorisé tant que la session est brouillon).
  Future<void> syncEcheancier(int sessionId, DateTime dateDebut, int nbMois);

  Future<List<SessionMois>> moisDe(int sessionId);
  Stream<List<SessionMois>> watchMoisDe(int sessionId);

  /// Persistance d'un mois (ouverture : statut `ouvert` + `ouvert_le`, tâche 3.1).
  Future<void> majMois(SessionMois mois);

  Future<List<Session>> tout();

  /// Mois **non ouverts** des sessions actives dont le 1er est atteint :
  /// la file d'attente que l'écran « Ouvrir le mois » présente (3.2).
  Stream<List<SessionMois>> watchMoisEnRetard();

  /// Flux réactif de toutes les sessions (début croissant).
  Stream<List<Session>> watchTout();

  /// Adhésions rattachées à la session — garde de la suppression de brouillon.
  Future<int> nbAdhesionsDe(int sessionId);

  /// Regroupe les écritures liées d'une même commande en une transaction
  /// (engagement M2, 6.5 : données + ligne d'audit insécables — même port que
  /// Famille/Encaissement/Decaissement/Ajustement, même base partagée).
  Future<T> transaction<T>(Future<T> Function() action);

  /// Suppression **physique** d'un brouillon : échéancier + barème + session,
  /// en une transaction. Exception D19 justifiée : un brouillon n'a aucune
  /// valeur fiscale ; les triggers interdisent la suppression d'une session
  /// validée (et, par FK `restrict`, d'une session déjà utilisée).
  Future<void> supprimerBrouillon(int sessionId);
}
