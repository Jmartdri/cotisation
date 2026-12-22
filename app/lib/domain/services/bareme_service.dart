import '../errors.dart';
import '../models/bareme.dart';
import '../models/journal_audit.dart';
import '../models/session.dart';
import '../repositories/bareme_repository.dart';
import '../repositories/journal_audit_ecriture.dart';
import '../repositories/session_repository.dart';
import '../values/date_effects.dart';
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
  BaremeService(
    this._sessions,
    this._baremes, {
    required JournalAuditWriter journal,
  }) : _journal = journal;

  final SessionRepository _sessions;
  final BaremeRepository _baremes;

  /// Trace de chaque écriture (règle 31, 6.4).
  final JournalAuditWriter _journal;

  /// Session en brouillon : définit (ou corrige) l'unique enregistrement.
  Future<Bareme> definirBaremeBrouillon(
    int sessionId, {
    required Montant montant,
    required DateTime dateDebut,
    required int auteur,
    required DateTime date,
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
      await _journal.journaliser(
        JournalAudit.tracer(
          objet: 'Bareme',
          objetId: id,
          operation: OperationAudit.creation,
          auteur: auteur,
          date: dateOnly(date),
          motif:
              'Tarif initial : ${montant.value} Ar à compter du '
              '${libelleMoisFr(dateDebut)}',
        ),
      );
      return nouveau.copyWith(id: id);
    }
    // Brouillon : un seul enregistrement, corrigé sur place (jamais supprimé).
    final corrige = existant.copyWith(montant: montant, dateDebut: dateDebut);
    await _baremes.maj(corrige);
    final changements = <(String, String, String)>[
      if (existant.montant != montant)
        ('montant', '${existant.montant.value} Ar', '${montant.value} Ar'),
      if (existant.dateDebut != dateDebut)
        (
          'à compter du',
          libelleMoisFr(existant.dateDebut),
          libelleMoisFr(dateDebut),
        ),
    ];
    for (final (champ, avant, apres) in changements) {
      await _journal.journaliser(
        JournalAudit.tracer(
          objet: 'Bareme',
          objetId: corrige.id!,
          operation: OperationAudit.modification,
          auteur: auteur,
          date: dateOnly(date),
          champ: champ,
          valeurAvant: avant,
          valeurApres: apres,
        ),
      );
    }
    return corrige;
  }

  /// Session active : passage de témoin au 1er de [dateDebut].
  /// L'ancien enregistrement garde son montant d'origine (historique, D9).
  Future<Bareme> changerMontant(
    int sessionId, {
    required Montant montant,
    required DateTime dateDebut,
    required int auteur,
    required DateTime date,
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
    await _journal.journaliser(
      JournalAudit.tracer(
        objet: 'Bareme',
        objetId: id,
        operation: OperationAudit.modification,
        auteur: auteur,
        date: dateOnly(date),
        champ: 'montant',
        valeurAvant: '${ancien.montant.value} Ar',
        valeurApres: '${montant.value} Ar',
        motif: 'à compter du ${libelleMoisFr(dateDebut)}',
      ),
    );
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
