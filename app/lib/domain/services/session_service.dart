import '../errors.dart';
import '../models/bareme.dart';
import '../models/session.dart';
import '../models/session_mois.dart';
import '../repositories/bareme_repository.dart';
import '../repositories/session_repository.dart';
import 'auth/authorisateur.dart';
import 'auth/garde_role.dart';
import '../values/date_effects.dart';
import '../values/montant.dart';
import '../values/statuts.dart';

/// Tâche 1.1 — Cycle de vie d'une session (règles 1 & 3, §4.1).
///
/// Commands CQRS : chacune charge l'agrégat, applique les invariants du
/// domaine (usines `Session`), vérifie les règles transverses (chevauchement)
/// puis persiste. Les erreurs sont typées (`DomainError`) pour l'UI.
///
/// Le barème est le **prérequis du démarrage** : aucune session ne devient
/// active sans montant de cotisation (la saisie vit dans le formulaire
/// session ; valeur identique à l'existant → on reprend l'existant).
class SessionService {
  SessionService(
    this._sessions, {
    required BaremeRepository baremes,
    Authorisateur? auteurs,
  }) : _baremes = baremes,
       _auteurs = auteurs;

  final SessionRepository _sessions;
  final BaremeRepository _baremes;

  /// Garde de rôle (5.2) : absente = non gardé (tests du moteur pur).
  final Authorisateur? _auteurs;

  /// `CreateSession` → brouillon + échéancier généré (séquences 1..nbMois).
  Future<Session> creerSession({
    required String libelle,
    required DateTime dateDebut,
    required DateTime dateFin,
    required int nbMois,
    Montant? montantBareme,
  }) async {
    final session = Session.brouillon(
      libelle: libelle,
      dateDebut: dateDebut,
      dateFin: dateFin,
      nbMois: nbMois,
    );
    final id = await _sessions.inserer(session);
    await _sessions.syncEcheancier(id, dateDebut, nbMois);
    if (montantBareme != null) {
      await _appliquerMontant(id, montantBareme, premierDuMois(dateDebut));
    }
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
    Montant? montantBareme,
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
    if (montantBareme != null) {
      await _appliquerMontant(id, montantBareme, premierDuMois(maj.dateDebut));
    }
    return maj;
  }

  /// `ValidateSession` : brouillon → active, dates figées.
  /// Chevauchement refusé ici (commande) — la base a sa propre garde (règle 3).
  Future<Session> validerSession(int id, {Montant? montantBareme}) async {
    await _exigerGestionnaire();
    final courante = await _parIdOuErreur(id);
    final validee = courante.valider();

    if (montantBareme == null && await _baremes.actif(id) == null) {
      throw ValidationError(
        'Barème requis : aucune session ne démarre sans montant de '
        'cotisation. Saisissez-le dans le formulaire de la session.',
      );
    }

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

    // Le démarrage active aussi le barème : créé au 1er de la session, ou
    // corrigé sur place si le brouillon en portait un (valeur identique →
    // on reprend l'existant, aucune nouvelle version).
    if (montantBareme != null) {
      await _appliquerMontant(
        id,
        montantBareme,
        premierDuMois(validee.dateDebut),
      );
    }
    await _sessions.maj(validee);
    return validee;
  }

  /// Suppression d'un **brouillon** avec ses dépendances (échéancier, barème).
  /// Exception assumée à D19 : un brouillon n'a aucune valeur fiscale ; une
  /// session validée reste à vie. Une session déjà peuplée de familles est
  /// refusée — ces enregistrements-là sont protégés par D19.
  Future<void> supprimerBrouillon(int id) async {
    final courante = await _parIdOuErreur(id);
    if (!courante.estBrouillon) {
      throw IllegalTransitionError(
        'Seule une session en brouillon se supprime : une session validée '
        'reste à vie (D19).',
      );
    }
    if (await _sessions.nbAdhesionsDe(id) > 0) {
      throw ValidationError(
        'Des familles sont déjà rattachées à ce brouillon : leur historique '
        'est protégé (D19), la session ne peut plus être supprimée.',
      );
    }
    // Défense en profondeur : un barème ayant déjà facturé ne peut partir
    // avec un brouillon (normalement impossible : pas d'obligation avant
    // validation — la garde l'écrit noir sur blanc).
    if (await _baremes.nbObligationsFacturees(id) > 0) {
      throw ValidationError(
        'Le barème de cette session a déjà servi à facturer : la suppression '
        'est refusée (D19).',
      );
    }
    await _sessions.supprimerBrouillon(id);
  }

  /// Montant saisi sur le brouillon : absent → création au 1er ; identique →
  /// reprise ; différent → l'enregistrement unique est corrigé sur place
  /// (règle 2 : le brouillon n'a jamais d'historique).
  Future<void> _appliquerMontant(
    int sessionId,
    Montant montant,
    DateTime premier,
  ) async {
    final existant = await _baremes.actif(sessionId);
    if (existant == null) {
      await _baremes.inserer(
        Bareme.creer(
          sessionId: sessionId,
          montant: montant,
          dateDebut: premier,
        ),
      );
      return;
    }
    if (existant.montant == montant && !existant.dateDebut.isBefore(premier)) {
      return;
    }
    // Un brouillon dont on a décalé le début laisse un barème hors période :
    // on le recale sur le 1ᵉʳ de la session. Un barème volontairement
    // décalé en milieu de session (saison) est conservé tel quel.
    await _baremes.maj(
      existant.copyWith(
        montant: montant,
        dateDebut: existant.dateDebut.isBefore(premier)
            ? premier
            : existant.dateDebut,
      ),
    );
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

  /// La garde n'agit que si le composition root a injecté l'identité :
  /// le moteur seul (tests) reste utilisable sans branche auth.
  Future<void> _exigerGestionnaire() async {
    final auteurs = _auteurs;
    if (auteurs != null) GardeRole.exigerGestionnaire(await auteurs.courant);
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
