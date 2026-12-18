# Tâche 2.3 — Reconduction des Familles

**Statut : ✅ terminée** (commit `38f759d`, 18/12/2026) — moteur pur, pas d'APK (règle : build seulement si UI change ; APK suivant en 2.4).

**Objectif métier** : Passer d'une session à l'autre sans rien perdre — l'opérateur **clique les familles** à reconduire (100 % opérateur, D13).
**Feature** : F2 — Familles & Membres (la cotisation solidaire)
**Dépend de** : [2.2 Mouvements de membres](2-2-membres-mouvements.md), [1.1 Cycle de vie](1-1-cycle-vie-session.md)
**Priorité** : P1

---

## Ce que l'utilisateur doit pouvoir faire (§4.5)

1. Créer la nouvelle session en brouillon (1.1).
2. Voir la liste des **familles actives de la session précédente**.
3. **Cocher** les familles à reconduire ; ajuster les membres par famille pendant le brouillon.
4. **Valider en bloc** ou famille par famille → crée les `AdhesionCotisation` de la nouvelle session.
5. Aucune validation côté famille : pas de statut « en attente », pas de relance.

## Travaux

- [x] `ReconduireFamille(familleId, nouvelleSessionId)` → `AdhesionCotisation` effet au **premier mois de la nouvelle session** (règle 4, D8)
- [x] `ReconduireEnBloc(sessionId, listeFamilles[])` — transaction unique, atomique
- [x] **O4 (non tranché, gestion provisoire)** : la nouvelle adhésion est créée en statut `planifiee` ; l'automate d'ouverture (3.1) bascule l'ancienne à `venue_a_terme` et la nouvelle à `active` au 1er mois de la nouvelle session. Centralisé, marqué `// O4 pending`.
- [x] Les membres peuvent être ajoutés/retirés pendant le brouillon → leurs dates d'effet suivent la règle commune (2.2) — rien de spécifique ici : les `AdhesionFamille` ne dépendent pas de la session.
- [x] Query : `watchFamillesActives(sessionPrecedente)` → liste de reconduction (familles `sortie` exclues, O3)

## Critères d'acceptation (DoD)

- [x] Reconduction de 10 familles en bloc → 10 adhésions `planifiee`, effet au 1er mois de la nouvelle session.
- [x] Retirer un membre pendant le brouillon → il ne compte pas dans la nouvelle session dès son mois d'effet. (Cas 2.2 : le retrait ferme la période d'effet indépendamment de la session ; test `membership_service_test`.)
- [x] À l'ouverture du 1er mois de la nouvelle session (3.1) : ancienne adhésion `venue_a_terme`, nouvelle `active` — jamais deux `active` simultanées (D10, garde d'unicité du dépôt vérifiée sur SQLite réel).
- [x] Refuser une famille dont la session cible chevauche l'adhésion active → message explicite (« déjà inscrite dans cette session », ou cible hors période).
- [x] Couverture unit tests : 100 % du service reconduction (0 ligne non couverte, 9 tests + 2 tests SQLite réel).

## Notes d'implémentation (18/12/2026)

- Service `lib/domain/services/reconduction_service.dart`.
- `activerAdhesionsPlanifiees(sessionId)` = la bascule O4 : garde temporelle (rien ne bascule avant le 1er du premier mois de la session) puis, par adhésion `planifiee` : ancienne active → `venueATerme` clôturée à la **veille** de l'effet (`fin_effet` exclusive = continuité exacte), nouvelle → `active` avec sa période d'effet d'origine. C'est le point d'appel de l'automate 3.1.
- Port `FamilleRepository` : `adhesionsPlanifieesDeSession` (+1, impl Drift + fake).
- O3 : une famille `sortie` n'est jamais proposée à la reconduction (`watchFamillesActives` filtre) et une reconduction vers elle est refusée par erreur explicite.
