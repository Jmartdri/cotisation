# Cotisation Familiale — Spécification des écrans (Flutter, Android)

Complément de `README.md` (métier). Ce fichier décrit **chaque écran** de l'application mobile : contenu, actions, états, règles d'aperçu, données lues et écrites.

Il reprend les identifiants du document « Cotisation Familiale : informations, actions et flux UI/UX » :

- **G1–G7** : groupes d'informations (famille, mois, membres, argent, session, traçabilité, état de l'app)
- **A1–A26** : actions
- **F1–F10** : flux
- **S01–S27** : écrans et feuilles, définis ici

---

## 0. Stack et hypothèses

- Flutter (Android), **Drift / SQLite**, local-first, **un seul opérateur**, aucun réseau.
- Material 3, couleur dynamique (Android 12+), mode sombre complet, libellés FR avec fichiers ARB prêts pour le malgache.
- Paquets suggérés : `go_router`, `flutter_riverpod`, `drift`, `share_plus`, `local_auth`, `dynamic_color`, `intl`.
- **Tous les montants sont des `int`** (ariary, sans décimale). Jamais de `double`.
- Les informations dérivées (reste dû, crédit, caisse, effectif) sont des **requêtes Drift**, jamais des colonnes.
- Chaque écriture métier est un **service de domaine** exécuté dans **une seule transaction Drift** (voir §5).

---

## 1. Conventions globales

### 1.1 Navigation

- `NavigationBar` à 4 destinations : **Accueil · Familles · Caisse · Plus**. L'état de chaque onglet est conservé (`StatefulShellRoute`).
- **Bouton flottant étendu « + Versement »** : visible sur Accueil, Familles et Caisse. Masqué sur Plus, sur la fiche famille (remplacé par sa barre d'actions) et sur tous les écrans plein.
- Les actions rapides s'ouvrent en **feuille modale** (la fiche reste visible derrière). Les formulaires de concentration (versement, session, décaissement) prennent **tout l'écran**. Les assistants sont des **steppers**.
- Retour système : ferme la feuille, puis l'écran. Un formulaire modifié demande une confirmation avant abandon.

### 1.2 Formats

| Élément | Format | Exemple |
| --- | --- | --- |
| Montant | entier, espace insécable entre milliers, unité « Ar » | `1 250 Ar` |
| Montant signé (aperçu) | signe explicite | `+55`, `−10` |
| Date courte | jour + mois abrégé | `12 janv.` |
| Date d'effet | date complète | `1er avril 2026` |
| Mois | nom du mois, année en sous-titre si hors session | `Mars` |

### 1.3 Typographie et grille

- Grille de 8 dp ; marges latérales de 16 dp ; cibles tactiles ≥ 48 dp.
- Montant héros : 36 sp, `FontFeature.tabularFigures()`. Titre d'écran : 22 sp. Corps : 14 sp. Libellés secondaires : 11–12 sp.
- Rayons : 12 dp (cartes), 16 dp (feuilles), 28 dp (boutons principaux).

### 1.4 Statuts

Un statut combine **toujours** couleur, icône et mot.

| Statut | Couleur | Icône | Texte |
| --- | --- | --- | --- |
| Soldé | vert | coche | `soldé` |
| Partiel | ambre | demi-cercle | `manque 5` |
| En attente (rien payé) | rouge doux | point plein | `à payer` |
| À venir (mois non ouvert) | gris, contour pointillé | calendrier | `avril` |
| Annulé (action manuelle seulement, D39) | gris | trait barré | `annulé` |
| **En recouvrement (famille sortie, D37)** | rouge doux en **ruban/bordure** seulement | billet | `recouvrement` |
| Crédit | bleu | plus | `crédit 55` |
| Famille sortie | gris | porte | `sortie` |
| Brouillon | hachuré | crayon | `brouillon` |

**Lecture par couleur (terrain 30/12)** : dans les listes d'échéances, le statut se lit par **légende en haut d'écran + ruban ou bordure colorée de la ligne** — pas de pastille-texte répétée sur chaque ligne, pas de fond coloré (UI fine).

### 1.5 Composants partagés

| Composant | Rôle | Écrans |
| --- | --- | --- |
| `AmountText` | montant en chiffres tabulaires + unité | tous |
| `StatusPill` | pastille de statut (couleur, icône, texte) | S02, S04–S06, S11, S15, S23 |
| `MonthStrip` | frise des mois de la session (mois tous visibles, à la ligne — pas de scroll) | S04, S20 |
| `MoneyKeypad` | pavé numérique propre, sans décimale, touche `000` | S07, S13, S18, S22 |
| `ImpactPreview` | aperçu d'effet : date d'effet + ancien → nouveau montant | S03, S09, S10, S12, S22, S23 |
| `AllocationPreview` | ventilation mois par mois + crédit reporté | S13, S15 |
| `SimulationCard` | crédit avant → après libération → après remboursement | S07, S18 |
| `FamilyTile` | ligne de famille : nom, effectif, reste dû, crédit, statut | S02, S13, S23 |
| `LedgerRow` | ligne d'écriture (versement ou décaissement), statut, lien « remplace » | S11, S17 |
| `ConfirmSheet` | feuille de confirmation avec récapitulatif des conséquences | S12, S15, S23, S26 |
| `PersonPicker` | recherche d'une personne existante, sinon création | S03, S09, S13 |
| `EmptyState` | illustration légère + phrase + action | toutes les listes |

### 1.6 Les trois aperçus

Chaque formulaire d'écriture affiche son effet **juste au-dessus du bouton de validation**, calculé en direct par une fonction pure (la même que celle de l'écriture réelle, testée unitairement) :

1. **Aperçu d'effet** : « Effet le 1er avril. Mars reste dû en entier. Cotisation : 30 → 40 Ar. »
2. **Ventilation** : où va chaque ariary (mois soldés, mois partiels, crédit reporté).
3. **Simulation** : crédit avant → après libération → après remboursement.

Le **bouton de validation reprend le résultat** : « Enregistrer 60 Ar », « Retirer Jean au 1er avril ».

### 1.7 Validation et erreurs

| Niveau | Quand | Affichage |
| --- | --- | --- |
| Saisie | champ vide, montant ≤ 0, date invalide | message sous le champ, bouton désactivé |
| Refus métier | une règle du README interdit l'opération (solde négatif, plafond dépassé) | feuille dédiée qui explique la cause et propose **l'action qui débloque** (S16) |
| Technique | échec Drift, base verrouillée | `SnackBar` + bouton « Réessayer » ; rien n'est écrit (transaction annulée) |

### 1.8 États transverses

- **Chargement** : squelettes (pas de spinner plein écran) ; les flux Drift répondent en quelques millisecondes, donc le squelette n'apparaît qu'au premier affichage.
- **Vide** : toujours une phrase et **une action** (« Aucune famille. Créer la première »).
- **Aucune session active** : l'accueil et la liste proposent « Créer une session » (S21) ; le bouton « + Versement » reste disponible (versement sur crédit).

### 1.9 Accessibilité

- Libellés TalkBack complets : « Mars, 30 ariary, payé 25, manque 5 ».
- Contraste AA minimum en clair comme en sombre ; aucun statut porté par la couleur seule.
- Texte qui suit la taille système jusqu'à 200 % ; les lignes de liste passent sur deux lignes plutôt que de tronquer un montant.

---

## 2. Carte de navigation et routes

```
Accueil ── S01
Familles ─ S02 ── S03 Nouvelle famille
           └── S04 Fiche famille ── S05 Mois ── S06 Détail ── S07 Corriger/rembourser
                                  ├─ S08 Membres ── S09 Ajouter/retirer, S10 Transférer
                                  ├─ S11 Argent ── S15 Écriture ── S16 Refus
                                  └─ menu ⋯ ── S12 Résilier, S18 Décaissement
Versement ─ S13 Nouveau versement ── S14 Reçu
Caisse ──── S17 ── S15 Écriture, S18 Décaissement
Plus ────── S19 ── S20 Sessions ── S21 Session, S22 Tarif, S23 Reconduction
                 ├─ S24 Personnes
                 ├─ S25 Journal d'audit
                 ├─ S28 Échéancier de session (tableau de contrôle)
                 └─ S26 Réglages et sauvegarde         (S27 Verrouillage : au lancement)
```

| Route | Écran | Type |
| --- | --- | --- |
| `/accueil` | S01 | onglet |
| `/familles` | S02 | onglet |
| `/familles/nouvelle` | S03 | plein écran |
| `/familles/:id?tab=mois\|membres\|argent\|audit` | S04, S05, S08, S11, S29 | écran à onglets |
| `/familles/:id/mois/:moisId` | S06 | feuille |
| `/familles/:id/mois/:moisId/corriger` | S07 | feuille |
| `/familles/:id/membres/ajouter`, `.../retirer/:personneId`, `.../transferer/:personneId` | S09, S10 | feuilles |
| `/familles/:id/resilier` | S12 | feuille haute |
| `/versement/nouveau?familleId=&corrige=` | S13 | plein écran |
| `/versement/:id/recu` | S14 | plein écran |
| `/ecriture/:type/:id` | S15 | feuille |
| `/caisse` | S17 | onglet |
| `/decaissement/nouveau?familleId=&motif=` | S18 | plein écran |
| `/plus` | S19 | onglet |
| `/plus/sessions`, `/plus/sessions/nouvelle`, `/plus/sessions/:id` | S20, S21 | écrans |
| `/plus/sessions/:id/tarif` | S22 | feuille |
| `/plus/sessions/:id/reconduction` | S23 | assistant |
| `/plus/personnes`, `/plus/audit`, `/plus/reglages` | S24, S25, S26 | écrans |
| `/plus/echeancier` | S28 | écran |
| `/verrouillage` | S27 | plein écran |

---

## 3. Écrans

### S01 — Accueil
**But** : répondre en un coup d'œil à « où en est-on ce mois-ci ? » et signaler ce qui demande une action. Données : G5, G7. Flux : F2, F10.

```
┌────────────────────────────────┐
│ Session 2026                [⚙]│
├────────────────────────────────┤
│ MARS · à encaisser             │
│ 980 Ar            / 1 240 Ar   │
│ ▓▓▓▓▓▓▓▓▓▓▓▓░░░░          79 % │
│ Encaissé 980 · Reste 260       │
├────────────────────────────────┤
│ (i) Au 1er avril : +2 / −1     │
│     membres · 1 240 → 1 280 Ar │
├────────────────────────────────┤
│ En retard (7)         Tout voir│
│ R  Rakoto          manque 5    │
│ A  Andria          manque 40   │
├────────────────────────────────┤
│ Crédits en attente · 3 · 120 Ar│
│ Sauvegarde il y a 12 j  [Faire]│
└────────────────────────────────┘
          [ + Versement ]
 Accueil  Familles  Caisse  Plus
```

**Blocs (de haut en bas, chacun masqué s'il est vide)**

1. **Bannière d'ouverture de mois** (A23) : « Février ouvert : 42 cotisations, 31 déjà soldées par crédit ». Fermable. Si plusieurs mois ont été rattrapés, elle les récapitule.
2. **Mois en cours** : dû total, encaissé, taux, barre de progression. Tap → liste des familles filtrée « En retard ».
3. **Changements au 1er prochain** : entrées, départs, résiliations, nouveau tarif, avec l'effet sur le dû total.
4. **En retard** : 3 à 5 familles classées par manque décroissant, lien « Tout voir ».
5. **Crédits en attente** : familles sorties avec crédit > 0 ; tap → liste filtrée.
6. **Rappel de sauvegarde** : visible si la dernière sauvegarde a plus de 7 jours.

**États** : sans session active → carte « Créer une session » (S21). Session en brouillon → carte « Continuer la reconduction » (S23). Tout à jour → phrase « Toutes les familles sont à jour ».

**Une seule session à l'honneur** *(retour 30/12 bis)* : c'est celle du sélecteur `‹ libellé · statut ›` (pleine largeur, ellipse si trop long, texte de statut teinté — feuille de liste au tap central). La carte session porte le **libellé** de la session (plus « Session en cours »), statut en couleur et ruban/bordure : bleu active · gris clôturée · orange brouillon ; une session active dont la date de fin est passée porte l'avertissement rouge « Session terminée depuis le … — à clôturer » (accueil et S20). « Mois en attente d'ouverture » et « En retard » sont restreints à la **session sélectionnée** et **masqués quand ils n'ont rien à dire** ; « Crédits en attente », « Changements au 1er prochain » et « Rappel de sauvegarde » restent transverses. Chaque ligne « Mois de la session » porte un **ruban de statut d'échéance** (couleurs S28) et ses chiffres lus *prévu · perçu · reliquat* ; une vue d'ensemble donne les totaux dû · perçu · recouvrement. Les montants utilisent une espace insécable avant « Ar » (`1 250 Ar` ne casse jamais).

**Actions** : A1 par le bouton flottant ; ouvrir une famille ; ouvrir la liste filtrée.

---

### S02 — Liste des familles
**But** : trouver une famille vite et voir sa situation. Données : G1 (résumé). Flux : F10.

- Barre de recherche permanente (`SearchBar`, filtre instantané sur le nom de famille **et** des membres).
- Chips de filtre à choix unique : **Toutes · En retard · Avec crédit · Sorties**. Tri : nom (par défaut) ou reste dû décroissant.
- `FamilyTile` : initiale en avatar, nom, « 3 membres · 30 Ar/mois », à droite le **reste dû** (ambre) ou « à jour » (coche), et une pastille bleue de crédit si > 0.
- AppBar : compteur « 42 familles » et action « + Famille » (S03).
- Famille de la session suivante en brouillon : badge « reconduite pour 2027 » (O4).
- **Vide** : « Aucune famille. Créer la première » (S03).

---

### S03 — Nouvelle famille (A4)
**But** : créer la famille (la création ne fait que créer — l'inscription à la session se propose à l'étape suivante, S04 `?inscrire=1`). Écran plein.

1. Champ **Nom de la famille**.
2. **Date de naissance de la famille** (ex-« Date de création (naissance + session) » — le champ ne note que la naissance, règle 38).
3. **Membres** : champ d'ajout rapide ; chaque validation (touche Entrée) ajoute une chip. `PersonPicker` propose d'abord les personnes existantes (affiche leur famille actuelle) avant de créer.
4. `ImpactPreview` : « Effet le 1er avril · premier mois dû : avril · 3 × 10 = 30 Ar par mois ».
5. **Rattrapage** : une date de naissance antérieure au début de session est bornée à la session à l'inscription (règle 38).

**Validation** : au moins un membre ; une personne ne peut pas avoir deux appartenances effectives à la fois ; une seule inscription active par famille.
**Bouton** : « Créer la famille » → fiche S04 de la nouvelle famille, qui porte le bouton **« ← Familles »** dans son AppBar (`?inscrire=1` ouvre la feuille d'inscription).

---

### S04 — Fiche famille (en-tête et barre d'actions)
**But** : le hub. Tout ce qu'on peut savoir et faire sur une famille. Données : G1. Flux : F1, F3, F5, F6.

```
┌────────────────────────────────┐
│ ←  Famille Rakoto  [Active]  ⋯ │
├────────────────────────────────┤
│ Reste dû    Crédit    Par mois │
│  5 Ar        0 Ar      30 Ar   │
│                        3 × 10  │
├────────────────────────────────┤
│ [Janv ✓][Févr ✓][Mars 5][Avr ┄]│
│ (i) Au 1er avril : +1 membre   │
│     → 40 Ar par mois           │
├────────────────────────────────┤
│  Mois   Membres   Transactions│
│                    Audit      │
│  ────                          │
│  (contenu de l'onglet)         │
├────────────────────────────────┤
│ [ Versement ] [ + Membre ] [⋯] │
└────────────────────────────────┘
```

- **Trois chiffres** : reste dû (ambre si > 0), crédit (bleu si > 0), cotisation mensuelle (« 3 × 10 » en sous-titre).
- **`MonthStrip`** : une pastille par mois de la session, **toutes visibles d'un coup** (elles passent à la ligne, aucun geste à faire — retour 30/12) ; tap → S06 du mois.
- **Bandeau de changements à venir** (masqué s'il n'y en a pas) : membres entrants ou sortants, nouveau tarif.
- **Barre d'actions fixe** : `Versement` (principal, ouvre S13 avec la famille choisie), `+ Membre` (S09), menu `⋯`.
- **Menu `⋯`** : Rembourser le crédit (S18, motif `rembourse_credit`) · Décaisser un secours (S18) · Modifier le nom (A5, petite feuille, tracé dans l'audit) · Résilier la famille (S12) · Historique de la famille (S25 filtré).

**Famille sortie** : en-tête grisé, bandeau « Famille sortie le 1er avril ». Si crédit > 0 : bandeau bleu « Crédit 25 Ar en attente » avec le bouton **Rembourser**. Le bouton `Versement` reste actif (recouvrement d'arriérés) ; `+ Membre` est masqué ; « Réactiver » est masqué tant que O3 n'est pas tranché (A7).

---

### S05 — Fiche famille, onglet Mois
**But** : lire l'état de chaque mois. Données : G1 (frise), G2.

- Légende des statuts en tête d'onglet (points colorés + mots, même vocabulaire que S28 — `LegendeStatuts`).
- Liste des mois de la session, **du plus récent au plus ancien** — **restreinte aux mois à la couverture d'adhésion de la famille** (règle 37) : une famille sortie ne voit aucun mois après son `fin_effet`, une famille hors session n'en voit aucun.
- Ligne : mois, « 30 Ar · 3 membres » en sous-titre, montant payé avec mini-barre, **ruban de la couleur du statut** (pas de pastille-texte — couleur seule, infobulle avec le mot).
- Mois **à venir** : ligne pointillée, non cliquable, texte « ouvre le 1er avril ».
- Mois annulé : barré, ruban gris.
- Tap sur une ligne → S06.
- **Haute de fiche** : la section au-dessus des onglets (trois chiffres, frise, bandeaux) prend sa hauteur naturelle — plus de demi-écran vide quand la famille n'a ni frise ni bandeau (famille hors session).

---

### S06 — Détail d'un mois (feuille)
**But** : expliquer un mois, ligne par ligne. Données : G2.

- En-tête : mois, `StatusPill`, trois chiffres **Dû net · Payé · Manque**.
- « **Calcul** » (dépliable) : effectif figé, tarif appliqué, dû d'origine (« 4 × 10 = 40 Ar »).
- « **Ajustements** » (si existants) : montant, motif, date, auteur, lien vers le remboursement associé.
- « **Payé par** » : liste des versements qui ont servi à ce mois (date, payeur, part imputée) ; tap → S15.
- Bouton **« Corriger ce mois »** → S07 (désactivé si le dû net est déjà à 0).

---

### S07 — Corriger ou rembourser un mois (feuille, A16 et A13)
**But** : un seul formulaire pour la régularisation et le remboursement d'une cotisation. Flux : F6, F7.

```
┌────────────────────────────────┐
│ Corriger février               │
│ Dû net 40 · payé 40            │
│ Montant à retirer       15 Ar  │
│ Motif  (Erreur d'effectif) ... │
│ Rembourser l'argent     [ ●─ ] │
│ ┌ Simulation ────────────────┐ │
│ │ Crédit actuel          30  │ │
│ │ Après libération       45  │ │
│ │ Après remboursement    30  │ │
│ │ Sortie de caisse       15  │ │
│ └────────────────────────────┘ │
│ [ Corriger et rembourser 15 Ar]│
└────────────────────────────────┘
```

**Champs** : montant à retirer (`MoneyKeypad`, ≤ dû net), motif (chips : Erreur d'effectif, Erreur de tarif, Geste commercial, Autre + texte libre), interrupteur **« Rembourser l'argent »** (désactivé par défaut).

**Aperçu**

- Interrupteur éteint : « Dû net 40 → 25. Excédent libéré vers le crédit : 15 Ar. » (régularisation, le crédit est conservé).
- Interrupteur allumé : `SimulationCard` en trois lignes + « Sortie de caisse : 15 Ar ».
- Montant = dû net : « Le mois sera annulé. »

**Libellé du bouton** : « Corriger 15 Ar » ou « Corriger et rembourser 15 Ar ».
**Garde-fous** : montant ≤ dû net ; si le remboursement est activé et que le crédit après libération est inférieur au montant, bouton désactivé avec le message « Crédit insuffisant après libération : 12 Ar disponibles ». Uniquement à la baisse (O6). Avertissement si la famille a des arriérés (C2, comportement provisoire : autorisé).
**Écriture** : service `corrigerMois` ; avec remboursement, ajustement + décaissement `rembourse_cotisation` dans **une transaction**, sans repassage par le FIFO (O7).

---

### S08 — Fiche famille, onglet Membres
**But** : voir et modifier la composition. Données : G3. Flux : F3, F4.

- En-tête : « Effectif actuel 3 · au 1er avril 4 ».
- Ligne de membre : avatar, nom, « depuis janv. 2026 ». Chips d'événement : `arrive le 1er avril` (vert), `quitte le 1er avril` (ambre).
- Menu de ligne : Retirer (S09) · Transférer (S10) · Modifier la personne (S24).
- Bouton **« + Ajouter un membre »** (S09).
- Section repliée **« Anciens membres »** : nom, période, motif de départ.

---

### S09 — Ajouter ou retirer un membre (feuilles, A8 et A9)
**Ajouter**

1. `PersonPicker` : recherche d'une personne existante ; option « Créer “Hery” » en dernière ligne. Si la personne appartient déjà à une autre famille, avertissement et proposition du transfert (S10).
2. Date réelle (aujourd'hui par défaut).
3. `ImpactPreview` : « Effet le 1er avril. Cotisation : 30 → 40 Ar. »

**Retirer** (règle 39, D44)

1. Membre en lecture seule, **date de retrait** (défaut aujourd'hui ; plancher = entrée du membre ; le passé est accepté — tout se recalcule en crédit/dette), motif (chips : Départ, Décès, Déménagement, Autre), **note libre** (rejoint la ligne d'audit).
2. `ImpactPreview` recyclé sur la date choisie : « Compte encore pour mars. Effet le 1er avril : 40 → 30 Ar. »
3. **Dernier membre** : carte d'alerte « C'est le dernier membre : la famille sera résiliée » ; le bouton devient « Continuer vers la résiliation » → S12 prérempli.

**Événement tardif** (le mois d'effet normal est déjà ouvert) : l'aperçu annonce « Effet le 1er mai (avril est déjà ouvert) » et propose « Corriger avril » (S07) pour régulariser.

---

### S10 — Transférer un membre (feuille, A10)
**But** : une seule opération, un seul mois d'effet, aucun mouvement d'argent.

1. Famille de destination : recherche parmi les familles actives (la famille d'origine est exclue) — seules celles qui **existent à la date du transfert** (règle 39).
2. **Date du transfert** (défaut aujourd'hui ; le passé est accepté ; plancher = entrée du membre) + **note libre** (rejoint la ligne d'audit).
3. **Double `ImpactPreview`** : « Famille F : 40 → 30 Ar au 1er avril » et « Famille G : 30 → 40 Ar au 1er avril », recalculé sur la date choisie. Mention fixe : « Aucun mouvement d'argent. Le crédit reste dans chaque famille. »
4. Bouton « Transférer Jean vers G ».

Si le membre est le dernier de F : bandeau « F n'aura plus de membre » avec la case **« Résilier F »** cochée par défaut (→ S12).

---

### S11 — Fiche famille, onglet Transactions
**But** : voir les flux d'argent de la famille. Données : G4 (limité à la famille). Flux : F6, F7.

*(Renommé « Argent » → « Transactions » le 30/12 à la demande du terrain ; l'ancien lien `?tab=argent` continue de fonctionner.)*

- Bloc **Crédit** en tête : montant, bouton « Rembourser » (S18, motif `rembourse_credit`), masqué si crédit = 0.
- Contrôle segmenté : **Tout · Versements · Décaissements**.
- `LedgerRow` : date, libellé (payeur ou motif), montant signé (+ entrée, − sortie), statut.
- Une écriture **annulée** est grisée et barrée ; une écriture ressaisie affiche « remplace le versement du 12 janv. ».
- Tap → S15.

---

### S29 — Fiche famille, onglet Audit *(ajouté 30/12 à la demande du terrain)*
**But** : lire l'histoire tracée de la famille sans quitter sa fiche. Données : G6 (journal d'audit), lecture de la famille.

- Onglet **après « Transactions »** ; lecture **seule** — aucune action sur le journal (règle 31 : le journal ne se corrige pas).
- Une ligne par événement concernant la famille, **du plus récent au plus ancien** : date, opération, champs changés (avant → après), motif, auteur — même présentation que S25.
- Rafraîchi **tout seul** après chaque action tracée sur la famille (sortie de session, réintégration, membre, virement…).
- État vide : « Aucun événement d'audit pour cette famille. »

---

### S12 — Résilier la famille (feuille haute, A6)
**But** : mesurer les conséquences avant de résilier. Flux : F5.

1. Date réelle, motif (chips).
2. Trois cartes de conséquences, calculées en direct :
   - **Dernier mois dû** : « Mars (le mois de résiliation est dû en entier) ».
   - **Arriérés** : « 2 mois, 80 Ar — à recouvrer ».
   - **Crédit** : « 25 Ar — restera en attente, remboursable plus tard ».
3. Bouton tonal d'alerte « Résilier la famille » après `ConfirmSheet`.

**Après validation** : la famille passe en statut sortie, reste consultable, et son crédit apparaît dans « Crédits en attente » (S01).

---

### S13 — Nouveau versement (plein écran, A1)
**But** : encaisser en 3 étapes depuis une fiche, 4 depuis n'importe où. Flux : F1.

```
┌────────────────────────────────┐
│ ✕  Nouveau versement           │
├────────────────────────────────┤
│ [Famille Rakoto] [Payeur ▾]    │
│               60 Ar            │
│     (Solder 5) (1 mois 30)     │
│ Aujourd'hui ▾   Réf. (option.) │
│ ┌ Ventilation automatique ───┐ │
│ │ Mars      +5       [soldé] │ │
│ │ Crédit    +55   à l'ouv. avr│ │
│ └────────────────────────────┘ │
│  1  2  3                       │
│  4  5  6        (MoneyKeypad)  │
│  7  8  9                       │
│ 000 0  ⌫                       │
│ [     Enregistrer 60 Ar     ]  │
└────────────────────────────────┘
```

**Étape famille** (seulement si l'écran est ouvert par le bouton flottant) : champ de recherche + chips « Récentes » et « En retard » ; une fois la famille choisie, le formulaire apparaît sur le même écran.

**Champs**

- **Payeur** : menu des membres actifs, **dernier payeur par défaut** ; option « Autre personne… » (`PersonPicker`).
- **Montant** : champ héros alimenté par `MoneyKeypad` (clavier système masqué). Suggestions : « Solder N » (manque le plus ancien) et « 1 mois N » (cotisation mensuelle).
- **Date** : aujourd'hui par défaut ; une date future est refusée (proposé).
- **Référence** : facultative.

**Aperçu** : `AllocationPreview` calculé par `simulerVentilation(familleId, montant)`, la même fonction que l'imputation réelle.

- Aucun mois ouvert à payer : « Tout part en crédit : 60 Ar ».
- Crédit reporté : « imputé à l'ouverture d'avril ».

**Alerte de doublon** (non bloquante, ambre) : « Un versement de 60 Ar a déjà été enregistré aujourd'hui pour cette famille ».

**Bouton** : « Enregistrer 60 Ar » (désactivé si montant ≤ 0). Une transaction crée le versement puis ses imputations, puis ouvre S14.
**Mode correction** (`?corrige=<id>`, A3) : bandeau « Correction du versement du 12 janv. (100 Ar) », champs préremplis, aperçu « avant / après » ; l'enregistrement annule puis ressaisit dans la même transaction. Un refus de solde négatif ouvre S16.

---

### S14 — Reçu (plein écran, A24)
**But** : confirmer, prouver, partager.

- Animation courte de coche, montant en héros, famille, payeur, date, référence.
- Ventilation figée : « Mars +5 (soldé) · Crédit +55 ».
- Numéro de reçu dérivé de l'identifiant du versement.
- Boutons : **Partager** (image ou PDF via `share_plus`, utile pour WhatsApp), **Nouveau versement** (même famille), **Retour à la famille**.
- Effet visuel : au retour sur S04, la pastille du mois concerné passe au vert avec une animation.

---

### S15 — Détail d'une écriture (feuille)
**But** : consulter, partager, annuler, corriger. Données : G4.

**Versement** : montant, payeur, date, référence, encaissé par, statut, lien « remplace / remplacé par ».

- **Ventilation** : mois → montant, statut du mois.
- Actions : **Partager le reçu** (A24), **Annuler** (A2), **Annuler et ressaisir** (A3 → S13 en mode correction).

**Décaissement** : montant, motif, session, bénéficiaires (chips), traité par, statut.

- Action : **Annuler** (A15). Un `rembourse_cotisation` précise « annule aussi l'ajustement de février ».

**Annuler** ouvre un `ConfirmSheet` avec la liste des effets calculés : « Mars repassera en partiel (manque 25) · Janvier restera soldé · Crédit : 55 → 0 ». Motif facultatif. Si la règle de solde négatif s'applique → S16.

---

### S16 — Refus du solde négatif (feuille dédiée)
**But** : transformer un refus en chemin guidé. Règle D29.

```
┌────────────────────────────────┐
│               (!)              │
│ Correction impossible pour     │
│ le moment                      │
│ Elle ferait passer le crédit à │
│ −10 Ar : 20 Ar ont déjà été    │
│ remboursés à la famille.       │
│ ┌────────────────────────────┐ │
│ │ Versements après corr.  90 │ │
│ │ Imputations            −80 │ │
│ │ Remboursements         −20 │ │
│ │ Crédit obtenu          −10 │ │
│ └────────────────────────────┘ │
│ [Enregistrer un reversement    │
│  de 20 Ar]                     │
│ [Fermer]                       │
└────────────────────────────────┘
```

- Une seule action principale : **enregistrer le reversement** (ouvre S13 prérempli, motif « reversement d'un remboursement indu »). À l'enregistrement, l'application **reprend automatiquement la correction** interrompue.
- Le détail du calcul est toujours affiché.
- Même feuille pour l'annulation d'un décaissement qui rendrait le crédit négatif.

---

### S17 — Caisse
**But** : où est l'argent, toutes familles confondues. Données : G4 (global). Flux : F10.

- En-tête : **solde de caisse** (versements valides − décaissements valides ; définition à confirmer), puis « Entrées » et « Sorties » de la période.
- Sélecteur de période : **Ce mois · Session · Personnalisée**.
- Contrôle segmenté **Tout · Versements · Décaissements** ; chips de motif pour les décaissements.
- `LedgerRow` avec nom de la famille ; tap → S15.
- AppBar : action **« Décaisser »** (S18) et menu **« Exporter la période (CSV) »** (A24).
- Bouton flottant : « + Versement » (S13).

---

### S18 — Décaissement (plein écran, A12 et A14)
**But** : un seul formulaire pour toutes les sorties d'argent. Le motif décide du reste.

1. **Famille** (préremplie depuis une fiche).
2. **Motif** (chips) : Rembourser le crédit · Rembourser une cotisation · Secours · Entraide · Autre.
3. Champs selon le motif :

| Motif | Champs | Aperçu | Particularités |
| --- | --- | --- | --- |
| Rembourser le crédit | montant (bouton « Tout ») | « Crédit 30 → 0 » | refus au-delà du crédit |
| Rembourser une cotisation | choix du mois (mois avec montant payé) puis S07 avec l'interrupteur déjà allumé | simulation en trois lignes | transaction ajustement + décaissement |
| Secours · Entraide · Autre | montant, bénéficiaires (chips : tous, quelques-uns, aucun), note | « Sans effet sur le crédit » | aucun plafond lié aux versements |

4. **Session** : ligne en lecture seule « Session 2026 » (O1, comportement provisoire).
5. **Date**.
6. Bouton : « Décaisser 15 Ar ».

**Avertissement** (C2, provisoire) : si la famille a des arriérés, bandeau ambre « 2 mois d'arriérés : 80 Ar ». Il n'empêche pas l'opération.

---

### S19 — Plus
**But** : accès aux fonctions rares.

Liste de lignes, avec badges :

- **Sessions et tarif** (badge « brouillon » s'il existe) → S20
- **Personnes** → S24
- **Journal d'audit** → S25
- **Réglages et sauvegarde** (point d'alerte si la sauvegarde est ancienne) → S26

---

### S20 — Sessions et tarif
**But** : piloter la session. Données : G5. Flux : F8, F9.

- **Carte « Session active »** : libellé, période, `MonthStrip` global (mois ouverts et à venir, tous visibles à la ligne), familles inscrites, dû mensuel total ; cartes (active, brouillon, clôturées) en **ruban/bordure de la couleur du statut** (cf. S01) et alerte « Session terminée depuis le … — à clôturer » sur l'active expirée.
- **Carte « Tarif par tête »** : « 10 Ar depuis janv. », bouton « Changer le tarif » (S22), historique dépliable (montant, période).
- **Carte « Brouillon »** (si existant) : « Session 2027 · 38 / 42 familles reconduites » ; **« Continuer la reconduction » est rangée dans le menu ⋯** de la carte (avec Modifier · Valider · Supprimer) — plus de bouton pleine largeur.
- Liste des sessions clôturées, en lecture seule.
- Bouton **« Nouvelle session »** (S21). La clôture est un **acte manuel** (A22, décision 19/12/2026) : l'écran offre le bouton « Clôturer » sur la session active, et le statut « clôturée » n'apparaît que après ce geste ; dépasser la date de fin ne clôture rien.

---

### S21 — Session (formulaire fusionné session + barème, A17 et A18)
**But** : créer ou modifier un brouillon. Le barème n'apparaît pas comme une entité : c'est « le tarif par tête ».

1. **Libellé** (proposé : « Session 2027 »).
2. **1er mois** (sélecteur de mois ; toujours un 1er du mois).
3. **Durée** en mois (stepper, 12 par défaut).
4. **Tarif par tête et par mois** (`MoneyKeypad`).
5. **Calendrier généré** : chips des mois (« janv. → déc. 2027 ») pour contrôle visuel.
6. Avertissement si la session chevauche une autre.

**Bouton** : « Enregistrer le brouillon ». Créer une session mène directement à l'étape Familles de S23. Une session validée ne permet plus de modifier ses dates (champs en lecture seule, mention « dates figées »).

---

### S22 — Changer le tarif (feuille, A19)

1. Nouveau montant (`MoneyKeypad`).
2. **À partir de** : liste des mois **non ouverts** (le premier est présélectionné).
3. `ImpactPreview` : « Tarif 10 → 12 Ar à partir de mai : +2 Ar × 118 membres = +236 Ar par mois pour 42 familles ».
4. Mention fixe : « Les mois déjà ouverts ne sont pas modifiés. »
5. Bouton « Appliquer à partir de mai ».

---

### S23 — Assistant de reconduction (A20 et A21)
**But** : reconduire les familles en quelques gestes. Flux : F9. Stepper : **① Session · ② Familles · ③ Récap**.

**① Session** : S21 en mode assistant.

**② Familles**

```
┌────────────────────────────────┐
│ ① Session ② Familles ③ Récap   │
│ 38 / 42 familles · 118 membres │
│ [Tout cocher]                  │
│ [x] Rakoto    3 membres [Modif]│
│     arriérés 5 Ar              │
│ [x] Andria    4 membres [Modif]│
│     crédit 25 Ar               │
│ [ ] Randria   2 membres        │
│ [        Suivant        ]      │
└────────────────────────────────┘
```

- Liste des familles actives de la session précédente, cases à cocher, « Tout cocher » et « Tout décocher ».
- Repères : « arriérés 5 Ar », « crédit 25 Ar ». Les familles sorties ne sont pas proposées.
- Bouton « Modifier » : feuille avec la liste des membres (cases) et « + Ajouter ».

**③ Récap** : nombre de familles, effectif total, **dû mensuel estimé** (effectif × tarif), crédits et arriérés reportés. Bouton **« Valider la session »** → `ConfirmSheet` « Les dates seront figées. Cette action est définitive. ».

**Brouillon** : chaque choix est enregistré au fur et à mesure ; quitter l'assistant ne perd rien. Les inscriptions reconduites prennent effet au premier mois de la nouvelle session (O4 : statut « planifiée » affiché par un badge).

---

### S24 — Personnes (A11)
**But** : retrouver une personne et corriger sa fiche. Données : G3 (historique).

- Liste recherchable : nom, famille actuelle (ou « sans famille »).
- Fiche : nom, coordonnées (modifiables, changement tracé dans l'audit), **familles successives** avec les périodes, motif de départ.
- Pas de suppression : seul un statut est possible.

---

### S25 — Journal d'audit
**But** : savoir qui a changé quoi. Données : G6.

- Filtres : objet (famille, personne, adhésion, session…), période, famille.
- Ligne : date, objet, résumé « nom : Rakoto → Rakotoarivelo », auteur.
- Tap → détail avant / après, motif.
- Lecture seule.

---

### S26 — Réglages et sauvegarde (A25)
**But** : protéger les données. La base vit sur un seul téléphone.

- **Opérateur** : nom (utilisé comme `encaisse_par` et `traite_par`).
- **Sauvegarde** : « Exporter maintenant » (fichier de base partagé vers Drive, WhatsApp…), date de la dernière sauvegarde, **rappel hebdomadaire**, « Restaurer une sauvegarde » (`ConfirmSheet` fort : « Remplace toutes les données actuelles »).
- **Sécurité** : verrouillage par PIN ou biométrie (A26), délai de verrouillage.
- **Affichage** : thème (système, clair, sombre), langue (FR, MG).
- **Technique** : dernier rattrapage de mois, version de l'application.

---

### S27 — Verrouillage
Écran plein au lancement et à la reprise après le délai choisi : PIN à 4–6 chiffres ou biométrie (`local_auth`). Après déverrouillage, l'application exécute le **rattrapage d'ouverture des mois** (A23) puis affiche S01.

---

### S28 — Échéancier de session : tableau de contrôle *(spécifié et réalisé 30/12 — remplace la liste « ouvert / à venir »)*
**But** : surveiller la session échéance par échéance ; voir où l'argent manque et **qui appeler**, avant même de regarder les factures. Données : mois de la session, obligations par famille, effectifs figés.

- Une ligne par **échéance de la session** (mois), du plus récent à l'ancien. La ligne porte : le statut (couleur seulement, cf. légende), **montant prévu · montant perçu** et le reliquat, **statistiques membres** (têtes facturées ce mois-là) et familles (total, soldées, partielles, en attente, en recouvrement).
- Le **prévu compte tout**, y compris la dette « en recouvrement » des familles sorties (D38) ; le détail les affiche **à part**.
- Tap sur une échéance → familles **groupées par statut** (à payer → partielles → **à recouvrer** en tête d'appel), puis tap famille → sa fiche. Un mois **à venir** n'a pas de détail : il n'existe encore rien à lister. Une famille n'y apparaît **que pour les mois de sa couverture** : jamais de ligne pour une famille sortie après ce mois (règle 37).
- **Légende des couleurs en haut d'écran** ; la ligne porte un **ruban / bordure colorée**, jamais de pastille-texte répétée ni de fond coloré (UI fine, terrain 30/12).
- Vocabulaire des statuts : D37 (À venir · En attente · Partiel · Soldé · En recouvrement · Annulée).

---

## 4. Transitions clés

| De | Geste | Vers | Retour |
| --- | --- | --- | --- |
| S01, S02, S17 | bouton « + Versement » | S13 (étape famille) | S14 puis écran d'origine |
| S04 | bouton « Versement » | S13 (famille choisie) | S14 puis S04 |
| S14 | « Nouveau versement » | S13 (même famille) | — |
| S05 | tap sur un mois | S06 | fermeture de la feuille |
| S06 | « Corriger ce mois » | S07 | S06 mis à jour |
| S08 | « Retirer » sur le dernier membre | S12 prérempli | S04 |
| S10 | case « Résilier F » cochée | S12 | S04 de F |
| S11, S17 | tap sur une écriture | S15 | feuille fermée |
| S15 | « Annuler et ressaisir » | S13 en mode correction | S15 / S11 |
| S15, S13 | refus de solde négatif | S16 | reprise de l'opération initiale après reversement |
| S16 | « Enregistrer un reversement » | S13 prérempli | reprise automatique |
| S18 | motif « Rembourser une cotisation » | choix du mois, puis S07 | S11 |
| S20 | « Nouvelle session » | S21, puis S23 | S20 |

---

## 5. Données par écran (Drift)

**Flux de lecture** (`watch()`, mise à jour automatique sans rafraîchissement manuel) :

| Écran | Flux |
| --- | --- |
| S01 | `moisEnCours(sessionId)`, `famillesEnRetard()`, `changementsAu1er()`, `creditsEnAttente()`, `derniereSauvegarde()` |
| S02 | `familles(filtre, recherche, tri)` |
| S04 | `familleResume(id)` (reste dû, crédit, cotisation mensuelle, effectif), `frise(familleId)`, `changementsAVenir(familleId)` |
| S05, S06 | `obligations(familleId)`, `obligationDetail(id)` (ajustements, imputations) |
| S08 | `membres(familleId)`, `anciensMembres(familleId)` |
| S11 | `ecritures(familleId, type)` |
| S13 | `simulerVentilation(familleId, montant)` (fonction pure, pas un flux) |
| S17 | `caisse(periode, type, motif)` |
| S20 | `sessionActive()`, `baremes(sessionId)`, `brouillon()` |
| S23 | `famillesReconductibles(sessionPrecedenteId)` |
| S24, S25 | `personnes(recherche)`, `audit(filtre)` |

**Services d'écriture** (une transaction chacun) :

| Service | Écran | Contenu de la transaction |
| --- | --- | --- |
| `creerFamille` | S03 | famille + personnes + adhésions famille + inscription |
| `enregistrerVersement` | S13 | versement + imputations FIFO |
| `annulerVersement` / `ressaisirVersement` | S15, S13 | annulation, imputations annulées, FIFO rejoué, contrôle du solde |
| `ajouterMembre`, `retirerMembre`, `transferer` | S09, S10 | adhésions avec mois d'effet ; transfert = clôture chez F + ouverture chez G |
| `resilierFamille` | S12 | fin d'inscription, statut de la famille, membres clos |
| `corrigerMois` | S07 | ajustement, libération vers le crédit, + décaissement si remboursement |
| `decaisser` | S18 | décaissement + bénéficiaires |
| `creerSession`, `changerTarif`, `reconduire`, `validerSession` | S21–S23 | session, barème, mois, inscriptions |
| `ouvrirMoisManquants` | S27 | obligations de chaque mois échu + imputation du crédit ; **idempotent** |
| `exporterBase`, `restaurerBase` | S26 | copie du fichier SQLite |

**Contrôles dans la transaction** (SQLite n'a pas de contrainte d'exclusion) : non-chevauchement des barèmes, des sessions et des appartenances d'une personne ; crédit ≥ 0 ; plafonds de remboursement. `CHECK (montant > 0)` et `UNIQUE` restent dans le schéma.

---

## 6. Ordre de réalisation conseillé

1. **Fondations** : thème Material 3, `formatAr`, `AmountText`, `StatusPill`, `MoneyKeypad`, schéma Drift et tests de la ventilation FIFO.
2. **Lecture** : S02 liste, S04 fiche, S05 mois, S06 détail (données de test insérées par script).
3. **Encaisser** : S13, S14, S15 (sans correction), puis S01 accueil minimal.
4. **Composition des familles** : S03, S08, S09, S10, S12.
5. **Cycle du mois** : `ouvrirMoisManquants`, bannière S01, S27.
6. **Session et tarif** : S20, S21, S22, puis S23 reconduction.
7. **Argent sortant et corrections** : S07, S18, S16 (refus guidé), annulations et ressaisies.
8. **Pilotage et sûreté** : S17 caisse, S24, S25, S26 (sauvegarde en priorité), polissage des animations.

Le jalon « utilisable sur le terrain » est atteint après l'étape 5.

---

## 7. Couverture

| Actions | Écrans |
| --- | --- |
| A1 | S13 |
| A2, A3, A15 | S15, S13 (mode correction), S16 |
| A4 | S03 |
| A5 | S04 (menu `⋯`) |
| A6 | S12 |
| A7 | masqué (O3 non tranché) |
| A8, A9 | S09 |
| A10 | S10 |
| A11 | S24 |
| A12, A14 | S18 |
| A13, A16 | S07 |
| A17, A18 | S21 |
| A19 | S22 |
| A20, A21 | S23 |
| A22 | S20 (bouton « Clôturer », acte manuel) |
| A23 | S27 (traitement), S01 (bannière) |
| A24 | S14, S15, S17 |
| A25 | S26 |
| A26 | S26, S27 |

| Groupes d'informations | Écrans |
| --- | --- |
| G1 | S02, S04 |
| G2 | S05, S06 |
| G3 | S08, S24 |
| G4 | S11, S15, S17 |
| G5 | S01, S20 |
| G6 | S16, S25 |
| G7 | S01, S26 |

## 8. Points ouverts qui touchent les écrans

| Point | Écran | Comportement provisoire |
| --- | --- | --- |
| C2 remboursement avec arriérés | S07, S18 | autorisé avec bandeau d'avertissement |
| O1 session de rattachement d'un vieux crédit | S18 | session active, lecture seule |
| O2 événement daté du 1er | S09, S10, S12 | toujours le mois suivant, écrit dans l'aperçu |
| O3 retour d'une famille sortie | S04 | « Réactiver » masqué |
| O4 reconduction et adhésion unique | S02, S23 | badge « reconduite pour 2027 » |
| O5 utilisateurs, référence unique | S13, S26 | un opérateur ; alerte de doublon non bloquante |
| O6 ajustement à la hausse | S07 | non proposé |
| O7 FIFO entre ajustement et décaissement | S07 | transaction atomique |
| Caisse | S17 | solde = versements valides − décaissements valides (à confirmer) |
| Date de versement | S13 | date future refusée (proposé) |
