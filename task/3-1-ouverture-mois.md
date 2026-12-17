# Tâche 3.1 — Ouverture de Mois (La Facturation)

**Objectif métier** : Chaque 1er du mois, le système **crée la facture de tout le monde** : le dû de chaque famille est né, figé, définitif. Rien ne bougera plus dans le mois.
**Feature** : F3 — Facturation mensuelle
**Dépend de** : [1.2 Barème](1-2-bareme-versionne.md), [2.2 Mouvements de membres](2-2-membres-mouvements.md)
**Priorité** : P0 — l'automate central du système (D31)

---

## Ce qui doit se passer tout seul (traitement du 1er, §4.3)

1. Pour chaque famille dont l'`AdhesionCotisation` couvre le mois : `effectif au 1er` × `barème en vigueur` → `ObligationMensuelle` **figée** (`montantDue`, `baremeId`, statut `en_attente`).
2. Le `SessionMois` passe `ouvert` (+ `ouvert_le`) — traitement **idempotent**.
3. **Imputer le crédit disponible** de la famille sur la nouvelle obligation (déclencheur b, règle 18 — branché par la tâche 4.1).
4. Ensuite la vie de l'obligation : `en_attente → partiel → solde`, ou `annulee` par ajustement total (4.3).

> « Rien ne change dans le mois ouvert : les entrées et sorties saisies pendant le mois n'agissent qu'à partir du mois suivant. » (§4.3)

## Travaux

- [ ] `openMonth(targetMonth)` — **idempotent** (exécuté 2 fois = 1 effet)
- [ ] **Rattrapage** : au démarrage de l'app, ouvrir tous les mois dont le 1er est passé et non ouverts (app éteinte le 1er)
- [ ] Couverture famille : `debutEffet` inclus → `finEffet` **exclu** (règle 12) ; famille sortie → plus d'obligation après `finEffet`, les ouvertes restent dues
- [ ] Bascule reconduction (2.3/O4) : à l'ouverture du 1er mois d'une nouvelle session, `planifiee → active` et ancienne → `venue_a_terme`
- [ ] Clôture automatique : `dateFin` dépassée → session `cloturee` (§4.1)
- [ ] Hook `onMonthOpened(famille, obligation)` → consommé par le FIFO crédit (4.1)
- [ ] Horloge injectée (`Clock`) — jamais de `DateTime.now()` non testable

## Critères d'acceptation (DoD)

- [ ] Ouverture janvier (4 membres, 10 Ar) → obligation 40 Ar, `en_attente`, figée.
- [ ] `openMonth(janvier)` × 3 → une seule obligation (idempotence).
- [ ] Redémarrage le 10/02 sans avoir tourné le 01/02 → rattrapage correct.
- [ ] `finEffet = 01/03` → plus d'obligation dès mars ; janv./févr. restent dues (règle 27, §4.6).
- [ ] Barème changé au 01/02 : janvier = ancien, février = nouveau (`baremeId` distincts).
- [ ] **Exemple §5.1 README** (famille Rakoto) reproduit à l'identique (janv. 40/40 solde, févr. 30 par crédit, mars partiel −5).
- [ ] Couverture unit tests de l'automate : 100 %.
