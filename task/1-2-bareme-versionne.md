# Tâche 1.2 — Barème Versionné

**Objectif métier** : Fixer et faire évoluer le prix de la cotisation (par tête et par mois) sans jamais réécrire le passé.
**Feature** : F1 — Sessions & Périodes de cotisation
**Dépend de** : [1.1 Cycle de vie](1-1-cycle-vie-session.md)
**Priorité** : P0

---

## Ce que l'utilisateur doit pouvoir faire

1. Définir le barème d'une session (montant/tête/mois).
2. Changer le montant **en cours de session** : l'ancien montant reste l'historique, le nouveau s'applique au mois de sa `date_debut`.
3. Consulter l'historique des montants d'une session.

## Travaux

### Commands
- [ ] `CreateBareme(sessionId, montant, dateDebut, dateFin)` — nouvel enregistrement ; l'ancien passe `actif = false` (dateFin ajustée), **jamais modifié autrement**
- [ ] En `brouillon` : le barème est modifiable (un seul enregistrement)

### Invariants (README §3.1 règle 2, D9)
- [ ] `dateDebut` = **1er d'un mois**
- [ ] Périodes **non chevauchantes** par session (exclusion sur `[dateDebut, dateFin]`)
- [ ] **Un seul enregistrement actif à la fois** par session
- [ ] Historique immuable ; `bareme_id` tracé sur chaque obligation (tâche 3.1)

### Queries
- [ ] `baremeActif(sessionId)`
- [ ] `baremeAppliqueAu(sessionId, premierDuMois)` — consommé par l'ouverture de mois (3.1)
- [ ] `watchHistoriqueBaremes(sessionId)` → Stream

## Critères d'acceptation (DoD)

- [ ] Barème débutant le 15 du mois → **refusé**.
- [ ] Deux périodes qui se recoupent d'un seul jour → **refusé**.
- [ ] Changement au 01/03 : `baremeAppliqueAu(01/02)` = ancien, `(01/03)` = nouveau.
- [ ] L'ancien enregistrement reste consultable, montant d'origine intact.
- [ ] Couverture unit tests : 100 % du service barème.
