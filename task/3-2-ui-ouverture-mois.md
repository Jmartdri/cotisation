# Tâche 3.2 — UI Ouverture de Mois & Facturation

**Objectif métier** : Ouvrir le mois de cotisation à l'écran et voir qui doit quoi.
**Feature** : F3 — Facturation mensuelle (tranche UI ; moteur 3.1 ✅ à sa livraison)
**Dépend de** : [3.1 Ouverture de mois](3-1-ouverture-mois.md), [2.4 UI Familles & Membres](2-4-ui-familles-membres.md)
**Priorité** : P0
**Fin de tâche** : bouton « Ouvrir le mois » à l'écran + vu des dûs par famille et par mois.

---

## Écrans

- [ ] Carte « Mois en attente d'ouverture » au tableau de bord : action **Ouvrir le mois** (confirmation + résumé prévisionnel : familles × effectif × barème)
- [ ] `mois_detail_screen.dart` : dû par famille (dû net de la vue `obligation_detail`), statut (en attente/partiel/solde/annulée), total du mois
- [ ] Alerte mois déjà ouvert / session en cours non clôturée → message explicite (automate 3.1 vs action manuelle)
- [ ] Drill-down famille : ses obligations des 12 derniers mois

## Critères d'acceptation (DoD)

- [ ] Ouverture de mois à l'écran → obligations créées atomiquement, listes à jour sans refresh.
- [ ] Impossible d'ouvrir deux fois le même mois (garde moteur remontée proprement à l'écran).
- [ ] Totaux écran == totaux base (test d'intégration) ; montants via `AmountText` uniquement.
- [ ] AsyncValue.when partout ; zéro hardcode ; analyze 0 issue ; tests verts ; APK arm64 livré.
