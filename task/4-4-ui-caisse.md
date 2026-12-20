# Tâche 4.4 — UI Caisse (Encaissements, Sorties, Ajustements)

**Objectif métier** : Faire vivre l'argent de la caisse à l'écran : encaisser, sortir, ajuster, rembourser — avec le solde toujours juste.
**Feature** : F4 — Argent en caisse (tranche UI ; moteurs 4.1–4.3 ✅ à leur livraison)
**Dépend de** : [4.1 Encaissements](4-1-inbound-money.md), [4.2 Sorties](4-2-outbound-money.md), [4.3 Ajustements](4-3-adjustment-engine.md), [3.2 UI Ouverture de Mois](3-2-ui-ouverture-mois.md)
**Priorité** : P0
**Fin de tâche** : APK arm64 — cycle argent complet utilisable à l'écran.

---

## Écrans

- [x] `versement_form_screen.dart` : livré en N2 sous le nom **S13/S14** (`versement_page.dart` + reçu) — famille → payeur → montant entier > 0 → date → référence ; imputations FIFO prévisualisées (S14) ; correction « annuler et ressaisir » (A3) ajoutée au lot 4.2.
- [x] `decaissement_form_screen.dart` : livré en 4.2 sous le nom **S18** (`decaissement_page.dart`) — motif obligatoire (D26) ; remboursement cotisation → simulation 3 lignes avant/après libération/après remboursement (règle 26) ; plafond = crédit contrôlé au service, bandeau arriéré non bloquant (C2).
- [x] `transactions_screen.dart` : livré par **S17** (`caisse_page.dart`) — journal global solde D37 + entrées/sorties de la période, sélecteur période, segment type, chips motifs, `LedgerRow` avec famille, tap → **S15** (`ecriture_detail_sheet.dart`) avec imputations liées, annulation par effets calculés et décomposition du refus D29 (**S16**). Journal par famille sur la fiche famille.
- [x] Tableau de bord : **S17** = solde de caisse (D37) + entrées/sorties de la période + FAB « + Versement » (coque N1) + « Décaisser » et export CSV de la période (A24) dans l'AppBar. Crédits en attente et arriérés : portés par la fiche famille (2.4) et l'Accueil complet (6.1/S01) — pas de doublon ici.
- [x] Écrans ajustements (4.3) : correction de versement (**S13 mode correction**, A3), remboursement de cotisation = ajustement + décaissement atomique (**S18**), annulation d'écriture avec annulation en chaîne de l'ajustement lié (**S15**, règle 31) ; traçabilité visible dans « Mouvements de caisse ». **Reporté en 6.5** : la feuille S07 « corriger le mois » (`corrigerMois`/`regulariser`, D34 seul geste non câblé) appartient à la fiche famille S05–S07.

## Critères d'acceptation (DoD)

- [x] Versement validé → solde + dûs + timeline actualisés **sans refresh manuel** — le journal S17, le solde et la fiche famille sont des flux Drift (`watchTransactionsGlobales`, `solde_famille`) ; les tests S15/S17/S18 relancent l'appareil et vérifient la relecture après écriture, sans redémarrage.
- [x] `rembourseCredit` > crédit : **impossible à valider** (bouton « Tout » plafonné au crédit, refus au service avec message en ligne) ; crédit jamais négatif (moteur 4.2, couverture 100 %).
- [x] Toute écriture annulée est contre-passée, jamais modifiée (D28) — visible à l'écran : statut « Annulée » + lien `remplace` dans S15 et le journal.
- [x] AsyncValue.when sur les flux ; montants entiers via `AmountText` ; analyze 0 issue ; 315 tests verts ; APK arm64 livré. Exception tracée : **O1** `traitePar: 1` en dur (S18 + modes S13) jusqu'à l'identité opérateur (5.2/S25) — **fermée par 5.2** (`10b7dff`) : les pages écrivent l'utilisateur courant.
