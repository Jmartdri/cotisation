import '../../values/montant.dart';

/// Lettrage FIFO **pur** (README §3.4 règles 16–19) : aucune I/O, aucune
/// base — uniquement des cibles et des montants. C'est la pièce que les
/// property tests matraquent ; les repositories, eux, ne font que porter
/// les lignes.

/// Dette candidate au lettrage : obligation avec son mois d'appartenance.
/// Le drapeau [moisOuvert] porte la règle 16 : un mois `aVenir` n'est
/// jamais lettré, fût-il la dette la plus ancienne.
class CibleFifo {
  const CibleFifo({
    required this.obligationId,
    required this.moisDebut,
    required this.duNet,
    required this.paye,
    required this.moisOuvert,
  });

  final int obligationId;
  final DateTime moisDebut;

  /// Dû net : montant_due figé − Σ ajustements valides (jamais stocké).
  final Montant duNet;
  final Montant paye;
  final bool moisOuvert;

  Montant get resteDu => duNet - paye;

  bool get lettrable => moisOuvert && resteDu.isPositive;

  CibleFifo avecPaiement(Montant montant) => CibleFifo(
    obligationId: obligationId,
    moisDebut: moisDebut,
    duNet: duNet,
    paye: paye + montant,
    moisOuvert: moisOuvert,
  );
}

/// Lettrage décidé par l'engine sur une obligation.
class LettreFifo {
  const LettreFifo({
    required this.obligationId,
    required this.montant,
    required this.seqFifo,
  });

  final int obligationId;
  final Montant montant;

  /// Rang du lettrage **dans la chronologie du versement** (traçabilité).
  final int seqFifo;
}

/// Résultat de l'application d'un montant disponible sur des cibles.
class PlanFifo {
  const PlanFifo({required this.lettres, required this.reliquat});

  final List<LettreFifo> lettres;

  /// Non absorbé → crédit famille (règle 19, vue `solde_famille`).
  final Montant reliquat;
}

/// Un versement avec ce qu'il lui reste à lettrer et son compteur de
/// lettres déjà posées (le `seq_fifo` reprend où il s'est arrêté, §5.1).
class VersementFifo {
  const VersementFifo({
    required this.versementId,
    required this.date,
    required this.restant,
    this.seqCourant = 0,
  });

  final int versementId;
  final DateTime date;
  final Montant restant;
  final int seqCourant;
}

/// Applique [disponible] sur les cibles ouvertes, mois le plus ancien
/// d'abord (règle 17), à raison de `min(disponible, reste du)` par
/// obligation (règle 19). La numérotation reprend à [seqDepart].
PlanFifo planFifo({
  required List<CibleFifo> cibles,
  required Montant disponible,
  int seqDepart = 1,
}) {
  final ordonnees = cibles.where((c) => c.lettrable).toList()
    ..sort((a, b) {
      final parMois = a.moisDebut.compareTo(b.moisDebut);
      return parMois != 0 ? parMois : a.obligationId.compareTo(b.obligationId);
    });
  final lettres = <LettreFifo>[];
  var reste = disponible;
  var seq = seqDepart;
  for (final cible in ordonnees) {
    if (!reste.isPositive) break;
    final montant = reste < cible.resteDu ? reste : cible.resteDu;
    lettres.add(
      LettreFifo(
        obligationId: cible.obligationId,
        montant: montant,
        seqFifo: seq++,
      ),
    );
    reste = reste - montant;
  }
  return PlanFifo(lettres: lettres, reliquat: reste);
}

/// Résultat du passage de tous les versements d'une famille sur ses cibles.
class ResultatLetrage {
  const ResultatLetrage({
    required this.lettresParVersement,
    required this.ciblesMaj,
  });

  /// Lettres à poser, groupées par versement (les lignes `Imputation` à écrire).
  final Map<int, List<LettreFifo>> lettresParVersement;

  /// Cibles telles qu'après lettrage — `montant_paye` et statut en sortie.
  final List<CibleFifo> ciblesMaj;
}

/// Déclencheurs a et b confondus : les versements valides **les plus anciens
/// d'abord**, chacun passé en FIFO sur les cibles ouvertes (règle 18).
/// [cibles] n'est pas modifié : le résultat porte l'état d'après.
/// [plafond] (D29, tâche 4.2) : le total imputé ne peut dépasser le crédit
/// net des remboursements — les versements les plus récents sont privés.
ResultatLetrage lettrerFamille({
  required List<VersementFifo> versements,
  required List<CibleFifo> cibles,
  Montant? plafond,
}) {
  final ordonnees = [...versements]
    ..sort((a, b) {
      final parDate = a.date.compareTo(b.date);
      return parDate != 0 ? parDate : a.versementId.compareTo(b.versementId);
    });
  var etat = [...cibles];
  final lettres = <int, List<LettreFifo>>{};
  var budget = plafond;
  for (final versement in ordonnees) {
    if (!versement.restant.isPositive) continue;
    if (budget != null && !budget.isPositive) continue;
    final disponible = budget == null || versement.restant < budget
        ? versement.restant
        : budget;
    final plan = planFifo(
      cibles: etat,
      disponible: disponible,
      seqDepart: versement.seqCourant + 1,
    );
    if (plan.lettres.isEmpty) continue;
    lettres[versement.versementId] = plan.lettres;
    if (budget != null) {
      final impute = plan.lettres.fold(
        Montant.zero,
        (somme, l) => somme + l.montant,
      );
      budget = budget - impute;
    }
    etat = [
      for (final c in etat)
        plan.lettres
            .where((l) => l.obligationId == c.obligationId)
            .fold(c, (maj, l) => maj.avecPaiement(l.montant)),
    ];
  }
  return ResultatLetrage(lettresParVersement: lettres, ciblesMaj: etat);
}
