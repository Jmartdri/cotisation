import '../errors.dart';
import '../models/adhesion_cotisation.dart';
import '../models/famille.dart';
import '../models/journal_audit.dart';
import '../repositories/famille_repository.dart';
import '../repositories/session_repository.dart';
import '../values/date_effects.dart';
import '../values/horloge.dart';
import '../values/statuts.dart';

/// Tâche 2.3 — Reconduction des familles (§4.5, D8, D13).
///
/// L'opérateur **clique les familles** de la session précédente à reconduire ;
/// aucune validation côté famille (pas de statut « en attente »). L'effet est
/// toujours le **premier mois de la nouvelle session** (règle 4).
///
/// O4 provisoire : la nouvelle adhésion naît `planifiee` ; l'automate
/// d'ouverture (3.1) basculera l'ancienne à `venueATerme` et la nouvelle à
/// `active` au 1er mois de la nouvelle session — jamais deux `active`
/// simultanées (D10, garde d'unicité du dépôt).
class ReconductionService {
  ReconductionService(this._familles, this._sessions, {required this.horloge});

  final FamilleRepository _familles;
  final SessionRepository _sessions;

  /// Horloge injectée (le domaine ne lit jamais l'heure seul).
  final Horloge horloge;

  /// O1 provisoire : opérateur local unique (cf. FamilleService).
  int auteur = 1;

  /// Query §4.5.2 : familles encore actives inscrites dans [sessionPrecedenteId]
  /// → liste de reconduction. Une famille `sortie` n'est pas reconduisible
  /// (retour non spécifié, O3).
  Stream<List<Famille>> watchFamillesActives(int sessionPrecedenteId) =>
      _familles.watchAdhesionsDeSession(sessionPrecedenteId).asyncMap((
        adhesions,
      ) async {
        final vues = <Famille>[];
        for (final a in adhesions) {
          if (!a.estActive) continue;
          final f = await _familles.familleParId(a.familleId);
          if (f != null && f.statut == StatutFamille.active) vues.add(f);
        }
        return vues;
      });

  /// `ReconduireFamille` — une adhésion `planifiee` dans la nouvelle session,
  /// effet au 1er de son premier mois (règle 4). Les membres en cours restent
  /// en cours : ils suivront la nouvelle session ; les ajustements de membres
  /// pendant le brouillon suivent la règle commune (2.2).
  ///
  /// Coche deux fois = sans effet observable : la seconde passe lève la
  /// `ValidationError` « déjà inscrite » de [_reconduire] (jamais de doublon) ;
  /// l'écran S23 la traite comme « déjà cochée », pas comme un échec.
  Future<AdhesionCotisation> reconduireFamille({
    required int familleId,
    required int nouvelleSessionId,
  }) => _familles.transaction(() => _reconduire(familleId, nouvelleSessionId));

  /// Décoche S23 : retire la famille du brouillon en supprimant son adhésion
  /// `planifiee` pour cette session. Erreur typée s'il n'y a rien en attente ;
  /// **jamais** sur une adhésion active ou passée — le statut est vérifié avant
  /// toute suppression, puis la ligne d'audit est posée dans la même
  /// transaction (règle 31).
  Future<void> annulerReconduction({
    required int familleId,
    required int sessionId,
    required int auteur,
    required DateTime date,
  }) => _familles.transaction(() async {
    final session = await _sessions.parId(sessionId);
    if (session == null) {
      throw ValidationError('Session introuvable (id: $sessionId).');
    }
    final famille = await _familles.familleParId(familleId);
    if (famille == null) {
      throw ValidationError('Famille introuvable (id: $familleId).');
    }
    final inscrite = (await _familles.adhesionsDeFamille(
      familleId,
    )).where((a) => a.sessionId == sessionId).firstOrNull;
    if (inscrite == null) {
      throw ValidationError(
        'Aucune reconduction en attente pour cette famille dans cette session.',
      );
    }
    if (inscrite.statutAdhesion != StatutAdhesionCotisation.planifiee) {
      // Une adhésion active ou passée est une inscription, plus une coche :
      // elle ne s'efface pas ici (D19 — rien de comptable ne disparaît).
      throw IllegalTransitionError(
        'Adhésion non annulable : statut ${inscrite.statutAdhesion.name}.',
      );
    }
    final supprimee = await _familles.supprimerPlanifiee(familleId, sessionId);
    if (!supprimee) {
      // Course : la planifiée n'existe plus — même refus, rien n'est tracé.
      throw ValidationError(
        'Aucune reconduction en attente pour cette famille dans cette session.',
      );
    }
    await _familles.journaliser(
      JournalAudit.tracer(
        objet: 'Adhesion',
        objetId: inscrite.id!,
        operation: OperationAudit.annulation,
        auteur: auteur,
        date: dateOnly(date),
        motif:
            'Famille « ${famille.nom} » retirée de la reconduction '
            '« ${session.libelle} »',
      ),
    );
  });

  /// `ReconduireEnBloc` (§4.5.4) — **transaction unique et atomique** : une
  /// famille refusée annule tout le bloc (rien n'est à moitié reconduit).
  Future<List<AdhesionCotisation>> reconduireEnBloc({
    required int nouvelleSessionId,
    required List<int> familleIds,
  }) => _familles.transaction(() async {
    final creees = <AdhesionCotisation>[];
    for (final familleId in familleIds) {
      creees.add(await _reconduire(familleId, nouvelleSessionId));
    }
    return creees;
  });

  /// Automate d'ouverture (3.1 appelle ceci au 1er mois de la nouvelle
  /// session) : `planifiee → active` + ancienne adhésion `venueATerme`
  /// clôturée à la veille de l'effet (le mois précédent reste dû, D30).
  Future<void> activerAdhesionsPlanifiees(int sessionId) async {
    final mois = await _sessions.moisDe(sessionId);
    if (mois.isEmpty) return;
    final premier = mois
        .map((m) => m.debut)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    if (dateOnly(horloge()).isBefore(premier)) return; // pas encore le 1er

    for (final a in await _familles.adhesionsPlanifieesDeSession(sessionId)) {
      await _familles.transaction(() => _activer(a));
    }
  }

  Future<void> _activer(AdhesionCotisation planifiee) async {
    // L'ancienne adhésion active de la famille s'arrête la veille de l'effet
    // de la nouvelle : continuité exacte, jamais de trou ni de chevauchement.
    // 6.6 (D1quater) : une inscription récente a désormais effet au 1ᵉʳ du
    // mois suivant — si cet effet est celui de la nouvelle session ou plus
    // tardif, l'ancienne adhésion n'a jamais rien facturé : elle se clôt à
    // son propre effet (période vide) et cède la place, sinon l'index unique
    // ux_adhesion_cotisation_active refuse la bascule (règle 3).
    final ancienne = await _familles.adhesionActive(planifiee.familleId);
    final cloturee =
        ancienne != null &&
            !ancienne.periode.debutEffet.isAfter(planifiee.periode.debutEffet)
        ? ancienne.terminer(
            StatutAdhesionCotisation.venueATerme,
            dateReelle: planifiee.periode.debutEffet.subtract(
              const Duration(days: 1),
            ),
          )
        : null;
    if (cloturee != null) {
      await _familles.majAdhesionCotisation(cloturee);
    }

    // La période d'effet de la nouvelle session démarre au 1er de son premier
    // mois ; l'effet de l'adhésion, lui, reste celui posé à la reconduction.
    await _familles.majAdhesionCotisation(
      AdhesionCotisation(
        id: planifiee.id,
        familleId: planifiee.familleId,
        sessionId: planifiee.sessionId,
        dateDebut: planifiee.dateDebut,
        periode: planifiee.periode,
        statutAdhesion: StatutAdhesionCotisation.active,
      ),
    );
    // Règle 31 : l'activation vaut écriture, elle se trace avec l'adhésion.
    await _familles.journaliser(
      JournalAudit.tracer(
        objet: 'Adhesion',
        objetId: planifiee.id!,
        operation: OperationAudit.modification,
        auteur: auteur,
        date: dateOnly(horloge()),
        champ: 'statut',
        valeurAvant: 'planifiee',
        valeurApres: 'active',
      ),
    );
  }

  // -------------------------------------------------------------------------

  Future<AdhesionCotisation> _reconduire(
    int familleId,
    int nouvelleSessionId,
  ) async {
    final session = await _sessions.parId(nouvelleSessionId);
    if (session == null) {
      throw ValidationError('Session introuvable (id: $nouvelleSessionId).');
    }
    final famille = await _familles.familleParId(familleId);
    if (famille == null) {
      throw ValidationError('Famille introuvable (id: $familleId).');
    }
    if (famille.statut == StatutFamille.sortie) {
      // O3 non tranché : rien n'est inventé pour le retour d'une famille sortie.
      throw IllegalTransitionError(
        'Famille en sortie : réactivation non spécifiée (O3).',
      );
    }

    if (session.statut != StatutSession.brouillon &&
        session.statut != StatutSession.active) {
      throw ValidationError(
        'Reconduction impossible : session ${session.statut.name}.',
      );
    }
    final actuelle = await _familles.adhesionActive(familleId);
    if (actuelle == null) {
      throw ValidationError(
        'La famille $familleId n a pas d adhesion active a reconduire.',
      );
    }
    if (actuelle.sessionId == nouvelleSessionId ||
        // Famille sortie de l'ancienne session mais déjà inscrite dans la cible
        // (adhésion planifiee ou terminée) : jamais de doublon.
        (await _familles.adhesionsDeFamille(
          familleId,
        )).any((a) => a.sessionId == nouvelleSessionId)) {
      throw ValidationError('La famille est déjà inscrite dans cette session.');
    }
    if (!actuelle.couvreLeMois(premierDuMois(session.dateDebut))) {
      // La période cible ne recoupe pas l'adhésion active (session déjà
      // terminée pour cette famille, ou trop ancienne) : message explicite.
      throw ValidationError(
        'Session cible invalide : la famille ne cotise pas encore '
        'au premier mois de cette session.',
      );
    }

    // Règle 4 / D8 : effet au premier mois de la nouvelle session. // O4 pending
    final adhesion = AdhesionCotisation.inscrire(
      familleId: familleId,
      sessionId: session.id!,
      dateDebut: session.dateDebut,
      debutEffet: premierDuMois(session.dateDebut),
      statut: StatutAdhesionCotisation.planifiee,
    );
    final id = await _familles.insererAdhesionCotisation(adhesion);
    // Règle 31 : une ligne par famille reconduite, dans la transaction même
    // (reconduireFamille comme reconduireEnBloc passent par ici).
    await _familles.journaliser(
      JournalAudit.tracer(
        objet: 'Adhesion',
        objetId: id,
        operation: OperationAudit.creation,
        auteur: auteur,
        date: dateOnly(horloge()),
        motif:
            'Famille « ${famille.nom} » reconduite dans la session '
            '« ${session.libelle} »',
      ),
    );
    return adhesion.copyWith(id: id);
  }
}
