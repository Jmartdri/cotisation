import '../models/adhesion_cotisation.dart';
import '../models/bareme.dart';
import '../models/journal_audit.dart';
import '../models/obligation_mensuelle.dart';
import '../models/session.dart';
import '../models/session_mois.dart';
import '../repositories/bareme_repository.dart';
import '../repositories/famille_repository.dart';
import '../repositories/obligation_repository.dart';
import '../repositories/session_repository.dart';
import '../values/date_effects.dart';
import '../values/horloge.dart';
import '../values/statuts.dart';

export '../repositories/obligation_repository.dart'
    show ObligationCreee, ResultatOuverture;

/// Tâche 3.1 — Ouverture de mois : l'automate central (D31, §4.3).
///
/// Chaque 1er du mois, pour chaque famille dont l'`AdhesionCotisation` couvre
/// le mois (règle 12 : `debutEffet` inclus → `finEffet` **exclu**) :
/// `effectif au 1er` × `barème en vigueur` → `ObligationMensuelle` **figée**
/// (statut `en_attente`), puis le `SessionMois` passe `ouvert` (+ `ouvert_le`).
/// Rien ne bouge plus dans un mois ouvert : les événements saisis en cours de
/// mois n'agissent que le mois suivant (ce sont les dates d'effet qui décident).
///
/// Ordre d'un cycle : bascule O4 (2.3) → clôtures échues (§4.1) → ouverture
/// des mois dus **dans l'ordre chronologique** (rattrapage du démarrage).
/// Un mois = **une seule transaction** ; deux exécutions = un seul effet.
///
/// L'imputation du crédit disponible sur la nouvelle obligation (déclencheur
/// b, règle 18) se branche en [onMoisOuvert] par la tâche 4.1.
class OuvertureMoisService {
  OuvertureMoisService({
    required SessionRepository sessions,
    required FamilleRepository familles,
    required BaremeRepository baremes,
    required ObligationRepository obligations,
    required this.horloge,
    this.onMoisOuvert,
  }) : _sessions = sessions,
       _familles = familles,
       _baremes = baremes,
       _obligations = obligations;

  final SessionRepository _sessions;
  final FamilleRepository _familles;
  final BaremeRepository _baremes;
  final ObligationRepository _obligations;

  /// Horloge injectée — le domaine ne lit jamais l'heure système lui-même.
  final Horloge horloge;

  /// Auteur des lignes d'ouverture (règle 31). O1 provisoire : le rattrapage
  /// tourne au démarrage, quand aucun utilisateur n'est encore connecté —
  /// l'automate signe donc comme l'opérateur local unique (le système),
  /// jamais comme un compte inventé.
  int auteur = 1;

  /// Hook 4.1 : appelé par mois ouvert, dans la transaction de ce mois.
  /// Y brancher l'imputation FIFO du crédit (déclencheur b, règle 18).
  final Future<void> Function(int sessionId, DateTime premierDuMois)?
  onMoisOuvert;

  /// `openMonth(targetMonth)` du doc — la cible est implicite : **tous** les
  /// mois dont le 1er est atteint et qui ne sont pas encore ouverts, y compris
  /// les mois passés sans que l'app tourne (rattrapage du démarrage).
  Future<ResultatOuverture> openMonth() async {
    final maintenant = horloge();
    final moisOuverts = <(int, DateTime)>[];
    final obligations = <ObligationCreee>[];

    // 1. Bascule O4 (2.3) avant la facturation du mois : // O4 pending
    await _activerPlanifiees(maintenant);

    // 2. Mois à ouvrir, dans l'ordre chronologique (rattrapage). La clôture
    // n'est plus automatique (arbitrage 19/12/2026, saisie des anciennes
    // données) : `active → cloturee` reste un acte manuel.
    final moisSansTarif = <DateTime>[];
    for (final (session, mois) in await _moisDuAVenir(maintenant)) {
      if (await _familles.moisEstOuvert(mois.id!)) continue; // idempotence
      // Pas de version couvrant le 1er → le tarif **actif** de la session
      // ouvre le mois (6.6, D3 : une session validée a un tarif par
      // construction ; les mois rattrapés figent le tarif courant, audit O1).
      // Aucun tarif du tout = corrompu : le mois reste `aVenir` et la cause
      // est rapportée, plus jamais de `continue` silencieux (R9-c).
      final bareme =
          await _baremes.appliquantAu(session.id!, mois.debut) ??
          await _baremes.actif(session.id!);
      if (bareme == null) {
        moisSansTarif.add(mois.debut);
        continue;
      }
      final creees = await _ouvrirMois(session.id!, mois, maintenant, bareme);
      moisOuverts.add((session.id!, mois.debut));
      obligations.addAll(creees);
    }
    return ResultatOuverture(
      moisOuverts: moisOuverts,
      obligations: obligations,
      moisSansTarif: moisSansTarif,
    );
  }

  /// Query D2 : effectif au 1er (règle 12) — alimente aussi l'UI (3.2).
  Future<int> effectifAu(int familleId, DateTime premierDuMois) async {
    final membres = await _familles.membresDeFamille(familleId);
    return membres.where((a) => a.compteAu(premierDuMois)).length;
  }

  // -------------------------------------------------------------------------

  /// Bascule O4 : `planifiee → active` dès le 1er du premier mois de la
  /// nouvelle session, ancienne adhésion → `venue_a_terme` clôturée à la
  /// veille de l'effet (jamais deux actives, D10). // O4 pending
  ///
  /// Règle 31 : la bascule est une écriture, elle se trace — par **lignes
  /// groupées** (une par mouvement, pas une par famille : sinon S25 se noie),
  /// dans la **même transaction** que les `majAdhesionCotisation`. Auteur et
  /// date = ceux des lignes d'ouverture du mois (pattern O1).
  Future<void> _activerPlanifiees(DateTime maintenant) async {
    final seul = dateOnly(maintenant);
    final aBasculer = (await _familles.adhesionsPlanifieesDeToutesSessions())
        .where((a) => !a.periode.debutEffet.isAfter(seul))
        .toList();
    if (aBasculer.isEmpty) return;

    final activeesParSession = <int, int>{};
    final termeesParSession = <int, int>{};
    await _familles.transaction(() async {
      for (final a in aBasculer) {
        final cloturee = await _basculer(a);
        activeesParSession[a.sessionId] =
            (activeesParSession[a.sessionId] ?? 0) + 1;
        if (cloturee != null) {
          termeesParSession[cloturee.sessionId] =
              (termeesParSession[cloturee.sessionId] ?? 0) + 1;
        }
      }
      // Une ligne groupée seulement si le mouvement a fait des passages.
      for (final e in activeesParSession.entries) {
        final sessionId = e.key;
        final n = e.value;
        final session = await _sessions.parId(sessionId);
        await _familles.journaliser(
          JournalAudit.tracer(
            objet: 'Adhesion',
            objetId: sessionId,
            operation: OperationAudit.modification,
            champ: 'statut',
            valeurAvant: 'planifiee',
            valeurApres: 'active',
            auteur: auteur,
            date: dateOnly(maintenant),
            motif:
                '$n cotisation${n == 1 ? '' : 's'} activée'
                '${n == 1 ? '' : 's'} pour '
                '« ${session?.libelle ?? 'session $sessionId'} »',
          ),
        );
      }
      for (final e in termeesParSession.entries) {
        final sessionId = e.key;
        final n = e.value;
        await _familles.journaliser(
          JournalAudit.tracer(
            objet: 'Adhesion',
            objetId: sessionId,
            operation: OperationAudit.modification,
            champ: 'statut',
            valeurAvant: 'active',
            valeurApres: StatutAdhesionCotisation.venueATerme.name,
            auteur: auteur,
            date: dateOnly(maintenant),
            motif:
                '$n cotisation${n == 1 ? '' : 's'} venue'
                '${n == 1 ? '' : 's'} à terme',
          ),
        );
      }
    });
  }

  /// Bascule d'une adhésion ; rend l'ancienne adhésion closée `venue_a_terme`
  /// (null si la famille n'en avait pas) — le comptage des passages remonte
  /// jusqu'à la ligne d'audit groupée.
  Future<AdhesionCotisation?> _basculer(AdhesionCotisation planifiee) async {
    final ancienne = await _familles.adhesionActive(planifiee.familleId);
    AdhesionCotisation? cloturee;
    if (ancienne != null &&
        ancienne.periode.debutEffet.isBefore(planifiee.periode.debutEffet)) {
      cloturee = ancienne.terminer(
        StatutAdhesionCotisation.venueATerme,
        dateReelle: planifiee.periode.debutEffet.subtract(
          const Duration(days: 1),
        ),
      );
      await _familles.majAdhesionCotisation(cloturee);
    }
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
    return cloturee;
  }

  Future<List<(Session, SessionMois)>> _moisDuAVenir(
    DateTime maintenant,
  ) async {
    final seul = dateOnly(maintenant);
    final dus = <(Session, SessionMois)>[];
    for (final session in await _sessions.tout()) {
      if (session.statut != StatutSession.active) continue;
      for (final m in await _sessions.moisDe(session.id!)) {
        if (!m.estOuvert && !m.debut.isAfter(seul)) dus.add((session, m));
      }
    }
    dus.sort((a, b) => a.$2.debut.compareTo(b.$2.debut));
    return dus;
  }

  Future<List<ObligationCreee>> _ouvrirMois(
    int sessionId,
    SessionMois mois,
    DateTime maintenant,
    Bareme bareme,
  ) async {
    // Les calculs se font hors transaction (la base est READ UNCOMMITTED :
    // pas de transactions imbriquées) ; l'écriture est une transaction unique.
    // Le barème est résolu par [openMonth] (couvrant, sinon tarif actif).
    final dues = <ObligationCreee>[];
    final adhesions = await _familles.adhesionsCouvrantMois(mois.debut);
    for (final adhesion in adhesions.where((a) => a.sessionId == sessionId)) {
      // La premiere facture d'une famille correspond a son premier mois
      // d'existence (debut_effet) ; les 1ers de mois anterieurs ne lui sont
      // jamais factures (règle du README : une famille ne doit rien avant son
      // premier mois d'appartenance).
      if (mois.debut.isBefore(adhesion.periode.debutEffet)) continue;
      if (await _obligations.parAdhesionEtMois(adhesion.id!, mois.id!) !=
          null) {
        continue; // idempotence
      }
      final effectif = await effectifAu(adhesion.familleId, mois.debut);
      if (effectif == 0) continue; // rien à facturer (famille vide)

      dues.add(
        ObligationCreee(
          familleId: adhesion.familleId,
          obligation: ObligationMensuelle.facturer(
            adhesionCotisationId: adhesion.id!,
            sessionMoisId: mois.id!,
            baremeId: bareme.id!,
            effectif: effectif,
            montantBareme: bareme.montant,
          ),
        ),
      );
    }

    final aEcrire = dues.map((d) => d.obligation).toList(growable: false);
    await _familles.transaction(() async {
      // Relire les mois à écrire dans la transaction : entre le calcul et
      // l'écriture, rien d'autre ne tourne (app mono-utilisateur locale).
      await _familles.ouvrirMois(
        mois: mois,
        obligations: aEcrire,
        ouvertLe: maintenant,
      );
      // Règle 31 : une ligne par mois ouvert, dans la transaction même.
      await _familles.journaliser(
        JournalAudit.tracer(
          objet: 'Mois',
          objetId: mois.id!,
          operation: OperationAudit.creation,
          auteur: auteur,
          date: dateOnly(maintenant),
          motif:
              'mois de ${libelleMoisFr(mois.debut)} ouvert : '
              '${aEcrire.length} cotisation${aEcrire.length == 1 ? '' : 's'}',
        ),
      );
      if (onMoisOuvert != null) {
        await onMoisOuvert!(sessionId, mois.debut);
      }
    });
    return dues;
  }
}
