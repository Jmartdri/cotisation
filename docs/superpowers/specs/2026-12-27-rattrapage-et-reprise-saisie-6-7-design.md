# Lot 6.7 — Rattrapage de facturation, date d'entrée, et reprise de la saisie

**Date :** 27/12/2026 · **Prédécesseur :** lot 6.6 (`067852b`, 1.5.0+6) clos.
**Sources :** `docs/TEST-EMULATEUR-2026-12-27.md` (test émulateur 1.4.0+5, trié à HEAD),
`RETOURS.md` (R1–R9 traités), arbitrages utilisateur 27/12 (ce document).

## 1. Pourquoi

L'évaluation du 27/12 sur émulateur confirme que le moteur de session tient (validation
rétroactive → 12 mois ouverts, tarif couvrant, accueil bavard — R9/R8 ✅) mais que le
**peuplement** échoue : impossible d'inscrire une famille rétroactivement, et plusieurs
écrans se taisent ou perdent le travail de l'opérateur. Le lot 6.6 a rendu les familles
visibles et inscriptibles « à aujourd'hui » ; il reste à leur rendre leur **histoire**.

Le besoin racine, dit par l'opérateur (27/12) : reconstituer l'année passée. Des familles
existent depuis juillet 2025 mais n'étaient pas dans l'app quand les mois se sont ouverts.
Inscrire une famille avec sa vraie date d'entrée doit créer **sur-le-champ** les échéances
depuis cette date, mois à leur tarif, crédit existant imputé, audit explicite.

## 2. Buts

1. **Effet d'inscription = mois de la date (E1).** Famille → session :
   `debutEffet = premierDuMois(date d'entrée)`. Le **mois de la date est dû** — entrée au
   15/07/2025 ⇒ première échéance juillet 2025, que la saisie ait lieu en août 2025 ou en
   février 2026. La règle « 1ᵉʳ du mois suivant » ne vaut plus que pour les
   **événements internes à une famille déjà inscrite** (personne qui entre/sort, transfert —
   règles 5/6 du README, inchangées).
2. **Rattrapage de facturation (E2).** Inscrire (création avec inscription, ou feuille
   « Inscrire à la session ») avec une date d'entrée dont l'effet précède des mois **déjà
   ouverts** crée pour cette famille une obligation sur **chacun de ces mois ouverts** :
   `1ᵉʳ du mois ≥ effet`, mois **échu** (1ᵉʳ ≤ aujourd'hui), au **tarif couvrant ce mois**
   (`appliquantAu(sessionId, 1ᵉʳ)` sinon tarif actif — même règle que T2/6.6). Les mois
   non encore ouverts se factureront normalement à leur ouverture (effet ≤ mois : déjà
   acquis). Idempotent : jamais deux obligations pour (famille, mois).
3. **Crédit imputé (E3).** Les obligations créées par le rattrapage consomment le crédit
   existant de la famille par le **même chemin FIFO** que le déclencheur b (séquencement
   chronologique des mois rattrapés). Aucune dette artificielle quand la famille a déjà payé.
4. **Champ date d'entrée (E4).** Le formulaire famille (S06) et la feuille « Inscrire à la
   session » portent un champ **date d'entrée** (défaut : aujourd'hui), borné à la session
   (antérieure au début de la session → refus inline avec la borne affichée, §1.7 ; postérieure
   à `dateFin` d'une session **active** : accepté — arbitrage 26/12). L'aperçu annonce la
   vérité : « Première facture : {mois} » et, si rattrapage : « Cette famille devra rattraper
   {n} mois ({premier}–{dernier}), total {montant} Ar. ». En création **hors session** pas de
   champ (pas de session, pas d'échéancier) — la date de création reste aujourd'hui.
5. **Écrans qui mentent → écrans qui parlent (E5).**
   - S06 : valider sans aucun membre choisi **dit pourquoi** (erreur inline sous le champ
     membres), au lieu de revenir silencieusement.
   - S02 sans session active : la page reste vivante — elle rend les familles **hors
     session** (population réelle, compteur, recherche) et propose les deux actions utiles
     (« Créer une famille », « Créer une session ») ; plus de « Aucune session » centré qui
     cache les familles existantes.
   - L'annulation du sélecteur système (export S26) ne déclenche plus le verrouillage
     immédiat (la reprise de focus compte comme activité).
6. **Dates en français (E6).** `flutter_localizations` + locale `fr` : sélecteurs de date en
   français (« Sélectionner la date », « OK », « Définir la date de début »), format
   `jj/MM/aaaa` **indiqué** dans le champ (hint « Ex : 01/07/2025 »), la saisie manuelle
   **remplace** le contenu au lieu de l'additionner, et le bouton reste désactivé avec la
   **cause affichée** si la date est invalide. `firstEntryDate` reculées (≈ 5 ans) pour la
   saisie historique sans 24 taps.
7. **Robustesse de saisie (E7).**
   - Verrouillage : le formulaire famille en cours de saisie **survit** au verrouillage puis
     déverrouillage (valeurs conservées). Si la cause racine est un remontage de route, la
     corriger ; sinon préserver l'état du formulaire (State hors du cycle du verrou).
   - Focus : taper dans un champ de saisie lui donne le focus (PIN S27 confirmation, champ
     recherche-membre S06) — gestion de `FocusNode` explicite là où le tap ne suit pas.
   - « Continuer la reconduction » (S01) reprend à l'étape atteinte plutôt qu'en ①, si
     l'état de la feuille est restaurable sans nouveau contrat ; sinon écart documenté.
8. **Cohérences (E8).** Libellé unique « Annuaire des personnes » (menu + écran) ; « Changer
   le PIN » mène à un écran titré sur son objet (pas « Verrouillage » générique) ; ⚙ S20 a un
     tooltip/label ; montants d'audit formatés « 10 000 Ar » comme partout ; les chips de
     motif (S17) n'apparaissent que sur le segment qui les concerne ; l'étape ② de la
     reconduction sans famille propose « Créer une famille » (une action, §1.8) ; Entrées/
     Sorties caisse affichés avec signe (§1.2).

## 3. Non-buts

- **Reçus / SMS / relance / poste de caisse / rapports** : hors produit (arbitrage 26/12,
  inchangé).
- **Traduction malgache** : la bascule FR/MG (§1.9) demande une refonte i18n complète du
  produit (tous les libellés, messages d'erreur, formats). Le lot pose la **locale française**
  ; le MG reste un projet à part, explicitement documenté comme écart connu.
- **Correction d'une date d'entrée après inscription** : le lot ne permet pas de « redater »
  une adhésion existante (réécriture d'historique, annulation/recréation des obligations
  associées : geste à concevoir avec le retour terrain, pas deviné ici). Écart connu, dit.
- **Suppression de famille** : non demandée, non faite.
- Pas de migration de schéma (v5 suffit : obligations, adhésions, mois existent tous).

## 4. Contraintes

- Suite complète verte à chaque tâche ; compteur **monotone** (base 641) ; assertions
  héritées adaptées **une par une justifiées** quand elles portaient la règle remplacée E1.
- `dart analyze lib test` = 0 ; `dart format` 0 changement ; UI et messages 100 % français,
  libellés dans `AppTexts` uniquement.
- Règle 31 : le rattrapage (obligations + imputations) s'écrit **dans la même transaction**
  que l'insertion de l'adhésion.
- Règle 7 du README : ne jamais **modifier** une obligation existante ; le rattrapage ne
  **crée** que les obligations absentes. C'est une autorisation explicite d'ajouter une
  dette sur un mois ouvert, pas de réécrire le mois.
- Les chiffres affichés viennent de lectures SQL ; loading → `SizedBox.shrink` dans les
  widgets testés.
- Pièges fake-async (semis dans le corps du test, coque déverrouillée, relectures
  `tester.runAsync`, registrants hors commits) ; aucun artefact `pub get` /
  `generated_plugin_registrant.*` / `pubspec.lock` dans les commits.
- APK en fin de lot : version `1.6.0+7`, build arm64, renommé `app-release-1.6.0.apk`.

## 5. Le comment, par décision

- **E1 — formule.** Un seul point de changement : `FamilleService._inscrire` →
  `debutEffet: premierDuMois(dateDebut)` (remplace `moisSuivant(...)` de T3/6.6). Les tests
  T3 qui pinnent le mois suivant portent la règle remplacée : adaptation justifiée une par
  une. L'aperçu S03 et la feuille T4 suivent la même autorité (règle 7 du README dans leur
  version « max(effet, premier mois non ouvert) » **ne s'applique plus à l'inscription de
  famille** — l'effet est la date choisie ; l'aperçu annonce `premierDuMois(entree)`).
  Les chemins « événements internes » (ajout/sortie de membre, `_ajouterMembre`) gardent
  le mois suivant — non touchés.
- **E2 — où vit le rattrapage.** Méthode de domaine `facturerRattrapage(sessionId,
  familleId, effet, date)` appelée **dans la transaction d'inscription** (les deux chemins :
  `creerFamille` avec inscription, `inscrireFamilleDansSession`). Elle liste les mois
  **ouverts** de la session entre effet et aujourd'hui, saute ceux où la famille a déjà une
  obligation, et crée sinon l'obligation au tarif couvrant (règle T2) avec l'**effectif au
  1ᵉʳ du mois** (query existante D2 `effectifAu`, cohérente avec l'ouverture normale — un
  membre entré après tel mois ne compte pas sur ce mois). Index unique
  (mois, famille) existant ou garde SELECT-before-insert : le lot vérifie et pinnent
  l'idempotence par test.
- **E2 — audit.** Une ligne `JournalAudit` par rattrapage, auteur opérateur, motif :
  « Rattrapage {famille} : {n} échéances créées ({premier mois}–{dernier mois}),
  total {montant} Ar ». Les écritures d'obligations elles-mêmes suivent le régime existant
  de l'ouverture (déclencheur d'audit des mois ne se déclenche pas ici : on n'ouvre pas de
  mois).
- **E3 — crédit.** Après création de chaque obligation rattrapée, imputer le crédit
  disponible par le **service d'imputation FIFO existant** (celui du déclencheur b) — même
  séquence, même trace d'imputation. Si le déclencheur b est un trigger SQL déclenché par
  l'ouverture, le rattrapage appelle le chemin d'imputation explicite équivalent ; le test
  pinnent : famille avec crédit 8 000 Ar, rattrapage 3 mois × 5 000 ⇒ obligations
  partiellement/soldées par l'ancien au neuf, résiduel dû correct.
- **E4 — calcul d'aperçu.** Lecture dédiée `apercuRattrapage(sessionId, effet)` (domaine →
  provider `FutureProvider.family`) : liste des mois ouverts ≥ effet et échus + total au
  tarif de chaque mois (Σ `appliquantAu ?? actif`). Borné (12 mois), pas de N+1 côté UI
  (une lecture, une requête par mois au plus, en service). La carte d'aperçu existante
  (`ImpactPreview`) affiche la ligne de rattrapage en plus de « Première facture ».
- **E4 — dateEntree moteur.** `creerFamille` et `inscrireFamilleDansSession` prennent une
  `dateEntree` **explicite non nulle** venue de l'UI (le service garde la valeur par défaut
  aujourd'hui pour les appels sans UI, ex. tests/reconduction). Garde `_sessionValide`
  inchangé (borne basse seulement).
- **E5 — S02 sans session.** Retirer le court-circuit `session == null → Centre(...)` :
  rendre la page avec `famillesHorsSessionProvider` comme population, bannière « Aucune
  session — familles hors session » et les actions « Créer une session » / FAB création.
  Les chips de retard/crédit disparaissent avec la session (pas de chiffres sans session).
- **E6 — localisation.** `flutter_localizations` + `intl`, `MaterialApp(locale: Locale('fr'),
  localizationsDelegates: GlobalMaterialLocalizations…)` ; vérifier que les formats de dates
  affichés (`AppFormats`, `libelleMoisFr`) sont bien français et ne changent pas — la
  locale de l'app ne doit **pas** franciser/malgachiser les mois déjà codés en dur.
  `showDatePicker` reçoit `helpText`/`cancelText`/`confirmText` français (fournis par la
  locale) et `initialDate`/`firstEntryDate` adaptés.
- **E7 — verrou & focus.** Cause racine à établir en début de tâche (regard sur le pilotage
  du verrou dans l'app-shell : le pop/remontage des routes au verrouillage explique la
  perte) ; le correctif garde le PIN **obligatoire** (jamais de contournement : la sécurité
  prime sur le confort). Focus : `onTap: () => focusNode.requestFocus()` explicite sur les
  champs fautifs ; test widget : tap sur le champ 2 → `isFocused == true`.
- **E8.** Corrections cosmiques sans nouveau contrat ; chaque item pinnent par un test
  d'affichage léger (libellé exact via `AppTexts`).

## 6. Ce qui reste au constructeur

- Ordre interne des tâches, noms de fichiers de test (préfixe `67`), découpage des commits.
- Choix d'implémentation de l'imposition du focus et de la préservation d'état du
  formulaire (State remounté vs `AutomaticKeepAlive` vs état remonté au-dessus du verrou)
  — le test dit ce qui doit se passer, pas comment.
- La manière d'obtenir le remplacement propre de la saisie manuelle du date-picker
  (controller + parse vs `initialEntryMode` alternatif) si l'append vient du picker Material.

## 7. Ce qui pourrait faire échouer ce lot (focus de revue)

1. **Le rattrapage ne double pas** : réinscrire / rejouer l'automate n'ajoute jamais une
   seconde obligation sur le même (famille, mois).
2. **Le crédit se comporte bien** : rattrapage + crédit existant = imputation chronologique
   FIFO, pas de dette résiduelle fausse ni de crédit consommé deux fois.
3. **E1 ne casse pas les membres** : les règles 5/6 (événements internes au mois suivant,
   mois de l'événement dû en entier) restent exactes — seule l'inscription de famille change.
4. **La transaction est une** : si le rattrapage échoue, l'inscription non plus (pas
   d'adhésion sans ses échéances dues, pas d'échéances orphelines).
5. **Les montants d'aperçu sont la vérité** : ce que la carte annonce = ce que la base
   crée (même fonction de calcul, pas de copié-collé de formule).
6. **La sécurité du PIN n'est pas relâchée** pour sauver les formulaires ou l'export.

## 8. Hors périmètre vérifié par le test émulateur, gardé tel quel

Horodatages d'audit à 00:00 (le journal stocke des dates, pas des heures — changer le
modèle d'audit est un autre lot) ; fiche personne sans action de rattachement (le chemin
existe depuis la famille) ; biométrie (pas de capteur émulateur, à valider sur device réel) ;
reprise exacte de la feuille de reconduction si l'état n'est pas restaurable sans refonte.
