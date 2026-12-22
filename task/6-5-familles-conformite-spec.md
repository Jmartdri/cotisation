# Tâche 6.5 — Familles et fiches conformes à la spec (S02–S12)

**Objectif métier** : Les écrans familles existent (2.4 ✅) mais pas au niveau de la spec README_UI : la fiche famille S04 doit répondre « cette famille, où en est-elle ? » sans empiler de navigation.
**Feature** : N3 de l'analyse d'écarts (moteurs 2.1/2.2 ✅ faits)
**Dépend de** : [Analyse d'écarts UI](analyse-ecarts-ui.md) ; **D36** (famille hors session : en attente — arbitrage en file) conditionne l'interrupteur d'inscription de S03 ; [4.2 Sorties](4-2-outbound-money.md) alimente l'onglet Argent (S11) et les feuilles S15–S16.
**Priorité** : P1
**Fin de tâche** : APK arm64 — S02/S04 conformes, onglets Mois/Membres/Argent.

---

## Travail

### S02 — Liste des familles (compléments)

- [x] Recherche aussi sur les **membres** (tuile « Rakoto · +2 »).
- [x] Chips Toutes / En retard / Avec crédit / Sorties ; tri par défaut = manque décroissant (S1).
- [x] `FamilyTile` à 3 chiffres (reste dû, crédit, cotisation mensuelle) — composants `AmountText` existants.
- [x] Badge « reconduite pour N+1 » quand une inscription est `planifiée` (O4, moteur ✅).

### S04 — Fiche famille (refonte)

- [x] En-tête : 3 chiffres + effet sur le dû (« Au 1ᵉʳ avril : 3 → 4 membres ») + `MonthStrip` (frise des mois de la session : soldé / partiel / en attente / crédit).
- [x] **Onglets Mois · Membres · Argent** (remplace l'affichage obligations seules).
- [x] Barre d'actions : Versement (→ `/versement/nouveau?familleId=`, ✅ prêt depuis N2), Rembourser le crédit (A12 — attend 4.2), Résilier (menu, → S12).

### S05–S07 — Mois + détail + corriger le mois (feuilles)

- [x] Vue « mois à venir » distincte du passé ; calcul dépliable « effectif figé × tarif en vigueur » ; « payé par » (dernier payeur, lecture `dernierPayeurDeFamille` ✅ écrits en N2).
- [x] **S07 `corrigerMois`** (récupéré de 4.4, 20/12) : feuille de correction d'une obligation — baisse/soldage manuel **jamais à la hausse** (O6), `AdjustmentService.regulariser` ✅ au moteur, libération de l'excédent vers le crédit, remboursement de cotisation intégré (ajustement + décaissement dans une transaction, O7).

### S08–S10 — Membres (feuilles)

- [x] `ImpactPreview` systématique sur date : « Effet le 1ᵉʳ avril : 30 → 40 Ar par mois » (les calculs existent au moteur 2.2, les feuilles 2.4 les affichent partiellement — harmoniser).
- [x] Transfert : double aperçu F et G + mention « aucun mouvement d'argent ».
- [x] Retirer le **dernier** membre → bascule vers S12 résiliation prérempli (règle du doc, comportement A9). **Note 6.4** : la refonte T7 a posé le message « la famille sera résiliée » SANS redirection — la présente bascule reste à livrer ici (la spec fait foi).

### S11–S12 — Argent + résilier

- [x] S11 : `LedgerRow` (entrée verte / sortie rouge / annulée barrée), filtre type ; tap → S15 (feuille détail, livrée par 4.2).
- [x] S12 résilier : 3 cartes de conséquences **calculées en direct** selon la date choisie (dernier mois dû, arriérés à recouvrer, crédit en attente) + `ConfirmSheet`.

## Critères d'acceptation (DoD)

- [x] S04 : les 3 chiffres de l'en-tête égaux aux lectures drift seules (`solde_famille`, `obligation_detail`) — test d'intégration après encaissement partiel.
- [x] `MonthStrip` : un mois soldé, un partiel, un en attente, un à venir — rendus distincts (widget test).
- [x] Retirer le dernier membre ouvre S12 préremplie, pas un simple message (test widget).
- [x] D36 (tranchée 20/12) : interrupteur d'inscription de S03 présent mais **désactivé** pour une famille hors session, avec explication ; la réintégration passe par la reconduction.
- [x] Analyze 0 issue ; tests verts (revue de branche 22/12 incluse : clôture qui solde les adhésions B1, date S12 expliquée I1, aperçus au tarif du mois d'effet I3).
- [x] APK arm64 livré — `app/build/app-release-1.4.0.apk` (24,1 Mo, v1.4.0+5) construit depuis master fusionné (`b5a9816`) le 22/12/2026, 618 tests.
  - **Honnête 22/12** : analyze 0 issue et tests verts vérifiés en branche ; l'APK arm64 reste à la main du contrôleur (merge + build + installation) — la case ne se ferme qu'à la livraison sur l'appareil, comme pour 6.4.
  - **Périmètre honnête** : la résiliation **rétro-active** n'est pas implémentée — la clôture prend effet à aujourd'hui, la date choisie n'estime que les conséquences (explicité à l'écran, I1).
