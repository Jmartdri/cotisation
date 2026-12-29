# Cotisation Familiale — Spécification consolidée

> **État au 29/12/2026, confronté au code.** Version livrée : **1.5.0+6** (lot 6.6, 27/12,
> schéma **v5**, 89 fichiers de test / 641 cas de test déclarés).
> Le **lot 6.7** (factures par personne, dates explicites, réconciliation) est **spécifié et
> planifié mais pas encore livré** : cible 1.6.0+7, schéma v6. Preuves dans le code :
> `date_effects.dart` applique toujours `moisSuivant`, aucune table `ObligationLigne`,
> aucun `reconcilierLignes`.
> Ce fichier est la synthèse propre et à jour des règles, du contexte et de l'architecture.
> Les documents d'origine restent dans le dépôt, non modifiés (voir §9).

---

## 1. Contexte et principes produit

- **Usage** : application Android locale (Flutter + Drift/SQLite), **local-first**, sans
  réseau ni service externe. Données sur l'appareil.
- **Unité de cotisation = la famille** (cotisation solidaire) : la famille adhère à une
  session ; chaque mois dû = **effectif de la famille × tarif par tête** ; les
  encaissements sont répartis automatiquement (FIFO) sur les échéances. Aucune dette ni
  solde individuel n'est affiché ni réclamé.
- **Montants** : ariary **entiers** partout (jamais de flottant, jamais de décimale).
- **Local-first** : la base SQLite est la seule source de vérité ; les chiffres affichés
  sont des lectures SQL / Drift réactives, jamais des calculs de présentation.
- **Comptes locaux** : un compte « Opérateur » (rôle `gestionnaire`) est seedé ; les rôles
  `operateur` / `gestionnaire` gardent les actions sensibles. L'accès à l'app est protégé
  par un **PIN obligatoire** (posé au premier lancement) et une biométrie optionnelle
  (§7). Il n'y a pas de multi-utilisateur en réseau ni de gestion de comptes à l'écran.
- **Principes produit non négociables** :
  1. **Jamais d'état bloquant silencieux** : chaque refus ou automatisme est nommé à
     l'écran, en français, avec l'action qui débloque.
  2. **L'aperçu dit la vérité** : tout formulaire d'écriture montre son effet au-dessus du
     bouton, calculé par la **même fonction** que l'écriture réelle ; le bouton reprend le
     résultat.
  3. **Ce qui est écrit fait foi** : aucune réécriture silencieuse du passé ; toutes les
     écritures sont tracées (règle 31) dans la transaction de leur effet.
  4. **L'humain encaisse, la machine lettre** : l'opérateur ne choisit jamais une
     imputation ; il saisit un versement, le FIFO fait le reste.
  5. **Archivage, pas suppression** : soft delete généralisé, historique consultable.

### Hors périmètre actuel (pistes, non planifiées, non implémentées)

Reçus envoyés (SMS/WhatsApp), relances automatiques, poste de caisse du dimanche,
campagnes ponctuelles, promesses de paiement, alerte décrochage, rapports d'assemblée /
de passation, multi-caisses, portail famille, prélèvement automatique, traduction
malgache (refonte i18n à part). Ces pistes viennent de `ANALYSE.md` (26/12) ; aucun code
ne les implémente.

---

## 2. Modèle de données (schéma v5 livré)

| Entité | Rôle |
|---|---|
| **Utilisateur** | Compte local (`nom`, rôle `operateur` / `gestionnaire`, PIN haché PBKDF2). Compte seedé « Opérateur » gestionnaire sans PIN au départ. |
| **Session** | Période de cotisation (`brouillon → active → cloturee`), avec échéancier (`SessionMois` de `a_venir` à `ouvert`). Clôture **manuelle uniquement** — jamais automatique à la date de fin. |
| **Barème** | Tarif **par tête et par mois**, versionné par session : périodes sans chevauchement commençant un 1er du mois, un seul actif à la fois, historique immuable. |
| **Personne / Famille** | Individus (nom, **coordonnées** ajoutées en v5) et groupements ; famille `active` ou `sortie` (jamais supprimée). |
| **AdhesionFamille** | Personne → Famille : dates réelles + `debut_effet` / `fin_effet` ; pilote l'effectif (le montant dû). |
| **AdhesionCotisation** | Famille → Session : statut `active / resilee / sortie_famille / venue_a_terme` (et `planifiee` en reconduction) ; une seule active par famille. |
| **ObligationMensuelle** | Dû d'une famille pour un mois : créé à l'ouverture du mois, `effectif`, `montant_due`, `bareme_id` **figés** ; `montant_paye` dérivé ; `du_net = montant_due − ajustements valides` ; statut `en_attente / partiel / solde / annulee`. |
| **AjustementObligation** | Réduction tracée du dû (`0 < montant ≤ dû net`, **baisse seule**), éventuellement liée à un décaissement de remboursement. |
| **Versement** | Entrée d'argent (`montant > 0`, date non future, payeur, référence) ; jamais de négatif ; `remplace_id` pour la correction. |
| **Imputation** | Affectation automatique versement → obligation, FIFO, sur mois **ouverts** uniquement ; `seq_fifo` par versement. |
| **Decaissement** | Sortie d'argent rattachée à une **session** et une **famille** (jamais à un mois), motif obligatoire (`rembourse_credit`, `rembourse_cotisation`, `secours`, `entraide`, `autre`), bénéficiaires et note libres. |
| **SoldeFamille** (vue `solde_famille`) | `crédit = Σ versements valides − Σ imputations valides − Σ décaissements valides de motif remboursement`, **toujours ≥ 0**, reportable entre sessions. |
| **JournalAudit** | Trace avant/après de toute écriture (objet, opération, champ, valeurs, auteur, date, motif). |

**Autres objets SQL** : vues `obligation_detail`, `transactions_famille` (lectures des
écrans) ; **triggers** soft delete (suppression physique interdite, sauf exceptions
brouillon : `session_mois` d'une session brouillon, `sessions`/`barèmes` brouillon sans
famille rattachée et adhésion `planifiee` décochée en S23) ; triggers d'**immuabilité des
montants** figés ; trigger de **non-chevauchement des sessions** ; **index uniques
partiels** (adhésion active par personne, barème actif par session, obligation non annulée
par famille/mois, adhésion famille en cours).

**Invariants structurants** : `montant_paye ≤ montant_du_net` ; somme des imputations
valides d'un versement ≤ son montant ; pas de doublon d'obligation active
(famille, mois) ; soldes et crédits jamais négatifs ; entités financières jamais
modifiées en place (contre-passation avec `remplace_id`).

### Schéma v6 prévu par le lot 6.7 (non livré)

Ajout de **`ObligationLigne`** : une facture (ObligationMensuelle) = une famille pour un
mois ; une ligne = une personne membre ce mois-là, au tarif du mois, avec son statut.
Dû de la facture = Σ lignes actives − ajustements ; statut de facture calculé depuis les
lignes. Migration : chaque facture existante redécoupée en lignes, invariant
« Σ dû et Σ payé avant = après » par famille, lignes anonymes (`membre_id NULL`)
journalisées si les membres ne sont pas reconstituables.

---

## 3. Règles métier

### 3.1 Session et barème
1. Valider une session (brouillon → active) **fige les dates** ; seul le brouillon est
   modifiable/supprimable (suppression refusée si des familles y sont rattachées).
2. Le tarif est un **objet de session** : à la validation, le tarif de départ prend effet
   au **1er du premier mois de la session** ; le changement de tarif (S22) refuse une date
   antérieure au début de la session.
3. Une famille n'a qu'**une seule AdhesionCotisation active** à la fois (chevauchement de
   sessions interdit).
4. Clôture : **acte manuel de l'opérateur** ; une session active dont la date de fin est
   dépassée reste traitable et inscriptible tant qu'elle n'est pas clôturée.
5. **Reconduction** : les familles cochées dans le brouillon de la nouvelle session
   passent `planifiee` puis `active` au **1er mois de la nouvelle session** (O4).

### 3.2 Adhésions, effectif et mois d'effet (règles livrées en 1.5.0+6)
6. **Tout changement d'adhésion** (entrée, sortie, transfert, résiliation, adhésion ou
   résiliation de famille) prend effet au **1er du mois suivant** la date de l'événement ;
   la date réelle est conservée. Y compris pour le 1er du mois (événement au 1er → mois
   suivant).
7. Le **mois de l'événement reste dû en entier** (sortie le 20/01 → compte en janvier ;
   entrée le 15/03 → compte en avril).
8. Un événement saisi **après ouverture** du mois ne réécrit jamais un mois ouvert :
   effet = `max(1er du mois suivant, premier mois non ouvert)` ; les mois déjà facturés
   en trop se régularisent par **ajustement** tracé. Pas de rejeu FIFO familial lors
   d'une correction (O7).
9. **Transfert F→G** : une seule opération atomique, même mois d'effet des deux côtés,
   aucune ligne d'argent, aucun partage de crédit entre familles ; une seule ligne
   d'audit ; si la famille F perd son dernier membre, F sort et G reste active.
10. **Solidarité** : un membre entré et sorti avant un même 1er ne compte jamais ; pas de
    solde individuel.
11. **Sortie de la famille** : déclenchée par le départ du dernier membre (ou la feuille
    S12) ; la famille passe `sortie`, les adhésions ouvertes sont clôturées, la cotisation
    s'arrête au mois d'effet (mois de l'événement dû en entier), les arriérés restent
    exigibles, le crédit éventuel reste « en attente » (remboursable plus tard sur demande,
    jamais forcé).
12. **Ré-adhésion** après interruption : pas d'arriéré rétroactif, on repart du mois
    d'effet de la nouvelle adhésion.
13. **Famille hors session** : créable sans session (interrupteur S03 désactivé avec
    explication, `creerFamilleHorsSession`) ; toujours visible dans la liste (section
    dédiée + chip « Hors session ») ; rattachement par la feuille **« Inscrire à la
    session »** ou par la reconduction. Inscription : session clôturée refusée, session
    active échue acceptée, effet au 1er du mois suivant.

### 3.3 Ouverture des mois et facturation
14. **Ouverture automatique** (au lancement, changement de session, validation) :
    idempotente, seules les sessions **actives** sont traitées, tous les mois passés
    d'une session active sont rattrapés dans l'ordre chronologique.
15. À l'ouverture : `effectif = membres couverts le 1er` × tarif en vigueur, obligation
    créée avec `effectif`, `montant_due` et `bareme_id` figés ; le crédit disponible est
    imputé dans la foulée. Pas de commande manuelle « Ouvrir le mois » dans l'UI.
16. Si un mois ne peut pas s'ouvrir (aucun tarif en base), l'accueil **nomme le mois et la
    cause** ; jamais de silence. Les mois de l'accueil affichent leur statut (Ouvert /
    À venir / Venu à terme — état dérivé, non persisté).
17. Validation d'une session : garantit que le tarif couvre le 1er mois ; pour une
    session déjà validée sans couverture, l'automate ouvre au tarif actif de la session.

### 3.4 Versement et imputation (FIFO)
18. `Versement` = entrée d'argent uniquement, `montant > 0`, date non future au **jour
    civil** (D38 : aujourd'hui ou avant).
19. **Imputation automatique** en FIFO sur les obligations `en_attente`/`partiel` des
    **mois ouverts** uniquement, **y compris entre sessions** (l'arriéré d'abord), ordre
    `SessionMois.debut` croissant ; reliquat = **crédit famille** reportable.
20. Deux déclencheurs : enregistrement d'un versement ; ouverture d'un mois (le crédit
    disponible éponge la nouvelle obligation, versements les plus anciens d'abord).
21. Aucune imputation sur un mois non ouvert ; jamais de solde négatif : toute écriture
    qui rendrait le crédit négatif est **refusée** (l'anomalie se traite d'abord, puis
    l'opération est rejouée).

### 3.5 Crédit, décaissements, remboursements, ajustements
22. Trop-perçu **conservé en crédit par défaut** ; remboursement seulement sur demande.
23. Toute sortie d'argent est un **Decaissement** (entité distincte du versement),
    rattaché à une session et une famille, motif obligatoire. La session doit couvrir la
    date du décaissement (O1). Les motifs `secours`, `entraide`, `autre` sont
    **indépendants des versements** (peuvent dépasser le crédit) et n'affectent ni le
    crédit ni les obligations.
24. `rembourse_credit` et `rembourse_cotisation` **débitent le crédit** et sont plafonnés
    au crédit disponible (calculé par le système, « ce qui est écrit fait foi »).
25. **Ajustement** : réduction tracée du dû, **jamais à la hausse** ; si le payé dépasse
    le nouveau dû, l'excédent est libéré vers le crédit (imputations reprises les plus
    récentes d'abord) ; un ajustement égal au dû net passe l'obligation `annulee`.
26. **Remboursement de cotisation** : deux opérations dans **une seule transaction** —
    ajustement de X sur l'obligation + décaissement `rembourse_cotisation` de X rattaché
    à la session de l'obligation. Annuler le décaissement annule l'ajustement lié.
27. **Solde de caisse** (S17) = Σ versements valides − Σ décaissements valides, toutes
    familles et depuis l'origine (D37).

### 3.6 Corrections et intégrité
28. **Argent** (`Versement`, `Decaissement`) : contre-passation uniquement — annuler puis
    ressaisir un nouvel enregistrement lié (`remplace_id`) ; l'annulation d'un versement
    annule ses imputations et rejoue le FIFO ; refus si le crédit deviendrait négatif.
29. **Autres objets** : modification directe autorisée, mais chaque champ touché est tracé
    dans `JournalAudit` (avant/après, auteur, date).
30. **Règle 31 — audit transactionnel** : toute écriture passe par un service de domaine
    et journalise **dans la même transaction** que son effet (session, barème, adhésions,
    membres, versements, décaissements, remboursements, coordonnées, reconduction…).
31. **Soft delete généralisé** : aucune suppression, seulement des statuts ; seules les
    exceptions brouillon listées en §2 sont physiquement supprimables.

### 3.7 Lot 6.6 — corrections du processus de saisie (livré, 1.5.0+6)
- Effet d'inscription = 1er du mois suivant (jamais le mois courant) ; refus typé si la
  session est clôturée ou sans session active ; session active échue reste inscriptible.
- Familles hors session visibles (section dédiée + compteur) ; feuille « Inscrire à la
  session » (menu ⋯ fiche famille et liste) ; lien famille ↔ session dans les deux sens.
- Bouton **« Encaisser »** sur le détail d'un mois (S06) : liste des familles qui doivent
  ce mois (nom + montant), chaque ligne ouvre le versement pré-rempli.
- Accueil parlant : statut de chaque mois, mois en cours, cause d'un blocage éventuel,
  message explicite quand aucun mois n'est ouvert ; rattrapage au tarif de la session.
- Fonctionnalités présentes et détaillées au-delà des anciennes specs : coordonnées des
  personnes (v5) et fiche personne, export CSV de la caisse (séparateur `;`),
  sauvegarde/restauration SQLite, partage/export du reçu, rôles et verrouillage PIN,
  sélecteur de session, recherche de familles (nom + membre), filtres de l'audit.

---

## 4. Évolution spécifiée — lot 6.7 (non livré)

**Modèle décidé** : une facture = une famille pour un mois ; une ligne de facture = une
personne membre ce mois-là, au tarif du mois. Chaque ligne a son statut, le statut de la
facture est calculé depuis ses lignes. Ajouter une personne avec une date passée crée sa
ligne ; la retirer l'annule. Plus de membres => plus de lignes => dû nul ; si la saisie
dit qu'une personne a rejoint en mars, mars a une facture.

Changements par rapport à l'existant :

1. **Dates d'effet explicites partout** — la règle « au 1er du mois suivant » est
   **abrogée** : dates d'entrée famille→session, date de rejoindre personne→famille,
   date de sortie ; le mois de la date compte dans les deux sens (entrée et sortie le
   même mois = une tête ; la règle « ne compte jamais » tombe).
2. **Transfert F→G** : le mois du transfert est payé par la nouvelle famille ; date au
   mois courant ou après (pas de transfert rétroactif) ; l'histoire déjà facturée reste
   figée (non re-attribuée).
3. **Réconciliation des lignes** (`reconcilierLignesFamille`) exécutée dans la
   transaction du déclencheur (inscription, rattachement daté, sortie datée) : crée les
   lignes manquantes, annule celles dont la personne n'était pas là, ne touche jamais
   montants ni paiements ; mois vide sans paiement ⇒ facture `annulee` ; mois vide avec
   paiement ⇒ dû réduit à hauteur du payé, excédent en crédit. Idempotent.
4. **Crédit** : après création de lignes, imputation par le FIFO existant
   (`imputerCreditDeFamille`).
5. **Aperçu honnête** : « Première facture : {mois} » et, si rattrapage, nombre de mois,
   période et total brut ; total annoncé identique à la somme relue en base.
6. **Écrans qui parlent** (S06, S02 sans session, S05 après sortie, remboursement sur
   session passée, verrouillage sans perte de formulaire, feuille d'ajout de membre
   au-dessus du clavier, dates en français `jj/MM/aaaa`).
7. **Migration v6** : la tâche la plus sensible ; invariant au centime par famille ;
   périodes historiques traduites vers la nouvelle convention sans générer d'argent
   rétroactif ; transferts passés conservés selon l'ancienne convention ; l'app refuse
   de démarrer si la migration échoue ; rappeler l'export de sauvegarde avant mise à jour.
8. **Cohérences** : libellé « Annuaire des personnes », audit des créations
   d'inscription, filtre Session de l'audit, chip Barème, montants formatés.

**Statut** : spec et plan (8 tâches TDD) prêts — commits docs du 27-28/12 ; cible
**1.6.0+7**, APK `app-release-1.6.0.apk`. Non commencé côté code.

---

## 5. Écrans et conventions UI

**Navigation réelle** (`app/lib/presentation/routes.dart`) : `GoRouter` avec un shell
`StatefulShellRoute` à **4 branches** conservant leur état — `/accueil`, `/familles`,
`/caisse`, `/plus` — plus des routes poussées :
`/plus/sessions`, `/plus/sessions/nouvelle`, `/plus/sessions/:id/modifier`,
`/plus/bareme`, `/plus/echeancier`, `/plus/reconduction`, `/plus/reglages`,
`/plus/personnes`, `/plus/personnes/:id`, `/plus/audit`, `/versement/nouveau`,
`/versement/recu`, `/decaissement/nouveau`, `/mois/:id`, `/familles/nouvelle`,
`/familles/:id`, `/familles/:id/obligations`.
Redirections legacy : `/sessions`, `/mois`, `/bareme`, `/echeancier`, `/reconduction`,
`/annuaire`. Beaucoup d'écrans (S05–S12, S15, S16) sont des **feuilles modales** ou des
onglets dans la fiche famille, pas des routes dédiées.

**Écrans (S01–S27) et implémentation réelle** :

| Zone | Écrans |
|---|---|
| Accueil | **S01** `AccueilPage` : session du jour, carte brouillon « Continuer la reconduction », mois en cours + cause de blocage éventuelle, changements au 1er suivant, retards, crédits de sortie, rappel de sauvegarde, mois ouverts (→ `/mois/:id`). Jamais de zéro mensonger (bloc masqué si vide). |
| Familles | **S02** `FamillesPage` `/familles` (recherche nom+membre, chips Toutes/En retard/Avec crédit/Sorties, section hors session + compteur, accès annuaire) · **S03** `FamilleFormPage` `/familles/nouvelle` · **S04** `FamilleDetailPage` `/familles/:id` (3 chiffres + onglets Mois · Personnes · Argent, renommage, actions membres, résilier, encaisser) · **S05** `FamilleObligationsPage` `/familles/:id/obligations` (12 derniers mois) · **S06** `MoisDetailPage` `/mois/:id` et feuille `mois_detail_feuille.dart` (détail d'un mois, bouton Encaisser) · **S07** feuille `corriger_mois_feuille.dart` (corriger / rembourser / ajuster) · **S08** onglet Personnes de S04 · **S09** ajout/retrait de membres (feuilles dans S04) · **S10** transfert (feuille S04) · **S11** onglet Argent (ledger + filtres) · **S12** feuille `resiliation_feuille.dart` (conséquences recalculées + ConfirmSheet). |
| Encaissement / caisse | **S13** `VersementPage` `/versement/nouveau` (pavé numérique, date, payeur, référence, suggestions, ventilation, mode correction `?corrige=<id>`, reversement après refus) · **S14** `RecuPage` `/versement/recu` (reçu photographié, partage) · **S15** feuille `ecriture_detail_sheet.dart` (détail + annulation simulée) · **S16** feuille de refus solde négatif (cause + action) · **S17** `CaissePage` `/caisse` (solde depuis l'origine, période ce mois/session/personnalisée, type tout/versements/décaissements, export CSV `;`, bouton Décaisser) · **S18** `DecaissementPage` `/decaissement/nouveau` (motifs, bénéficiaires, note, simulation remboursement). |
| Plus | **S19** `PlusPage` `/plus` · **S20** `SessionsListPage` `/plus/sessions`, `SessionFormPage` `/plus/sessions/nouvelle` et `/:id/modifier`, `BaremePage` `/plus/bareme`, `EcheancierPage` `/plus/echeancier` · **S22** changement de tarif via `tarif_feuille.dart` (à partir d'un mois non ouvert, aperçu d'impact) · **S23** `ReconductionPage` `/plus/reconduction` (3 étapes, planifiées) · **S24** `AnnuairePage` `/plus/personnes` + `PersonneDetailPage` `/plus/personnes/:id` (coordonnées v5) · **S25** `AuditPage` `/plus/audit` (filtres objet/période/famille, feuille détail) · **S26** `ReglagesPage` `/plus/reglages` (compte connecté en lecture seule, export/restauration avec saisie `REMPLACER`, thème système/clair/sombre, PIN/biométrie/délai de verrouillage, bloc technique) · **S27** `VerrouPage` + `GardeGlobal` (couvre shell et routes poussées) + feuille de changement de PIN. |

**Conventions UI** :

- **Tout en français** via `AppTexts` centralisé. **Formats maison** dans `AppFormats` :
  montants entiers avec espace insécable et « Ar » (`1 250 Ar`), dates `dd/MM/yyyy`, mois
  `janvier 2026` (ou `janvier` seul). Pas d'`intl`, pas de `flutter_localizations`, pas de
  fichiers ARB ; le sélecteur de date est celui du système.
- **Thème** : Material 3, `ColorScheme.fromSeed` avec une couleur seed fixe
  (`AppColors.seed`), clair / sombre / système persisté (`shared_preferences`), chiffres
  tabulaires par défaut.
- **Statuts** toujours couleur + icône + mot (soldé, manque X, à payer, à venir, annulé,
  crédit, sortie, brouillon).
- **Les trois aperçus** au-dessus du bouton : effet (date + ancien → nouveau montant),
  ventilation (où va chaque ariary), simulation (crédit avant → après libération → après
  remboursement).
- **Erreurs** : saisie sous le champ (bouton désactivé) ; refus métier en feuille dédiée
  expliquant la cause et proposant l'action qui débloque ; technique en SnackBar +
  « Réessayer », rien n'est écrit.
- **Vide** : toujours une phrase + une action ; chiffres = lectures SQL Drift, jamais
  calculés en présentation ; chargements discrets, cibles ≥ 48 dp, TalkBack, aucun statut
  par la couleur seule.
- **Sécurité** : voir §7 (PIN PBKDF2, biométrie optionnelle, verrou global).

---

## 6. Architecture technique

- **Stack réelle** (`app/pubspec.yaml`) : Flutter / Dart (domaine en Dart pur, aucune
  dépendance Rust), `flutter_riverpod`, `drift` + `drift_flutter` (SQLite),
  `go_router`, `shared_preferences`, `flutter_secure_storage`, `crypto`,
  `local_auth`, `share_plus`, `file_picker`, `package_info_plus`, `path_provider`,
  `path`, `cupertino_icons`.
  **Absents du code** : `intl`, `flutter_localizations`, ARB, `dynamic_color`.
- **Organisation `app/lib/`** : `domain/` (models, values, services, repositories =
  ports, errors), `data/` (base Drift `datasources/database.dart`, `sauvegarde.dart`
  `VACUUM INTO`, `partage.dart`, `session_stockage.dart`, implémentations des ports),
  `presentation/` (pages, contrôleurs/providers, feuilles, routes, shell, garde),
  `core/` (thème, `AppTexts`, `AppFormats`, widgets partagés, reçu), `composition/`
  (`providers.dart`, câblage).
- **Flux** : UI → provider Riverpod → service de domaine (commande) → transaction Drift
  unique (écriture + audit + FIFO) → flux Drift réactif → providers → UI. Les lectures
  SQL centralisées (vues `solde_famille`, `obligation_detail`, `transactions_famille`)
  alimentent les écrans.
- **Migrations** : schéma v5 livré (colonne `personnes.coordonnees` en v5, triggers
  d'immuabilité, index uniques partiels, FK actives) ; v6 par le lot 6.7. Toute migration
  doit garder les données de l'appareil et refuser de démarrer en cas d'échec.
- **Sauvegarde / restauration** : export `VACUUM INTO` vers
  `cotisation-AAAA-MM-JJ.db` (instantané cohérent SQLite), restauration par fermeture
  propre de la base, remplacement du fichier et suppression des `-wal`/`-shm` ; double
  confirmation par saisie `REMPLACER`. Rappel de sauvegarde sur l'accueil et date de
  dernière sauvegarde persistée.
- **Qualité** : 89 fichiers de test, **641 cas de test déclarés** (`test`/`testWidgets`)
  à 1.5.0+6 ; tests unitaires domaine + tests widget + tests d'intégration sur SQLite
  réel ; fakes via `ProviderScope`, pièges fake-async connus. `dart analyze lib test` à
  0 issue lors de la dernière livraison. (Tests non relancés pendant ce nettoyage de
  documentation.)
- **Build** : APK release arm64 avec
  `flutter build apk --release --target-platform android-arm64` et
  `JAVA_HOME=C:\Program Files\Java\jdk-21.0.2` ; mise à jour directe sans perte de
  données (désinstaller l'ancienne version seulement en cas de conflit de signature).
  Version actuelle : `1.5.0+6` ; cible lot 6.7 : `1.6.0+7`.

---

## 7. État de livraison et contexte historique utile

**Livré** : moteur métier (session/barème, familles/membres, ouverture de mois,
finances), écrans S01–S27 (coque, encaissement, caisse, familles, sessions, audit,
sauvegarde, verrouillage PIN), puis lot 6.6 (réparation du processus de saisie : retours
terrain R1–R9 clos). **Six lots successifs** : 1.x moteur de base, 2.x familles/membres,
3.x ouverture de mois, 4.x finances/caisse, 5.x socle UI/accès, 6.1–6.5 conformité specs
UI, 6.6 réparation saisie, 6.7 spécifié.

**Comptes, rôles et verrouillage (réel)** : entité `Utilisateur` avec rôles `operateur` et
`gestionnaire` ; compte unique seedé « Opérateur » (gestionnaire) sans PIN. Les commandes
sensibles (validation de session, décaissements de remboursement) passent par
`GardeRole.exigerGestionnaire`. Au premier lancement, S27 impose la **pose du PIN**
(4–6 chiffres, haché **PBKDF2** dans `pin_hasher.dart`, jamais stocké en clair) ;
biométrie (`local_auth`) optionnelle ; verrouillage au retour au premier plan avec délai
configurable (immédiat / 1 min / 5 min / jamais) ; `GardeGlobal` couvre le shell et toutes
les routes poussées ; « verrouiller ≠ se déconnecter » ; changement de PIN avec l'ancien
PIN.

**Décisions structurantes** (journal complet dans `README.md` §6 et l'historique des
commits) :

- D1–D34 : modèle de domaine (Versement ≠ Decaissement, AdhesionFamille ≠
  AdhesionCotisation, FIFO inter-sessions, crédit famille, ajustement à la baisse,
  contre-passation, pas de solde négatif, soft delete, barème versionné, transaction
  claire…).
- D35 : clôture de session **manuelle** (pas de clôture automatique).
- D36 : famille hors session = état attendu, interrupteur S03 désactivé avec
  explication, rattachement par « Inscrire à la session » / reconduction.
- D37 : solde de caisse = versements valides − décaissements valides (toutes familles,
  depuis l'origine).
- D38 : date de versement future refusée (jour civil courant max) ; même règle pour les
  décaissements.

**Choix par défaut / points provisoires encore dans le code** : O1 (session du
décaissement = session couvrant la date, préférences, auteur automate), O2 (effet
`moisSuivant`), O4 (bascule `planifiee` au 1er mois de la nouvelle session), O5 (versement
déjà valide), O6 (baisse seule), O7 (pas de rejeu FIFO familial lors d'une correction),
C1 (`remplace_id`), C2 (remboursement avec arriérés autorisé par défaut, avec bandeau
d'avertissement).

**Limites et choix assumés** : pas de suppression de famille ; modification rétroactive
des dates d'adhésion non permise (écart dit) ; les cartes prévisionnelles (effectif ×
tarif) peuvent diverger volontairement des factures sur les mois rattrapés ; la dette par
personne n'est jamais affichée (solidarité familiale) ; PIN oublié = changement avec
l'ancien PIN ou réinstallation ; traduction malgache hors lot ; pas de gestion de comptes
multi-utilisateurs à l'écran.

**Retours terrain R10 (re-test 27/12 sur 1.5.0+6)** : toujours **ouverts**, ciblés par le
lot 6.7 non livré — clavier sur feuille « Ajouter un membre », sortie de famille
incohérente dans les listes, formulaire perdu au verrouillage, dates en anglais, audit
incomplet, remboursement sur session passée, première facture hors session. Rapport
complet : `docs/TEST-EMULATEUR-2026-12-27.md` (§5) et captures `docs/screens/v2-*.png`.

**Avis produit (`ANALYSE.md`, 26/12)** : le cœur comptable est solide et doit être gardé
(exactitude, audit, famille comme unité, mois-facture, PIN) ; le prochain grand chantier
proposé est l'assistant de gestion (relance, reçu envoyé, encaissement raccourci, poste
de caisse du dimanche, rapports), à planifier hors lots techniques. **Rien de cela n'est
implémenté** : c'est de la vision, pas une spécification active.

---

## 8. Points ouverts / choix par défaut en vigueur

| Sujet | Comportement actuel (1.5.0+6) |
|---|---|
| Remboursement avec arriérés | autorisé, bandeau d'avertissement (C2) |
| Session de rattachement d'un vieux crédit | session active à la date du décaissement, lecture seule (O1) |
| Événement daté du 1er | mois suivant (règle actuelle ; changera avec 6.7 : dates explicites) |
| Retour d'une famille sortie | pas de réactivation de la même famille ; nouvelle famille (crédit non transféré) |
| Ajustement à la hausse | non proposé (baisse uniquement) |
| FIFO entre ajustement et décaissement de remboursement | transaction atomique, aucun repassage |
| Date d'adhésion / rattachement existante re-datée | non permis dans 6.7 (geste à concevoir avec le terrain) |
| Traduction malgache | hors périmètre, i18n à part |

---

## 9. Documentation d'origine (conservée dans le dépôt, non modifiée)

Ces fichiers restent la source longue ; ce document est la synthèse à jour. **Attention** :
plusieurs sont antérieurs aux lots 6.5–6.6 ou purement historiques (voir `spec/README.md`
pour le tri effectué) :

- `README.md` — spec fonctionnelle historique (règles détaillées, modèle, D1–D34) ;
  **antérieure à 6.6/6.7** : ses règles 5–9 doivent être lues à travers le §4 ci-dessus.
- `README_UI.md` — spécification détaillée des écrans S01–S27 et conventions UI
  (antérieure aux écrans réellement livrés en 6.5/6.6 ; toujours utile pour le détail
  d'intention).
- `Cotisation Familiale informations, actions et flux UI UX.md` — groupes d'information
  G1–G7, catalogue d'actions A1–A26, flux F1–F10, matrice écrans/actions (source de
  conception).
- `ANALYSE.md` — avis produit complet du 26/12 (forces, manques, pistes par échelons) :
  vision hors périmètre, non implémentée.
- `RETOURS.md` — retours terrain R1–R10 avec état de traitement et arbitrages (R1–R9
  clos en 6.6, R10 ouvert → 6.7).
- `docs/TEST-EMULATEUR-2026-12-27.md` — rapports de test émulateur (passes 1.4 et 1.5).
- `docs/superpowers/specs/` et `docs/superpowers/plans/` — specs et plans détaillés des
  lots 6.3, 6.4, 6.5, 6.6, 6.7 (détail de mise en œuvre et critères de recette).
- `task/` — fiches de tâches 1.1 à 6.5, tableau de bord et journal d'avancement
  (historique).
- `technical-feature.md`, `technical.md`, `state_management.md` — docs techniques du
  17/12, **obsolètes** (cibles desktop/web, migration Supabase, checklists non cochées) ;
  ne pas s'y fier, l'architecture réelle est au §6.
- `.superpowers/sdd/` — rapports de revue et de progression (non versionné).
