import '../models/adhesion_cotisation.dart';
import '../models/adhesion_famille.dart';
import '../models/famille.dart';
import '../models/journal_audit.dart';
import '../models/personne.dart';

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

  Future<int> insererAdhesionCotisation(AdhesionCotisation adhesion);
  Future<void> majAdhesionCotisation(AdhesionCotisation adhesion);
  Future<AdhesionCotisation?> adhesionActive(int familleId);
  Future<List<AdhesionCotisation>> adhesionsDeFamille(int familleId);

  /// Adhésions `planifiee` d'une session (bascule d'ouverture, 2.3/3.1).
  Future<List<AdhesionCotisation>> adhesionsPlanifieesDeSession(int sessionId);

  Future<int> insererAdhesionFamille(AdhesionFamille adhesion);
  Future<void> majAdhesionFamille(AdhesionFamille adhesion);
  Future<AdhesionFamille?> adhesionFamilleParId(int id);
  Future<List<AdhesionFamille>> membresDeFamille(int familleId);

  /// Requêtes : flux réactif de toutes les adhésions (passées et en cours)
  /// d'une famille.
  Stream<List<AdhesionFamille>> watchMembresDeFamille(int familleId);

  Stream<List<AdhesionCotisation>> watchAdhesionsDeSession(int sessionId);

  /// Le membre [personneId] a-t-il déjà une adhésion famille en cours ?
  /// (règle 10 : une seule famille à la fois)
  Future<AdhesionFamille?> adhesionFamilleEnCours(int personneId);

  /// Exécute [action] dans une transaction : tout ou rien.
  Future<T> transaction<T>(Future<T> Function() action);
}
