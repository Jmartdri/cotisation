# Familles conformes à la spec S02–S12 (6.5) — Plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** amener les écrans familles au niveau de la spec README_UI — la liste S02 (recherche membres, chips, tuiles à 3 chiffres), la fiche S04 en hub (en-tête 3 chiffres, frise des mois de la famille, onglets Mois·Membres·Argent, barre d'actions), les feuilles S05–S12 (mois, correction/remboursement, membres, transfert, argent, résiliation), et honorer les engagements pris en clôturant 6.4 (audit des écritures membres, audit dans les transactions).

**Architecture :** refonte de `famille_detail_page.dart` en hub à onglets au-dessus des providers existants (`familleDetailProvider`, `membresAvecNomProvider`, `transactionsFamilleProvider`, `soldeFamilleProvider`) ; extensions de lectures drift ciblées (statuts par mois d'une famille, recherche avec membres, anciens membres) ; un service nouveau `corrigerMois` (S07) bâti sur `AdjustmentService.regulariser` + décaissement `rembourse_cotisation` dans la MÊME transaction, sans repassage FIFO (O7) ; `MonthStrip` (livré 6.4) étendu aux états par famille sans casser l'usage S20 ; les chips S02 absorbent la puce-filtre 6.1.

**Tech Stack :** Flutter, Riverpod, Drift (schéma v5 — aucune migration prévue ici), go_router. Tests : `flutter_test`, coque `test/presentation/coque_test_helper.dart` (`coqueDeverrouillee`/`coquePropre`), base mémoire drift.

**Spec :** `README_UI.md` §S02-S12 + fiche `task/6-5-familles-conformite-spec.md` (+ ses notes d'engagements 6.4).

## Global Constraints

- Chaînes via `AppTexts` (français), montants via `AppFormats`/`AmountText` ; `AsyncValue.when` partout, loading → `SizedBox.shrink` dans les widgets testés (jamais de spinner sous `pumpAndSettle`) ; `dart analyze lib test` 0.
- Toute écriture : audit dans la MÊME transaction que l'écriture (règle 31 + engagement M2 — ne pas reproduire le patron hors transaction).
- Aucune arithmétique métier en présentation : soldes, dûs, effectifs viennent des lectures SQL ; les aperçus (ImpactPreview) ont droit à l'arithmétique d'affichage déjà admise (écart × effectif).
- Pièges fake-async hérités : semis dans le corps du test, boot `coqueDeverrouillee`, fin `coquePropre`, lecture de port sous `tester.runAsync` si `watch().first`, `generated_plugin_registrant*` hors commits.
- `MonthStrip` est un contrat (clé `month-strip`, usage S20) : toute extension doit garder `sessions_s20_test` vert sans retoucher le test.
- Version : pas de bump dans les tâches ; bump `1.4.0+5` au commit docs final.

## Review Focus

- **S07 jamais à la hausse (O6)** : `corrigerMois` refuse tout montant > dû net et toute hausse ; avec remboursement, ajustement + décaissement sont insécables (une transaction) et le FIFO n'est pas rejoué (O7) — test de rollback.
- **Trois chiffres = lectures seules (DoD)** : en-tête S04 et tuiles S02 égalent `solde_famille`/`obligation_detail` après encaissement partiel réel (test d'intégration, pas de fixture peint).
- **Dernière tête (A9)** : retirer le dernier membre OUVRE S12 prérempli (pas un simple message) ; le 6.4 avait laissé un message sans redirection — l'engager, pas le re-discuter.
- **D36** : interrupteur « Inscrire à la session active » visible mais DÉSACTIVÉ pour une famille hors session, avec explication ; la réintégration passe par la reconduction.
- **Audit des membres (engagement M1)** : ajouter/retrait/transfert tracent chacun leur ligne objet adhésion, dans leur transaction.
- **Filtres S02** : les chips remplacent la puce-filtre 6.1 sans régression du paramètre `?etat=` (accueil → chip présélectionnée visible) ; le verdict accueil « toutes les familles sont à jour » se conditionne à ≥ 1 famille inscrite (suivi 6.1).

---

### Task 1 — S02 Liste des familles conforme

**Files:**
- Modify: `app/lib/presentation/pages/familles_page.dart` (chips, compteur, tri), tuile (`FamilyTile` — chercher son nom réel dans la page), `app/lib/core/textes/app_texts.dart`
- Modify: `app/lib/data/datasources/database.dart` (recherche élargie membres si nécessaire), controllers associés `app/lib/presentation/familles_controllers.dart`
- Test: `app/test/presentation/familles_s02_test.dart` (créé ou extends `familles_24_test`), extensions data si nouvelle lecture

**Interfaces:**
- Consumes : `famillesSessionProvider`, `soldesFamillesProvider`, `watchFamillesNommees`, `membresAvecNomProvider`, `watchReconduitesBrouillonIds` (badge reconduite), `?etat=` + `filtreInitial` (6.1).
- Produit : chips Toutes/En retard/Avec crédit/Sorties (choix unique, clé `chips-filtre-familles`, l'état sélectionné est visible) ; la puce-filtre 6.1 est ABSORBÉE : `?etat=retard|credit` pré-sélectionne la chip, plus de bandeau séparé ; recherche instantanée sur nom de famille **et** membres (« Rakoto · +2 ») ; compteur AppBar « {n} familles » ; tri nom (défaut) / reste dû décroissant ; badge « reconduite pour {N+1} ».

- [ ] **Step 1 — Tests rouges** : 1) taper le prénom d'un membre filtre sa famille, tuile « Rakoto · +2 » ; 2) chip « En retard » sélectionnée = familles à manque > 0 seulement, chip visible sélectionnée ; 3) `?etat=credit` arrive sur chip « Avec crédit » active ; 4) tuile = reste dû (ambre si > 0) + pastille crédit si solde < 0 + « {n} membres · {tarif}/mois » — valeurs du semis via les lectures seules ; 5) compteur AppBar ; 6) badge reconduite quand brouillon futur + cette famille planifiée ; 7) tri « reste dû décroissant » ordonne le semis.
- [ ] **Step 2 — Implémentation** ; suite ciblée verte ; `flutter test test/presentation/accueil_s01_test.dart` sans régression (la puce-filtre 6.1 avait SON test : l'adapter au comportement chip, assertion équivalente).
- [ ] **Step 3 — Suivi 6.1** : `accueil_page.dart` — « Toutes les familles sont à jour » seulement si ≥ 1 famille inscrite (sinon rien) ; test ajouté dans `accueil_s01_test.dart` (mois ouvert, 0 famille → pas de verdict).
- [ ] **Step 4 — Complète + analyze 0** ; commit `6.5: S02 recherche membres, chips de filtre, tuiles a trois chiffres`.

---

### Task 2 — S04 hub : en-tête, frise, onglets, barre d'actions

**Files:**
- Modify: `app/lib/presentation/pages/famille_detail_page.dart` (refonte), `app/lib/core/widgets/month_strip.dart` (états par famille), `app_texts.dart`, lectures dans `database.dart` (statuts des mois d'UNE famille ; changements à venir de la famille)
- Test: `app/test/presentation/famille_hub_s04_test.dart`

**Interfaces:**
- Consumes : `familleDetailProvider`, `soldeFamilleProvider`, `barèmeCourantProvider`/tarif en vigueur, `watchEffectifAu`, `MonthStrip` (contrat 6.4).
- Produit : en-tête 3 chiffres (reste dû ambre / crédit bleu / « {n} × {tarif} = {mensuel} ») clé `entete-trois-chiffres` ; `MonthStrip` famille (clé `month-strip-famille`) : soldé ✓, partiel (montant), en attente, à venir ┄, annulé barré — tap → callback posé (S06 branché en T3) ; bandeau « Au 1ᵉʳ {mois} : {±n} membres → {nouveau mensuel} » masqué sans changement ; onglets `TabBar` clés `onglet-mois`/`onglet-membres`/`onglet-argent` — contenu T3/T5/T6, en attendant le contenu actuel honnête (liste obligations / liste membres existante / ledger basique via `transactionsFamilleProvider`) ; barre d'actions fixe `Versement` (route `/versement/nouveau?familleId=` — vérifier le paramètre, prêt depuis N2), `+ Membre`, menu `⋯` : Rembourser le crédit (S18 `rembourse_credit`, masqué si crédit = 0) · Décaisser un secours (S18) · Modifier le nom (feuille tracée — existe, la câbler au menu) · Résilier (S12) · Historique (S25 filtré famille) ; **famille sortie** : en-tête grisé, bandeau date de sortie, bandeau bleu crédit en attente + bouton Rembourser, `+ Membre` masqué, Versement actif.

- [ ] **Step 1 — Tests rouges** (semis : famille avec mois soldé + partiel + à venir, un membre à effet futur, crédit d'une autre famille sortie) : les 3 chiffres égaux aux lectures après un encaissement partiel RÉEL (`VersementService`, pas de peinture) ; frise rendue avec les 4 états distincts ; bandeau changement « Au 1ᵉʳ avril : +1 membre → 40 Ar par mois » aux valeurs du semis ; onglets commutent ; menu ⋯ complet ; sortie : + Membre absent, Versement présent, bandeaux.
- [ ] **Step 2 — Implémentation** ; `sessions_s20_test` prouve que `MonthStrip` n'a pas régressé sans être retouché ; commit `6.5: S04 hub famille (trois chiffres, frise, onglets, barre d'actions, etat sortie)`.

---

### Task 3 — S05/S06 mois + détail (lecture seule)

**Files:**
- Modify: `famille_detail_page.dart` (onglet Mois), feuille nouveau fichier `app/lib/presentation/mois_detail_feuille.dart`
- Test: `app/test/presentation/mois_s05_s06_test.dart`

- [ ] **Step 1 — Tests rouges** : S05 mois du plus récent à l'ancien, sous-titre « {dû} · {n} membres », mini-barre payé, `StatusPill` ; à venir = ligne pointillée non cliquable « ouvre le 1ᵉʳ {mois} » ; annulé barré. S06 (tap) : 3 chiffres dû net/payé/manque, calcul dépliable « {effectif} × {tarif} = {dû} » (effectif FIGÉ de l'obligation, relu), ajustements listés (montant/motif/date/auteur), « payé par » (versements imputés, tap → S15 existant), bouton « Corriger ce mois » désactivé si dû net = 0 (feuille S07 branchée en T4 — ici posée désactivée/placeholder documenté).
- [ ] **Step 2 — Implémentation** ; commit `6.5: S05 liste des mois famille et S06 detail d'un mois`.

---

### Task 4 — S07 service `corrigerMois` + feuille (le domaine du lot)

**Files:**
- Create/Modify: `app/lib/domain/services/financial/adjustment_service.dart` (ou nouveau `corriger_mois_service.dart` — au choix motivée au rapport), tests domaine `app/test/domain/services/financial/`
- Create: `app/lib/presentation/corriger_mois_feuille.dart` ; Modify: `mois_detail_feuille.dart` (brancher le bouton)
- Test: `app/test/presentation/corriger_mois_s07_test.dart`

**Interfaces:**
- Consumes : `AdjustmentService.regulariser` (existant, sans appelant UI jusqu'ici) ; `decaissement_service` motif `rembourse_cotisation` ; `soldeFamilleProvider` ; audit `JournalAuditWriter` DANS la transaction.
- Produit : `corrigerMois({obligationId, montantRetire, motif, rembourser, auteur, date})` — ajuste à la baisse (refus hausse et montant > dû net, O6), libère l'excédent vers le crédit, ou décaisse `rembourse_cotisation` du même coup si `rembourser` (garde : crédit après libération ≥ montant, sinon erreur typée « Crédit insuffisant après libération : {x} disponibles »), AUCUN rejeu FIFO (O7) ; audit de l'opération complète, une transaction.

- [ ] **Step 1 — Tests service rouges** : baisse simple (dû 40→25, crédit +15) ; remboursement (ajustement + décaissement, crédit inchangé au net, sortie caisse) ; refus hausse ; refus > dû net ; refus remboursement si crédit insuffisant APRÈS libération ; rollback (forcer une erreur post-ajustement → ni ajustement ni décaissement en base) ; lignes d'audit présentes.
- [ ] **Step 2 — Tests écran rouges** : la SimulationCard du marbre (crédit actuel / après libération / après remboursement / sortie caisse) recalculée live ; interrupteur off → ligne « Excédent libéré vers le crédit » ; montant = dû net → « Le mois sera annulé. » ; libellé bouton « Corriger {m} » / « Corriger et rembourser {m} » ; garde bouton désactivé + message crédit insuffisant ; avertissement arriérés (autorisé, pas bloquant — comportement provisoire C2).
- [ ] **Step 3 — Implémentation** ; commit `6.5: S07 corrigerMois (baisse seule, remboursement transactionnel, sans FIFO)`.

---

### Task 5 — S08/S09/S10 membres (onglet + feuilles + dernière tête + D36)

**Files:**
- Modify: `famille_detail_page.dart` (onglet Membres conforme, menu de ligne), feuilles S09/S10 (existantes depuis 6.4 T7 — harmoniser), `famille_form_page.dart` (D36), tests `familles_24_test.dart`/nouveau `membres_s08_s10_test.dart`

- [ ] **Step 1 — Tests rouges** : S08 « Effectif actuel 3 · au 1ᵉʳ avril 4 », chips « arrive le 1ᵉʳ avril » / « quitte le 1ᵉʳ avril », menu ligne Retirer/Transférer/**Modifier la personne** (→ fiche S24 `/plus/personnes/:id`), section repliée « Anciens membres » (nom, période, motif — via `adhesionsSuccessivesDePersonne`/lecture famille) ; S09 ajouter : personne déjà ailleurs → avertissement + proposition transfert (S10 prérempli) ; événement tardif → « Effet le 1ᵉʳ {mois} ({mois ouvert} est déjà ouvert) » + proposition « Corriger {mois ouvert} » → S07 ; retirer dernière tête → carte alerte + bouton **« Continuer vers la résiliation »** → S12 avec la famille préremplie (DoD 6.5, engagement 6.4) ; S10 transfert : doubles ImpactPreview F/G aux montants du semis + mention « Aucun mouvement d'argent… » + bouton « Transférer {prénom} vers {G} » ; si dernière tête de F : bandeau + case « Résilier F » cochée par défaut ; D36 : famille hors session → interrupteur S03 présent, désactivé, explication lisible.
- [ ] **Step 2 — Implémentation** ; commit `6.5: S08-S10 membres (evenements, ancienness, dernier membre vers S12, transfert, D36)`.

---

### Task 6 — S11 Argent + S12 résiliation (conséquences live)

**Files:**
- Modify: `famille_detail_page.dart` (onglet Argent conforme), feuille S12 existante (T7-6.4 → 3 cartes), `app_texts.dart`
- Test: `app/test/presentation/argent_s11_s12_test.dart`

- [ ] **Step 1 — Tests rouges** : S11 bloc Crédit en tête + « Rembourser » (S18 `rembourse_credit`), segmenté Tout/Versements/Décaissements, `LedgerRow` signée (entrée +, sortie −), annulée grisée barrée, ressaisie « remplace le versement du {date} », tap → S15 (feuille existante) ; S12 : trois cartes calculées en DIRECT selon la date (dernier mois dû en entier ; arriérés « {n} mois, {m} — à recouvrer » ; crédit « {m} — restera en attente »), `ConfirmSheet`, après résiliation : statut sortie + crédit visible dans « Crédits en attente » S01 (reprise du parcours 6.1).
- [ ] **Step 2 — Implémentation** ; commit `6.5: S11 onglet Argent (ledger signe) et S12 trois consequences live`.

---

### Task 7 — Engagements 6.4 (M1 + M2) + docs + version

**Files:**
- Modify: `membership_service.dart` (audit ajouter/retrait/transfert, DANS leurs transactions), `session_service.dart` / `versement_service.dart` / `decaissement_service.dart` (audit ramené dans la transaction), + tests des services concernés
- Docs : `task/6-5-familles-conformite-spec.md` (cases), `task/README.md` (journal 6.5), `app/pubspec.yaml` `1.4.0+5`

- [ ] **Step 1 — Tests rouges M1** : après ajouter/retrait/transfert, lire le journal par le port : ligne objet adhésion avec résumé « famille : avant → après » / motif, auteur ; échec attendu : aucune ligne.
- [ ] **Step 2 — Implémentation M1** (transactions préservées : l'audit est écrit avant commit, rollback = pas de ligne).
- [ ] **Step 3 — Tests rouges M2** : pour session/versement/décaissement, forced-erreur après écriture → ni écriture NI ligne (et non : écriture sans ligne) ; restructurer les trois services pour écrire audit + données dans la même transaction (le patron atomique existe en contre-passation/ouverture — l'imiter).
- [ ] **Step 4 — Docs** : fiche cochée honnêtement, journal 6.5 avec hashes, version `1.4.0+5` ; commit séparé `docs 6.5: …`.

---

## après la branche (contrôleur, hors tâches)

Suite complète + analyze sur HEAD → relecture indépendante (focus : S07 transactionnel O6/O7, trois chiffres = lectures seules, A9 redirection S12, D36, audit M1/M2, contrat MonthStrip non régressé) → merge master + push → APK arm64 (`JAVA_HOME=C:\Program Files\Java\jdk-21.0.2`, `flutter build apk --release --target-platform android-arm64`) → livrer chemin + taille, rappeler la désinstallation préalable.
