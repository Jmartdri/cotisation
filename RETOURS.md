# RETOURS — Retour terrain APK 1.4.0+5 (23–26/12/2026)

> Objectif : tout traiter d'un coup. Chaque retour suit le même gabarit :
> **Ce que voit l'utilisateur → Constat dans le code (cause) → Décision à prendre (proposition) → État.**
>
> Aucune ligne de code n'avait été écrite sur la base de ces retours à la rédaction.
> **Statut (27/12/2026)** : le lot **6.6** les a traités de bout en bout (T1–T7, APK 1.5.0+6) ; chaque retour porte ci-dessous son état, avec le commit de la tâche qui le clôt.
> Contexte des tests : session **01/07/2025 → 30/06/2026**, mois **juillet → novembre 2025 jamais ouverts**, saisie de versements d'occasion.

---

## R1 — Versement saisi directement en crédit

**Retour (23/12)** : « Je saisis les cotisations de l'année 2025 (juillet 2025 → juin 2026), le versement part directement en crédit. »

**Constat** : comportement conforme au moteur, pas un bug — la cause est en amont.
- Une obligation de mois n'existe qu'à l'**ouverture du mois**. Les cibles d'imputation (`ciblesDeFamille`, `app/lib/data/repositories/encaissement_repository_impl.dart`) ne retiennent que les mois ouverts non soldés.
- Juillet → novembre 2025 n'ayant jamais été ouverts, le FIFO ne trouve **aucune dette** → tout part en crédit.
- Rien n'est perdu : à chaque ouverture de mois, le déclencheur b (`VersementService.imputerCredit`) éponge l'arriéré avec le crédit disponible.

**Mais c'est bien un défaut d'UX** : l'app ne dit nulle part « ce mois n'est pas encore ouvert ». Voir R4.

**Procédure de rattrapage (valide dès maintenant)** : les mois de la session s'ouvrent **tout seuls** (R8 : la validation de session, puis chaque lancement de l'app, déclenchent l'automate qui rattrape tous les mois échus dans l'ordre). Donc : **saisir les versements directement** — ils s'imputent sur les mois déjà ouverts, le plus ancien d'abord. Si un mois refuse de s'ouvrir, la seule cause possible est l'absence de barème couvrant ce mois (définir le tarif, S22).

**Décision** : aucune sur le moteur. **Corrigé par R8** : les mois étaient déjà ouverts automatiquement à la validation de la session (j'avais écrit l'inverse). La reprise est donc simple : saisir les versements directement — ils s'imputent sur les mois déjà ouverts, dans l'ordre ancien d'abord.

**État 6.6** : **traité** — T2 `d92f643` (le mois s'ouvre toujours au tarif de session : plus de dette invisible), T6 `c1cf460` (l'accueil explique l'attente au lieu de se taire) ; épinglé bout en bout par `app/test/domain/recomposition_terrain_66_test.dart`.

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

**État 6.6** : **traité** — T4 `818729a` (section « Hors session (n) » dans l'écran Familles + feuille « Inscrire à la session », jamais de compteur muet).

---

## R3 — Pas d'« Encaisser » sur l'écran détail du mois

**Retour (26/12)** : « Taper sur un mois (liste Mois ouverts de l'accueil) ouvre un écran Détail du mois : ajouter un bouton **Encaisser** à droite du titre serait la meilleure option. »

**Constat** : le versement avec famille pré-choisie existe déjà (`/versement/nouveau?familleId=`), mais le détail du mois ne l'expose pas. Le détail du mois est une vue d'ensemble session ; il manque une action directe.

**Décision** : *à valider techniquement* — bouton « Encaisser » dans l'en-tête du détail du mois :
- soit il ouvre directement le versement du **premier famille en retard** du mois,
- soit il affiche une **liste des familles en retard** du mois, chacune menant à son versement pré-rempli (recommandé : c'est le geste réel de clôture du mois).

**État 6.6** : **traité** (option recommandée) — T5 `d1c1cae` : bouton « Encaisser » dans l'en-tête du détail du mois, feuille listant les familles qui doivent ce mois, chaque ligne ouvrant le versement pré-choisi.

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

**État 6.6** : **traité** — T6 `c1cf460` (chaque mois de l'accueil porte son statut — Ouvert / À venir / Venu à terme — et la cause du blocage est nommée : plus jamais de liste muette ni de silence) ; l'ouverture elle-même reste automatique et garantie par T2 `d92f643`.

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

**État 6.6** : **traité** (arbitrage utilisateur 26/12 : accepter tant que la session n'est pas clôturée) — T3 `7e14a4f` : effet d'inscription au **1ᵉʳ du mois suivant** (jamais le mois courant), refus typé si session clôturée avec message nommant la reconduction, aperçu S03 calculé depuis l'échéancier (« Première facture : {mois} »). Une famille créée le 27/12/2026 est donc facturée à partir de janvier 2027 — et d'aucun mois 2025-2026.

---

## R6 — Lien famille ↔ session absent dans les deux sens

**Retour (26/12)** : « Attacher une famille à une session (au choix ou "session active") n'est pas présenté ; aucune option pour faire cela. Il faut une UI pour facilement relier / détacher une famille d'une session. »

**Constat** : synthétise R2 (rattacher) + R5 (cohérence de l'effet). Le moteur sait faire (`inscrireFamilleDansSession`, résiliation `terminer(...)` avec effet au 1ᵉʳ du mois suivant) ; il manque **l'interface** : ni choix de session, ni état d'inscription visible, ni point d'entrée.

**Décision** : voir R2. Point d'entrée proposé : menu ⋯ de la fiche famille « Inscrire à une session » + écran Familles (action groupée « Inscrire les familles hors session ») ; état lisible « Insérée : 2025-2026 · à jour » ou « Hors session — inscrire ».

**État 6.6** : **traité** — T4 `818729a` : le lien famille↔session existe dans les deux sens (feuille « Inscrire à la session » depuis la fiche famille et depuis l'écran Familles, effet annoncé au mois suivant, garde « déjà inscrite ») ; le détachement reste la résiliation S12, inchangée.

---

## R7 — Versements partis en crédit : rattrapage manuel ou automatique ?

**Constat complémentaire** (liens R1/R4) : les crédits déjà saisis dans l'app ne sont pas perdus. À chaque ouverture de mois, le crédit est imputé automatiquement sur le mois qui naît (`imputerCredit`). Les versements saisis maintenant pour des mois non encore ouverts se consommeront seuls à l'ouverture de ces mois.

**Décision à prendre** : juste confirmer la méthode de reprise des saisies :
1. Ouvrir les mois **dans l'ordre chronologique** (juillet, août, …) ;
2. ne saisir les versements qu'après ouverture.
Aucune correction en base nécessaire — mais on peut vérifier le crédit actuel et son imputation prévue sur demande (écran Journal / Solde de la famille).

**État 6.6** : **traité** — T2 `d92f643` + T6 `c1cf460` : la méthode de reprise est confirmée par le moteur lui-même, crédit résiduel consommé seul à l'ouverture du mois suivant (déclencheur b non régressé — pinné par `app/test/domain/recomposition_terrain_66_test.dart` et par `test/domain/services/financial/versement_service_test.dart`).

---

## R8 — « Mois ouverts » : la liste est muette, sans statut ni bouton — mais elle dit VRAI

**Retour (26/12)** : « Après création + validation d'une session, on a tout de suite la liste des mois sous "Mois ouverts". Je ne sais pas s'ils sont ouverts ou pas : tout ce qui est écrit c'est "<Mois> <Année>" puis "<rang>/<total>". Et il n'y a aucun bouton "Ouvrir". »

**Constat — la liste dit vrai, elle ne l'affiche simplement pas :**
- La validation d'une session déclenche **immédiatement l'automate d'ouverture** (« rattrapage immédiat », `sessions_list_page.dart` l.228 ; même politique qu'au démarrage). Donc oui : **à la validation, les mois dont le 1ᵉʳ est atteint sont réellement ouverts** — juillet, août, septembre, octobre, novembre, décembre 2025 sont ouverts d'un coup (et chacun a facturé les familles dont l'effet les couvrait).
- Le garde-fou qui manque est **dans la liste** : `_MoisOuverts` (`accueil_page.dart`) peint `mois` + « n/N » avec un chevron décoratif, **sans aucun mot de statut** — le statut existe (`session_mois.statut` : ouvert / à venir), la lecture existe, l'écran ne le montre pas.
- Le bouton « Ouvrir le mois » existe dans l'app (écran Sessions, frise des mois, carte de session active — `ouvrirMoisCommand`) ; l'accueil ne le propose pas, alors que c'est l'écran du matin.
- Vérifié au passage : pas de facturation fantôme — le moteur ne facture un mois passé à une famille que si son **effet couvre ce mois** (`_ouvrirMois`, `debut.isBefore(debutEffet) → pas de facture`), et n'ouvre pas un mois sans barème le couvrant.

**Décision à prendre** : *arbitrage d'ergonomie* — l'ouverture est déjà 100 % automatique, elle n'a pas besoin de commande.
- **Constat** : l'automate (A23) tourne **à chaque lancement de l'app** (coque de verrouillage, avant l'accueil), **à chaque changement de session**, et **à la validation d'une session**. `openMonth()` est idempotent, rattrape tous les mois dus dans l'ordre. Le bouton manuel « Ouvrir le mois » est un raccourci hérité, pas une nécessité.
- **Décision (26/12, utilisateur)** : **pas d'action UI « Ouvrir le mois »** — ce serait faire porter à l'opérateur une mécanique automatique. Le bouton manuel de S20 est retiré ; à la place, l'accueil **explique** quand l'automate est bloqué : « juillet 2025 attend son ouverture — aucun barème ne couvre ce mois » avec lien vers le tarif (S22). C'est la seule raison pour laquelle un mois ne s'ouvre pas ; c'est la seule chose que l'opérateur doit pouvoir lire et régler.

**État** : **cause définitive identifiée en R9** (mois jamais ouverts). Reprise réelle des saisies : voir R9 — « effet immédiat ». Les mois ne s'ouvriront qu'avec un tarif couvrant juillet 2025 ; les crédits en attente s'imputeront alors tout seuls.

**État 6.6** : **traité** — T6 `c1cf460` : la liste des mois dit vrai *et* le dit (statut par mois, cause du blocage nommée, message quand rien n'est ouvert) ; la commande manuelle « Ouvrir le mois » reste retirée, l'automatisme est désormais garanti par T2 `d92f643`.

---

## R9 — Le tarif est une règle de session, pas une règle par mois (⚠️ fond, corrige R8)

**Retour (26/12)** : « "Un barème ne couvre pas le mois saisi : cela devrait être littéralement impossible — le barème est obligatoire à l'ouverture de session. Et ce n'est pas logique : le barème est au niveau de la session, pas de l'échéancier. » Vérification terrain : le bloc « Mois en cours » de l'accueil n'affiche **rien**.

**Constat — l'utilisateur a raison, et le piège est réel :**
- **La validation exige bien un barème** : `SessionService.validerSession` refuse sans barème (`session_service.dart` l.153-158) — la porte est fermée à l'entrée, comme tu le dis.
- **Mais l'automate raisonne au mois.** `openMonth()` saute **tout mois** dont le premier n'est pas couvert par une version du barème (`ouverture_mois_service.dart`, « Pas de barème en vigueur → on n'ouvre pas le mois »). Or :
  1. un barème saisi **à la validation** a sa date d'effet = **le jour de la validation**, pas le 1ᵉʳ juillet de la session → **les mois antérieurs à la validation ne sont couverts par aucune version du barème → l'automate ne les ouvre jamais** ;
  2. `tout()` (la liste des sessions de l'automate) ne filtre **ni brouillon ni session clôturée** : une session antérieure restée en base avec des mois échus serait rattrapée par-dessus la session active ;
  3. le bloc « Mois en cours » de l'accueil est **vide par design** quand aucun mois n'est ouvert (`if (t == null || t.du.isZero) return SizedBox.shrink()`) : **l'écran ne dit rien, il se tait.**
- **Ta vérification tranche** : le « Mois en cours » n'affiche rien ⇒ **aucun mois n'est réellement ouvert** sur ta session 2025. La liste que tu voyais sous « Mois ouverts » était l'**échéancier figé** (créé à la validation) que l'automate a **refusé d'ouvrir** — et le titre du bloc ment. Tout se tient :
  - les mois ne sont pas ouverts → aucune famille n'a de dette ;
  - donc les versements partent **directement en crédit** (R1 : cause définitive) ;
  - et rien ne te l'a dit (R4, R8 : liste muette, bloc silencieux).

**Correction de R8** : la décision « pas de commande Ouvrir » reste vraie — l'ouverture doit rester automatique — **mais elle est conditionnelle à la correction R9** : tant que l'automate peut refuser en silence, supprimer le bouton laisse l'opérateur sans recours. La correction est en amont : rendre le refus **impossible ou explicite**, pas offrir un contournement manuel.

**Décision à prendre** : *arbitrage de règle* — trois volets, aucun débat de fond nécessaire.
**(Précision du partenaire 26/12, retenue : le barème est l'objet central du paramétrage — « pour la session X, la cotisation est K Ar par tête » — et son versionnement sert à changer le montant en cours de session ou préparer la suivante. Le modèle est bon ; les trois corrections ci-dessous le réparent sans le changer.)**
- **(a) Barème effet 1ᵉʳ jour de la session** : à la validation, la date d'effet du barème est le **1ᵉʳ de la session** (et non le jour de validation) → couverture totale par construction ; un changement de tarif ultérieur (S22) reste à effet 1ᵉʳ du mois choisi, borné à la session. La validation refuse un barème dont l'effet ne couvre pas le 1ᵉʳ du premier mois.
- **(b) L'automate ne voit QUE la session active** : `tout()` → sessions actives seules (le brouillon et le clôturé n'ont rien à ouvrir). Et la règle d'ouverture redevient celle de la session : *une session validée a un tarif → tous ses mois s'ouvrent* ; le test « le barème couvre-t-il ce 1ᵉʳ ? » ne reste qu'en garde-fou de sécurité (jamais en silence : s'il bloque, il s'affiche — volet c).
- **(c) Le refus devient lisible** : si un mois ne peut s'ouvrir, **l'accueil affiche la cause** (plus jamais de silence) et propose le remède (définir le tarif, S22).

**Effet immédiat sur ta saisie** : tant que (a) n'est pas livré, aucun mois de la session 2025 ne s'ouvrira tant que le tarif ne couvre pas juillet 2025. Contournement existant : **changement de tarif à effet 1ᵉʳ juillet 2025** (S22) puis relancer l'app — l'automate ouvrira juillet → décembre et facturera les familles inscrites dont l'effet couvre ces mois. (Si les familles ont un effet janvier 2027 — R5 — elles ne seront facturées sur aucun mois : R5 reste le verrou principal.)

**État 6.6** : **traité, les trois volets** — (a) T1 `37878cc` : la validation garantit que le tarif couvre le 1ᵉʳ mois de la session (recale du barème saisi tard, borne S22 déjà en place) ; (b) T2 `d92f643` : l'automate ouvre tout mois d'une session active **au tarif de la session** et ne voit que les sessions actives ; (c) T6 `c1cf460` : si un mois ne peut pas s'ouvrir (base corrompue, aucun tarif du tout), `moisSansTarif` le rapporte et l'accueil nomme le mois + la cause, plus jamais de `continue` silencieux. Le scénario complet — session validée en décembre 2026 pour juillet 2025, rattrapage des 12 mois, crédits épongés — est pinné par `app/test/domain/recomposition_terrain_66_test.dart`.

---

## R10 — Re-test émulateur sur 1.5.0+6 (27/12) — consolidé pour le lot 6.7

**Retour** : second émulateur, APK 1.5.0+6 (`067852b`), quatre scénarios demandés
(inscription, membres, crédit, sortie). Rapport complet + captures :
`docs/TEST-EMULATEUR-2026-12-27.md` §5, `docs/screens/v2-*.png`.

**Confirmations** (le 6.6 tient) : PIN S27 créé du premier coup, création hors session
visible (« Hors session (1) »), sélecteur de personne fonctionnel, feuille « Inscrire à
la session » opérationnelle, crédit et reçu n° 1 conformes, caisse juste.

**Ouvert, consolidé dans le lot 6.7** (spec `docs/superpowers/specs/2026-12-27-rattrapage-et-reprise-saisie-6-7-design.md`) :
1. ❌ Feuille « Ajouter un membre » sous le clavier → gestion des membres impossible → **E8**.
2. ❌ « Marquer sortie » : fiche « Sortie » mais reste « à jour » dans Toutes, chip
   Sorties vide, bandeau daté 01/01/2027 (artefact `fin_effet = mois suivant`) → **E6**.
3. ⚠️ Famille inscrite sur session entièrement passée : première facture jamais due
   (hors session) → **résolu par E2+E4** (date d'entrée + réconciliation).
4. ❌ Formulaires perdus au verrouillage ; dates en anglais → **E8 / E7** (déjà au plan).
5. ⚠️ Audit : pas de ligne création/inscription de famille ; montants bruts ; filtre
   « Session » vide ; chip « Barème » ≠ « Tarif initial » → **E9**.
6. ⚠️ Remboursement de crédit refusé hors session couvrant la date → date proposée
   d'office dans la session → **E6**.

**État 6.7** : **pris en charge** — spécifié, en attente d'exécution.

---

## R11 — Retour terrain sur 1.6.0 (30/12) — échéances, statuts, onglets

**Retour** (utilisateur, téléphone réel) : lecture des échéances et des statuts.
Tout a été tranché le jour même : règles 32–37 et décisions D37–D42
(README §3.8 et §6), écran S28 et onglet S29 (README_UI).

1. Vocabulaire des statuts de mois d'une famille (À venir · En attente ·
   Partiel · Soldé · En recouvrement · Annulée) → **règle 32, D37**.
2. « En recouvrement » (dette d'une famille sortie, même partiellement payée) :
   compte dans le prévu, distinct dans le détail → **règle 33, D38**.
3. « Annulée » seulement par action manuelle → **règle 34, D39**.
4. Une famille sortie voyait des mois « À venir / En attente » qu'elle ne paiera
   jamais → **règles 35 et 37, D40 et D42** ; corrigé (fiche famille comme
   échéancier n'affichent que ce qui existe).
5. Date de sortie acceptée après la fin de session → **règle 36, D41** ; bloqué
   (domaine + date proposée plafonnée).
6. Écran Échéancier indigent (liste « ouvert / à venir ») → **écran S28**,
   tableau de contrôle : par mois prévu · perçu · reliquat, stats familles et
   têtes, légende de couleurs, tap → familles groupées par statut (recouvrement
   étiqueté) — **réalisé**.
7. Frises des mois (fiche famille et fiche session) : tous les mois visibles
   d'un coup, à la ligne, sans glisser — **réalisé**.
8. Onglet « Argent » → **« Transactions »** ; nouvel onglet **« Audit »** après
   lui (S29) : histoire tracée de la famille, lecture seule — **réalisé**.
9. Vérification de l'empilement échéancier → famille → détail du mois : chaque
   retour dépile un cran, rien ne s'empile — **épinglé par test**.

**État R11** : **traité** le jour même (lot 6.7).

---

## R12 — Retour terrain sur 1.6.0 (30/12 bis) — saisies datées et cartes pilotes

**Retour** (utilisateur, téléphone réel, scenarios créés : famille A 01/07/25
2 membres, famille B 01/10/25 1 membre, session « 2025-2026 » 01/07/25→30/06/26).
Fond validé : factures et échéances justes des deux côtés.

**Saisies qui manquent de date ou de sens**
1. Libellé création « Date de création (naissance + session) » : reliquat
   périmé, le champ ne note que la naissance de la famille → renommé
   « Date de naissance de la famille » (+ unifier le helpText du picker).
2. Après création : pas de retour explicite vers la liste → bouton
   « ← Familles » dans l'AppBar de la fiche.
3. Inscription : date d'entrée proposée 01/12/2026 sur une session finie en
   juin → **règle 38 (D43)** : défaut = max(naissance famille, début
   session), sélecteur borné à la fenêtre de session, hors fenêtre refusé.
4. Retrait d'un membre : pas de date saisie (« aujourd'hui » en dur) et pas
   de note ; idem transfert → **règle 39 (D44)** : date + note, date passée
   acceptée, planchers = entrée du membre et famille d'accueil existante ;
   garde « pas de transfert antérieur » remplacée.

**Affichage à gouverner**
5. Fiche famille : grand vide au-dessus des onglets pour une famille hors
   session (moitié d'écran réservée par un Expanded) → section haute à
   hauteur naturelle ; hiérarchie de textes à ranger.
6. Onglet Mois : les pastilles-texte de statut polluent l'UI → couleur
   seule (ruban + légende, même vocabulaire que S28).
7. Accueil : deux vérités coexistent (flèches = sélection ; certaines cartes
   lisent la session active toute seule ou toutes sessions). Gouvernance :
   une seule session à l'honneur, celle des flèches ; carte titre = libellé
   de la session ; statut en couleur (bleu actif, gris clôturé, orange
   brouillon, avertissement « session terminée depuis le … — à clôturer »
   quand active expirée — c'est le cas de la 2025-2026, dont l'automate a
   ouvert « Juin 2026 » aujourd'hui, comportement conforme) ;
   « Mois en attente d'ouverture » et « En retard » restreintes à la session
   sélectionnée et masquées quand vides ; ligne de mois avec ruban de
   statut + prévu · perçu · reliquat ; « Ar » passe en espace insécable.
8. Navigation de session : pleine largeur, « ‹ libellé · statut (ellipse) › ».
9. S20 : « Continuer » la reconduction rangé dans le menu ⋯ de la carte
   brouillon ; cartes en ruban de couleur.

**État R12** : **traité** le jour même (lot 6.7) — règles 38-39 + correctifs
fiche famille et accueil/sessions, 729 tests verts.

---

## Synthèse — décisions en attente

| # | Sujet | Arbitrage | Proposition |
|---|-------|-----------|-------------|
| R1 | Versement en crédit | aucun (usage) | ouvrir les mois avant de verser |
| R2 | Rattacher une famille | léger | feuille « Inscrire à la session » + vue familles hors session |
| R3 | Encaisser sur le détail du mois | léger | liste des familles en retard → versement pré-rempli |
| R4 | Mois à venir invisibles | léger | cause du crédit expliquée au versement ; pas de bouton ouvrir (voir R8) |
| **R5** | **Effet d'inscription hors session** | **métier (règle 4)** | **refuser l'inscription d'effet hors fenêtre, message explicite** |
| R6 | UI lien famille↔session | léger | R2 + état d'inscription lisible |
| R7 | Reprise des crédits saisis | aucun | les mois étaient déjà ouverts — saisir les versements directement |
| **R8** | **Liste des mois muette / pas d'action « Ouvrir »** | **tranchée 26/12** | **automatisme conservé (pas de commande) — mais conditionné à R9** |
| **R9** | **Le barème bloque l'ouverture des mois antérieurs à la validation** | **métier (validée 26/12)** | **effet du barème = 1ᵉʳ de la session ; automate = session active seule ; cause lisible à l'accueil** |

**Arbitrage tranché le 26/12 (R8)** : aucune commande manuelle « Ouvrir le mois » — l'ouverture est automatique (A23 : lancement, changement de session, validation de session). L'UI doit *informer* (statut par mois, cause du blocage), pas commander.

**Ordre de traitement proposé (lot 6.6)** : R9 d'abord (c'est le verrou maître : sans lui, rien ne facture), puis R5 (effet d'inscription dans la fenêtre de session), puis R2/R6 (rattachement), puis R3/R4/R8 (lisibilité). Les données déjà saisies (familles hors session, crédits) restent intactes et seront régularisées à l'ouverture réelle des mois.

**Méthode de traitement proposée** : un seul lot « **6.6 — Rattage terrain** », spec + plan + TDD comme les lots précédents, avec la règle 5 (R5) tranchée d'abord (c'est la seule qui touche au métier), puis R2/R3/R4/R6 en UI pure. Livraison : APK arm64 + les données existantes intactes (aucune migration prévue à ce stade).

**Renvois journal projet** : commit `0d53e91` (task/README.md, 26/12).
