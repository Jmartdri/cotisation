import '../errors.dart';
import '../values/montant.dart';
import '../values/statuts.dart';

/// Dette de cotisation d'une famille pour un mois (README §2).
/// `effectif` et `montantDue` sont **figés à la création** (D28, D31) ;
/// le dû ne baisse que par ajustement valide (D34).
class ObligationMensuelle {
  const ObligationMensuelle({
    required this.id,
    required this.adhesionCotisationId,
    required this.sessionMoisId,
    required this.baremeId,
    required this.effectif,
    required this.montantDue,
    required this.montantPaye,
    required this.totalAjustements,
    required this.statut,
    this.totalLignes,
  });

  /// Usine de l'ouverture de mois : `montant_due = barème × effectif`, figé.
  factory ObligationMensuelle.facturer({
    required int adhesionCotisationId,
    required int sessionMoisId,
    required int baremeId,
    required int effectif,
    required Montant montantBareme,
  }) {
    if (effectif <= 0) {
      throw ValidationError(
        'Une obligation suppose un effectif > 0 (reçu: $effectif).',
      );
    }
    return ObligationMensuelle(
      id: null,
      adhesionCotisationId: adhesionCotisationId,
      sessionMoisId: sessionMoisId,
      baremeId: baremeId,
      effectif: effectif,
      montantDue: Montant.derive(montantBareme.value * effectif),
      montantPaye: Montant.zero,
      totalAjustements: Montant.zero,
      statut: StatutObligation.enAttente,
    );
  }

  final int? id;
  final int adhesionCotisationId;
  final int sessionMoisId;

  /// Barème appliqué, tracé (D9).
  final int baremeId;
  final int effectif;

  /// Dû d'origine, **jamais modifié** — le dû reste explicable (D34).
  final Montant montantDue;

  /// Dérivé : Σ imputations valides (règle 20).
  final Montant montantPaye;

  /// Dérivé : Σ ajustements valides.
  final Montant totalAjustements;
  final StatutObligation statut;

  /// 6.7 : Σ lignes actives (facture par personne), lu de la vue. Null =
  /// facture d'avant la bascule ou entité de test sans lignes — le dû d'
  /// origine sert de source. La garde de paiement porte sur cette source.
  final Montant? totalLignes;

  /// Source du dû : Σ lignes actives quand elles existent (6.7), sinon le dû
  /// d'origine figé. Jamais stocké.
  Montant get _sourceDu => totalLignes ?? montantDue;

  /// Dû net = source du dû − Σ ajustements valides (calculé, jamais stocké).
  Montant get montantDuNet => _sourceDu - totalAjustements;

  /// Reste à encaisser sur cette obligation.
  Montant get resteDu => montantDuNet - montantPaye;

  bool get estAnnulee => statut == StatutObligation.annulee;
  bool get estSoldee => statut == StatutObligation.solde;

  /// Applique un paiement/imputation de [montant] ; statut recalculé.
  ObligationMensuelle avecPaiement(Montant montant) {
    if (estAnnulee) {
      throw IllegalTransitionError('Obligation annulée : plus aucun paiement.');
    }
    final paye = montantPaye + montant;
    if (paye > montantDuNet) {
      throw ValidationError(
        'Paiement (${paye.value}) supérieur au dû net (${montantDuNet.value}).',
      );
    }
    return copyWith(
      montantPaye: paye,
      statut: paye == montantDuNet
          ? StatutObligation.solde
          : StatutObligation.partiel,
    );
  }

  /// Applique un ajustement valide de [montant] (D34) ; dû net recalculé.
  ObligationMensuelle avecAjustement(Montant montant) {
    if (estAnnulee) {
      throw IllegalTransitionError('Obligation déjà annulée.');
    }
    if (montant > montantDuNet) {
      throw ValidationError(
        'Ajustement (${montant.value}) > dû net (${montantDuNet.value}) : refusé (règle 25).',
      );
    }
    final total = totalAjustements + montant;
    final net = _sourceDu - total;
    return copyWith(
      totalAjustements: total,
      statut: net.isZero
          ? StatutObligation.annulee
          : (montantPaye >= net ? StatutObligation.solde : statut),
    );
  }

  ObligationMensuelle copyWith({
    int? id,
    int? adhesionCotisationId,
    int? sessionMoisId,
    int? baremeId,
    int? effectif,
    Montant? montantDue,
    Montant? montantPaye,
    Montant? totalAjustements,
    StatutObligation? statut,
    Montant? totalLignes,
  }) {
    return ObligationMensuelle(
      id: id ?? this.id,
      adhesionCotisationId: adhesionCotisationId ?? this.adhesionCotisationId,
      sessionMoisId: sessionMoisId ?? this.sessionMoisId,
      baremeId: baremeId ?? this.baremeId,
      effectif: effectif ?? this.effectif,
      montantDue: montantDue ?? this.montantDue,
      montantPaye: montantPaye ?? this.montantPaye,
      totalAjustements: totalAjustements ?? this.totalAjustements,
      statut: statut ?? this.statut,
      totalLignes: totalLignes ?? this.totalLignes,
    );
  }
}
