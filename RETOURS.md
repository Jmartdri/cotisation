# RETOURS — Retour terrain APK 1.4.0+5 (23–26/12/2026)

> Objectif : tout traiter d'un coup. Chaque retour suit le même gabarit :
> **Ce que voit l'utilisateur → Constat dans le code (cause) → Décision à prendre (proposition) → État.**
>
> Aucune ligne de code n'a été écrite sur la base de ces retours. Tout est en attente d'arbitrage.
> Contexte des tests : session **01/07/2025 → 30/06/2026**, mois **juillet → novembre 2025 jamais ouverts**, saisie de versements d'occasion.

---

## R1 — Versement saisi directement en crédit

**Retour (23/12)** : « Je saisis les cotisations de l'année 2025 (juillet 2025 → juin 2026), le versement part directement en crédit. »

**Constat** : comportement conforme au moteur, pas un bug — la cause est en amont.
- Une obligation de mois n'existe qu'à l'**ouverture du mois**. Les cibles d'imputation (`ciblesDeFamille`, `app/lib/data/repositories/encaissement_repository_impl.dart`) ne retiennent que les mois ouverts non soldés.
- Juillet → novembre 2025 n'ayant jamais été ouverts, le FIFO ne trouve **aucune dette** → tout part en crédit.
- Rien n'est perdu : à chaque ouverture de mois, le déclencheur b (`VersementService.imputerCredit`) éponge l'arriéré avec le crédit disponible.

**Mais c'est bien un défaut d'UX** : l'app ne dit nulle part « ce mois n'est pas encore ouvert ». Voir R4.

**Procédure de rattrapage (valide dès maintenant)** :
1. Sessions → **Ouvrir le mois** de juillet 2025, puis août, etc. (le reçu montre le crédit consommé à chaque ouverture).
2. Saisir les versements **après** ouverture : ils s'imputent sur les mois ouverts.

**Décision** : aucune sur le moteur. Reprendre la saisie dans l'ordre ci-dessus.

---

## R2 — Famille créée = absente de la liste, compteur « 0 familles »

**Retour (26/12)** : « Après saisie d'une famille, elle n'apparaît pas dans l'écran liste, et il est écrit 0 familles. »

**Constat** : la famille est bien en base, mais **hors session** (ou inscrite hors fenêtre de facturation — voir R5).
- `famillesSessionProvider` → `FamilleService.watchFamilles(sessionId)` → ne renvoie que les familles ayant une **adhésion de cotisation** dans la session. Sans adhésion, la famille est invisible de la liste : c'est le compteur à 0.
- Le formulaire de création **propose** l'inscription (interrupteur D36), mais l'inscription échoue ou n'a pas lieu sans session active.
- **Trous réels** :
  1. aucun écran pour **rattacher une famille existante** à une session (`FamilleService.inscrireFamilleDansSession` existe au moteur, sans appelant UI) ;
  2. aucun écran pour **choisir la session** de rattachement ;
  3. la famille hors session est invisible nulle part : pas d'onglet, pas de filtre, pas d'accès.

**Décision à prendre** : *peu d'arbitrage* — construire le rattachement.
- **Proposition** : feuille « Inscrire à la session » (menu ⋯ de la fiche famille, et action depuis l'écran Familles) : choix de session + date d'effet (1ᵉʳ du mois couvert, calculée par le moteur) + garde « déjà inscrite ». Le détachement reste la résiliation S12 (le moteur clôture famille + adhésion + membres — ne pas inventer de double chemin).
- **Arbitrage ouvert** : ajouter ou non une **vue « familles hors session »** (filtre dans la liste, ou bannière d'accueil « 3 familles ne sont inscrites à aucune session — les inscrire »).

---

## R3 — Pas d'« Encaisser » sur l'écran détail du mois

**Retour (26/12)** : « Taper sur un mois (liste Mois ouverts de l'accueil) ouvre un écran Détail du mois : ajouter un bouton **Encaisser** à droite du titre serait la meilleure option. »

**Constat** : le versement avec famille pré-choisie existe déjà (`/versement/nouveau?familleId=`), mais le détail du mois ne l'expose pas. Le détail du mois est une vue d'ensemble session ; il manque une action directe.

**Décision** : *à valider techniquement* — bouton « Encaisser » dans l'en-tête du détail du mois :
- soit il ouvre directement le versement du **premier famille en retard** du mois,
- soit il affiche une **liste des familles en retard** du mois, chacune menant à son versement pré-rempli (recommandé : c'est le geste réel de clôture du mois).

---

## R4 — Les mois « à venir » sont invisibles ; rien ne force l'ouverture

**Retour (26/12)** : « Tous les mois sont déjà affichés sous "Mois ouverts" dans la page d'accueil → donc ils sont déjà ouverts au moment de la validation de session ? »

**Constat** : **non** — la validation de session ne fait que passer la session de *brouillon* à *active* ; elle **gèle l'échéancier** (12 lignes créées avec le statut *à venir*). Ouvrir un mois est un geste séparé, un par un. La confusion vient de ce que :
- la section « Mois ouverts » de l'accueil (`accueil_page.dart`, bloc `_MoisOuverts`) **ne liste que les mois `ouvert`** : les mois à venir n'apparaissent pas du tout, aucun bouton « Ouvrir le mois de juillet 2025 » à l'accueil ;
- la liste des familles, l'accueil et le versement fonctionnent sans qu'aucun mois soit ouvert : rien n'alerte, et les versements partent en crédit en silence (R1).

**Décision à prendre** : *peu d'arbitrage* — rendre le geste évident.
- **Proposition** : à l'accueil, quand la session a des mois `aVenir` dont le 1ᵉʳ est ≤ aujourd'hui : bandeau d'action directe « **Ouvrir juillet 2025** » (le plus ancien d'abord, l'automate rattrape les mois passés). Le mois ouvert et le mois à venir s'affichent côte à côte mais **visuellement distincts** (ouvert ≠ à venir).
- Au versement : quand « tout part en crédit », afficher la cause + le remède : « Aucun mois ouvert à payer — 60 Ar en crédit » + bouton « Ouvrir le mois de {mois} ».
- À la validation de session : avertissement si des mois de l'échéancier sont déjà passés (« 5 mois sont déjà passés et ne seront pas facturés avant leur ouverture »).

---

## R5 — Aperçu des effets « Effet le 1ᵉʳ janv. 2027 » alors que la session est 2025 (⚠️ fond)

**Retour (26/12)** : « Session en cours = 2025 ; j'active "Inscrire à la session active" ; l'aperçu affiche "Effet le 1ᵉʳ janv. 2027" → ce n'est pas logique. »

**Constat — deux défauts distincts :**

**a) L'aperçu S03 est un brouillon peint.** `famille_form_page.dart` l.58 calcule `effet = moisSuivant(horloge())` : le **lendemain du mois courant**, sans consulter l'échéancier de la session. Le texte de l'aperçu ne reflète donc jamais la session affichée.

**b) Et le moteur tombe réellement à côté.** `FamilleService._inscrire` (règle 4) pose `debutEffet = premierDuMois(date du jour)` = **1ᵉʳ janvier 2027** — soit **après le 30/06/2026**, fin de la session 2025. Résultat : la famille est inscrite à la session 2025 avec une adhésion dont l'effet est **hors fenêtre de la session** → elle ne sera **jamais facturée** sur cette session. Le modèle d'inscription (`AdhesionCotisation.inscrire`) n'a **aucun garde-fou** bornant l'effet à la fenêtre de la session.
- Le cas symétrique existe : une famille saisie **pendant** la session 2025 (ex. décembre 2025) tombe elle à jour — c'est l'usage normal.

**Décision à prendre** : *arbitrage de règle métier* — la règle 4 doit-elle refuser ou accepter une inscription d'effet hors session ?
- **Proposition recommandée (a : refuser)** : `AdhesionCotisation.inscrire` refuse une adhésion d'effet postérieur à la fin de la session, avec message : « La session 2025-2026 est terminée (30 juin 2026) — inscrivez la famille dans la session active ou lors de sa reconduction. » L'écran S03 dit alors honnêtement : « Aucune session ne peut facturer cette famille » et l'interrupteur reste désactivé avec explication.
- **Alternative (b : accepter en conscience)** : inscription possible mais famille **non facturée** (zéro obligation, visible dans un filtre « familles hors fenêtre »).
- **Dans les deux cas** : l'aperçu des effets doit être calculé depuis **l'échéancier de la session** (premier mois non ouvert), plus depuis la date du jour.

---

## R6 — Lien famille ↔ session absent dans les deux sens

**Retour (26/12)** : « Attacher une famille à une session (au choix ou "session active") n'est pas présenté ; aucune option pour faire cela. Il faut une UI pour facilement relier / détacher une famille d'une session. »

**Constat** : synthétise R2 (rattacher) + R5 (cohérence de l'effet). Le moteur sait faire (`inscrireFamilleDansSession`, résiliation `terminer(...)` avec effet au 1ᵉʳ du mois suivant) ; il manque **l'interface** : ni choix de session, ni état d'inscription visible, ni point d'entrée.

**Décision** : voir R2. Point d'entrée proposé : menu ⋯ de la fiche famille « Inscrire à une session » + écran Familles (action groupée « Inscrire les familles hors session ») ; état lisible « Insérée : 2025-2026 · à jour » ou « Hors session — inscrire ».

---

## R7 — Versements partis en crédit : rattrapage manuel ou automatique ?

**Constat complémentaire** (liens R1/R4) : les crédits déjà saisis dans l'app ne sont pas perdus. À chaque ouverture de mois, le crédit est imputé automatiquement sur le mois qui naît (`imputerCredit`). Les versements saisis maintenant pour des mois non encore ouverts se consommeront seuls à l'ouverture de ces mois.

**Décision à prendre** : juste confirmer la méthode de reprise des saisies :
1. Ouvrir les mois **dans l'ordre chronologique** (juillet, août, …) ;
2. ne saisir les versements qu'après ouverture.
Aucune correction en base nécessaire — mais on peut vérifier le crédit actuel et son imputation prévue sur demande (écran Journal / Solde de la famille).

---

## Synthèse — décisions en attente

| # | Sujet | Arbitrage | Proposition |
|---|-------|-----------|-------------|
| R1 | Versement en crédit | aucun (usage) | ouvrir les mois avant de verser |
| R2 | Rattacher une famille | léger | feuille « Inscrire à la session » + vue familles hors session |
| R3 | Encaisser sur le détail du mois | léger | liste des familles en retard → versement pré-rempli |
| R4 | Mois à venir invisibles | léger | bouton « Ouvrir {mois} » à l'accueil + cause du crédit au versement |
| **R5** | **Effet d'inscription hors session** | **métier (règle 4)** | **refuser l'inscription d'effet hors fenêtre, message explicite** |
| R6 | UI lien famille↔session | léger | R2 + état d'inscription lisible |
| R7 | Reprise des crédits saisis | aucun | ouvrir les mois dans l'ordre, puis verser |

**Méthode de traitement proposée** : un seul lot « **6.6 — Rattage terrain** », spec + plan + TDD comme les lots précédents, avec la règle 5 (R5) tranchée d'abord (c'est la seule qui touche au métier), puis R2/R3/R4/R6 en UI pure. Livraison : APK arm64 + les données existantes intactes (aucune migration prévue à ce stade).

**Renvois journal projet** : commit `0d53e91` (task/README.md, 26/12).
