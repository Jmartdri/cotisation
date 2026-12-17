# Tâche 1.1 — Cycle de vie d'une Session

**Objectif métier** : Définir et piloter les périodes de cotisation (ce que l'opérateur valide, fige, puis clôture).
**Feature** : F1 — Sessions & Périodes de cotisation
**Dépend de** : [5.1 Fondations](5-1-fondation-domaine-persistence.md)
**Priorité** : P0

---

## Ce que l'utilisateur doit pouvoir faire

1. Créer une session en **brouillon** (libellé, dates, nb de mois) → l'échéancier des mois se génère.
2. Corriger une session **tant qu'elle est brouillon** ; ne plus pouvoir toucher aux dates ensuite.
3. **Valider** la session (`brouillon → active`) — dates figées.
4. Voir l'échéancier mois par mois (Janvier → Décembre, séquence 1..n).
5. La session se **clôture** à sa date de fin (`active → cloturee`).

## Travaux

### Commands (domaine, CQRS)
- [ ] `CreateSession(libelle, dateDebut, dateFin, nbMois)` → `brouillon` + génère les `SessionMois` (sequence 1..nbMois, enum mois, debut/fin, statut `a_venir`)
- [ ] `UpdateSessionDraft(...)` — autorisé **uniquement** en `brouillon` (règle 1, §4.1)
- [ ] `ValidateSession(id)` → `active`, dates figées
- [ ] `CloseSession(id)` → `cloturee` (déclenchée à `dateFin` par l'automate de la tâche 3.1, idempotent)

### Invariants (README §3.1, §4.1)
- [ ] **Chevauchement de sessions interdit** (règle 3, D10) — refus commande + garde base
- [ ] `nbMois == écart de mois entre dateDebut et dateFin`
- [ ] Session active/clôturée : modification des dates rejetée (seul le **brouillon** modifie les dates)
- [ ] Ordonnancement : `SessionMois.debut` croissant = ordre FIFO global (règle 17)

## Critères d'acceptation (DoD)

- [ ] Session 01/01/2026 × 12 mois → 12 `SessionMois` (JANV→DECEMBRE, sequence 1..12).
- [ ] Double validation → erreur de transition illégale.
- [ ] Modification dates session `active` → refus.
- [ ] S2 `[06/2026..05/2027]` avec S1 `[01/2026..12/2026]` → **refusé** (chevauchement).
- [ ] Couverture unit tests cycle de vie : 100 %.
