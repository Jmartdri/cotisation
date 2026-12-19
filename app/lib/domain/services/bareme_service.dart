import '../errors.dart';
import '../models/bareme.dart';
import '../models/session.dart';
import '../repositories/bareme_repository.dart';
import '../repositories/session_repository.dart';
import '../values/montant.dart';
import '../values/statuts.dart';

/// Tâche 1.2 — Barème versionné (règle 2, D9) : le prix évolue, le passé non.
///
/// Deux régimes seulement :
/// - session **brouillon** : le barème est une simple ligne modifiable ;
/// - session **active** : tout changement est un *passage de témoin* —
///   l'enregistrement actif est borné puis désactivé, un nouveau naît à sa
///   `dateDebut` (1er de mois). L'historique n'est jamais réécrit.
class BaremeService {
  BaremeService(this._sessions, this._baremes);

  final SessionRepository _sessions;
  final BaremeRepository _baremes;

  /// Session en brouillon : définit (ou corrige) l'unique enregistrement.
  Future<Bareme> definirBaremeBrouillon(
    int sessionId, {
    required Montant montant,
    required DateTime dateDebut,
  }) async {
    final session = await _sessionOuErreur(sessionId);
    if (!session.estBrouillon) {
      throw IllegalTransitionError(
        'Session non brouillon : le barème évolue par changerMontant (D9).',
      );
    }
    _valuerDansLaSession(session, dateDebut);

    final nouveau = Bareme.creer(
      sessionId: sessionId,
      montant: montant,
      dateDebut: dateDebut,
    );
    final existant = await _baremes.actif(sessionId);
    if (existant == null) {
      final id = await _baremes.inserer(nouveau);
      return nouveau.copyWith(id: id);
    }
    // Brouillon : un seul enregistrement, corrigé sur place (jamais supprimé).
    final corrige = existant.copyWith(montant: montant, dateDebut: dateDebut);
    await _baremes.maj(corrige);
    return corrige;
  }

  /// Session active : passage de témoin au 1er de [dateDebut].
  /// L'ancien enregistrement garde son montant d'origine (historique, D9).
  Future<Bareme> changerMontant(
    int sessionId, {
    required Montant montant,
    required DateTime dateDebut,
  }) async {
    final session = await _sessionOuErreur(sessionId);
    if (session.estBrouillon) {
      throw IllegalTransitionError(
        'En brouillon, le barème se corrige directement '
        '(definirBaremeBrouillon).',
      );
    }
    if (session.statut == StatutSession.cloturee) {
      throw IllegalTransitionError('Session clôturée : plus de changement.');
    }
    _valuerDansLaSession(session, dateDebut);

    final ancien = await _baremes.actif(sessionId);
    if (ancien == null) {
      throw ValidationError('Aucun barème actif sur cette session.');
    }
    // Saisie à l'identique : ce n'est pas un changement — on reprend
    // l'existant, aucune nouvelle version (D9 ne versionne que le nouveau).
    if (ancien.montant == montant) return ancien;
    if (!dateDebut.isAfter(ancien.dateDebut)) {
      throw OverlapError(
        'Le nouveau barème doit commencer après le 1er '
        '${ancien.dateDebut.month}/${ancien.dateDebut.year} en cours.',
      );
    }

    // Période close inclusive : l'ancien couvre le dernier jour du mois
    // précédent, le nouveau naît au 1er de [dateDebut].
    final cloture = ancien.clore(
      dateFin: dateDebut.subtract(const Duration(days: 1)),
    );
    final nouveau = Bareme.creer(
      sessionId: sessionId,
      montant: montant,
      dateDebut: dateDebut,
    );
    final id = await _baremes.temoin(ancien: cloture, nouveau: nouveau);
    return nouveau.copyWith(id: id);
  }

  /// Query — barème actuellement en vigueur (peut être null avant définition).
  Future<Bareme?> baremeActif(int sessionId) => _baremes.actif(sessionId);

  /// Query — barème appliqué au 1er d'un mois (consommé par 3.1, règle 11).
  Future<Bareme?> baremeAppliqueAu(int sessionId, DateTime premierDuMois) =>
      _baremes.appliquantAu(sessionId, premierDuMois);

  /// Query — historique complet, dateDebut croissant.
  Future<List<Bareme>> historique(int sessionId) =>
      _baremes.historique(sessionId);

  Stream<List<Bareme>> watchHistoriqueBaremes(int sessionId) =>
      _baremes.watchHistorique(sessionId);

  Future<Session> _sessionOuErreur(int sessionId) async {
    final s = await _sessions.parId(sessionId);
    if (s == null) {
      throw ValidationError('Session introuvable (id: $sessionId).');
    }
    return s;
  }

  void _valuerDansLaSession(Session session, DateTime dateDebut) {
    if (dateDebut.isBefore(session.dateDebut) ||
        dateDebut.isAfter(session.dateFin)) {
      throw ValidationError(
        'Le barème doit débuter dans la période de la session '
        '($dateDebut hors bornes).',
      );
    }
  }
}
