# Tâche 4.4 — UI Caisse (Encaissements, Sorties, Ajustements)

**Objectif métier** : Faire vivre l'argent de la caisse à l'écran : encaisser, sortir, ajuster, rembourser — avec le solde toujours juste.
**Feature** : F4 — Argent en caisse (tranche UI ; moteurs 4.1–4.3 ✅ à leur livraison)
**Dépend de** : [4.1 Encaissements](4-1-inbound-money.md), [4.2 Sorties](4-2-outbound-money.md), [4.3 Ajustements](4-3-adjustment-engine.md), [3.2 UI Ouverture de Mois](3-2-ui-ouverture-mois.md)
**Priorité** : P0
**Fin de tâche** : APK arm64 — cycle argent complet utilisable à l'écran.

---

## Écrans

- [ ] `versement_form_screen.dart` : famille → payeur → montant entier > 0 → date → référence (§4.2, 1 écran) ; imputations FIFO prévisualisées avant validation
- [ ] `decaissement_form_screen.dart` : motif **obligatoire** ; motif remboursement cotisation → **simulation crédit** avant → après libération → après remboursement (règle 26) + refus en ligne si > crédit (O6)
- [ ] `transactions_screen.dart` : timeline entrées vertes / sorties rouges, filtre motif ; `transaction_detail_screen.dart` avec imputations liées + bouton « Contre-passer » (motif de refus D29 affiché si bloqué)
- [ ] Tableau de bord : solde caisse, crédits en attente (D20), arriérés ; FAB « Nouveau versement »
- [ ] Écrans ajustements (4.3) : annulation d'obligation, correction, avec traçabilité journal visible

## Critères d'acceptation (DoD)

- [ ] Versement validé → solde + dûs + timeline actualisés **sans refresh manuel** (test intégration flux complet).
- [ ] `rembourseCredit` > crédit : **impossible à valider** (validation en ligne) ; crédit jamais négatif.
- [ ] Toute écriture annulée est contre-passée, jamais modifiée (D28) — visible à l'écran.
- [ ] AsyncValue.when partout ; zéro hardcode ; montants entiers `AmountText` ; analyze 0 issue ; tests verts ; APK arm64 livré.
