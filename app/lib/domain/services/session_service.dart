import '../errors.dart';
import '../models/bareme.dart';
import '../models/journal_audit.dart';
import '../models/session.dart';
import '../models/session_mois.dart';
import '../repositories/bareme_repository.dart';
import '../repositories/journal_audit_ecriture.dart';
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
    required JournalAuditWriter journal,
    Authorisateur? auteurs,
  }) : _baremes = baremes,
       _journal = journal,
       _auteurs = auteurs;

  final SessionRepository _sessions;
  final BaremeRepository _baremes;

  /// Trace de chaque écriture (règle 31, 6.4).
  final JournalAuditWriter _journal;

  /// Garde de rôle (5.2) : absente = non gardé (tests du moteur pur).
  final Authorisateur? _auteurs;

  /// `CreateSession` → brouillon + échéancier généré (séquences 1..nbMois).
  Future<Session> creerSession({
    required String libelle,
    required DateTime dateDebut,
    required DateTime dateFin,
    required int nbMois,
    Montant? montantBareme,
    required int auteur,
    required DateTime date,
  }) async {
    final session = Session.brouillon(
      libelle: libelle,
      dateDebut: dateDebut,
      dateFin: dateFin,
      nbMois: nbMois,
    );
    // Engagement M2 (6.5) : écritures ET lignes d'audit dans la même
    // transaction — un crash après le point d'audit roule tout (règle 31).
    return _sessions.transaction(() async {
      final id = await _sessions.inserer(session);
      await _sessions.syncEcheancier(id, dateDebut, nbMois);
      if (montantBareme != null) {
        await _appliquerMontant(
          id,
          montantBareme,
          premierDuMois(dateDebut),
          auteur,
          date,
        );
      }
      await _tracer(
        JournalAudit.tracer(
          objet: 'Session',
          objetId: id,
          operation: OperationAudit.creation,
          auteur: auteur,
          date: dateOnly(date),
          motif: 'Session « $libelle » créée ($nbMois mois)',
        ),
      );
      return session.copyWith(id: id);
    });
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
    required int auteur,
    required DateTime date,
  }) async {
    final courante = await _parIdOuErreur(id);
    final maj = courante.modifierBrouillon(
      libelle: libelle,
      dateDebut: dateDebut,
      dateFin: dateFin,
      nbMois: nbMois,
    );
    // M2 : correction + échéancier + barème + lignes, tout ou rien.
    return _sessions.transaction(() async {
      await _sessions.maj(maj);
      final datesChangees =
          courante.dateDebut != maj.dateDebut || courante.nbMois != maj.nbMois;
      if (datesChangees) {
        await _sessions.syncEcheancier(id, maj.dateDebut, maj.nbMois);
      }
      if (montantBareme != null) {
        await _appliquerMontant(
          id,
          montantBareme,
          premierDuMois(maj.dateDebut),
          auteur,
          date,
        );
      }
      await _tracerChamps(
        objetId: id,
        auteur: auteur,
        date: date,
        changements: [
          if (maj.libelle != courante.libelle)
            ('libelle', courante.libelle, maj.libelle),
          if (maj.dateDebut != courante.dateDebut)
            ('debut', _jour(courante.dateDebut), _jour(maj.dateDebut)),
          if (maj.dateFin != courante.dateFin)
            ('fin', _jour(courante.dateFin), _jour(maj.dateFin)),
          if (maj.nbMois != courante.nbMois)
            ('duree', '${courante.nbMois} mois', '${maj.nbMois} mois'),
        ],
      );
      return maj;
    });
  }

  /// `ValidateSession` : brouillon → active, dates figées.
  /// Chevauchement refusé ici (commande) — la base a sa propre garde (règle 3).
  Future<Session> validerSession(
    int id, {
    Montant? montantBareme,
    required int auteur,
    required DateTime date,
  }) async {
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

    // M2 : le barème porte ses propres lignes — démarrage et traçage
    // forment une seule écriture insécable.
    return _sessions.transaction(() async {
      if (montantBareme != null) {
        await _appliquerMontant(
          id,
          montantBareme,
          premierDuMois(validee.dateDebut),
          auteur,
          date,
        );
      }
      await _sessions.maj(validee);
      await _tracer(
        JournalAudit.tracer(
          objet: 'Session',
          objetId: id,
          operation: OperationAudit.modification,
          auteur: auteur,
          date: dateOnly(date),
          champ: 'statut',
          valeurAvant: courante.statut.name,
          valeurApres: validee.statut.name,
        ),
      );
      return validee;
    });
  }

  /// Suppression d'un **brouillon** avec ses dépendances (échéancier, barème).
  /// Exception assumée à D19 : un brouillon n'a aucune valeur fiscale ; une
  /// session validée reste à vie. Une session déjà peuplée de familles est
  /// refusée — ces enregistrements-là sont protégés par D19.
  Future<void> supprimerBrouillon(
    int id, {
    required int auteur,
    required DateTime date,
  }) async {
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
    // M2 : la suppression et sa trace ne font qu'un.
    await _sessions.transaction(() async {
      await _sessions.supprimerBrouillon(id);
      await _tracer(
        JournalAudit.tracer(
          objet: 'Session',
          objetId: id,
          operation: OperationAudit.annulation,
          auteur: auteur,
          date: dateOnly(date),
          motif: 'Brouillon « ${courante.libelle} » supprimé',
        ),
      );
    });
  }

  /// Montant saisi sur le brouillon : absent → création au 1er ; identique →
  /// reprise ; différent → l'enregistrement unique est corrigé sur place
  /// (règle 2 : le brouillon n'a jamais d'historique).
  Future<void> _appliquerMontant(
    int sessionId,
    Montant montant,
    DateTime premier,
    int auteur,
    DateTime date,
  ) async {
    final existant = await _baremes.actif(sessionId);
    if (existant == null) {
      final id = await _baremes.inserer(
        Bareme.creer(
          sessionId: sessionId,
          montant: montant,
          dateDebut: premier,
        ),
      );
      await _tracer(
        JournalAudit.tracer(
          objet: 'Bareme',
          objetId: id,
          operation: OperationAudit.creation,
          auteur: auteur,
          date: dateOnly(date),
          motif:
              'Tarif initial : ${montant.value} Ar à compter du '
              '${libelleMoisFr(premier)}',
        ),
      );
      return;
    }
    if (existant.montant != montant || existant.dateDebut.isBefore(premier)) {
      // Un brouillon dont on a décalé le début laisse un barème hors période :
      // on le recale sur le 1ᵉʳ de la session. Un barème volontairement
      // décalé en milieu de session (saison) est conservé tel quel.
      final avant = existant.montant;
      await _baremes.maj(
        existant.copyWith(
          montant: montant,
          dateDebut: existant.dateDebut.isBefore(premier)
              ? premier
              : existant.dateDebut,
        ),
      );
      // Seule une correction du montant se trace : le simple recale de date
      // (à montant égal) est un ajustement interne du brouillon.
      if (avant != montant) {
        await _tracer(
          JournalAudit.tracer(
            objet: 'Bareme',
            objetId: existant.id!,
            operation: OperationAudit.modification,
            auteur: auteur,
            date: dateOnly(date),
            champ: 'montant',
            valeurAvant: '${avant.value} Ar',
            valeurApres: '${montant.value} Ar',
          ),
        );
      }
    }
    // R9-a — garde de couverture : après validation, le 1ᵉʳ mois de la
    // session doit avoir un tarif, sinon l'automate d'ouverture refuse les
    // mois en silence. Un barème « saisi tard » (postérieur au premier mois)
    // est recalé sur `premier` : ajustement interne silencieux, comme le
    // recale de date ci-dessus (pas de ligne d'audit à montant égal).
    if (await _baremes.appliquantAu(sessionId, premier) == null) {
      final versions = await _baremes.historique(sessionId);
      if (versions.isNotEmpty) {
        await _baremes.maj(versions.first.copyWith(dateDebut: premier));
      }
    }
  }

  /// `CloseSession` : active → cloturee. Idempotent — consommé par
  /// l'automate de la tâche 3.1 à la date de fin, et invocable manuellement.
  Future<Session?> cloturerSession(
    int id, {
    required int auteur,
    required DateTime date,
  }) async {
    final courante = await _parIdOuErreur(id);
    if (courante.statut == StatutSession.cloturee) {
      return courante; // idempotent
    }
    final cloturee = courante.cloturer();
    // M2 : statut et trace ensemble.
    await _sessions.transaction(() async {
      await _sessions.maj(cloturee);
      await _tracer(
        JournalAudit.tracer(
          objet: 'Session',
          objetId: id,
          operation: OperationAudit.modification,
          auteur: auteur,
          date: dateOnly(date),
          champ: 'statut',
          valeurAvant: courante.statut.name,
          valeurApres: cloturee.statut.name,
          motif: 'Clôture manuelle (A22)',
        ),
      );
    });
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

  Future<void> _tracer(JournalAudit audit) => _journal.journaliser(audit);

  /// Une ligne par champ réellement changé (pattern renommage, règle 31).
  Future<void> _tracerChamps({
    required int objetId,
    required int auteur,
    required DateTime date,
    required List<(String, String?, String?)> changements,
  }) async {
    for (final (champ, avant, apres) in changements) {
      await _tracer(
        JournalAudit.tracer(
          objet: 'Session',
          objetId: objetId,
          operation: OperationAudit.modification,
          auteur: auteur,
          date: dateOnly(date),
          champ: champ,
          valeurAvant: avant,
          valeurApres: apres,
        ),
      );
    }
  }

  String _jour(DateTime d) => '${d.day}/${d.month}/${d.year}';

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
