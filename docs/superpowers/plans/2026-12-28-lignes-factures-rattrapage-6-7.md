# Lot 6.7 — Lignes de facture par personne, rattrapage, dates explicites — Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (méthode
> choisie : exécution native, TDD allégé, revue indépendante unique en fin de branche).
> Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** factures composées de lignes par personne, rattrapage de facturation à date
d'entrée saisie, dates d'effet explicites partout, écrans qui parlent, dates en français.

**Architecture :** nouvelle table `obligation_lignes` (une ligne active par personne et
par facture) avec migration v6 qui redécoupe les factures existantes au centime près ;
la source du dû devient Σ lignes − ajustements ; service de domaine `facturation_famille`
(nu, sans transaction propre) qui réconcilie les lignes à chaque écriture déclarative et
les annonce en mode lecture (aperçu) ; UI : champs date partout, verrou en couche au-
dessus de l'arbre vivant, localisation `fr`.

**Tech Stack :** Flutter / Riverpod / Drift (SQLite) / flutter_test + fake_async.

**Spec :** `docs/superpowers/specs/2026-12-27-rattrapage-et-reprise-saisie-6-7-design.md`
(avec les 3 builder-checks intégrés — elle fait autorité, ce plan l'exécute).

## Global Constraints

- Suite complète verte à chaque tâche ; compteur **monotone** (base 641) ;
  `dart analyze lib test` = 0 ; `dart format` = 0 changement.
- **TDD allégé (arbitrage utilisateur 28/12, « plus vite »)** : RED-first strict
  uniquement sur le domaine et la migration (T1–T3) ; sur l'UI (T4–T8), implémenter puis
  épingler par un test d'affichage par correction (libellé exact via `AppTexts`), pas de
  cycle RED complet par widget. Les preuves du §6 de la spec restent dues intégralement.
- UI 100 % française ; libellés dans `AppTexts` uniquement ; chiffres affichés = lectures
  SQL ; loading → `SizedBox.shrink` dans les widgets testés.
- Règle 31 : écritures tracées dans la transaction de leur effet ; réconciliation =
  **une** ligne d'audit résumée, auteur opérateur.
- Aucun trigger SQLite affaibli ; aucun `montant`/`montant_due`/`effectif`/`bareme_id`
  modifié après écriture ; `montant_paye` et statuts seuls restent modifiables (déjà le
  cas).
- `reconcilierLignesFamille` est **nue** (pas de `transaction()` à elle — interdiction
  des transactions imbriquées, cf. `ouverture_mois_service.dart:234`).
- Pièges fake-async : semis dans le corps du test, coque `coqueDeverrouillee`,
  `tester.runAsync` pour les relectures, registrants hors commits.
- Commits : jamais `pubspec.lock` / `generated_plugin_registrant.*` / artefacts `pub get`.
- APK fin de lot : `1.6.0+7`, arm64, `app-release-1.6.0.apk` (géré par le contrôleur).
- Tests hérités adaptés **un par un justifiés** dans le rapport de tâche ; liste connue :
  `periode_effet_test.dart:39-64`, `membership_service_test.dart:175/199/227`,
  `polissage_64_test.dart:377`, `membres_s08_s10_test.dart:717/829`,
  `famille_service_fakes.dart:374-375`, `inscription_effet_66_test.dart`,
  `famille_form_apercu_66_test.dart`, `famille_service_test`, `famille_repository_test`.

## Review Focus

1. **Rejouer ne consomme jamais deux fois** : réconciliation rejouée + automate +
   redémarrage ⇒ aucune ligne de plus, crédit imputé une seule fois (solde relu après
   relance) — T3.
2. **La translation `fin_effet` ne rétro-facture personne** : totaux dû/payés de chaque
   famille identiques avant/après migration ; les périodes vides règle 9 marquées
   « jamais compté » ne génèrent aucune ligne — T1.
3. **Deux factures du même mois** (résiliation→réinscription, index par adhésion) :
   la réconciliation résout la facture existante, jamais de doublon de ligne active
   (famille, mois, personne) — T3.
4. **`payé ≤ Σ lignes − ajustements` vrai à chaque commit** : `avecPaiement` ne lève
   jamais après annulation de lignes (l'ajustement résiduel du cas 4 clôture toujours la
   réconciliation) — T3.
5. **Verrou en couche** : arbre vivant mais inatteignable porte fermée (pas de focus,
   pas d'écriture), PIN jamais contourné — T6.
6. **Aperçu = vérité** : le total annoncé est produit par le mode lecture de la
   réconciliation et égal à la somme relue en base après écriture, dans le même test —
   T3/T4.

---

### Task 1 : Schéma v6 — lignes de facture, migration au centime, ouverture qui crée les lignes

**Files:**
- Create: migration + table dans `app/lib/data/datasources/database.dart` (tables, `onCreate`, `onUpgrade` v6, triggers en constantes partagées — leçon v5 écrite `database.dart:259-271`)
- Create: `app/test/data/migration_v6_test.dart` (pattern de `test/data/migration_v5_test.dart`, fixture v5 épinglée par `PRAGMA user_version`)
- Modify: vue `obligation_detail` (`database.dart:624-638`) et les lectures du dû : `watchMoisFamille:854`, `watchRetardsFamilles:1293`, `watchRetardsAvecNom:1396`, `watchTotauxMoisEnCours:1326`, `moisPayesPourRemboursement:1204`, `etatMoisOuverts:1249`
- Modify: `app/lib/data/repositories/encaissement_repository_impl.dart` (`ciblesDeFamille:48-51`), `app/lib/data/repositories/ajustement_repository_impl.dart` (`obligationAjustable:19-34`), `app/lib/domain/entities/obligation_mensuelle.dart` (`avecPaiement:75-91`, `montantDuNet`)
- Modify: `app/lib/data/repositories/famille_repository_impl.dart` (`_ouvrirMois:425-453` — créer les lignes en batch dans la même transaction) et `app/lib/domain/services/ouverture_mois_service.dart` (`effectifAu:105-109` → variante rendant les `personne_id`)

**Interfaces:**
- Produces : table Drift `obligationLignes` → colonnes SQL `obligation_lignes(id, obligation_id, membre_id NULL, montant, statut 'active'|'annulee', cree)` ; index partiel `ux_obligation_ligne_active UNIQUE(obligation_id, membre_id) WHERE statut='active' AND membre_id IS NOT NULL` ; triggers `UPDATE OF montant` + anti-DELETE ; colonne `adhesion_familles.motif_fin` (ajout v6 si absente, marqueur `'jamais_compte'`) ; helper `Future<int> sommeLignesActives(int obligationId)` ; `Future<List<int>> tetesDuMois(int familleId, DateTime premier)` (convention **inclusive** post-migration).
- Migration v6 (dans `onUpgrade`, une seule transaction Drift) :
  1. créer table + triggers + index + `motif_fin` ;
  2. **translation historique** : toute adhésion clôturée non vide `fin_effet ← premierDuMois(fin_effet − 1 jour)` ; périodes vides (`fin_effet == debut_effet`) ⇒ `motif_fin='jamais_compte'` (elles ne comptent jamais) ;
  3. **split** : pour chaque facture, têtes au 1ᵉʳ du mois selon la convention **ancienne** avant translation — lire d'abord, écrire ensuite — sinon `effectif` connu : n lignes égales `montant_due ~/ n`, dernière ligne absorbante ; `n == 0` ⇒ une ligne anonyme (`membre_id NULL`) = `montant_due` ; factures `annulee` ⇒ lignes `annulee` ; journaliser les lignes anonymes (compteur log Drift) ;
  4. recréer la vue `obligation_detail` avec `total_lignes` (Σ lignes `active`) et `du_net = total_lignes − total_ajustements` ; les lectures modifiées ajoutent `obligation_lignes` à `readsFrom`.
- **Invariant prouvé** : par famille, Σ dû et Σ payé avant = après, au centime ; ré-exécution idempotente ; aucune ligne issue d'une période `jamais_compte` ; transferts passés dans le camp où ils ont été facturés.

- [ ] **Step 1 :** générer le fixture v5 (base v5 peuplée des configurations réelles : soldée, partielle, annulée, ajustée, mois à effectif 0, résiliée→réinscrite, transfert passé) et écrire `migration_v6_test.dart` RED : invariant centime, idempotence, lignes anonymes journalisées, jamais_compte sans ligne, statut des lignes = statut facture, `sommeLignesActives`, `tetesDuMois` inclusif.
- [ ] **Step 2 :** implémenter table/triggers/index/motif_fin + migration (ordre 1→4 ci-dessus) + bascule des lectures + `avecPaiement` sur Σ lignes − ajustements ; `flutter test test/data/migration_v6_test.dart` puis suite complète verte ; `dart analyze lib test` = 0.
- [ ] **Step 3 :** `_ouvrirMois` crée la facture **et** une ligne par tête (`tetesDuMois`) ; audit d'ouverture inchangé (compte les factures, pas les lignes).
- [ ] **Step 4 :** adapter les tests hérités cassés par la bascule (justification une par une) ; commit `feat(6.7-t1): schema v6 lignes de facture, migration au centime, ouverture par têtes`.

### Task 2 : Modèle d'effet — dates explicites, inclusif, transfert au présent

**Files:**
- Modify: `app/lib/domain/entities/periode_effet.dart` (`couvre:54-58` inclusif ; `cloturerA` → `premierDuMois(sortie)` ; règle 9 : `fin == debut` n'est plus « jamais compté » en écriture — entrée+sortie même mois = une tête ce mois)
- Modify: `app/lib/domain/entities/adhesion_famille.dart` (`entree:32` : `debutEffet` reçu en paramètre, plus de `moisSuivant` interne ; `cloturer:65-88` idem convention)
- Modify: `app/lib/domain/services/famille_service.dart` (`_inscrire:386` → `premierDuMois(dateDebut)` ; `_clorePourSortie:328-331` → `premierDuMois(réelle)`)
- Modify: `app/lib/domain/services/membership_service.dart` (ajout : `dateRejoindre` explicite ⇒ `debutEffet = premierDuMois(date)` ; `_moisEffet:266-274` supprimé pour le chemin ajout, conservé ailleurs si appelant restant ; **transfert** : date bornée au mois courant ou après, erreur typée `TransfertTropAncienError` ; `finEffet` F = 1ᵉʳ du mois précédent celui de G ⇒ le mois du transfert n'a de têtes que chez G)
- Modify: SQL `database.dart:701,724,759,948,1358` et `famille_repository_impl.dart:407-412` : `fin_effet >= ?` (inclusif) + filtre `motif_fin <> 'jamais_compte'`
- Create: garde de réentrée dans `membership_service` : refuser `dateRejoindre` dont le mois chevauche une période déjà portée par la même personne dans la même famille, erreur typée nommant le mois en conflit.

**Interfaces:**
- Consumes : Task 1 (`tetesDuMois` inclusif, `motif_fin`).
- Produces : convention unique `debutEffet = premierDuMois(date de la participation)`, `finEffet = premierDuMois(date de sortie)` (inclusif) ; `MembershipService.ajouterMembre(familleId, personneId, {DateTime? dateRejoindre})` ; `transferer(familleIdCible, personneId, {required DateTime moisTransfert})` avec garde présent/avenir.

- [ ] **Step 1 :** RED domaine : famille inscrite 15/07/2025 ⇒ effet 01/07 ; membre ajouté 15/03/2026 ⇒ compte dès mars ; sortie 20/01 ⇒ compte jusqu'en janvier inclus ; entrée+sortie même mois ⇒ une tête ; réentrée sur période existante ⇒ refus nommant le mois ; transfert daté du passé ⇒ `TransfertTropAncienError` ; transfert en mars ⇒ lignes de mars uniquement chez G.
- [ ] **Step 2 :** implémenter ; suite verte (adaptations héritées justifiées une par une, dont la liste Global Constraints) ; commit `feat(6.7-t2): dates d'effet explicites, comparaison inclusive, transfert au présent`.

### Task 3 : Réconciliation des lignes — écriture, aperçu, crédit, transaction une

**Files:**
- Create: `app/lib/domain/services/facturation_famille_service.dart`
- Modify: `app/lib/domain/services/versement_service.dart` (extraire `imputerCreditDeFamille(int familleId, DateTime date)` du corps de boucle de `imputerCredit:120-125`)
- Modify: `app/lib/domain/services/famille_service.dart` (`creerFamille` et `inscrireFamilleDansSession` : paramètre `DateTime dateEntree` (défaut aujourd'hui), garde partagé `validerDateEntree` — borne basse = début de session, erreur typée `EntreeAvantSessionError(borne)`, la feuille était non gardée — puis appel nu de la réconciliation dans la transaction)
- Modify: `membership_service` (après ajout/sortie datés : appel nu de la réconciliation depuis `premierDuMois(date)`).

**Interfaces:**
- Produces :
  - `Future<ResultatReconciliation> reconcilierLignesFamille(AppDatabase db, int sessionId, int familleId, DateTime depuisMois, DateTime aujourdhui)` — **nue** (même handle de `db` dans la transaction de l'appelant, jamais son propre `transaction()`) ; parcourt les mois **ouverts** de `premierDuMois(depuisMois)` à `aujourdhui` ; par mois : `tetesDuMois` → crée les lignes absentes (tarif `appliquantAu(sessionId, premier) ?? actif` ; facture du mois **résolue** : active existante, sinon `annulee` réactivée en statut recalculé, sinon créée avec `montantDue: 0` — le dû vit dans les lignes), annule les lignes dont la personne n'est plus là ; jamais de doublon actif (famille, mois, personne) ; à la fin : jamais de `payé > Σ lignes − ajustements` (ajustement résiduel du cas 4 par le chemin `adjustment_service`/`planifierLiberation` existant) ; mois sans ligne active ni paiement ⇒ facture `annulee` ; puis `imputerCreditDeFamille` ; puis **une** ligne d'audit « Réconciliation {famille} : {n} lignes créées, {m} annulées ({premier}–{dernier}) ».
  - `Future<ApercuReconciliation> apercuReconciliation({int sessionId, int? familleId, required DateTime depuisMois, required DateTime aujourdhui})` — **mode lecture du même calcul par mois** (aucune formule recopiée) ; rend `(nbMois, premier, dernier, totalBrut)` ; `ResultatReconciliation` rend les mêmes champs après écriture.
  - `ApercuReconciliation` / `ResultatReconciliation` : mêmes 4 champs + compteurs.
- Tests exigés (RED d'abord) : idempotence triple (rejouer + automate + redémarrage, solde crédit relu — preuve Review Focus 1) ; crédit 8 000 / rattrapage 3 × 5 000 FIFO partiel résiduel 7 000 ; résiliée→réinscrite sans doublon (Review Focus 3) ; annulation→recréation sur saisie datée (arbitrage mars) ; erreur injectée ⇒ **rien** écrit (participation comprise) ; aperçu == somme relue en base (Review Focus 6) ; `EntreeAvantSessionError` sur les **deux** chemins ; audit une ligne formatée.

- [ ] **Step 1 :** RED `app/test/domain/reconciliation_67_test.dart` (tous les cas ci-dessus).
- [ ] **Step 2 :** implémenter service + `imputerCreditDeFamille` + garde partagé + câblage des trois déclencheurs ; suite verte ; commit `feat(6.7-t3): reconciliation des lignes, apercu par mode lecture, credit cible famille`.

### Task 4 : Dates à l'écran + aperçu honnête

**Files:**
- Modify: `app/lib/presentation/pages/famille_form_page.dart` (champ **date d'entrée** défaut aujourd'hui, remplace `dateEntree: null:221` ; les membres de création portent cette date ; message inline `EntreeAvantSessionError` avec la borne ; `ImpactPreview` : « Première facture : {premierDuMois(entree)} » + ligne rattrapage)
- Modify: `app/lib/presentation/pages/famille_detail_page.dart` (feuille « Inscrire à la session » : même champ + même aperçu ; lieu du champ date de rejoindre dans la feuille d'ajout de membre)
- Modify: feuille « Ajouter un membre » (`famille_detail_page.dart`) : `showModalBottomSheet(isScrollControlled: true)` + padding `MediaQuery.viewInsets` — bouton et résultats joignables clavier ouvert (bloquant re-test v2 ②)
- Create: provider `apercuRattrapageProvider = FutureProvider.family<ApercuReconciliation, ({int sessionId, int? familleId, DateTime effet})>` dans `app/lib/presentation/familles_controllers.dart` (mode lecture T3 ; supprimer `premierMoisNonOuvertProvider:165` si plus d'appelant).

**Libellés (AppTexts) :** « Date d'entrée » ; hint « Ex : 01/07/2025 » ; « Cette famille devra rattraper {n} mois ({premier}–{dernier}), total {montant} Ar — le crédit existant s'imputera automatiquement. » ; « Première facture : {mois} ».

- [ ] **Step 1 :** implémenter les trois écrans + provider (les libellés via `AppTexts`).
- [ ] **Step 2 :** tests widget d'affichage (semis, coque déverrouillée, `runAsync`) : création avec date passée → carte exactly rattrapage ; date hors fenêtre → message inline avec borne ; feuille membre joignable avec inset clavier simulé (`MediaQuery.viewInsetsOf` grand) ; adapt. `famille_form_apercu_66_test` (justifiée).
- [ ] **Step 3 :** suite verte + analyze 0 ; commit `feat(6.7-t4): dates d'entree et de rejoindre a l'ecran, apercu du rattrapage, feuille membre elevable`.

### Task 5 : Écrans qui parlent

**Files:**
- Modify: `app/lib/presentation/pages/familles_page.dart:69` (mort du court-circuit `session == null` : rendre la page sur `famillesHorsSessionProvider`, bannière « Aucune session », actions « Créer une session »/création ; chips retard/crédit sans session = absentes)
- Modify: `famille_form_page.dart` `_enregistrer:201` (`_choisis.isEmpty → return` ⇒ erreur inline sous le champ membres)
- Modify: sortie de famille — cohérence liste/fiche (chip « Sorties » rend la famille, « Toutes » ne l'affiche plus « à jour », bandeau = **mois de sortie** depuis `finEffet`, pas de date décalée) ; investigateurs : providers `familles_controllers` + chip états dans `familles_page`/`famille_detail_page`
- Modify: feuille « Rembourser le crédit » — date proposée d'office = dernier jour de la session de l'adhésion quand aujourd'hui n'est couvert par aucune session ; message de refus nomme la borne utilisable
- Modify: `app/lib/presentation/verrou_controllers.dart` — retour au premier plan : décision sur le **délai écoulé**, jamais verrouillage sur l'événement de cycle de vie (annulation du sélecteur système ne verrouille plus).

- [ ] **Step 1 :** implémenter les cinq corrections.
- [ ] **Step 2 :** un test d'affichage par correction (libellés exacts ; S02 sans session avec une famille hors session visible + compteur ; 0 membre ⇒ message ; chip Sorties après sortie ; date remboursée pré-remplie ; reprise de focus sans verrou).
- [ ] **Step 3 :** suite verte ; commit `fix(6.7-t5): ecrans qui parlent - S02 vivant, membres requis, sortie coherente, remboursement datee, retour d'export`.

### Task 6 : Verrou en couche + focus

**Files:**
- Modify: `app/lib/presentation/garde_global.dart:57-65` (+ `main.dart:43-44`) : plus de remplacement du sous-arbre — `Stack` [arbre routeur vivant sous `IgnorePointer`+`AbsorbPointer` quand verrouillé, `VerrouPage` pleine couche par-dessus] ; le routeur reste monté, le State survit.
- Modify: `app/lib/presentation/verrou_page.dart` (confirmation PIN : `FocusNode` explicite, `onTap → requestFocus`) et champ recherche-membre S06 idem.
- Reconduction S01 « Continuer » : reprendre à l'étape atteinte si restaurable sans nouveau contrat, sinon documenter l'écart dans le rapport de tâche (défaut : écart documenté).

- [ ] **Step 1 :** implémenter la couche + focus.
- [ ] **Step 2 :** tests croisés exigés : saisie → verrou → déverrouillage ⇒ valeurs présentes ; porte fermée ⇒ tap sur un champ du sous-arbre sans effet (pas de focus) ; PIN obligatoire (mauvais PIN = pas d'accès) ; tap champ PIN ⇒ `isFocused`.
- [ ] **Step 3 :** suite verte ; commit `fix(6.7-t6): verrou en couche - le formulaire survit, arbre inatteignable, focus explicite`.

### Task 7 : Dates en français

**Files:**
- Modify: `app/pubspec.yaml` (`flutter_localizations: {sdk: flutter}` + `intl` à l'épingle imposée) ; `app/lib/main.dart` (`locale: Locale('fr')`, `supportedLocales`, delegates Global Material/Cupertino/Widgets).
- Modify: les 4 appels `showDatePicker` (`firstEntryDate` ≈ aujourd'hui − 5 ans, `initialDate` borné) ; champs date manuels : controller + parse `jj/MM/aaaa`, **remplacement** (pas d'append), bouton désactivé + cause affichée si invalide, hint « Ex : 01/07/2025 ».

- [ ] **Step 1 :** pub get (sans committer lock/registrant), câbler la locale, adapter les pickers et la saisie manuelle.
- [ ] **Step 2 :** tests : aide du sélecteur « Sélectionner la date » en français ; format d'un mois via `AppFormats` inchangé (non-régression locale) ; saisie manuelle remplace et parse ; cause affichée date invalide.
- [ ] **Step 3 :** suite verte ; commit `feat(6.7-t7): localisation fr des selecteurs de date, saisie manuelle remplace`.

### Task 8 : Cohérences, README, version

**Files:**
- Modify (un test d'affichage chacun) : libellé unique « Annuaire des personnes » (menu + écran) ; titre écran « Changer le PIN » ; tooltip ⚙ S20 ; montants d'audit formatés « 10 000 Ar » (`AppFormats`) ; chips motif S17 sur leur segment seulement ; Entrées/Sorties caisse avec signe ; reconduction ② sans famille ⇒ action « Créer une famille » ; audit : ligne à la **création de famille** et à l'**inscription session** (D36) ; filtre période « Session » de l'audit non vide quand la session porte des écritures ; chip « Barème » rend « Tarif initial ».
- Modify: `README.md` — règles 5/6/7/8/9 réécrites au texte de la spec §1 (dates explicites, mois de l'événement compté, réconciliation sur demande datée, jamais de modification silencieuse, transfert au présent à la nouvelle famille, solidarité familiale à l'écran) ; commit docs séparé.
- Modify: `app/pubspec.yaml` version `1.6.0+7` ; `RETOURS.md` (R10 → état livré avec SHA) ; `task/README.md` journal.

- [ ] **Step 1 :** implémenter les cohérences + tests d'affichage.
- [ ] **Step 2 :** README réécrit (commit `docs: README regles 5-9 aux dates d'effet explicites (arbitrages 27-28/12)`).
- [ ] **Step 3 :** version + journal ; suite complète + analyze + format ; commit `chore(6.7-t8): coherence libelles, audit complet, version 1.6.0+7`.

## Post-plan (contrôleur)

- Revue indépendante finale sur la branche entière (rôle reviewer, §6 de la spec comme
  grille) ; corrections si blocants.
- Merge FF + push ; APK `flutter build apk --release --target-platform android-arm64`
  (JAVA_HOME JDK 21), renommé `app-release-1.6.0.apk`, rappel **export de sauvegarde
  avant installation** (migration v6 sur données réelles).
- Suppression du worktree `..\cotisation-66` après validation 1.5.0 sur appareil.
