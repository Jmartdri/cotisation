# Test sur émulateur cloud — évaluation des fonctionnalités — 27/12/2026

App **Cotisation** pilotée à distance sur émulateur Android cloud (Limrun, Android 16,
720×1616), avec saisie de données complète : session rétroactive **2025**, personnes,
familles, validation, caisse, audit.

Chaque fonctionnalité **prévue** par la spec (`README.md` décisions D, `README_UI.md`
S01–S27, `RETOURS.md` R1–R9) est confrontée à ce qui a été **réalisé** pendant le test.

- Captures : `docs/screens/NN-*.png`. La revue écran par écran est en **Annexe A** de ce fichier.
- Version testée : **1.4.0+5** — voir §1 (décalage avec le dépôt).

## 1. Remarque préalable — version testée ≠ dépôt en fin de journée

| | Valeur |
| --- | --- |
| APK testé | **1.4.0+5** (build cloud du matin) |
| Dépôt pendant le test | epic **66 en cours de commits** (T4→T7) |
| Dépôt le soir | `067852b` **1.5.0+6** « retours clos » |

Deux conséquences :

1. **Tests rouges fantômes.** `flutter test` sur le sandbox cloud (matin) : 279 verts /
   **339 rouges**. Rejoué le soir sur HEAD 1.5.0+6 : **641 tests, tous verts** (1 min 17).
   Les 339 rouges venaient d'un **arbre en cours de modification** uploadé pendant le
   travail parallèle de la session d'implémentation (tests TDD écrits avant leurs
   implémentations) — pas d'une dette réelle. **Règle : ne builder/tester qu'un commit
   identifié.**
2. **Fonctionnalités 66 déjà promises.** L'epic 66 ajoute « familles hors session visibles +
   feuille *Inscrire à la session* » (T4) et « l'accueil dit les statuts de mois » (T6).
   Les verdicts ❌/⚠️ ci-dessous sur la famille sont à **revalider sur 1.5.0+6**. Un point
   semble **toujours ouvert** dans le HEAD : `famille_form_page.dart:221 → dateEntree: null`
   (pas de champ date d'entrée).

## 2. Évaluation fonctionnalité par fonctionnalité

Échelle : ✅ réalisé conforme à la spec · ⚠️ réalisé partiellement · ❌ prévu mais non
fonctionnel en test · ⛔ prévu mais **invérifiable** dans les conditions du test.

### Session & moteur

| Fonctionnalité prévue | Réalisé au test | Verdict |
| --- | --- | --- |
| Créer une session avec dates passées (décision 19/12/2026) | Session 2025 créée 01/01→31/12/2025, 12 mois. Pièges du sélecteur de date : libellés anglais, format `jj/MM/yyyy` non indiqué, texte saisi append au contenu | ⚠️ |
| Valider en retard → rattrapage des mois à la validation (R9, décision 19/12) | **12 mois ouverts d'un coup** à « Valider » ; audit : « mois de janvier…décembre 2025 ouvert : 0 cotisations » ×12 ; confirmation avant figement | ✅ |
| Barème obligatoire couvrant le 1ᵉʳ mois (R9a) | 10 000 Ar exigé à la création ; carte « Tarif par tête — 10 000 Ar depuis janvier 2025 » + « Changer le tarif » + « Historique » | ✅ |
| Accueil dit où on en est et ce qui bloque (S01, R8/R9c) | Après validation : « Aucun mois en attente : tout est à jour », liste « Mois ouverts », carte « Sauvegarde à faire → Faire ». Sans session : chevrons muets | ✅ |
| Assistant de reconduction (S22) | Étape ① OK (brouillon résumé, reprendre). Étape ② sans famille existante : « rien à reconduire » sans proposer de créer ; la reprise repart de ① au lieu de reprendre | ⚠️ |
| Clôture de session | Bouton « Clôturer » présent sur la carte active ; cycle complet non joué | ⛔ |

### Familles & personnes

| Fonctionnalité prévue | Réalisé au test | Verdict |
| --- | --- | --- |
| Annuaire des personnes : créer, retrouver, corriger (S24) | « Jean Rakoto » créé (dialog « Nom »), listé, fiche ouverte, renommable. Fiche sans action de rattachement à une famille | ⚠️ |
| Créer une famille avec membres (S06, règle 10 atomique) | **Trois obstacles** : (a) sélecteur de personne qui ne prend pas le focus au tap et page de sélection toujours « Aucun élément » malgré l'annuaire rempli — seul le détour (bouton + → suggestions) fonctionne ; (b) création « hors session » qui **revient sans message et ne crée rien** (liste à 0, audit Famille = aucune ligne) ; (c) formulaire intégralement vidé si le verrou se déclenche en cours de saisie | ❌ (1.4.0+5, à revalider 1.5.0+6) |
| Inscrire une famille à la session active (S06/R6, D36) | Refusé en session rétroactive : « La date d'entrée doit être dans la session active. » **et aucun champ date d'entrée n'existe** (`dateEntree: null`). La reconduction ne rattrape pas (②). Verrou dur du scénario « rattraper les années passées » | ❌ |
| Effets datés et annoncés (règles 4/5, R5) | « Aperçu des effets » présent et honnête : « Effet le 1ᵉʳ janvier 2027 · premier mois dû : janvier 2027 · 1 × 10 000 = 10 000 Ar/mois » | ✅ |
| Liste des familles : trouver vite, voir la situation (S02/S05, R2 hors session) | Avec session : compteur, recherche, chips (Toutes/En retard/Avec crédit/Sorties), empty state avec action ✅. **Sans session : écran mort** (aucune action). La section « Hors session (n) » n'a jamais pu être observée (voir ❌ création) | ⚠️ |

### Cotisations & caisse

| Fonctionnalité prévue | Réalisé au test | Verdict |
| --- | --- | --- |
| Versement sur famille, imputation FIFO, crédit, « Solder » (S13) | Invérifiable : aucune famille inscrite possible (verrou ci-dessus). FAB et écran prêts | ⛔ |
| Caisse : solde origine, entrées/sorties, périodes, motifs, filtres (S17) | Structure conforme à la spec et empty state honnête ; aucun mouvement observable | ⚠️ |
| Décaissements avec motif (Rembourser, Secours, Entraide, Autre) | Boutons présents ; écriture non testée (solde à 0) | ⛔ |
| Export CSV de la période | Bouton présent ; non joué | ⛔ |

### Transverse

| Fonctionnalité prévue | Réalisé au test | Verdict |
| --- | --- | --- |
| Verrouillage par PIN, délai, reprise (S27, doc 6.3) | PIN 4–6 chiffres + avertissement honnête ; déverrouillage OK ; délai « Immédiat » observable (le verrou est même tombé **pendant** un flux de saisie, avec perte de données — voir S06). **Bug de focus** : la confirmation du PIN tape dans le 1ᵉʳ champ (bloque le 1ᵉʳ lancement). Biométrie : ⛔ pas de capteur sur l'émulateur | ⚠️ |
| Changer le PIN | Formulaire 3 champs correct, sujet au même piège de focus | ⚠️ |
| Journal d'audit : qui a changé quoi, filtres objet/période/famille, lecture seule (S25) | Riche et conforme : chaque écriture = verbe + objet + date + opérateur ; filtres réactifs ; empty state véridique. Mineurs : montants non formatés (« 10000 Ar »), rattrapage horodaté à 00:00 | ✅ |
| Sauvegarde/restauration (S26) | « Exporter maintenant » ouvre le sélecteur système (sans explication du contenu du fichier) ; annuler déclenche le verrou immédiat ; cycle export→restaurer non joué ; rappel « exportez aujourd'hui » présent | ⚠️ |
| Réglages : langue FR/MG, thème, délai (S26, §1.9) | Thème ✅, délai ✅, opérateur ✅ ; **langue FR/MG absente** | ⚠️ |
| Libellés cohérents (§1) | « Personnes » vs « Annuaire des personnes » ; entrée « Changer le PIN » → écran titré « Verrouillage » | ⚠️ |

## 3. Bilan

**Acquis (le moteur et la session tiennent la spec)** : session rétroactive → validation →
rattrapage des 12 mois, barème daté, accueil bavard, audit exemplaire. C'est la colonne
vertébrale de R8/R9/R9a et elle **fonctionne**.

**Le maillon manquant est la famille** : en l'état testé, on ne peut pas peupler une
session rétroactive — création silencieusement muette, sélecteur de personne hors d'usage,
et absence de date d'entrée. Tout ce qui dépend de la famille (versement, FIFO, crédit,
caisse en mouvement, décaissements, relance en retard) est resté **⛔ invérifiable**.
L'epic 66 (1.5.0+6) a peut-être ouvert la porte par la feuille « Inscrire à la session » :
**prochaine étape = rejouer ce test sur 1.5.0+6**, séquence : famille hors session → fiche →
inscrire → versement daté janvier 2025 → caisse → audit.

## 4. Tests automatisés — récapitulatif de l'écart

| Exécution | Arbre | Résultat |
| --- | --- | --- |
| Cloud sandbox (matin) | 1.4.0+5 + working tree en cours d'epic 66 | 279 verts / **339 rouges** |
| Local (soir) | HEAD `067852b` = 1.5.0+6 | **641 verts / 0 rouge**, 1 min 17 |

Les rouges du matin : artefact de snapshot parallèle, pas une dégradation du produit.

## 5. Re-test sur 1.5.0+6 (même journée, second émulateur)

L'APK **1.5.0+6** (HEAD `067852b`, build local JDK 17) a été ré-installé sur un émulateur
neuf et **les seuls points ❌/⚠️ de l'Annexe A ont été re-jugés**, plus quatre scénarios
demandés : inscription d'une famille, membres, crédit, sortie de session.
Captures : `docs/screens/v2-*.png`.

### 5.1 Verdicts sur les points précédents

| Point 1.4.0+5 | Verdict 1.5.0+6 |
| --- | --- |
| S27 focus PIN (confirmation dans le 1ᵉʳ champ) | **Corrigé** ✔ — PIN créé du premier coup, clavier ouvert |
| S06 création famille hors session silencieuse | **Corrigé** ✔ — puce « Hors session (1) », carte visible, membre rattaché |
| S06 sélecteur de personne (focus + liste vide) | **Corrigé** ✔ — recherche inline, tap = ajoute |
| S05 section « Hors session (n) » (R2/R6) | **Corrigé** ✔ — visible, dépliable, avec explication reconduction |
| S06 impossibilité d'inscrire à une session | **Partiel** ⚠️ — feuille « Inscrire à la session » (menu ⋯) fonctionne : la famille entre dans la session ; mais date d'entrée = aujourd'hui forcé (pas de champ), première facture hors session (§5.2) |
| Formulaire vidé au verrouillage | **Non corrigé** ❌ — Nouvelle session : date et tarif perdus après déverrouillage |
| Dates non localisées | **Non corrigé** ❌ — « Select date / Switch to input » sur session, versement, décaissement |
| Audit montants bruts / horodatage / filtres | **Partiel** ⚠️ — tout est tracé et daté du jour réel, mais : montants bruts (« 100000 Ar »), heures à 00:00, **période « Session » = vide** après rattrapage, ligne « Tarif initial » invisible du chip « Barème » (visible du chip « Autre ») |

### 5.2 Les quatre scénarios demandés

**① Inscription d'une famille à la session — ✔ avec réserve.** Feuille du menu ⋯ :
session visée + dates + « Première facture : janvier 2027 » annoncés avant écriture ;
après confirmation la famille quitte « Hors session » et le compteur passe à « 1 familles ».
Réserve : pour une session **entièrement passée**, la règle 7
(max(1ᵉʳ du mois suivant, 1ᵉʳ mois non ouvert), tous les mois étant ouverts) donne une
première facture **hors session** — la famille ne paiera jamais rien pour 2025. À trancher.

**② Membres d'une famille — ❌ bloque à l'écran.** « + Membre » ouvre « Ajouter un membre »
mais la feuille **ne se soulève pas quand le clavier s'ouvre** (`showModalBottomSheet` sans
`isScrollControlled`, contrairement au formulaire famille) : résultats de recherche et bouton
d'ajout restent sous le clavier, bouton jamais activable → **ajout de membre impossible** en
720×1616. Retrait de membre : non observable sans ajout préalable.

**③ Crédit — ✔ moteur, ⚠️ règle bloquante.** Versement 100 000 Ar à dû 0 : aperçu
« Aucun mois à payer : tout part en crédit », reçu n° 1, en-tête « Crédit 100 000 Ar ».
⋯ → « Rembourser le crédit » (masqué à crédit = 0 ✔), chip « Tout », aperçu « Crédit
100 000 Ar → 0 Ar ». Mais à la date du jour : « Aucune session ne couvre le 27/12/2026 :
le décaissement doit être rattaché à une session » — remboursement **impossible** tant que
la session est entièrement passée ; daté du 01/01/2025 il passe (tracé dans l'audit et la
caisse). Message honnête, mais l'opérateur est bloqué sans le prévoir.

**④ Retrait d'une famille de la session — ✔ flux, ❌ liste.** Feuille Résiliation soignée
(motif, « prend effet dès aujourd'hui », aperçu dernier mois dû / arriérés / crédit),
audit « statut : active → sortie » tracé. Mais après : la fiche affiche « Sortie » avec le
bandeau « Famille sortie le **01/01/2027** » (cliquée le 27/12/2026), pendant que S05 garde
la famille dans « Toutes » à « **à jour** » et que le chip « Sorties » affiche « Aucune
famille ne correspond » — **liste et fiche en désaccord** (R6 non satisfait en liste).

### 5.3 Caisse après mouvements — ✔

Solde 0 Ar depuis l'origine ; entrées 100 000 Ar (versement du jour) ; sorties de la
période 0 Ar (le décaissement daté 01/01/2025 est hors période — cohérent). Motifs encore
affichés segmenté sur « Tout » (⚠️ inchangé).

### 5.4 Priorités mises à jour (1.5.0+6)

1. ❌ Feuille « Ajouter un membre » sous le clavier → gestion des membres impossible.
2. ❌ S05 après « Marquer sortie » : toujours « à jour » dans Toutes, chip Sorties vide,
   bandeau daté 01/01/2027.
3. ❌ Inscription/reprise de famille sur session entièrement passée : facture jamais due,
   hors session — arbitrage à écrire avec la règle 7.
4. ❌ Formulaires perdus au verrouillage ; dates en anglais (inchangés depuis 1.4).
5. ⚠️ Audit : création de famille et inscription sans ligne (D36 incomplet) ; montants
   non formatés ; chip « Barème » ≠ ligne « Tarif initial ».
6. ⚠️ Remboursement de crédit : proposer d'office une date dans la session de l'adhésion.

---

## Annexe A — Revue écran par écran

> Chaque capture `docs/screens/NN-*.png` est jugée contre l'objectif de l'écran dans
> `README_UI.md` et les retours terrain `RETOURS.md` (R1–R9).
> Échelle : ✅ conforme à l'objectif · ⚠️ partiel · ❌ contredit l'objectif · 💡 amélioration.

### S27 — Verrouillage (premier lancement) — `00-*.png`

- ✅ PIN 4–6 chiffres, message d'avertissement « sans lui, rien n'est récupérable » — clair, honnête.
- 💡 Les deux champs PIN sont masqués (`password=true`) mais **sans icône œil** : sur un PIN
  court, un « afficher » accélérerait la confirmation.
- ❌ **Bug clavier** : après avoir saisi le 1ᵉʳ champ, la frappe du 2ᵉ champ atterrit dans le
  1ᵉʳ (le focus ne suit pas le tap sur « Confirmez le PIN » quand le pavé numérique est ouvert).
  Saisie de la confirmation impossible au premier essai — bloquant au tout premier lancement
  (reproduit 2 fois ; contournement : fermer le clavier entre les champs).

### S01 — Accueil (vide) — `01-*.png`

- **Objectif** : « où en est-on ce mois-ci ? » + signaler ce qui demande action.
- ✅ Empty state avec phrase + **une action** (« Créer une session ») : conforme §1.8.
- ✅ FAB « Versement » disponible sans session : conforme §1.8 (versement sur crédit).
- ⚠️ Le sélecteur « ‹ Aucune session › » occupe la place de la bannière de mois sans rien
  expliciter : deux chevrons muets sur l'accueil « du matin ».
- ❌ (R8/R9, constat de la version vide) Quand des mois passés ne sont pas ouverts, rien ne
  l'explique ici — le correctif a depuis été validé en données 2025 pleines (voir
  « Validation d'une session rétroactive » plus bas).

### S02/S05 — Familles — `02-*.png`, `22-*.png`

- **Objectif** : trouver une famille vite, voir sa situation.
- ❌ **Sans session** : « Aucune session » centré, sans recherche, sans chips, sans compteur,
  sans action — l'objectif est abandonné et §1.8 (état vide = une action) est contredit.
- ➕ **Rattrapant** : dès qu'une session (même brouillon) existe, l'écran devient riche —
  compteur, recherche, chips Toutes/En retard/Avec crédit/Sorties, « Créer la première », FAB.
- ❌ R2/R6 : la section « Hors session (n) » n'a jamais pu être observée en test (la création
  de famille elle-même est en défaut, cf. S06).

### S17 — Caisse — `03-*.png`, `31-*.png`

- **Objectif** : où est l'argent, toutes familles confondues.
- ✅ Structure complète et conforme : solde « depuis l'origine », Entrées/Sorties de la
  période, Ce mois · Session · Personnalisée, segmenté Tout · Versements · Décaissements,
  chips motif, « Décaisser » + export CSV dans l'appbar, FAB Versement. Bon écran.
- ⚠️ Chips de motif affichées même segmenté sur « Tout » (elles ne concernent que les
  décaissements) ; Entrées/Sorties sans signe `+`/`−` (§1.2).
- ✅ Empty state véridique ; ⚠️ sans action (§1.8 voudrait phrase + action).

### S19 — Plus — `04-*.png`

- ✅ Les 4 lignes demandées (Sessions et tarif · Personnes · Journal d'audit · Réglages et
  sauvegarde), hiérarchie propre ; FAB masqué : conforme §1.1.
- ⚠️ Badge « brouillon » non observable au moment de la capture vide.

### S20 — Sessions et tarif — `05-*.png`, `18-*.png`, `26-*.png`

- **Objectif** : piloter la session.
- ⚠️ Vide : roue dentée ⚙ sans libellé dans l'appbar (action muette) ; pas de carte « Tarif
  par tête » avant la première session.
- ✅ Avec session validée : carte complète — statut, bandeau des mois, « 0 familles inscrites ·
  Dû mensuel 0 Ar », « Tarif par tête — 10 000 Ar depuis janvier 2025 » + « Changer le tarif » +
  « Historique », « Clôturer ». R9a visible. ⚠️ Lien « dû ↔ tarif » non expliqué.

### S24 — Personnes — `06-*.png`, `20-*.png`, `21-*.png`

- **Objectif** : retrouver une personne, corriger sa fiche.
- ✅ Recherche permanente + empty state + FAB « Nouvelle personne » ; création (dialog « Nom »),
  fiche avec « Familles successives ».
- ⚠️ La fiche personne n'offre **aucune action** rattacher une famille / créer une famille.
- 💡 Libellés : « Personnes » (menu) vs « Annuaire des personnes » (écran).

### S25 — Journal d'audit — `07-*.png`, `29-*.png`, `30-*.png`

- **Objectif** : qui a changé quoi ; filtres objet/période/famille ; lecture seule.
- ✅ Filtres plus riches que la spec (Objet ×9, Période, Famille) et réactifs ; contenu
  exemplaire : « Tarif initial : 10000 Ar à compter du janvier 2025 », « Session « Session
  2025 » créée (12 mois) », « statut : brouillon → active », « mois de janvier 2025 ouvert :
  0 cotisations » ×12. Empty state honnête (« Aucune ligne avec ces filtres. »).
- ⚠️ Le bloc de filtres occupe ~40 % de l'écran avant donnée (9 chips sur 3 lignes en 720 px).
- ⚠️ Montants bruts (« 10000 Ar » vs « 10 000 Ar » partout ailleurs) ; rattrapage horodaté à 00:00.

### S26 — Réglages et sauvegarde — `08-*.png`, `19-*.png`

- **Objectif** : protéger les données.
- ✅ Opérateur · Sauvegarde (Exporter maintenant / Restaurer) · Affichage (Système/Clair/Sombre) ·
  Sécurité (Changer le PIN, délai Immédiat/1 min/5 min/Jamais). Bloc Sauvegarde en tête, mention
  honnête sur le PIN (« ne chiffre pas les données »), rappel « exportez aujourd'hui ».
- ⚠️ §1.9 : langue FR/MG absente. Biométrie non visible (émulateur sans capteur — à vérifier
  sur device réel, les tests widget existent).
- ⚠️ « Exporter maintenant » ouvre le sélecteur système sans expliquer le contenu du fichier ;
  l'annuler déclenche le verrouillage immédiat.

### Verrouillage / Changer le PIN — `09-*.png`, `10-*.png`, `12-*.png`

- ✅ Écran Sécurité propre (Changer le PIN + délai) ; déverrouillage PIN simple, conforme.
- ⚠️ Entrée « Changer le PIN » menant à un écran titré « Verrouillage ».
- ⚠/❌ Même piège de focus que S27 : la confirmation tape dans le champ précédent tant que le
  pavé numérique est ouvert.

### S21 — Nouvelle session — `13-*.png`

- ✅ « Montant de cotisation » exigé à la création (« aucune session ne démarre sans ») : R9a.
- ✅ Bouton valider désactivé tant que début/durée manquants, avec la cause affichée : §1.7.
- ⚠️ **Sélecteur de date non localisé** : « Select date », « Enter Date », « Invalid format. »…
  en anglais dans une app française.
- ⚠️ Format `jj/MM/yyyy` attendu mais **jamais indiqué** ; exemple (« Ex : 01/01/2025 ») absent.
- ❌ La saisie manuelle **s'ajoute** au texte existant (« 12/27 » + « 01/01/2025 ») et OK reste
  désactivé silencieusement.
- ⚠️ Pour une saisie historique 2025 : 24 taps « mois précédent » depuis aujourd'hui. Le report
  à nouveau mérite une proposition d'office (1ᵉʳ janvier de l'année précédente) ou un sélecteur
  année d'abord.

### Validation d'une session rétroactive — `26-*.png`, `27-*.png`

- **Objectif (R9 + décision 19/12/2026)** : valider en retard doit rattraper les mois, avec
  cause lisible.
- ✅ Menu ⋮ → « Valider » → confirmation claire (« Les dates et l'échéancier seront figés. »).
- ✅ **Rattrapage immédiat** : les 12 mois 2025 ouverts d'un coup ; S01 « Mois ouverts »
  janvier→décembre ; audit 12 lignes « mois de X 2025 ouvert : 0 cotisations ». **R9 satisfait.**
- ✅ R9a : tarif couvre janvier 2025, date d'effet visible. ✅ R8 : S01 « tout est à jour »,
  « Sauvegarde à faire → Faire ».
- ⚠️ Horodatages du rattrapage tous à 00:00 au lieu de l'heure réelle de validation.

### Assistant reconduction — `15-*.png`, `16-*.png`, `17-*.png`

- ✅ Étape ① : brouillon résumé (libellé, période, 12 mois) avec « Continuer ».
- ⚠️ « Continuer la reconduction » (S01) repart de ① au lieu de reprendre où on l'avait laissée.
- ❌ Étape ② sans famille existante : « Aucune session précédente : rien à reconduire », sans
  proposer la seule action utile (« Créer une famille »).

### S06 — Nouvelle famille — `23-*.png`, `28-*.png` — écran le plus fragile de l'app

- **Objectif (S06/R5)** : créer une famille, y rattacher des personnes, l'inscrire à la session.
- ❌ **Bug 1 — création hors session silencieusement fausse** : nom valide + 1 membre,
  inscription sur off → retour à S05 **sans message**, 0 famille, et audit filtre Famille =
  « Aucune ligne » : l'écriture n'a pas eu lieu mais rien ne le dit. Contredit §1.7 et D36.
- ❌ **Bug 2 — pas de date d'entrée** (`famille_form_page.dart:221 : dateEntree: null`) :
  en session rétroactive, l'inscription est refusée (« La date d'entrée doit être dans la
  session active. ») **sans champ à corriger**, et la reconduction ne rattrape pas (②).
  Dead-end du scénario officiel « rattraper les années passées ».
- ❌ **Bug 3 — sélecteur de personne sans focus au tap** : la frappe part dans « Nom »
  (« Famille RakotoJean » sur les captures) ; TAB ne déplace pas le focus non plus.
- ❌ **Bug 4 — page de sélection de personne toujours vide** : « Aucun élément » avec 1 personne
  dans l'annuaire, puce « Sans famille actuelle » retirée, recherche « Jean » sans effet.
- ✅ « Aperçu des effets » : « Effet le 1ᵉʳ janvier 2027 · premier mois dû : janvier 2027 ·
  1 × 10 000 = 10 000 Ar par mois » — exactement l'esprit R5.
- ❌ Le formulaire est **entièrement vidé** quand le verrou se déclenche puis qu'on déverrouille.

### Résultats du scénario historique 2025

1. Session 2025 validée en retard : ✅ 12 mois ouverts d'un coup ; ✅ barème couvre janvier
   2025 (R9a) ; ✅ rattrapage lisible sur S01 et dans l'audit (R8/R9 côté session).
2. Famille inscrite : ❌ impossible (S06 bugs 1–4) — le R5 « effet décalé » n'a pas pu être
   observé de bout en bout.
3. Versements datés 2025 : ⛔ non testables (aucun destinataire). Caisse prête mais invideable.
4. Conclusion : la décision 19/12/2026 tient **pour la session**, pas **pour les familles** —
   reboucher en priorité (date d'entrée bornée à la fenêtre de session + recalcul de l'aperçu).

### Verdict synthématique (priorités de correction)

| Priorité | Sujet | Écrans |
| --- | --- | --- |
| 1 | Création de famille hors session qui échoue sans rien dire (ni liste, ni audit, ni message) | S06/S05 (R2) |
| 2 | Pas de date d'entrée au formulaire famille → impossible d'inscrire une famille à une session rétroactive ; reconduction muette (②) → scénario 19/12/2026 inapplicable aux familles | S06/S04 (R5/R9, D36) |
| 3 | Sélecteur de personne inutilisable (focus introuvable au tap, page toujours vide) | S06/S24 |
| 4 | Focus PIN (confirmation dans le 1ᵉʳ champ) ; formulaire famille perdu au verrouillage | S27/S06 |
| 5 | Dates non localisées, format `jj/MM/yyyy` non indiqué, texte append | S21/S04 |
| 6 | S02 sans session = écran mort ; chevrons muets ; libellés incohérents ; langue MG et biométrie absentes ; montants d'audit non formatés, horodatages 00:00 | S01/S02/S05/S24/S26/S25 |
