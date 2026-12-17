# Tâche 2.3 — Reconduction des Familles

**Objectif métier** : Passer d'une session à l'autre sans rien perdre — l'opérateur **clique les familles** à reconduire (100 % opérateur, D13).
**Feature** : F2 — Familles & Membres (la cotisation solidaire)
**Dépend de** : [2.2 Mouvements de membres](2-2-mouvements-membres.md), [1.1 Cycle de vie](1-1-cycle-vie-session.md)
**Priorité** : P1

---

## Ce que l'utilisateur doit pouvoir faire (§4.5)

1. Créer la nouvelle session en brouillon (1.1).
2. Voir la liste des **familles actives de la session précédente**.
3. **Cocher** les familles à reconduire ; ajuster les membres par famille pendant le brouillon.
4. **Valider en bloc** ou famille par famille → crée les `AdhesionCotisation` de la nouvelle session.
5. Aucune validation côté famille : pas de statut « en attente », pas de relance.

## Travaux

- [ ] `ReconduireFamille(familleId, nouvelleSessionId)` → `AdhesionCotisation` effet au **premier mois de la nouvelle session** (règle 4, D8)
- [ ] `ReconduireEnBloc(sessionId, listeFamilles[])` — transaction unique, atomique
- [ ] **O4 (non tranché, gestion provisoire)** : la nouvelle adhésion est créée en statut `planifiee` ; l'automate d'ouverture (3.1) bascule l'ancienne à `venue_a_terme` et la nouvelle à `active` au 1er mois de la nouvelle session. Centralisé, marqué `// O4 pending`.
- [ ] Les membres peuvent être ajoutés/retirés pendant le brouillon → leurs dates d'effet suivent la règle commune (2.2)
- [ ] Query : `watchFamillesActives(sessionPrecedente)` → liste de reconduction

## Critères d'acceptation (DoD)

- [ ] Reconduction de 10 familles en bloc → 10 adhésions `planifiee`, effet au 1er mois de la nouvelle session.
- [ ] Retirer un membre pendant le brouillon → il ne compte pas dans la nouvelle session dès son mois d'effet.
- [ ] À l'ouverture du 1er mois de la nouvelle session (3.1) : ancienne adhésion `venue_a_terme`, nouvelle `active` — jamais deux `active` simultanées (D10).
- [ ] Refuser une famille dont la session cible chevauche l'adhésion active → message explicite.
- [ ] Couverture unit tests : 100 % du service reconduction.
