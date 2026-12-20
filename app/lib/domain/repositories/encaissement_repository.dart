import '../models/imputation.dart';
import '../models/versement.dart';
import '../services/financial/fifo_engine.dart';

/// Port de caisse (tâche 4.1) : écritures `Versement` / `Imputation` et
/// lectures du crédit. Les écritures groupées sont **atomiques** : un
/// encaissement et son lettrage forment une seule transaction.
abstract interface class EncaissementRepository {
  /// Dettes de la famille encore lettrables : statuts
  /// `enAttente`/`partiel`, **tous mois** — c'est l'engine qui applique la
  /// règle 16 (mois ouvert) avec le drapeau porté par chaque cible.
  Future<List<CibleFifo>> ciblesDeFamille(int familleId);

  /// Versements valides de la famille avec reste à lettrer > 0, datés,
  /// chacun muni de son compteur de lettres déjà posées.
  Future<List<VersementFifo>> versementsImputables(int familleId);

  /// Familles ayant à la fois un crédit vivant et une dette lettrable
  /// — la liste de passage du déclencheur b.
  Future<Set<int>> famillesImputables();

  /// Déclencheur a : la ligne `Versement` et ses lettres, une seule écriture
  /// logique (règle 18a). Retourne le versement muni de son id.
  Future<Versement> enregistrerVersementEtLettrage({
    required Versement versement,
    required List<LettreFifo> lettres,
  });

  /// Écrit des lettres sur des versements déjà enregistrés (déclencheur b,
  /// rejeu) : imputations + `montant_paye` + statuts, une seule transaction.
  Future<void> appliquerLettrage({
    required Map<int, List<LettreFifo>> lettresParVersement,
    required DateTime date,
  });

  /// Remise à plat pour le rejeu : imputations valides de la famille →
  /// `annulee`, obligations non annulées repartent payé 0 / `enAttente`.
  /// Rien n'est supprimé (D28).
  Future<void> annulerLettragesDeFamille(int familleId);

  /// Crédit famille (vue `solde_famille`) : lu à l'instant, jamais stocké.
  Future<int> soldeFamille(int familleId);

  Stream<int> watchSoldeFamille(int familleId);

  /// Lettres d'une obligation, SEQ FIFO en tête — timeline du lettrage.
  Stream<List<Imputation>> watchImputations(int obligationId);

  // --- Contre-passation et contrôles D29 (tâche 4.2) ---------------------

  /// Regroupe les écritures liées d'une même commande en une transaction.
  Future<T> transaction<T>(Future<T> Function() action);

  Future<Versement?> versementParId(int id);

  /// Écriture `Versement` insérée **sans lettres** : le rejeu FIFO suit
  /// immédiatement (annulation-ressaisie, règle 31).
  Future<Versement> insererVersementSansLettrage(Versement versement);

  /// Contre-passation : statut `annule` seulement (D28).
  Future<void> annulerVersementEcriture(int versementId);

  /// Σ versements valides de la famille (formule du crédit, règle 20).
  Future<int> totalVersementsValides(int familleId);

  /// Σ imputations valides du versement (argent déjà lettré avec lui).
  Future<int> lettresValidesDeVersement(int versementId);

  /// Σ décaissements valides qui débitent le crédit (règle 24).
  Future<int> totalRemboursements(int familleId);
}
