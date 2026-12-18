# Tâche 3.1 — Ouverture de Mois (La Facturation)

**Statut : ✅ terminée** (commit `504ec35`, 18/12/2026) — moteur pur, pas d'APK (règle : build seulement si UI change ; APK suivant en 3.2).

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

- [x] `openMonth(targetMonth)` — **idempotent** (exécuté 2 fois = 1 effet). La cible est implicite : tous les mois dus (1er atteint, non ouvert).
- [x] **Rattrapage** : au démarrage de l'app, ouvrir tous les mois dont le 1er est passé et non ouverts (app éteinte le 1er) — dans l'ordre chronologique.
- [x] Couverture famille : `debutEffet` inclus → `finEffet` **exclu** (règle 12) ; famille sortie → plus d'obligation après `finEffet`, les ouvertes restent dues. La famille n'est factifiée qu'à partir de son **1er mois d'existence** (`debut_effet`) — jamais avant.
- [x] Bascule reconduction (2.3/O4) : à l'ouverture du 1er mois d'une nouvelle session, `planifiee → active` et ancienne → `venue_a_terme` (veille de l'effet). // O4 pending
- [x] Clôture automatique : `dateFin` dépassée → session `cloturee` (§4.1).
- [x] Hook `onMoisOuvert(sessionId, premier)` → consommé par le FIFO crédit (4.1). Appelé **dans la transaction du mois**, après figeage des obligations.
- [x] Horloge injectée (`Horloge`) — le domaine ne lit jamais l'heure système (garde architecture_test).

## Critères d'acceptation (DoD)

- [x] Ouverture janvier (4 membres, 10 Ar) → obligation 40 Ar, `en_attente`, figée. (`ouverture_mois_service_test` : obligation due = effectif × barème, statut `en_attente`.)
- [x] `openMonth()` × 3 → une seule obligation (idempotence) — garde `moisEstOuvert` + index unique `ux_obligation_non_annulee` vérifié sur SQLite réel.
- [x] Redémarrage le 10/02 sans avoir tourné le 01/02 → rattrapage correct (mois ouverts dans l'ordre chronologique).
- [x] `finEffet = 01/03` → plus d'obligation dès mars (fin exclusive, règle 12) ; janv./févr. restent dues.
- [x] Barème changé au 01/02 : janvier = ancien, février = nouveau (`appliquantAu` renvoie l'enregistrement dont la période couvre le 1er).
- [ ] **Exemple §5.1 README** (Rakoto : janv. 40/40 solde, févr. 30 par crédit, mars partiel −5) — la **facturation** (janv.) est produite par 3.1 ; le **solde par crédit** et le **partiel** sont la branche 4.1 (FIFO `onMoisOuvert`) + 4.2/4.3. Ce DoD complet se clôture en 4.x.
- [x] Couverture unit tests de l'automate : 100 % (0 ligne non couverte, 10 tests + 2 SQLite réel).

## Notes d'implémentation (18/12/2026)

- Service `lib/domain/services/ouverture_mois_service.dart` ; port `ObligationRepository` (+ impl Drift `obligation_repository_impl.dart`).
- Ordre d'un cycle `openMonth()` : bascule O4 → clôtures échues → mois dus triés par date. **Un mois = une transaction unique** (calculs hors transaction — la base est `READ UNCOMMITTED`, pas d'imbrication drift).
- `total_ajustements` n'est **pas stocké** (D34 : calculé) — la vue `obligation_detail` le dérive par JOIN ; la table obligation ne porte que `montant_due`, `montant_paye`, `statut`.
- Nouveaux ports : `SessionRepository.majMois` + `cloturerSessionsEchues` ; `FamilleRepository.adhesionsCouvrantMois` + `adhesionsPlanifieesDeToutesSessions` + `moisEstOuvert` + `ouvrirMois` (transaction d'écriture par mois).
- `onMoisOuvert` = l'accroche exacte où 4.1 branchera l'imputation FIFO du crédit (déclencheur b, règle 18).
