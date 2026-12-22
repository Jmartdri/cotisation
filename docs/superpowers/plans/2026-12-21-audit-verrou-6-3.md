# 6.3 Audit & verrouillage (S25/S27) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Livrer S25 (journal d'audit filtrable, lecture seule) et S27 (verrou PIN/biométrie à délai réglé dans S26), le rattrapage A23 s'exécutant entièrement avant le premier rendu de S01.

**Architecture:** Nouveau port `JournalAuditRepository` (première lecture de `journal_audits`) ; domaine `Verrouillage` pur (délai + arme, sans plugin) ; `AuthRepository` gagne `deverrouiller()` (verrou ≠ logout) ; le garde de session vit dans `AppShell` (le routeur ne lit aucune auth) ; biométrie derrière un seam écrasable sur `LocalAuthentication` ; cycle de vie derrière un seam `AppLifecycle`.

**Tech Stack:** Flutter, Riverpod, Drift, go_router 14, local_auth ^3.0.2, PreferencesStore (SharedPreferences), flutter_secure_storage (existant).

**Spec:** `docs/superpowers/specs/2026-12-21-audit-verrou-6-3-design.md` (+ `task/6-3-audit-verrou.md`, `README_UI.md` S25/S26/S27).

## Global Constraints

- Suite complète verte (358 tests avant ce lot) et `flutter analyze` 0 issue à chaque fin de tâche.
- Tests : `flutter test <chemin>` depuis `app/` ; lancer la suite complète en arrière-plan si > 1 min.
- Sous fake-async **aucun channel de plugin ne répond** : tout appel `local_auth` passe par un seam écrasé en test ; ne jamais `await` un futur de plugin dans un chemin d'affichage widget-test (piège 6.2).
- Textes FR uniquement dans `lib/core/textes/app_texts.dart`.
- Le 6.3 n'ajoute **aucune** écriture dans `journal_audits` (le filtre famille lit les adhésions **historiques**, `dateFin` non borné — règle 30).
- Le verrouillage sur délai n'appelle **jamais** `logout()` ; il n'y a pas de reset PIN sans ancien PIN.
- Commit à chaque tâche ; code puis docs séparés (protocole du projet).

## Review Focus

- Redémarrage à froid avec PIN posé → l'écran S27 s'impose avant toute donnée visible ; un tap ne doit jamais le contourner.
- Mauvais PIN répété → message d'erreur, hash intact, aucune session ouverte (test d'inspection de la base déjà couvert en 5.2 — épingler le comportement UI).
- Reprise après délai « jamais » → aucun verrou, réglage toujours visible dans S26 (pas d'impasse silencieuse).
- Ligne d'audit dont l'auteur a été supprimé ou le champ nul → jamais de texte inventé ni d'id brut affiché.
- Filtre famille combiné avec objet/période → les trois se composent (ET), y compris personnes d'adhésions passées.

---

### Task 1: Port + impl lecture du journal d'audit

**Files:**
- Create: `app/lib/domain/models/ligne_audit.dart`
- Create: `app/lib/domain/repositories/journal_audit_repository.dart`
- Create: `app/lib/data/repositories/journal_audit_repository_impl.dart`
- Modify: `app/lib/composition/providers.dart` (nouveau `journalAuditRepositoryProvider`)
- Test: `app/test/data/journal_audit_repository_test.dart`

**Interfaces:**
- Produces:
  - `class LigneAudit { final int id; final DateTime date; final String objet; final int objetId; final OperationAudit operation; final String? champ; final String? valeurAvant; final String? valeurApres; final int auteur; final String auteurNom; final String? motif; final String resume(); }` (`resume()` = « champ : avant → après » si champ+valeurs, sinon libellé d'opération ; n'invente jamais de valeur).
  - `enum ObjetAudit { famille, personne, autre }` + `ObjetAudit objetAuditDepuis(String)` (mapping sur les valeurs écrites par `journaliser()`, inconnu → `autre`).
  - `class JournalFiltre { final ObjetAudit? objet; final (DateTime, DateTime)? periode; final int? familleId; }` avec `const JournalFiltre({this.objet, this.periode, this.familleId})`.
  - `abstract interface class JournalAuditRepository { Stream<List<LigneAudit>> watch(JournalFiltre filtre); }` — tri date décroissante ; `familleId` = lignes `objet='Famille' AND objetId=F` **ou** `objet='Personne'` dont la personne a **déjà** adhéré à F (join `adhesions`, `dateFin` non borné, règle 30) ; auteur inconnu en base → `auteurNom = '(utilisateur supprime)'` (texte réel FR dans AppTexts, passé en paramètre d'impl ou résolu côté impl avec la constante AppTexts).
- Consumes: tables Drift `journalAudits`, `utilisateurs`, `adhesions` (existantes).

- [ ] **Step 1: Écrire les tests échouants** (`journal_audit_repository_test.dart`, Drift mémoire `AppDatabase.forTesting(NativeDatabase.memory())`, helpers d'insertion via `db.journaliser(JournalAudit.tracer(...))` + inserts directs utilisateurs/adhesions) :
  - « watch sans filtre : date decroissante, auteur nom joint » (2 utilisateurs, 2 lignes → noms, pas d'id).
  - « auteur supprime de la base : etiquette utilisateur supprime, jamais l'id brut ».
  - « filtre objet personne : uniquement les lignes Personne ».
  - « filtre periode borne exclusive aux bornes » (bornes incluses, hors bornes exclu).
  - « filtre famille inclut les personnes des adhesions passees » (membre sorti — dateFin posé — visible ; non-membre invisible ; ligne Famille objetId=F visible).
  - « filtres composes : objet + periode + famille en ET ».
  - « resume : champ avec avant/apres → "nom : Rakoto → Rakotoarivelo" ; creation sans champ → libelle operation seule ; aucune valeur inventee quand valeurApres est null ».
  - « le watch n\'ecrit rien : aucun INSERT/UPDATE via l\'intercepteur _CompteurEcritures » (réutiliser le pattern de `test/data/partage_test.dart`).
- [ ] **Step 2: Run** `flutter test test/data/journal_audit_repository_test.dart` — FAIL (symboles inconnus).
- [ ] **Step 3: Implémenter** modèle + port + impl Drift (select + leftJoin utilisateurs ; sous-requête adhesions pour le filtre famille ; `watch()` Drift pour le flux). `resume()` dans le modèle domaine, pur.
- [ ] **Step 4: Run** — PASS.
- [ ] **Step 5: Commit** `git add ... ; git commit -m "6.3: lecture du journal d'audit (port + impl Drift)"`.

---

### Task 2: Écran S25 (liste + filtres + détail)

**Files:**
- Create: `app/lib/presentation/audit_controllers.dart`
- Create: `app/lib/presentation/audit_page.dart`
- Modify: `app/lib/core/textes/app_texts.dart` (bloc S25 : `auditFiltreObjet`, `auditFiltrePeriode`, `auditFiltreFamille`, `auditTous`, `auditAuteurSupprime`, libellés objets, `auditDetailTitre`, …)
- Modify: `app/lib/presentation/routes.dart` (route `/plus/audit` → `AuditPage`)
- Modify: `app/lib/presentation/pages/plus_page.dart:22-27` (entrée Journal : `bientot: true` → route `/plus/audit`)
- Test: `app/test/presentation/audit_s25_test.dart`

**Interfaces:**
- Consumes: `journalAuditRepositoryProvider` (task 1), `JournalFiltre`, `LigneAudit.resume()`, `famillesNommeesProvider` (existant, pour le selecteur famille).
- Produces: `filtreAuditProvider` (`Notifier<JournalFiltre>`), `lignesAuditProvider` (`StreamProvider<List<LigneAudit>>` dérivé du filtre), `AuditPage` (widget sans paramètre).

- [ ] **Step 1: Tests widget échouants** (boot standard `UncontrolledProviderScope` + `databaseProvider` mémoire + horloge figée ; inserts via `db.journaliser`) :
  - « S25 liste date, objet, resume, auteur » (une ligne renommage : « nom : Rakoto → Rakotoarivelo » visible, auteur par son nom).
  - « filtres composables : objet Personne + periode excluent le reste » (chips/contrôles tapés, liste filtrée).
  - « filtre famille : les lignes des personnes du passé de la famille restent ».
  - « tap ligne → feuille detail avant/apres + motif » (et aucune action d'ecriture dans la feuille).
  - « auteur supprime : etiquette, pas l'id ».
  - « entrenee Plus Journal n\'est plus bientot : tap → S25 rendu » (boot full-router, pattern `reglages_s26_test.dart:230-255`).
  - « apres un renommage via l\'app, la ligne apparait sans rechargement » (flux live).
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implémenter** controllers + page : barre de filtres (chips objet, plage période simple « Ce mois / Session / Personnalisée » comme S17 si réutilisable sinon deux `showDateRangePicker` — choisir le plus simple testable ; selecteur famille en bottom sheet), `ListView` de tuiles (date `AppFormats.date` + heure, objet, resume, auteur), tap → `showModalBottomSheet` détail (avant/après/motif/auteur/date complète), lecture seule stricte.
- [ ] **Step 4: Run** — PASS + `flutter analyze` 0.
- [ ] **Step 5: Commit** « 6.3: ecran S25 journal d\'audit (lecture seule, filtres) ».

---

### Task 3: Domaine Verrouillage (délai, arme, cycle de vie)

**Files:**
- Create: `app/lib/domain/verrou/verrouillage.dart`
- Create: `app/lib/presentation/verrou_controllers.dart` (contrôleurs + seams)
- Modify: `app/lib/presentation/preferences_store.dart` (clé `cleDelaiVerrou` — constante ici, pas ailleurs : convention 6.2)
- Test: `app/test/domain/verrou/verrouillage_test.dart` + `app/test/presentation/verrou_controllers_test.dart` (container, pas widget)

**Interfaces:**
- Produces:
  - `enum DelaiVerrou { immediat, uneMinute, cinqMinutes, jamais }` + `delaiDepuisCode(String)` / `code(DelaiVerrou)` (persistance : `'immediat'|'1min'|'5min'|'jamais'`, défaut `immediat`).
  - `class Verrouillage` (pur, injecté d'une horloge) : `bool Armed({required bool avaitUnPin, required DateTime? derniereActivite, required DateTime maintenant})` — `jamais` → false ; `immediat` → vrai dès qu'une session a existé ; sinon `maintenant - derniereActivite > delai`.
  - seam `AppLifecycle` : `final appLifecycleProvider = Provider<AppLifecycle>(_ => AppLifecycleReel())` ; `AppLifecycleReel` expose `Stream<AppLifecycleState>` (via `WidgetsBindingObserver`, `ensureInitialized`-safe) et `DateTime dernierResume` / `DateTime? dernierPause` en mémoire.
  - `class ControleurVerrou extends Notifier<bool>` (`true` = verrouillé) : `build()` = armé au froid si l'utilisateur courant a un PIN (sinon faux — la pose forcée est l'état « premierePose » du contrôleur d'identité) ; méthodes `arremer()`, `lever()`, `changerDelai(DelaiVerrou)`.
  - `controleurVerrouProvider = NotifierProvider<ControleurVerrou, bool>`.
- Consumes: `PreferencesStore`, `horlogeProvider` (existant), `authControllerProvider` (existant, lecture `aUnPin`).

- [ ] **Step 1: Tests échouants** : code/délai aller-retour persistés ; « jamais → jamais armé même après 1 h » ; « immediat + PIN pose → armé au froid » ; « utilisateur sans PIN (bootstrap) → non armé, la pose forcée prend le relais » ; « 5 min : 4 min 59 → pas armé, 5 min 01 → armé » ; « changerDelai persiste et re-arme selon la valeur ».
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implémenter** (domaine pur d'abord, contrôleurs après).
- [ ] **Step 4: Run** — PASS.
- [ ] **Step 5: Commit** « 6.3: domaine verrouillage (delais, armement, seam cycle de vie) ».

---

### Task 4: `deverrouiller()` au port 5.2 + seam biométrie

**Files:**
- Modify: `app/lib/domain/repositories/auth_repository.dart` (ajout `Future<Utilisateur> deverrouiller();`)
- Modify: `app/lib/data/repositories/auth_repository_impl.dart` (impl)
- Modify: `app/lib/presentation/auth_controller.dart` (méthode `deverrouiller()` qui recharge l'état comme `connexion`)
- Create: `app/lib/presentation/biometrie.dart` (seam)
- Modify: `app/pubspec.yaml` (local_auth déjà ajouté au spike — vérifier, et `android/app/src/main/AndroidManifest.xml` : `<uses-permission android:name="android.permission.USE_BIOMETRIC"/>`)
- Test: extensions de `app/test/data/auth_repository_test.dart` + `app/test/presentation/auth_controller_test.dart` + `app/test/presentation/biometrie_test.dart` (container)

**Interfaces:**
- Produces:
  - `AuthRepository.deverrouiller()` : relit l'id de session en stockage sécurisé (jamais effacé par le verrou — verrou ≠ logout) → `parId` ; session absente → `PinIncorrectError` (on ne déverrouille pas ce qui n'existe pas). N'écrit rien de nouveau.
  - `class Biomtrie` (seam) : `Future<bool> disponible()` ; `Future<bool> verifier(String raison)` — impl réelle sur `LocalAuthentication.canCheckBiometrics`/`isDeviceSupported`/`authenticate` ; `biometrieProvider = Provider<Biomtrie>` écrasable.
  - `prefererBiometrieProvider` (`Notifier<bool>`, préférence `cleBiometrie`, défaut false) : la biométrie n'est tentée que si l'utilisateur l'a activée et `disponible()`.
- Consumes: `SessionStockage`, `DepotUtilisateurs` (existants).

- [ ] **Step 1: Tests échouants** : « deverrouiller apres verrou : session toujours en stockage → meme utilisateur » ; « deverrouiller sans session (vrai logout) : erreur typée, pas de session fantome » ; « deverrouiller n\'ecrit aucun nouveau secret, le hash est intact » (inspection base) ; « biometrieProvider fake : disponible/verifier pilotables » ; « AuthController.deverrouiller met a jour l\'etat » (container).
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implémenter** ; l'impl réelle de `Biomtrie` n'est JAMAIS exercée sous widget test (toujours écrasée).
- [ ] **Step 4: Run** — PASS (suite auth complète inchangée à part les ajouts).
- [ ] **Step 5: Commit** « 6.3: deverrouiller (verrou != logout) + seam biometrie local_auth ».

---

### Task 5: Écran S27 (porte + réglages) et pose forcée au 1er lancement

**Files:**
- Create: `app/lib/presentation/verrou_page.dart`
- Modify: `app/lib/presentation/auth_controller.dart` (exposer `aUnPin`/première pose : l'état `AsyncData(u)` avec `u.aUnPin == false` ET aucun PIN dans la base = mode pose)
- Modify: `app/lib/core/textes/app_texts.dart` (bloc S27 : `verrouTitre`, `verrouSaisiePin`, `verrouPosePin`, `verrouConfirmerPin`, `verrouBiometrie`, `verrouChangerPin`, `verrouAncienPin`, `verrouNouveauPin`, `verrouDelai`, messages d'erreur…)
- Test: `app/test/presentation/verrou_s27_test.dart`

**Interfaces:**
- Consumes: `authControllerProvider.connexion()`, `deverrouiller()` (task 4), `depotUtilisateursProvider.creer/definirPin` (existant, pour la pose), `biometrieProvider`, `prefererBiometrieProvider`, `controleurVerrouProvider.lever()`.
- Produces: `VerrouPage({required VerrouMode mode})`, `enum VerrouMode { porte, reglages }` — mode `porte` : plein écran sans retour, déverrouille (PIN via `connexion`, biométrie si activée+disponible) puis `controleurVerrou.lever()` ; premier lancement sans PIN : formulaire de pose (PIN + confirmation, `Pin.saisi`), jamais de contournement. Mode `reglages` : pousser depuis S26 — « Changer le PIN » (ancien exigé → `definirPin`), activer/désactiver biométrie (grisée et ligne absente si `disponible()` false — résolu HORS chemin de peinture, en state, pour ne jamais pendre sous fake-async).

- [ ] **Step 1: Tests widget échouants** (fake `Biomtrie`, `sessionStockageProvider` simule) :
  - « premiere pose : pas de PIN en base → champs pose + confirmation, PIN valide pose et verrou leve ».
  - « confirmation differente → erreur, aucun PIN ecrit en base » (inspection).
  - « porte : mauvais PIN → message, aucune session ; bon PIN → session + leve ».
  - « biometrie activee et dispo (fake) → bouton biometrie, tap → deverrouille » ; « non dispo → aucune ligne biometrie ».
  - « changer PIN (mode reglages) : ancien incorrect refuse, correct → ancien hash remplace » (login avec nouveau PIN prouve).
  - « PIN 4-6 chiffres : 3 chiffres refuse » (regex Pin existante, message FR).
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implémenter** (pad de saisie : `TextField` chiffres suffit — pas de refonte du keypad existant hors périmètre).
- [ ] **Step 4: Run** — PASS.
- [ ] **Step 5: Commit** « 6.3: ecran S27 verrouillage (porte, pose forcee, reglages) ».

---

### Task 6: Garde AppShell + rattrapage A23 terminé avant S01 + cycle de vie

**Files:**
- Modify: `app/lib/presentation/app_shell.dart` (garde de session devant le contenu du shell)
- Modify: `app/lib/main.dart` (observateur de cycle de vie → `controleurVerrou.arremer()` sur pause/resume selon délai)
- Modify: `app/lib/presentation/ouverture_mois_controllers.dart` — `demarrageOuvertureProvider` EST déjà un `FutureProvider<void>` sur `openMonth()` (awaitable, `.future` utilisable) ; `verificationOuvertureProvider` est un déclencheur feu-et-oubli sur changement de session — ne pas le toucher
- Test: `app/test/presentation/verrou_garde_test.dart` (full-router)

**Interfaces:**
- Consumes: `controleurVerrouProvider`, `authControllerProvider`, `demarrageOuvertureProvider`, `VerrouPage(mode: porte)` (tasks 3–5).
- Produces: invariant testable — tant que `(session absente OU verrou armé)`, le body du shell est `VerrouPage(porte)` et AUCUN contenu de branche (accueil/familles/caisse) ni `demarrageOuvertureProvider` n'est actif ; la transition déverrouillage → contenu **attend la fin** du rattrapage avec un état transitoire `AppTexts.ouvertureEnCours` (« Ouverture des mois… »).

- [ ] **Step 1: Tests full-router échouants** (fake session/verrou, DB mémoire) :
  - « froid avec PIN pose : premier frame = S27, aucun texte d\'accueil visible ».
  - « apres deverrouillage : attente du rattrapage (etat transitoire visible) puis S01 ; au premier texte d\'accueil, le mois est ouvert en base » (test d\'ordre DoD : inspecter la base a la peinture).
  - « verrou non arme (jamais) : aucun verrou, S01 direct, reglage reste visible dans S26 » (ce dernier assert est en task 7 ; ici juste « pas de porte »).
  - « pause puis resume apres delai 1min (horloge injectee) → verrou rearme, la page courante disparait ».
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implémenter** : dans `AppShell.build`, avant le Scaffold courant : si verrouillé/session absente → `VerrouPage(porte)` (sans NavigationBar). L'observateur de cycle de vie vit dans un widget hôte au-dessus du shell (le shell peut ne pas être monté au froid — mais il L'EST, c'est la racine ; sinon le loger dans `CotisationApp`). Le watch de `demarrageOuvertureProvider` reste dans le shell : non monté = pas de rattrapage, c'est exactement l'invariant voulu ; pendant la transition, la page de porte attend `ref.read(demarrageOuvertureProvider.future)` avant `lever()` — l'état transitoire s'affiche dans la porte.
- [ ] **Step 4: Run** — PASS (attention : les tests full-router existants de 6.2 bootent sans PIN posé → mode pose ; mettre à jour leurs helpers en passant une session simulée déverrouillée dans le container, ne pas casser leur sens).
- [ ] **Step 5: Commit** « 6.3: garde de session dans la coque, rattrapage avant S01, cycle de vie ».

---

### Task 7: S26 Sécurité active (délai, PIN, biométrie, honnêteté)

**Files:**
- Modify: `app/lib/presentation/reglages_page.dart` (carte Sécurité : lignes actives)
- Modify: `app/lib/core/textes/app_texts.dart` (libellés délai, note `securiteNoteHonnete` : « Le verrou gêne l'accès ; il ne chiffre pas les données. » + mention réinstallation/restauration pour PIN oublié)
- Test: `app/test/presentation/reglages_s26_test.dart` (extensions)

**Interfaces:**
- Consumes: `controleurVerrouProvider` (délai), `VerrouPage(mode: reglages)` poussé par la ligne PIN, `biometrieProvider.disponible()` (hors chemin de peinture), `navigateurProvider`/`context.push`.
- Produits: la ligne Sécurité → `push('/verrouillage')` (mode réglages) ; segment délai (4 valeurs) persisté immédiatement ; note honnête visible.

- [ ] **Step 1: Tests échouants** : « segment delai : choisir 5min persiste cleDelaiVerrou » ; « delai jamais : le segment reste visible et selectionnable » (pas d'impasse) ; « ligne PIN → pousse VerrouPage reglages » ; « la note d\'honnete (pas de chiffrement) est visible » ; tests existants S26 inchangés (la carte n'est plus inerte : mettre à jour le seul test qui l'assertait telle quelle s'il existe).
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implémenter.**
- [ ] **Step 4: Run** — PASS + suite complète verte en arrière-plan + `flutter analyze` 0.
- [ ] **Step 5: Commit** « 6.3: S26 securite active (delai, acces reglages PIN, note honnete) ».

---

### Task 8: Traçabilité règle 31 (vérification) + APK + docs

**Files:**
- Modify: `task/6-3-audit-verrou.md` (cases DoD), `task/README.md` (journal + 18/21), `task/PLAN-6-3.md` (coché)
- Create: `task/PLAN-6-3.md` (le présent plan copié en fiche d'exécution, comme PLAN-6-2)

- [ ] **Step 1: Inventaire règle 31** : grep des UPDATE d'entités nommées dans `lib/domain/services` — chaque écriture directe a son `journaliser()` ; consigner le trou A11 (coordonnées) au journal, action reportée en 6.4 (NE PAS le corriger ici).
- [ ] **Step 2: Tests d'inventaire** : un test data « toute modification de nom famille/personne produit une ligne de journal » existe déjà (5.1/2.1) — le ré-exécuter, le citer dans la fiche.
- [ ] **Step 3: APK** : `$env:JAVA_HOME='C:\Program Files\Java\jdk-21.0.2'; flutter build apk --release --target-platform android-arm64` (arrière-plan ; vérifier la permission biométrie dans le manifeste si le plugin la réclame au build).
- [ ] **Step 4: Docs** : fiche 6-3 cochée (le DoD « lien S25 depuis Plus » prouvé par le test task 2), journal + avancement 18/21, commit docs avec hash du code, push.

---

## Self-review (après écriture)

1. **Couverture spec** : S25 liste/filtres/détail/auteur (tasks 1-2) ; S27 PIN+biométrie+délai+pose forcée (3-5) ; ordre A23 (6) ; S26 sécurité (7) ; règle 31 (8). Verrou ≠ logout (4). Aucune écriture de journal ajoutée — vérifié : aucun `journaliser()` nouveau n'est introduit.
2. **Cohérence des types** : `DelaiVerrou`/`controleurVerrouProvider` (3) consommés tels quels en 5-7 ; `VerrouMode` (5) consommé en 6-7 ; `JournalFiltre` (1) consommé en 2.
3. **Piège fake-async** : `biometrieProvider.disponible()` n'est JAMAIS attendue dans un build (résolu en state/controller) ; le garde attend `demarrageOuvertureProvider.future` — provider pur Drift, répond en fake-async (pas un plugin).
4. **Proportion** : les corps sont laissés à l'implémenteur ; seules les signatures, valeurs de spec et assertions sont figées.

