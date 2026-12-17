import '../errors.dart';
import '../models/session.dart';
import '../models/session_mois.dart';
import '../repositories/session_repository.dart';
import '../values/date_effects.dart';
import '../values/statuts.dart';

/// Tâche 1.1 — Cycle de vie d'une session (règles 1 & 3, §4.1).
///
/// Commands CQRS : chacune charge l'agrégat, applique les invariants du
/// domaine (usines `Session`), vérifie les règles transverses (chevauchement)
/// puis persiste. Les erreurs sont typées (`DomainError`) pour l'UI.
class SessionService {
  SessionService(this._sessions);

  final SessionRepository _sessions;

  /// `CreateSession` → brouillon + échéancier généré (séquences 1..nbMois).
  Future<Session> creerSession({
    required String libelle,
    required DateTime dateDebut,
    required DateTime dateFin,
    required int nbMois,
  }) async {
    final session = Session.brouillon(
      libelle: libelle,
      dateDebut: dateDebut,
      dateFin: dateFin,
      nbMois: nbMois,
    );
    final id = await _sessions.inserer(session);
    await _sessions.syncEcheancier(id, dateDebut, nbMois);
    return session.copyWith(id: id);
  }

  /// `UpdateSessionDraft` — autorisé **uniquement** en brouillon (règle 1).
  /// Si les dates changent, l'échéancier est recalé (upsert + surplus supprimés).
  Future<Session> modifierBrouillon(
    int id, {
    String? libelle,
    DateTime? dateDebut,
    DateTime? dateFin,
    int? nbMois,
  }) async {
    final courante = await _parIdOuErreur(id);
    final maj = courante.modifierBrouillon(
      libelle: libelle,
      dateDebut: dateDebut,
      dateFin: dateFin,
      nbMois: nbMois,
    );
    await _sessions.maj(maj);
    final datesChangees =
        courante.dateDebut != maj.dateDebut || courante.nbMois != maj.nbMois;
    if (datesChangees) {
      await _sessions.syncEcheancier(id, maj.dateDebut, maj.nbMois);
    }
    return maj;
  }

  /// `ValidateSession` : brouillon → active, dates figées.
  /// Chevauchement refusé ici (commande) — la base a sa propre garde (règle 3).
  Future<Session> validerSession(int id) async {
    final courante = await _parIdOuErreur(id);
    final validee = courante.valider();

    final conflits = await _sessions.chevauchant(
      validee.dateDebut,
      validee.dateFin,
      excludeId: id,
    );
    if (conflits.isNotEmpty) {
      throw OverlapError(
        'La session chevauche « ${conflits.first.libelle} » '
        '(${conflits.first.dateDebut.day}/${conflits.first.dateDebut.month} '
        '→ ${conflits.first.dateFin.day}/${conflits.first.dateFin.month}).',
      );
    }

    await _sessions.maj(validee);
    return validee;
  }

  /// `CloseSession` : active → cloturee. Idempotent — consommé par
  /// l'automate de la tâche 3.1 à la date de fin, et invocable manuellement.
  Future<Session?> cloturerSession(int id) async {
    final courante = await _parIdOuErreur(id);
    if (courante.statut == StatutSession.cloturee) {
      return courante; // idempotent
    }
    final cloturee = courante.cloturer();
    await _sessions.maj(cloturee);
    return cloturee;
  }

  /// Clôtures automatiques dues : toutes les actives dont `dateFin` est passée.
  Future<List<Session>> cloturerSessionsEchues(DateTime maintenant) async {
    final closes = <Session>[];
    for (final s in await _sessions.tout()) {
      if (s.statut == StatutSession.active &&
          dateOnly(s.dateFin).isBefore(dateOnly(maintenant))) {
        closes.add((await cloturerSession(s.id!))!);
      }
    }
    return closes;
  }

  Future<List<SessionMois>> echeancier(int sessionId) =>
      _sessions.moisDe(sessionId);

  Stream<List<Session>> watchSessions() => _sessions.watchTout();

  Future<Session> _parIdOuErreur(int id) async {
    final s = await _sessions.parId(id);
    if (s == null) {
      throw ValidationError('Session introuvable (id: $id).');
    }
    return s;
  }

  /// Garde transverse réutilisable (ex : écran de création qui prévient tôt).
  Future<void> verifierChevauchement(DateTime debut, DateTime fin) async {
    final premier = premierDuMois(debut);
    final conflits = await _sessions.chevauchant(premier, fin);
    if (conflits.isNotEmpty) {
      throw OverlapError(
        'Période déjà couverte par « ${conflits.first.libelle} ».',
      );
    }
  }
}
