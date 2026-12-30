import '../../errors.dart';
import '../../models/decaissement.dart';
import '../../models/journal_audit.dart';
import '../../repositories/decaissement_repository.dart';
import '../../repositories/encaissement_repository.dart';
import '../../repositories/journal_audit_ecriture.dart';
import '../../repositories/session_repository.dart';
import '../../values/date_effects.dart';
import '../../values/horloge.dart';
import '../../values/motifs.dart';
import '../../values/montant.dart';
import '../../values/statuts.dart';
import '../auth/authorisateur.dart';
import '../auth/garde_role.dart';

/// Sorties d'argent (tâche 4.2, règles 21–24) : toute sortie est demandée,
/// justifiée (motif obligatoire), plafonnée pour les remboursements (D18 :
/// **ce qui est écrit fait foi**, le plafond est calculé par le système) et
/// tracée. Les autres motifs sont indépendants des versements (D29).
class DecaissementService {
  DecaissementService({
    required DecaissementRepository decaissements,
    required EncaissementRepository caisse,
    required SessionRepository sessions,
    required Horloge horloge,
    required JournalAuditWriter journal,
    Authorisateur? auteurs,
  }) : _decaissements = decaissements,
       _caisse = caisse,
       _sessions = sessions,
       _horloge = horloge,
       _journal = journal,
       _auteurs = auteurs;

  final DecaissementRepository _decaissements;
  final EncaissementRepository _caisse;
  final SessionRepository _sessions;
  final Horloge _horloge;

  /// Trace de chaque écriture (règle 31, 6.4).
  final JournalAuditWriter _journal;

  /// Garde de rôle (5.2) : absente = non gardé (tests du moteur pur).
  final Authorisateur? _auteurs;

  Future<Decaissement> decaisser({
    required int familleId,
    required Montant montant,
    required MotifDecaissement motif,
    required DateTime date,
    required int traitePar,
    List<int> beneficiaires = const [],
    String? note,
  }) async {
    if (!montant.isPositive) {
      throw ValidationError(
        'Un décaissement est une sortie d’argent strictement positive '
        '(reçu: ${montant.value}).',
      );
    }
    if (motif == MotifDecaissement.rembourseCotisation) {
      throw ValidationError(
        'Le remboursement d’une cotisation est un ajustement suivi d’un '
        'décaissement (règle 26) : utiliser le motif « Rembourser une '
        'cotisation » avec le choix du mois.',
      );
    }
    _guarderDatePasFutur(date);
    // O1 pending : rattachement provisoire = session couvrant la date du
    // décaissement (lecture en cours de confirmation).
    final sessionId = await _sessionCouvrantLaDate(date);
    if (motif.debiteCredit) {
      // Un remboursement débite le crédit famille : gestionnaire seul (5.2).
      final auteurs = _auteurs;
      if (auteurs != null) {
        GardeRole.exigerGestionnaire(await auteurs.courant);
      }
      final credit = await _caisse.soldeFamille(familleId);
      if (montant.value > credit) {
        throw InsufficientCreditError(
          'Le remboursement dépasse le crédit disponible de la famille '
          '(plafond : $credit Ar). Pour donner davantage, utiliser un '
          'autre motif (règle 23).',
          plafond: credit,
        );
      }
    }
    final decaissement = Decaissement.payer(
      sessionId: sessionId,
      familleId: familleId,
      montant: montant,
      motif: motif,
      date: date,
      traitePar: traitePar,
      note: note,
    );
    // Exécutoire même après la sortie de la famille (règle 23) : aucune
    // condition sur le statut de la famille ici.
    // Engagement M2 (6.5) : écriture + ligne d'audit dans la même
    // transaction — crash après le point d'audit = ni décaissement, ni ligne.
    final cree = await _decaissements.transaction(() async {
      final cree = await _decaissements.inserer(
        decaissement,
        beneficiaires: beneficiaires,
      );
      // Règle 31 : l'auteur est celui porté par l'écriture (traite_par).
      await _journal.journaliser(
        JournalAudit.tracer(
          objet: 'Decaissement',
          objetId: cree.id!,
          operation: OperationAudit.creation,
          auteur: traitePar,
          date: dateOnly(date),
          motif: 'Décaissement (${motif.name}) : ${montant.value} Ar',
        ),
      );
      return cree;
    });
    return cree;
  }

  Future<int> _sessionCouvrantLaDate(DateTime date) async {
    final aujourdhui = _horloge();
    final lendemain = const Duration(days: 1);
    final couvrantes = (await _sessions.tout())
        .where(
          (s) =>
              s.statut != StatutSession.brouillon &&
              !date.isBefore(s.dateDebut) &&
              date.isBefore(s.dateFin.add(lendemain)),
        )
        .toList();
    if (couvrantes.isEmpty) {
      // 6.7 T5 (#4) : le refus nomme la borne UTILISABLE, pas seulement la
      // date fautive — le plus récent jour de session encore rattachable.
      final bornes = (await _sessions.tout())
          .where((s) => s.statut != StatutSession.brouillon)
          .map((s) => s.dateFin)
          .toList();
      final derniere = bornes.isEmpty
          ? null
          : bornes.reduce((a, b) => a.isAfter(b) ? a : b);
      final borne = derniere == null
          ? 'Aucune session validée ne peut accueillir ce décaissement.'
          : 'Aucune session ne couvre le ${_jour(date)} : la borne la plus '
                'récente utilisable est le ${_jour(derniere)} (date de saisie '
                ': ${_jour(aujourdhui)}).';
      throw ValidationError(borne);
    }
    return couvrantes.first.id!;
  }

  void _guarderDatePasFutur(DateTime date) {
    // Idem D38 : comparaison au jour civil près.
    final aujourdhui = _horloge();
    final franchitDemain = DateTime(
      date.year,
      date.month,
      date.day,
    ).isAfter(DateTime(aujourdhui.year, aujourdhui.month, aujourdhui.day));
    if (franchitDemain) {
      throw ValidationError(
        'La date du décaissement ne peut pas être dans le futur (D38).',
      );
    }
  }

  String _jour(DateTime d) => '${d.day}/${d.month}/${d.year}';
}
