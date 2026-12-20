import '../../errors.dart';
import '../../models/versement.dart';
import '../../repositories/decaissement_repository.dart';
import '../../repositories/encaissement_repository.dart';
import '../../values/motifs.dart';
import '../../values/montant.dart';
import 'versement_service.dart';

/// Contre-passation (tâche 4.2, D28/règle 31) : une écriture ne se corrige
/// jamais en place — on annule, on rejoue le FIFO, et la commande **refuse**
/// si l'opération ferait passer le crédit calculé sous zéro (D29) :
/// `crédit = Σ versements valides − Σ imputations valides − Σ remboursements`.
///
/// Refus (README §4.9) : l'argent du versement corrigé est déjà consommé par
/// ses lettres et par les remboursements sortis ; si le nouveau total ne
/// couvre pas les deux, l'anomalie est traitée d'abord (reversement).
class ContrePassationService {
  ContrePassationService({
    required EncaissementRepository caisse,
    required DecaissementRepository decaissements,
    required VersementService versements,
  }) : _caisse = caisse,
       _decaissements = decaissements,
       _versements = versements;

  final EncaissementRepository _caisse;
  final DecaissementRepository _decaissements;
  final VersementService _versements;

  /// Annulation simple : l'écriture reste (`annule`), ses lettres sont
  /// défaites et le FIFO canonique est rejoué sur les versements valides.
  Future<void> annulerVersement({required int versementId, String? motif}) =>
      _caisse.transaction(() async {
        final versement = await _requireVersement(versementId);
        await _controleD29(
          familleId: versement.familleId,
          annule: versement,
          remplacePar: null,
        );
        await _caisse.annulerVersementEcriture(versementId);
        await _versements.replayFifo(versement.familleId);
      });

  /// Annulation + ressaisie liée (`remplaceId`, C1) dans la même transaction :
  /// c'est la correction du §4.9. Retourne la nouvelle écriture.
  Future<Versement> annulerEtRessaisirVersement({
    required int versementId,
    required Montant montant,
    required int payeurPersonneId,
    required DateTime date,
    required int encaissePar,
    String? transactionRef,
    String? motif,
  }) => _caisse.transaction(() async {
    if (!montant.isPositive) {
      throw ValidationError(
        'Le versement de remplacement doit être strictement positif '
        '(reçu: ${montant.value}).',
      );
    }
    final ancien = await _requireVersement(versementId);
    await _controleD29(
      familleId: ancien.familleId,
      annule: ancien,
      remplacePar: montant.value,
    );
    await _caisse.annulerVersementEcriture(versementId);
    final nouveau = await _caisse.insererVersementSansLettrage(
      Versement.encaisser(
        familleId: ancien.familleId,
        payeurPersonneId: payeurPersonneId,
        montant: montant,
        date: date,
        transactionRef: transactionRef,
        encaissePar: encaissePar,
        remplaceId: versementId,
      ),
    );
    await _versements.replayFifo(ancien.familleId);
    return nouveau;
  });

  /// Un décaissement annulé rend le crédit plus grand, jamais plus petit :
  /// pas de contrôle D29 ici. Un `rembourseCotisation` annule aussi son
  /// ajustement lié (règle 31).
  Future<void> annulerDecaissement({
    required int decaissementId,
    String? motif,
  }) => _decaissements.transaction(() async {
    final decaissement = await _decaissements.parId(decaissementId);
    if (decaissement == null) {
      throw ValidationError('Décaissement $decaissementId inconnu.');
    }
    decaissement.annuler(); // refuse la double annulation.
    await _decaissements.annulerEcriture(decaissementId);
    if (decaissement.motif == MotifDecaissement.rembourseCotisation) {
      await _decaissements.annulerAjustementsLiees(decaissementId);
    }
  });

  Future<Versement> _requireVersement(int id) async {
    final versement = await _caisse.versementParId(id);
    if (versement == null) {
      throw ValidationError('Versement $id inconnu.');
    }
    if (!versement.estValide) {
      throw IllegalTransitionError('Écriture déjà annulée.');
    }
    return versement;
  }

  /// §4.9 : le crédit que donnerait l'opération en conservant les lettres
  /// existantes et les remboursements sortis. Négatif → refus avec détail S16.
  Future<void> _controleD29({
    required int familleId,
    required Versement annule,
    required int? remplacePar,
  }) async {
    final totalVersements = await _caisse.totalVersementsValides(familleId);
    final lettres = await _caisse.lettresValidesDeVersement(annule.id!);
    final remboursements = await _caisse.totalRemboursements(familleId);
    final projete = CreditProjete(
      versements: totalVersements - annule.montant.value + (remplacePar ?? 0),
      imputations: lettres,
      remboursements: remboursements,
    );
    if (projete.credit < 0) {
      throw InsufficientCreditError(
        'Correction impossible pour le moment : elle ferait passer le crédit '
        'à ${projete.credit} Ar ($remboursements Ar ont déjà été remboursés '
        'à la famille). Traitez l’anomalie d’abord — un reversement — puis '
        'rejouez (règle 31, D29).',
        projete: projete,
      );
    }
  }
}
