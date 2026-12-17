# Tâche 2.1 — Familles & Personnes

**Objectif métier** : Tenir l'annuaire — les gens (Personnes) et les groupes qui cotisent (Familles).
**Feature** : F2 — Familles & Membres (la cotisation solidaire)
**Dépend de** : [5.1 Fondations](5-1-fondation-domaine-persistence.md), [1.1 Cycle de vie](1-1-cycle-vie-session.md)
**Priorité** : P0

---

## Ce que l'utilisateur doit pouvoir faire

1. Enregistrer une **Personne** (entité propre, indépendante de sa famille du moment).
2. Créer une **Famille** et l'inscrire à la session active (`AdhesionCotisation`).
3. Consulter une famille à jamais, même sortie (soft delete, D19).

## Travaux

- [ ] `CreatePersonne(nom, prenom)` — une Personne existe sans famille
- [ ] `CreateFamille(nom, membresInitiaux[])` → crée `Famille (statut active)` + `AdhesionCotisation(famille, sessionActive, debutEffet = 1er mois couvert)` + `AdhesionFamille` pour chaque membre initial (`debutEffet` = mois d'effet)
- [ ] **Une seule AdhesionCotisation ACTIVE par famille** (règle 3, D10) — garde commande + index partiel
- [ ] Queries : `watchFamilles(sessionId)`, `watchFamille(id)` (historique complet : adhésions, membres passés), `searchPersonnes(terme)`
- [ ] Toute modification directe (nom famille, personne) → tracée dans `JournalAudit` (règle 31)

## Critères d'acceptation (DoD)

- [ ] Une Personne peut exister sans aucune adhésion.
- [ ] Deux adhésions `active` pour la même famille → refus.
- [ ] Famille sortie : toujours consultable avec tout son historique ; aucune suppression physique.
- [ ] Modification du nom d'une famille → ligne `JournalAudit` (avant/après/auteur).
- [ ] Couverture unit tests : 100 %.
