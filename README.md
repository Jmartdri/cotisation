# Cotisation Familiale — Spécification fonctionnelle et modèle de données

Application de gestion de cotisations orientée **famille** : les familles adhèrent à des
sessions de cotisation, le montant dû de chaque mois dépend du **nombre de membres** de la
famille, et les encaissements sont **automatiquement répartis** (imputés) sur les échéances.

> **Documents du projet**
> - `README.md` (ce fichier) : **source de vérité unique** — définitions, modèle, règles, comportements, journal des décisions (§6) et points ouverts (§7). Écrit toujours en **version finale** : pas d'historique des états antérieurs.
> - Les décisions D1–D34 du journal §6 sont **toujours exprimées à l'actuel** : une décision modifiée est réécrite, les décisions abrogées sont retirées.
>
> **Terminologie** : `Versement` (entrée de caisse), `Decaissement` (sortie de caisse), `AdhesionFamille` (Personne→Famille), `AdhesionCotisation` (Famille→Session).
>
> **Principe directeur** : tout changement prend effet à une **date d'effet explicite** — le **1er du mois de la date saisie** (entrée et sortie incluses) — et le dû d'un mois est **figé à l'ouverture du mois**. Il n'existe ni prorata, ni montant provisoire ; le dû ne baisse que par **ajustement** tracé (D34).

---

## 1. Définitions

| Terme | Définition |
|-------|------------|
| **Session** | Période de cotisation calendaire (par défaut 12 mois), avec un **barème** et un cycle de vie `brouillon → active → cloturee`. |
| **Valider (une session)** | Action qui fait passer une session de `brouillon` à `active` : les dates sont figées à ce moment ; le barème ne peut plus évoluer que par **nouvel enregistrement Barème**. |
| **SessionMois** | Un mois de l'échéancier d'une session : séquence (rang 1..n), mois calendaire (enum `JANV…DECEMBRE`), début, fin, statut `a_venir / ouvert`. Unité d'échéance. |
| **Ouverture de mois** | Traitement **automatique du 1er de chaque mois** : crée les obligations des familles couvertes, **une ligne par membre** (barème **figé**), marque le mois `ouvert`, puis impute le crédit disponible (§4.3). |
| **Date d'effet** | **1er du mois de la date d'un événement d'adhésion** (entrée, sortie, transfert, résiliation), saisie à l'écran : c'est à partir de ce 1er que le changement compte, **inclus** (et jusqu'au 1er du mois de sortie **inclus**). L'ancienne règle « au 1ᵉʳ du mois suivant » est abrogée (règle 5). La date réelle de l'événement reste conservée à côté. |
| **Transaction claire** | Principe : une écriture actée (obligation créée, **ligne de facture**, imputation, solde) n'est **jamais reprise ni modifiée**. Le mois de l'événement reste dû en entier ; un mois ouvert n'est jamais réécrit — les lignes **naissent ou s'annulent**, les montants d'origine et les paiements ne bougent jamais. |
| **Barème** | Montant de cotisation **par tête et par mois**, entité **versionnée** rattachée à la session : une période (`date_debut`, `date_fin`) commençant un **1er de mois**, un seul enregistrement **actif à la fois**, périodes **sans chevauchement** ; les enregistrements passés forment l'historique. |
| **Personne** | Individu, entité propre indépendante de sa famille du moment. |
| **Famille** | Groupement de personnes cotisant ensemble ; porte un crédit et une adhésion de cotisation. |
| **Cotisation solidaire** | C'est **la famille** qui cotise, jamais la personne : il n'y a aucun solde individuel. |
| **AdhesionFamille** | **Adhésion d'une Personne à une Famille** (dates réelles + `debut_effet` / `fin_effet`). **Impacte le montant à payer** (effectif). |
| **AdhesionCotisation** | Adhésion d'une **Famille à une Session** de cotisation (dates réelles + `debut_effet` / `fin_effet`). Déclenche les obligations mensuelles. |
| **ObligationMensuelle** | Mois dû pour une famille, **créé à l'ouverture du mois** : effectif au 1er × barème, **figé dès la création** (il ne baisse que par **ajustement**, D34), avec montant payé et statut. |
| **Versement** | Entrée d'argent en caisse (payeur personne, montant, date, référence). **Jamais** de montant négatif. |
| **Imputer** | Affecter une partie d'un versement à une obligation : le système crée une ligne `Imputation` et augmente `montant_paye`. **Automatique**, jamais saisi par l'opérateur ni choisi par le payeur. |
| **Imputation** | Ligne d'affectation `versement → obligation`, calculée en **FIFO** sur les **mois ouverts** uniquement. |
| **Crédit famille** | Reliquat des versements non imputés ; reportable, y compris d'une session à l'autre. Sert aux **imputations futures** ou à un **remboursement manuel** ; **diminué** par les décaissements de motif remboursement. |
| **Decaissement** | Toute **sortie d'argent de la caisse** au profit d'une famille **pour une session donnée** — il ne concerne **pas un mois** ni une échéance, seulement la **session** et la **famille** (et ses membres, en bénéficiaires optionnels). **Indépendant des versements** : aucun plafond lié à ce que la famille a versé (sauf les motifs de remboursement, plafonnés au crédit). Exécuté **sur demande uniquement**. |
| **Remboursement** | Motif de décaissement qui **débite le crédit famille** : `rembourse_credit` (restitution du crédit non absorbé) ou `rembourse_cotisation` (restitution d'une cotisation déjà payée, via un ajustement). |
| **Ajustement (d'obligation)** | **Réduction tracée** du dû d'une obligation (montant libre, jamais à la hausse). Si le payé dépasse le nouveau dû, l'excédent est **libéré vers le crédit**. Seul, il sert de **régularisation** ; couplé à un décaissement `rembourse_cotisation`, il forme un **remboursement de cotisation** (D34). |
| **Bénéficiaire (de décaissement)** | Personnes citées dans un décaissement (tous les membres, quelques-uns, ou aucun) — **purement informatif** : précise la raison, ne sert pas de clé de répartition. |
| **Contre-passation** | Correction d'un `Versement` ou d'un `Decaissement` : l'enregistrement est **annulé** (statut) et, si besoin, **ressaisi** par un nouvel enregistrement lié. Un montant n'est jamais modifié en place. |
| **Sortie de la famille** | Procédure déclenchée quand le **dernier membre** quitte la famille : fin d'adhésion à sa date d'effet, statut `sortie`. |
| **Reconduction** | Recréation de l'`AdhesionCotisation` d'une famille dans une nouvelle session, **100 % opérateur** (clic-clic). |

---

## 2. Modèle de données

> **Type des montants** : tout montant, **y compris les soldes et le crédit** (`SoldeFamille`, `montant_du_net`), est un **entier numérique, sans virgule ni décimale** (ariary entiers). Contrainte `> 0` sur les montants **saisis** : `Barème.montant`, `Versement.montant`, `Imputation.montant`, `Decaissement.montant`, `AjustementObligation.montant`, `montant_due`. Les montants **dérivés** sont des entiers `≥ 0` par construction (`montant_paye`, `crédit` — jamais négatif, jamais à virgule). En SQL : `INTEGER`/`BIGINT` ; en Rust : `u32`/`u64` — **jamais** de flottant.

```text
Session(id, libelle, date_debut, date_fin, nb_mois, statut)
    ↳ statut : brouillon / active / cloturee
Barème(id, session_id, montant, date_debut, date_fin, actif)
    ↳ UN SEUL enregistrement actif à la fois par session
    ↳ périodes NON chevauchantes (exclusion sur [date_debut, date_fin])
    ↳ date_debut = 1er d'un mois ; un enregistrement passé n'est jamais modifié
SessionMois(id, session_id, sequence, mois, debut, fin, statut, ouvert_le)   ← échéancier
    ↳ sequence : rang du mois dans la session (1..nb_mois)
    ↳ mois : enum JANV, FEVR, MARS, AVRIL, MAI, JUIN,
             JUILLET, AOUT, SEPTEMBRE, OCTOBRE, NOVEMBRE, DECEMBRE
    ↳ statut : a_venir / ouvert ; ouvert_le renseigné à l'ouverture du mois
    ↳ UNIQUE(session_id, sequence) ; ordre FIFO global = SessionMois.debut croissant

Personne(id, nom, …)
Famille(id, nom, date_creation, statut)
    ↳ statut : active / sortie (soft delete) — jamais supprimée

AdhesionFamille(id, personne_id, famille_id, debut, debut_effet,
                fin, fin_effet, motif_fin)
    ↳ adhésion Personne → Famille
    ↳ debut / fin = dates réelles (information) ;
      debut_effet / fin_effet = 1er du mois (les deux inclus, règle 5) : ils pilotent l'effectif
    ↳ périodes d'effet NON chevauchantes par personne (une seule appartenance effective à la fois)
    ↳ transfert F→G : le mois du transfert se facture chez G (fin_effet F = mois d'avant)

AdhesionCotisation(id, famille_id, session_id, date_debut, debut_effet,
                   date_fin, fin_effet, statut)
    ↳ adhésion Famille → Session
    ↳ dates réelles + périodes d'effet (1er du mois, les deux inclus)
    ↳ statut : active / resilee / sortie_famille / venue_a_terme
    ↳ UNIQUE : une seule adhésion ACTIVE par famille

ObligationMensuelle(id, adhesion_cotisation_id, session_mois_id, bareme_id,
                    effectif, montant_due, montant_paye, statut)
    ↳ créée à l'ouverture du mois ; effectif et montant_due FIGÉS à la création
    ↳ effectif = nb d'AdhesionFamille dont la période d'effet couvre le 1er du mois
    ↳ montant_due = Barème dont la période contient le 1er du mois × effectif
    ↳ statut : en_attente / partiel / solde / annulee (annulee = dû net à 0)
    ↳ UNIQUE(adhesion_cotisation_id, session_mois_id) parmi les obligations non annulées
    ↳ montant_du_net = montant_due − Σ ajustements valides (calculé) ;
      le dû ne baisse que par ajustement (D34)
    ↳ montant_paye = Σ imputations valides ; montant_paye ≤ montant_du_net

AjustementObligation(id, obligation_id, montant, motif, date, auteur,
                     decaissement_id, statut)
    ↳ réduction tracée du dû d'une obligation : 0 < montant ≤ montant_du_net
    ↳ decaissement_id : renseigné quand l'ajustement fait partie d'un remboursement
      de cotisation ; vide pour une simple régularisation
    ↳ jamais modifié ; statut : valide / annule (annulé avec le décaissement lié)

Versement(id, famille_id, payeur_personne_id, montant, date,
          transaction_ref, encaisse_par, statut, remplace_id)
    ↳ uniquement des ENTRÉES d'argent ; montant > 0
    ↳ statut : valide / annule ; remplace_id → versement annulé que celui-ci remplace

Decaissement(id, session_id, famille_id, montant, motif, date,
             statut, traite_par, remplace_id)
    ↳ rattaché à une SESSION et une FAMILLE — jamais directement à un mois,
      une échéance ou un versement (pour rembourse_cotisation, le lien avec le mois
      passe par l'AjustementObligation)
    ↳ toute SORTIE d'argent au profit de la famille
    ↳ motif OBLIGATOIRE : rembourse_credit / rembourse_cotisation (débitent le crédit,
      plafonnés au crédit) ; secours / entraide / autre… (sans effet sur le crédit,
      indépendants des versements)
    ↳ statut : valide / annule ; remplace_id : idem Versement
DecaissementBeneficiaire(decaissement_id, personne_id)
    ↳ membres de la famille : tous, quelques-uns ou aucun —
      raison uniquement, jamais clé de répartition

Imputation(id, versement_id, obligation_id, montant, seq_fifo, date, statut)
    ↳ créée automatiquement, FIFO, sur mois ouverts uniquement
    ↳ déclencheurs : enregistrement d'un versement ; ouverture d'un mois
    ↳ statut : valide / annulee ; somme(Imputation valide) ≤ Versement.montant

JournalAudit(id, objet, objet_id, operation, champ, valeur_avant,
             valeur_apres, auteur, date, motif)

SoldeFamille (= vue, pas une table)
    ↳ crédit = Σ versements valides − Σ imputations valides
               − Σ décaissements valides de motif remboursement ; reportable entre sessions
    ↳ les décaissements d'autres motifs (secours, entraide…) n'entrent pas dans le calcul
    ↳ toujours ≥ 0 (D29) : aucune écriture ne peut le rendre négatif ;
      le système refuse l'opération qui le ferait (contre-passation, remboursement)
```

**Relations clés :** `Personne —< AdhesionFamille >— Famille —< AdhesionCotisation >— Session —< SessionMois`,
`AdhesionCotisation —< ObligationMensuelle >— SessionMois`, `Versement —< Imputation >— ObligationMensuelle`,
`ObligationMensuelle —< AjustementObligation >— Decaissement` (décaissement optionnel),
`Session —< Decaissement >— Famille` (bénéficiaires : `Decaissement —< DecaissementBeneficiaire >— Personne`).

---

## 3. Règles de gestion

### 3.1 Session et barème
1. **Valider** une session = l'action qui la fait passer de `brouillon` à `active` : les **dates** sont figées à la validation.
2. Le barème est une entité **versionnée** (§2) : un seul enregistrement **actif à la fois**, périodes **jamais chevauchantes**, **début de période = 1er d'un mois**, enregistrements passés conservés comme **historique** et jamais modifiés. Un changement de montant prend effet au mois de la `date_debut` du nouvel enregistrement ; chaque obligation garde le barème utilisé à sa création (`bareme_id`).
3. **Chevauchement de sessions interdit** ; une famille n'a qu'**une seule AdhesionCotisation ACTIVE** à la fois.
4. Au changement de session : **reconduction** des familles par l'opérateur (voir §4.5) ; l'adhésion reconduite prend effet au **premier mois de la nouvelle session**.

### 3.2 Adhésions et dates d'effet (impacte le montant)
5. **Dates d'effet explicites partout.** Tout changement d'adhésion — adhésion ou résiliation d'une famille, entrée d'un membre, sortie, transfert F→G — porte une **date d'effet explicite**, saisie à l'écran : `début_effet = 1er du mois de la date saisie`, `fin_effet = 1er du mois de la sortie`, les deux **inclus**. La règle ancienne « au 1ᵉʳ du mois suivant » est **abrogée** : le mois de la date compte, dans les deux sens.
6. **Le mois de l'événement compte** : un membre qui entre le 15/03 compte **à partir de mars inclus** ; un membre qui sort le 20/01 compte **jusqu'à janvier inclus**. Une personne ajoutée avec une date passée ⇒ la ligne de facture de ce mois est **créée** ; une personne retirée datée d'avant ⇒ sa ligne de ce mois est **annulée**. Jamais un montant ni un paiement ne sont modifiés : les lignes naissent ou s'annulent (règle 25 inchangée pour les ajustements).
7. Un événement saisi **après** l'ouverture du mois concerné ne réécrit jamais un mois ouvert **sans action explicite** : par défaut `mois d'effet = max(1er du mois de l'événement, premier mois non ouvert)`. La régularisation des mois ouverts se fait par la **réconciliation des lignes**, demandée et **datée** par l'opérateur (`depuisMois` explicite) : elle crée/annule les lignes mois par mois, ramène le dû au réel, impute le crédit existant, et rend l'excédent payé en **crédit** — le tout dans la transaction de son effet, tracé en **une ligne d'audit** (règle 31). **Jamais de modification silencieuse** : l'aperçu annonce à l'écran, par le même calcul en mode lecture, exactement ce que la réconciliation va écrire.
8. **Transfert F→G** : le mois du transfert est payé par la **nouvelle famille** (l'ancienne ne compte plus la personne ce mois-là) ; ni trou, ni double cotisation, **aucun mouvement d'argent**. Le transfert se saisit **au présent ou pour l'avenir** — sa date ne peut pas être antérieure au mois courant. L'histoire est figée : les transferts déjà facturés avant la mise à jour ne sont pas re-attribués.
9. **Cotisation solidaire** : la famille cotise, jamais la personne — l'app n'affiche ni ne réclame jamais une dette par personne ; le statut par ligne reste des coulisses comptables, le statut affiché est celui de la facture, calculé depuis ses lignes. Un membre entré et sorti **dans le même mois** compte **une tête ce mois-là** (l'ancienne règle « ne compte jamais » est abrogée).
10. Quand le **dernier membre sort** → procédure de **Sortie de la famille** (§4.6) : la famille cotise jusqu'au mois de l'événement inclus.

### 3.3 Calcul du mois dû
11. À l'**ouverture du mois** (le 1er), pour chaque famille couverte : crée l'obligation (facture **famille × mois**) **et une ligne par membre** dont la période d'effet couvre le 1er, `montant = barème` du mois, **figé à la création**. `effectif` = lignes actives ; le **dû = Σ lignes actives − Σ ajustements valides** (`total_lignes − total_ajustements`). La facture reste l'**ancrage du paiement** : les imputations la référencent, intouchées.
12. Une obligation n'existe que pour les mois couverts par la période d'effet de l'`AdhesionCotisation` de la famille (`debut_effet` **inclus** à `fin_effet` **inclus**, la convention inclusive de la règle 5).
13. Reprise après interruption : la famille reprend **à partir du mois d'effet de sa ré-adhésion**, sur la base de ses membres actifs du moment. Le **rattrapage** des mois ouverts écoulés depuis cette date est fait par la **réconciliation** (règle 7), sur demande datée de l'opérateur, jamais de façon silencieuse ni par-delà le `debut_effet`.

### 3.4 Versement et imputation
14. `Versement` = **entrée d'argent uniquement** (payeur personne, montant > 0, date, référence) ; jamais de négatif, jamais de type remboursement.
15. **Imputer** = affecter automatiquement une partie d'un versement à une obligation (ligne `Imputation` + hausse de `montant_paye`). Le payeur ne désigne jamais de mois ; l'opérateur ne saisit aucune imputation.
16. **Éligibilité** : obligations `en_attente` ou `partiel` de la famille dont le mois est **ouvert**. Jamais d'imputation sur un mois non ouvert ; les obligations `solde` et `annulee` sont ignorées.
17. **Ordre (FIFO)** : mois le plus ancien d'abord (`SessionMois.debut` croissant), **y compris entre sessions** : l'arriéré d'une session précédente est épongé avant la session en cours.
18. **Deux déclencheurs** : (a) à l'**enregistrement d'un versement** ; (b) à l'**ouverture d'un mois**, où le crédit disponible est imputé sur la nouvelle obligation (versements les plus anciens d'abord).
19. **Montant** : par obligation, `min(reste disponible, montant_du_net − montant_paye)`, jusqu'à épuisement. Le reliquat non absorbé devient le **crédit famille**, reportable, **y compris dans une autre session**.
20. **Invariants** : `Σ imputations valides d'un versement ≤ montant du versement` ; `montant_paye = Σ imputations valides de l'obligation ≤ montant_du_net` ; `crédit = Σ versements valides − Σ imputations valides − Σ décaissements valides de motif remboursement ≥ 0` (D29).

### 3.5 Crédit et décaissement
21. Un trop-perçu est **gardé en crédit par défaut**, jamais remboursé d'office.
22. Le crédit est destiné aux **imputations futures** ou à un **remboursement manuel** sur demande.
23. Toute sortie d'argent est un **`Decaissement`, entité distincte du versement**. Il est **indépendant des versements** : un décaissement hors remboursement (secours, entraide, autre) peut dépasser tout ce que la famille a versé. Il est rattaché à une **session** et une **famille** (jamais directement à un mois), sur **demande**, à tout moment — même après la sortie de la famille — et **toujours tracé** (**motif obligatoire**, bénéficiaires optionnels, montant, date, auteur).
24. **Deux motifs de remboursement** : `rembourse_credit` (restitution du crédit) et `rembourse_cotisation` (règle 26). Tous deux **débitent le crédit** et sont **plafonnés au crédit disponible**. Les autres motifs (secours, entraide, autre) ne touchent ni le crédit ni les obligations. Le plafond est **calculé par le système** selon ces règles écrites : **ce qui est écrit fait foi**. Session de rattachement du remboursement d'un vieux crédit : → O1.
25. **Ajustement d'une obligation** : réduction **tracée** du dû, seule exception au dû figé. Uniquement **à la baisse** (`0 < montant ≤ montant_du_net` ; hausse → O6), jamais modifié. `montant_du_net = montant_due − Σ ajustements valides`. Si `montant_paye > montant_du_net`, l'**excédent est libéré vers le crédit** : les imputations de l'obligation sont reprises **les plus récentes d'abord** (contre-passation partielle : annulation, puis recréation du solde). Un ajustement égal au dû net passe l'obligation en `annulee`. Seul, il sert de **régularisation** (règle 7) : le crédit libéré est conservé.
26. **Remboursement d'une cotisation** : **deux opérations liées dans une seule transaction** — (1) l'ajustement de `X` Ar sur l'obligation visée, (2) un décaissement `rembourse_cotisation` de `X` Ar, qui débite le crédit (règle 24) et se rattache à la **session de l'obligation**. Montant `X` **libre** (remboursement partiel d'un mois possible, total = obligation `annulee`). Refusé si le crédit, après libération, est inférieur à `X`. Aucun repassage par le FIFO entre (1) et (2) (→ O7). L'annulation du décaissement annule l'ajustement lié.

### 3.6 Résiliation d'une famille
27. La cotisation **s'arrête au mois de résiliation, inclus** (`fin_effet` = 1er du mois de la sortie) : le **mois de résiliation est dû en entier** ; aucune obligation n'est créée après `fin_effet`.
28. Les **mois antérieurs échus restent exigibles** (recouvrement des créances).
29. S'il reste un crédit : **remboursement non obligatoire** → état « **crédit X en attente** » sur la famille, remboursable plus tard sur demande.

### 3.7 Intégrité des données
30. **Soft delete généralisé** : aucune suppression, uniquement des statuts ; tout l'historique reste consultable.
31. **Corrections** :
    - **Argent** (`Versement`, `Decaissement`) : **contre-passation** — annulation de l'enregistrement puis ressaisie liée (`remplace_id`) ; l'annulation d'un versement annule ses imputations, les obligations repassent en `en_attente`/`partiel` et le FIFO est rejoué sur le crédit restant ; l'annulation d'un `rembourse_cotisation` annule aussi son ajustement lié. **Refus si la contre-passation rendrait le crédit négatif** (crédit déjà remboursé entre-temps) : un solde négatif est le signal d'une anomalie, l'opérateur la traite d'abord (recouvrement ou ajustement), puis rejoue la correction (D29).
    - **Obligations** : jamais modifiées en place ; le dû ne baisse que par **ajustement** tracé (règle 25), y compris pour la régularisation (règle 7).
    - **Autres objets** (adhésions, personnes, session en brouillon…) : **modification directe**, mais **chaque objet touché est tracé** dans le `JournalAudit` (qui, quoi, quand, avant/après).

### 3.8 Échéances de session : statuts et « en recouvrement » (terrain 30/12)
32. **Vocabulaire unique des échéances** (moteur, écrans, légende) : **À venir** (mois pas encore ouvert) · **En attente** (dû, non payé, dans les délais) · **Partiel** (paiement partiel) · **Soldé** (tout est payé) · **En recouvrement** · **Annulée**.
33. **En recouvrement** = reste dû d'une famille **sortie de la session ou résiliée** : sa dette **demeure exigible même partiellement payée** (règle 28), mais elle ne cotise plus. Elle **compte dans le total « prévu »** de l'échéance et se **distingue dans le détail** (D38).
34. **Annulée ne vient que d'une action manuelle** (§4.7 ou annulation explicite d'une facture d'une famille) : ni la sortie ni une adhésion ne produisent jamais de mois annulé. Les échéances **futures** d'une famille sortie ne sont **jamais créées** (règles 12 et 27 — règle confirmée et gardée le 30/12) : il n'y a donc rien à annuler après une sortie.
35. La fiche d'une famille ne doit **jamais afficher** un mois qu'elle ne paiera pas : au-delà de son `fin_effet` ou hors de ses périodes d'adhésion, aucun mois ne doit paraître « En attente » ou « À venir » (D40 — correction 30/12 : une famille sortie voyait encore des « échéances futures »).
36. La date de **« Quitter la session »** ne peut pas être postérieure à la **date de fin de session** (refus nommant la fin) : on ne quitte pas une session finie.
37. **N'afficher que ce qui existe** : l'échéancier de la session comme la fiche famille ne montrent **jamais de facture d'un mois hors de la période d'adhésion** d'une famille. Pour une famille sortie de la session, aucun mois postérieur à son `fin_effet` ne doit paraître sous son nom — ni facture, ni ligne « En attente », ni ligne « À venir » — car **ces factures n'existent pas** (écho de la règle 35, étendu à tout écran d'échéances, D42).

### 3.9 Dates saisies des gestes famille et membres (terrain 30/12 bis)

38. **Date d'entrée à l'inscription** (D43) : proposée par défaut = **le plus tardif de la date de naissance de la famille et du premier jour de la session** (une famille née avant la session rattrape les mois passés ; née en cours de route, elle commence à sa naissance). Le sélecteur est **borné à la fenêtre de la session** et toute date hors fenêtre est refusée — y compris sur une session finie mais non clôturée.
39. **Retrait et transfert d'un membre demandent une date et une note** (D44) : la date peut être **antérieure à aujourd'hui** — les mois déjà facturés se recalculent des deux côtés et l'écart part en dette ou en crédit. Garde-fous : jamais antérieure à **l'entrée du membre** dans la famille ; pour le transfert, la **famille d'accueil doit exister à cette date**. Le mois d'effet suit la date saisie (règles 7 et 8 inchangées : le mois du départ compte ; le mois du transfert est payé par la famille d'accueil). La note libre rejoint la ligne d'audit du geste.


---

## 4. Comportements (workflows)

### 4.1 Cycle de vie d'une Session
```
brouillon ──valider (dates figées)──▶ active ──clôture manuelle──▶ cloturee
   ▲ seul état où les dates de la session sont modifiables
```
**Aucune clôture automatique** (décision 19/12/2026, saisie des données
anciennes) : le dépassement de `date_fin` ne change rien ; l'opérateur clôture
lui-même quand il le décide. Une session active dont la date de fin est passée
continue donc d'être traitée par l'automate (rattrapage de ses mois).

### 4.2 Enregistrement d'un versement (automatique, 1 écran)
1. Saisir : famille, payeur (personne), montant, date, référence.
2. Le système crée le `Versement` puis **impute en FIFO** les obligations `en_attente/partiel` de la famille sur les **mois ouverts** (déclencheur a).
3. Ce qui n'est pas absorbé → crédit famille (`SoldeFamille`).
4. Chaque obligation mise à jour change de statut : `solde` si `montant_paye = montant_du_net`, sinon `partiel`.

### 4.3 Ouverture de mois et cycle de vie d'une obligation (traitement automatique du 1er)
1. Pour chaque famille dont l'`AdhesionCotisation` couvre le mois : calculer l'**effectif au 1er**, appliquer le **barème** en vigueur, créer l'obligation (`montant_due` **figé**, statut `en_attente`).
2. Marquer le `SessionMois` `ouvert` (traitement **idempotent**).
3. **Imputer le crédit disponible** de la famille sur la nouvelle obligation, en FIFO (déclencheur b).
4. Ensuite : `en_attente → partiel → solde` au fil des imputations, ou `annulee` par ajustement total (règle 25).

Rien ne change dans le mois ouvert sans **action explicite** : les entrées et sorties saisies pendant le mois n'agissent qu'à compter du **1er du mois de leur date saisie** ; les mois ouverts déjà passés se régularisent par la **réconciliation** datée (règle 7), jamais en silence.

### 4.4 Entrée, départ d'un membre / transfert F→G
- **Entrée** : créer l'`AdhesionFamille` (date réelle) ; `debut_effet` = 1er du mois de la date saisie.
- **Départ simple** : clôturer l'`AdhesionFamille` (fin réelle + motif) ; `fin_effet` = 1er du mois de la sortie, **inclus**. Le membre compte encore pour le mois du départ. Dernier membre → §4.6.
- **Transfert F→G** : **une seule opération**, saisie **au présent ou pour l'avenir** (un mois passé est refusé). Le **mois du transfert se facture chez G** ; F compte jusqu'au mois d'avant — ni trou, ni double tête, aucune part à calculer, aucun décaissement, aucun versement. Le crédit de F reste chez F, celui de G chez G, et chacun suit le §3.5.

### 4.5 Ouverture d'une session (reconduction, 100 % opérateur)
1. Créer la session en **brouillon** (dates + barème).
2. Le système affiche les familles actives de la session précédente.
3. L'opérateur **clique les familles** à reconduire ; il peut **ajouter/retirer des membres** par famille.
4. **Valider en bloc** ou famille par famille → crée les `AdhesionCotisation` de la nouvelle session (effet au premier mois de la session, règle 4).
5. **Valider** la session (`brouillon → active`) → les dates sont figées.

Aucune validation côté famille : pas de statut « en attente », pas de relance possible ni nécessaire. (→ O4 pour l'articulation avec l'adhésion ACTIVE unique.)

### 4.6 Sortie de la famille
1. Départ du dernier membre (à sa date d'effet) → la famille passe en statut `sortie` (soft delete), son `AdhesionCotisation` prend le statut `sortie_famille` avec `fin_effet` = 1er du mois de la sortie, **inclus**. Les obligations déjà ouvertes, dont celle du mois de l'événement, **restent dues** ; plus aucune obligation après `fin_effet`.
2. Le système liquide la situation : obligations échues impayées → **recouvrement** ; crédit > 0 → **crédit X en attente**.
3. La famille reste consultable à jamais (historique, adhésions, versements) ; le décaissement du crédit (`rembourse_credit`) peut intervenir **à tout moment plus tard**, comme opération tracée.

### 4.7 Correction d'une erreur
- **Versement ou décaissement** : contre-passation (règle 31) — annuler, puis ressaisir ; le système annule les imputations liées et rejoue le FIFO.
- **Obligation mal facturée** : **ajustement** (règle 25), jamais de modification en place.
- **Autre objet** : modification directe ; chaque champ touché journalisé dans `JournalAudit`.

### 4.8 Remboursement (du crédit ou d'une cotisation)
**Remboursement du crédit** (`rembourse_credit`) :
1. L'opérateur choisit la famille et le montant ; le système affiche le crédit disponible.
2. Montant supérieur au crédit → **refusé** (pour donner davantage, utiliser un autre motif, règle 23).
3. Création du `Decaissement` (session de rattachement : → O1) ; le crédit diminue du montant.

**Remboursement d'une cotisation** (`rembourse_cotisation`) :
1. L'opérateur choisit la famille, l'**obligation** (le mois) et le montant `X` (libre, ≤ dû net).
2. Le système simule : crédit avant → après libération → après remboursement ; **refus** si le crédit après libération est inférieur à `X`.
3. À la validation, **une seule transaction** : ajustement de `X` (imputations reprises, plus récentes d'abord, excédent libéré vers le crédit), puis décaissement `rembourse_cotisation` de `X`, rattaché à la **session de l'obligation**.
4. Tout est tracé ; une erreur se corrige par contre-passation du décaissement, qui annule l'ajustement lié.

### 4.9 Exemple : versement corrigé des mois après (refus D29)
Un versement de **100 Ar** saisi le 12/01 aurait dû être **90 Ar**. Depuis : imputations 40 (janv.) + 40 (févr.), **crédit 20 remboursé** (`rembourse_credit`, à l'époque parfaitement plafonné), puis ouverture de mars (dû 30).

1. L'opérateur tente de **contre-passer** le versement de 100 Ar : après annulation et rejoué du FIFO, le crédit calculé serait `90 − 80 − 20 = −10` → **REFUS** (D29) : un solde négatif signale une anomalie, le système ne la laisse pas entrer dans les comptes.
2. L'anomalie est traitée **d'abord** : la famille **reverse 20 Ar** (nouveau `Versement` motivé « reversement d'un remboursement indu », tracé dans `JournalAudit`).
3. La correction devient possible : **annulation** du versement de 100 Ar (imputations 40 + 40 → `annulee`) puis **ressaisie** de **90 Ar**, même date 12/01. FIFO rejoué sur les versements valides (90 + 20) :

| Mois | Dû | Imputé | Statut |
|------|-----|--------|--------|
| janv. | 40 | 40 | solde |
| févr. | 40 | 40 | solde |
| mars | 30 | **10** | **partiel — manque 20** |

4. Contrôle final : versements valides 90 + 20 = 110 ; imputations valides 90 ; remboursements 20 ; crédit = 110 − 90 − 20 = **0**. Aucun solde négatif n'a existé à aucun instant. Le manque de 20 Ar sur mars est un **arriéré ordinaire** (`partiel`), recouvré par les prochains versements — pas un solde famille.

---

## 5. Exemples de référence

### 5.1 Famille Rakoto (imputation, départ, ouverture de mois)

Barème de session : **10 Ar / tête / mois**. Adhésion effective dès le 01/01/2026, **4 membres**.
Rakoto verse **95 Ar** le 12/01. **Jean quitte la famille le 20/01** → `fin_effet` = 01/02.

| Date | Événement | Effectif | Dû | Imputation | Statut du mois | Crédit après |
|------|-----------|----------|----|------------|----------------|--------------|
| 01/01 | Ouverture de janvier | 4 | 40 | — | en_attente | 0 |
| 12/01 | Versement de 95 Ar | | | 40 → janvier | **solde** | 55 |
| 20/01 | Départ de Jean (effet 01/02) | | | — | — | 55 |
| 01/02 | Ouverture de février | 3 | 30 | 30 (crédit) → février | **solde** | 25 |
| 01/03 | Ouverture de mars | 3 | 30 | 25 (crédit) → mars | **partiel — manque 5** | 0 |

Imputations créées : 40 + 30 + 25 = 95 = versement (`seq_fifo` 1, 2, 3). Total dû 40 + 30 + 30 = 100 ; versé 95 ; reste 5 sur mars.
Si Rakoto avait versé **100 Ar** le 12/01 : janvier 40, crédit 60, février 30 (crédit 30), mars 30 (crédit 0), tout soldé.

### 5.2 Transfert F→G
Jean passe de la famille F à la famille G le **15/03**. `fin_effet` chez F = `debut_effet` chez G = **01/04**.
Mars est facturé à F (Jean compte dans l'effectif de F au 1er mars) ; avril est facturé à G (Jean compte dans l'effectif de G au 1er avril). Aucun mouvement d'argent.

### 5.3 Remboursement partiel d'une cotisation
Famille de 4 membres, 10 Ar/tête, qui a versé **150 Ar** : janvier, février et mars (40 Ar chacun) sont soldés, crédit **30 Ar**. Elle demande le remboursement de **15 Ar** sur février.

| Étape | Février (dû net / payé) | Σ imputations valides | Crédit | Sorti de la caisse |
|-------|-------------------------|-----------------------|--------|--------------------|
| Départ | 40 / 40 | 120 | 30 | 0 |
| (1) Ajustement de 15 | 25 / 25 (15 libérés) | 105 | 45 | 0 |
| (2) `rembourse_cotisation` 15 | 25 / 25 | 105 | 30 | 15 |

Contrôle : 150 − 105 − 15 = 30. Variantes :
- Remboursement **total** de février (`X` = 40) : dû net 0, obligation `annulee`, crédit 70 puis 30 après remboursement, 40 Ar sortis.
- `rembourse_credit` de 50 Ar : **refusé** (plafond 30). Un `secours` de 50 Ar resterait possible, car sans effet sur le crédit.

---

## 6. Journal des décisions (D1–D44)

Toujours exprimé à l'actuel : une décision modifiée est réécrite, une décision abrogée est retirée.

| # | Décision | Justification |
|---|----------|---------------|
| D1 | Deux entités distinctes : encaissement brut (`Versement`) et `Imputation` (répartition sur les échéances) | Encaisser et lettrer sont deux rôles différents ; le lettrage permet détection de doublons et calcul d'arriéré |
| D2 | Effectif du mois = membres dont la période d'effet couvre le **1er du mois** ; tous les changements prennent effet au 1er du mois suivant (D30) | Le passé ne bouge jamais ; pas de reprise rétroactive |
| D3 | Liquidation à la résiliation : trop-perçu → crédit/décaissement, reste dû → **recouvrement** | Couvre les deux sens de la liquidation |
| D4 | Transfert de membre F→G : **une seule opération**, `fin_effet` chez F = `debut_effet` chez G ; ni trou, ni double cotisation, **aucun mouvement d'argent** ; aucune part calculée entre familles | Le mois entamé reste à la charge de F ; les familles règlent leur équilibre en dehors du système ; une seule opération évite les incohérences de deux saisies séparées |
| D5 | Pas d'arriéré rétroactif après ré-adhésion : on repart du mois d'effet de la ré-adhésion, sur les membres actifs | La cotisation est assise sur l'effectif courant |
| D6 | Reliquat de versement = **crédit famille** en caisse, reportable même entre sessions | Évite de restituer pour rien ; le crédit travaille pour les mois suivants |
| D7 | Imputation **uniquement sur mois ouverts**, **FIFO** par `SessionMois.debut` croissant, **y compris entre sessions** (arriérés d'abord) | Ordre déterministe ; pas de provisionnement d'un mois dont le dû n'existe pas encore |
| D8 | Rollover = ouverture + **reconduction** des familles avec ajustement des membres, effet au premier mois de la nouvelle session | Continuité sans perdre l'historique |
| D9 | Barème **versionné** : un seul enregistrement actif à la fois, périodes sans chevauchement **commençant un 1er de mois**, historique jamais modifié, montant tracé par `bareme_id` sur l'obligation | Le passé ne bouge plus ; le SessionMois matérialise l'échéancier |
| D10 | **Une seule adhésion ACTIVE** par famille ; chevauchement de sessions interdit | Empêche le double paiement d'un même mois |
| D11 | Imputation **automatique**, déclenchée par l'enregistrement d'un versement et par l'ouverture d'un mois | L'opérateur encaisse, le système lettre ; sans le second déclencheur, le crédit ne serait jamais consommé |
| D12 | Le remboursement n'est pas un encaissement typé | Le décaissement est une entité distincte (D23, D26) |
| D13 | Reconduction **100 % opérateur** (clic-clic, en bloc ou famille par famille), aucune validation famille | Rien ne peut rester bloqué ; la fenêtre de vérification = la durée du brouillon |
| D14 | Membre entré et sorti avant un même 1er : ne compte jamais, pas de solde individuel ; **dernier membre sortant → Sortie de la famille** | C'est la famille qui cotise, jamais la personne |
| D15 | Le transfert ne déclenche ni calcul de part ni transfert de crédit : le crédit reste attaché à la famille | Simplicité ; la responsabilité reste humaine sur l'argent entre familles |
| D16 | Trop-perçu : **crédit conservé par défaut**, pas d'espèces | Le remboursement est l'exception |
| D17 | Corrections des objets non financiers : **modification directe**, chaque objet touché tracé (`JournalAudit`) | Simplicité d'exploitation sans perdre la piste d'audit |
| D18 | **Ce qui est écrit fait foi** : le plafond d'un remboursement est calculé par le système, pas négocié verbalement | Égalité de traitement entre familles |
| D19 | **Soft delete généralisé**, aucun hard delete | Historique et crédits toujours consultables |
| D20 | Crédit résiduel après sortie : état « **crédit X en attente** », remboursable sur demande, **jamais forcé** | Pas de sortie d'argent non sollicitée, mais rien n'est oublié |
| D21 | Deux niveaux d'adhésion distincts : personne→famille (impacte le montant) et famille→session (déclenche les obligations) | La personne est distincte de son appartenance ; le transfert devient une opération d'adhésion famille |
| D22 | Résiliation d'une famille : effet au 1er du mois suivant, mois de résiliation dû en entier ; mois antérieurs exigibles ; décaissement associé tracé et non obligatoire | Symétrie avec la règle membre D2 ; principe de transaction claire (D30) |
| D23 | Le **décaissement est une entité distincte** de l'encaissement, jamais un montant négatif ou typé | Un versement se laisse absorber par des imputations ; une sortie se demande, se calcule, s'exécute une fois — cycles de vie différents ; évite les sommes négatives qui faussent totaux, FIFO et reçus |
| D24 | L'encaissement s'appelle **`Versement`**, la sortie **`Decaissement`** | Un « paiement » peut désigner l'entrée comme la sortie d'argent ; `Versement`/`Decaissement` lèvent l'ambiguïté |
| D25 | Deux adhésions distinctes : **`AdhesionFamille`** = Personne→Famille ; **`AdhesionCotisation`** = Famille→Session | Les noms reflètent l'objet de l'adhésion : on adhère **à une famille** ou **à la cotisation**, aucune confusion entre les deux niveaux |
| D26 | **`Decaissement`** = toute sortie d'argent au profit d'une famille, **rattachée à une session et à la famille (jamais à un mois ou une échéance)** ; **motif obligatoire** ; bénéficiaires optionnels via `DecaissementBeneficiaire` (membres de la famille, raison purement informative) | Un besoin d'argent de la famille n'est pas forcément la restitution d'un trop-perçu ni lié à un mois ; le motif obligatoire permet de distinguer les effets sur les comptes (D32) |
| D27 | Tous les montants **et tous les soldes** sont des **entiers sans virgule** (`Barème`, `Versement`, `Imputation`, `Decaissement`, `AjustementObligation`, `montant_due` saisis `> 0` ; montants dérivés entiers `≥ 0` : `montant_paye`, `montant_du_net`, `crédit`) | L'ariary se manipule en entiers : le flottant introduit des erreurs d'arrondi dans les totaux, le FIFO et les soldes ; `> 0` à la saisie empêche montants vides ou nuls |
| D28 | **Contre-passation pour l'argent** : `Versement`, `Decaissement` et `Imputation` ne sont jamais modifiés après création ; corriger = annuler puis ressaisir (`remplace_id`), imputations annulées, FIFO rejoué. L'annulation d'un `rembourse_cotisation` annule son ajustement lié | Un montant déjà utilisé (imputé, remboursé) ne se réécrit pas silencieusement ; la cascade est visible et auditée |
| D29 | **Pas de solde négatif** : `SoldeFamille` est un entier toujours ≥ 0, sans virgule. Le système **refuse** toute écriture qui le rendrait négatif (remboursement, contre-passation d'un argent déjà remboursé) ; l'anomalie est traitée d'abord (reversement ou ajustement), puis l'opération est rejouée. Un dû non couvert reste une **obligation `partiel`** (arriéré ordinaire), jamais un solde | Un solde négatif signale un problème, ce n'est pas un état de compte ; aucun décaissement ne peut partir d'un solde négatif ; la caisse reste toujours équilibrée écriture par écriture |
| D30 | **Principe de transaction claire** : tout changement d'adhésion (membre ou famille) prend effet au **1er du mois suivant** l'événement ; dates réelles conservées (`debut`/`fin`) à côté des dates d'effet (`debut_effet`/`fin_effet`) ; le mois de l'événement reste dû en entier ; un mois ouvert n'est jamais réécrit — événement tardif : effet au premier mois non ouvert + régularisation explicite par ajustement | Une seule règle, un seul régime, ni prorata ni état provisoire ; les écritures actées ne sont jamais reprises |
| D31 | **Ouverture de mois** : traitement **automatique du 1er** (idempotent) — crée les obligations des familles couvertes (effectif et barème **figés**), marque le `SessionMois` `ouvert` | Le dû est connu et stable dès le 1er du mois ; plus de provisoire ni de recalcul en cascade ; le mois ouvert devient une frontière d'audit |
| D32 | **Deux motifs de remboursement** : `rembourse_credit` et `rembourse_cotisation` **débitent le crédit** et sont **plafonnés au crédit disponible** ; les autres motifs (secours, entraide…) sont sans effet sur le crédit et **indépendants des versements** ; `crédit = Σ versements − Σ imputations − Σ remboursements` | Le motif décide de l'effet sur les comptes ; un remboursement ne peut pas rendre le crédit négatif, alors qu'un secours peut dépasser les versements |
| D33 | **Imputation = affectation automatique** d'une partie d'un versement à une obligation, `min(reste, dû net − payé)` ; payeur et opérateur ne désignent jamais rien | Ordre déterministe, aucun montant provisoire ; l'humain encaisse, la machine lettre |
| D34 | **Ajustement d'obligation** : réduction tracée du dû, seule exception au dû figé, montant libre à la baisse ; l'excédent payé est **libéré vers le crédit** (imputations reprises les plus récentes d'abord). Seul = régularisation ; **couplé à un décaissement `rembourse_cotisation` dans une seule transaction** = remboursement d'une cotisation | Le dû reste explicable (`montant_due` d'origine + ajustements tracés) au lieu d'être réécrit ; un seul mécanisme couvre régularisation, remboursement partiel et remboursement total |
| D35 | *(6.5, non porté ici sur le moment)* Passer l'horloge au-delà de `date_fin` ne clôture rien : statut `active` conservé, aucun dialog spontané — la clôture est une action de l'opérateur | Cycle de vie de la session laissé à l'opérateur |
| D36 | *(6.5, non porté ici sur le moment)* Interrupteur « Inscrire à la session active » désactivé pour une famille hors session. **Abrogé 29/12 (6.7 T13)** : plus d'interrupteur — la création crée seulement, l'adhésion devient l'étape suivante ; une famille peut tenir **plusieurs sessions** (en cours et à venir) | Une étape franche et un aperçu du moteur valent mieux qu'un interrupteur qui mente |
| D37 | **Vocabulaire unique des statuts d'échéance** : À venir · En attente · Partiel · Soldé · **En recouvrement** · Annulée (règle 32) | Une seule légende pour tous les écrans ; la dette des familles sorties se distingue sans s'effacer |
| D38 | Le **recouvrement compte dans le « prévu »** du total de session et s'affiche **à part dans le détail** de l'échéance ; statut conservé même si la famille sortie a **partiellement payé** | Le recouvrement est une réalité visible, pas une comptabilité parallèle (écran S28) |
| D39 | **`Annulée` seulement par action manuelle** (correction §4.7 ou annulation explicite) ; une sortie ne produit jamais de mois annulé — le futur n'est simplement jamais créé (règle 34) | « Annulée » = décision assumée de l'opérateur ; aucune écriture silencieuse |
| D40 | La fiche famille (onglet Mois) ne montre **que les mois à sa couverture** : aucun mois « En attente » / « À venir » hors des périodes d'adhésion (règle 35) | Une fiche ne doit jamais laisser croire à une cotisation qui ne naîtra jamais |
| D41 | La date de sortie de session ne peut pas dépasser la **date de fin de session** (refus nommant la fin) (règle 36) | On ne quitte pas une session finie ; aucune adhésion close à une date non sensée |
| D42 | **Règle « n'afficher que ce qui existe »** : aucun écran d'échéances (fiche famille, échéancier de session) ne montre un mois hors de la couverture d'adhésion d'une famille ; les mois après `fin_effet` d'une famille sortie n'ont **aucune facture** et n'apparaissent donc jamais (règle 37) | Le moteur ne crée jamais ces factures : les afficher ferait croire à une dette qui n'existe pas |
| D43 | Date d'entrée à l'inscription = **max(naissance de la famille, premier jour de la session)**, sélecteur borné à la fenêtre de session, hors fenêtre refusé (règle 38) | L'opérateur saisit la réalité (la famille existe depuis sa naissance) ; le défaut actuel (1ᵉʳ du mois courant) sortait de la session et facturerait faux |
| D44 | Retrait et transfert de membre : **date + note saisies**, date passée acceptée (plancher = entrée du membre ; transfert : famille d'accueil existant à cette date), mois d'effet suivant la date saisie (règle 39) | Un membre parti en août doit s'enregistrer en décembre avec la date d'août ; le recalcul des mois et l'écart en crédit/dette existent déjà dans le moteur |

---

## 7. Points ouverts et conflits (non tranchés)

### Conflits en attente d'arbitrage

| # | Question | Options | Retenu provisoirement |
|---|----------|---------|------------------------|
| C1 | Sens du lien de contre-passation : la nouvelle écriture pointe vers l'ancienne (`remplace_id`) ou l'ancienne pointe vers la nouvelle (`annule_par_id`) ? | a) `remplace_id` : une colonne, null si simple annulation sans ressaisie ; b) `annule_par_id` : visible depuis l'écriture d'origine | a) `remplace_id` |
| C2 | Remboursement (crédit ou cotisation) alors que la famille a des **arriérés** : l'argent libéré doit-il d'abord éponger l'arriéré ? | a) refus tant qu'un arriéré existe ; b) autorisé, l'arriéré reste dû ; c) la libération repasse par le FIFO et le remboursement est plafonné au crédit restant après FIFO | à trancher |

### Points ouverts

| # | Question | Options / note |
|---|----------|----------------|
| O1 | À quelle session rattacher le remboursement d'un crédit né en session 1 et demandé en session 3 ? | a) session active à la date du décaissement ; b) session d'origine du crédit ; c) facultatif pour `rembourse_credit`, obligatoire pour les autres motifs |
| O2 | Événement daté **du 1er** du mois (ex. adhésion le 01/03) : effet le jour même ou le mois suivant ? | a) toujours le mois suivant (règle actuelle, uniforme) ; b) le jour même si c'est un 1er |
| O3 | Famille `sortie` qui revient (règle 13) | a) réactiver la même famille (crédit conservé) ; b) nouvelle famille (sort du crédit à définir) |
| O4 | Reconduction vs adhésion ACTIVE unique : la nouvelle adhésion est créée pendant que l'ancienne est encore `active` | Introduire un statut « planifiée » ; définir qui passe l'ancienne à `venue_a_terme` et quand |
| O5 | Non traités : utilisateurs et rôles (`encaisse_par`, `traite_par` en texte libre), unicité de `transaction_ref`, fuseau horaire, verrouillage après clôture de session, anonymisation vs soft delete | À spécifier avant le DDL |
| O6 | Ajustement **à la hausse** (dû facturé en moins par erreur) : autorisé ? | a) non, uniquement à la baisse (règle 25, retenu par défaut) ; b) oui, par un ajustement de signe contraire, avec les mêmes traces |
| O7 | Remboursement de cotisation : confirmer qu'aucun repassage FIFO n'a lieu entre l'ajustement et le décaissement (transaction atomique) | Lecture retenue provisoirement |

**Prochaines étapes :** trancher C1–C2 et O1 (bloquants pour le DDL), puis schéma de base relationnelle (DDL), structures Rust, scénarios de tests métier (événement saisi après ouverture de mois, contre-passation après remboursement, remboursement partiel d'une cotisation, transfert F→G, imputation entre sessions, crédit reporté entre sessions).
