# Lot 6.6 — Réparation du processus de saisie : plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** faire facturer la réalité par le moteur (tarif couvrant toute la session, ouverture automatique sans silence, effet d'inscription au mois suivant) et rendre visible à l'écran tout ce qui attend (statuts de mois, familles hors session, cause de blocage).

**Architecture :** corrections en trois couches — moteur (`session_service`, `ouverture_mois_service`, `famille_service`), lectures drift réactives (familles hors session), et UI (accueil, S03, détail du mois, fiche famille). Aucune migration de schéma : tout tient sur v5.

**Tech Stack :** Flutter / Riverpod (Notifier/StreamProvider) / Drift (SQL réactif) / go_router / tests `flutter_test` + `fake_async`.

**Spec :** `docs/superpowers/specs/2026-12-26-reparation-processus-saisie-6-6-design.md` (décisions D0-D5, arbitrages utilisateur 26/12 — à lire avant toute tâche).

## Global Constraints

- Suite complète verte à chaque tâche ; base 618 tests, compteur **monotone** (aucun test supprimé, assertions jamais affaiblies — adaptations d'héritage justifiées une par une dans le rapport).
- `dart analyze lib test` → 0 warning/error (dossier `app/`).
- Toute écriture tracée (`JournalAudit`) **dans la même transaction** que son effet (règle 31).
- Les chiffres affichés viennent uniquement de lectures SQL ; loading → `SizedBox.shrink` dans les widgets testés.
- UI et messages en français, libellés dans `AppTexts` uniquement (jamais de chaîne en dur dans les pages).
- Pièges fake-async : semis dans le corps du test, `coqueDeverrouillee`/`coquePropre`, relectures via `tester.runAsync`, registrants hors commits.
- Pas de migration de schéma (v5), pas de nouvelle table.
- Commandes depuis `app/` : `flutter test <fichier>` (échelle 1), `flutter test` (suite), `dart analyze lib test`.
- Piège known : `StatutSessionMois` ne prend **que** `aVenir | ouvert` — « venu à terme » est un libellé dérivé, jamais persisté.

## Review Focus

1. **Session validée après coup** (validation en déc. 2026 d'une session juil. 2025 → juin 2026) : les 12 mois doivent s'ouvrir et facturer au tarif de la session, sinon la cause est nommée à l'accueil — cas réel de l'opérateur, silencieusement cassé aujourd'hui.
2. **Famille inscrite dans une session active au terme dépassé** : inscription possible (règle utilisateur 26/12 « active tant que non clôturée »), effet au 1ᵉʳ du mois suivant, première facture annoncée à l'écran.
3. **Famille inscrite dans une session clôturée** : refus typé avec message lisible mentionnant la reconduction — jamais un écran qui disparaît ou un mute.
4. **Mois sans aucun tarif sur la session** (corrompu/impossible après validation) : le mois reste `aVenir` et l'accueil affiche le mois + la cause ; plus jamais de `continue` silencieux.
5. **Versement avant ouverture de mois** (crédit) : le crédit se consomme seul à l'ouverture réelle (déclencheur b, non régressé) et l'accueil explique l'attente plutôt que se taire.

---

### Task 1 — Validation : le tarif couvre le 1ᵉʳ mois de la session (R9-a)

**Files:**
- Modify: `app/lib/domain/services/session_service.dart` (`_appliquerMontant`, chemin `validerSession`)
- Test: `app/test/domain/session_validation_bareme_66_test.dart` (créer)

**Interfaces:**
- Consumes : `BaremeRepository.actif(sessionId)`, `appliquantAu(sessionId, premier)`, `_baremes.maj(...)` ; `SessionRepository` existants.
- Produces : comportement public de `SessionService.validerSession` — après validation, `appliquantAu(sessionId, premierDuMois(session.dateDebut)) != null` toujours vrai.

- [ ] **Step 1 — Test rouge** `session_validation_bareme_66_test.dart` : brouillon 01/07/2025 → 30/06/2026 ; tarif inséré au **01/09/2025** (cas « saisi tard ») ; `validerSession(...)` ; puis `expect(await baremes.appliquantAu(id, DateTime(2025,7,1)), isNotNull)` et `expect(baremes.actif(id)!.dateDebut, DateTime(2025,7,1))`. Deuxième cas : tarif déjà au 01/07 inchangé (pas de recale inutile, `dateDebut` et `montant` identiques après validation).

- [ ] **Step 2 — Exécuter, vérifier l'échec** : `flutter test test/domain/session_validation_bareme_66_test.dart` → FAIL (juillet découvert).

- [ ] **Step 3 — Implémenter** dans `_appliquerMontant` (appelé par `validerSession` avec `premier = premierDuMois(dateDebut)` — ne pas toucher aux chemins brouillon `creerSession`/`modifierBrouillon`, D0bis) : après la logique existante, **garde de couverture** — si `appliquantAu(sessionId, premier) == null` et qu'une version existe, recaler la version **la plus ancienne** à `premier` (copyWith + `maj`, trace interne silencieuse comme le recale existant l.286-296 : ajustement de date à montant égal, pas de ligne d'audit).

- [ ] **Step 4 — Test vert** : `flutter test test/domain/session_validation_bareme_66_test.dart` → PASS.

- [ ] **Step 5 — Suite domaine + commit** : `flutter test test/domain` puis commit `fix(66-T1): validation garantit la couverture du 1er mois par le tarif`.

### Task 2 — Automate : ouverture garantie par le tarif de session, blocage nommé (R9-b/c, D3)

**Files:**
- Modify: `app/lib/domain/repositories/obligation_repository.dart:27` (`ResultatOuverture`)
- Modify: `app/lib/domain/services/ouverture_mois_service.dart:83,227` (`openMonth`, `_ouvrirMois`)
- Test: `app/test/domain/ouverture_mois_tarif_session_66_test.dart` (créer)

**Interfaces:**
- Consumes : `BaremeRepository.appliquantAu`, `BaremeRepository.actif` (déjà injecté : `_baremes`).
- Produces : `ResultatOuverture({required List<(int, DateTime)> moisOuverts, required List<ObligationCreee> obligations, List<DateTime> moisSansTarif = const []})` — `moisSansTarif` = 1ers de mois d'une session active que l'automate n'a pas pu ouvrir, chronologiques. Task 6 lit ce champ via le provider d'automate.

- [ ] **Step 1 — Test rouge** : (a) session **active** seedée en base validée « à l'ancienne » (tarif daté 01/12/2026, mois juillet-décembre 2025 `aVenir`) → `openMonth()` ouvre les 12 mois, obligations au **montant du tarif actif**, `moisOuverts.length == 12` ; (b) session active **sans aucun tarif** (corrompu) → 0 ouverture, `resultat.moisSansTarif` contient tous les 1ers échus ; (c) session **brouillon** avec mois échus → rien n'est ouvert (régression : le filtre `statut != active` l.210 est déjà là, on le pinnent).

- [ ] **Step 2 — Échec** : `flutter test test/domain/ouverture_mois_tarif_session_66_test.dart` → FAIL sur (a) (0 mois ouverts, skip silencieux l.83) et (b) (champ inexistant).

- [ ] **Step 3 — Implémenter** : étendre `ResultatOuverture` avec `moisSansTarif` (défaut `const []`) ; dans `openMonth`, remplacer le skip l.83 par `final bareme = await _baremes.appliquantAu(session.id!, mois.debut) ?? await _baremes.actif(session.id!); if (bareme == null) { moisSansTarif.add(mois.debut); continue; }` et passer `bareme` en paramètre de `_ouvrirMois` (supprimer la relecture interne l.227-228, garder `if (bareme == null) return const []` supprimé → signature `_ouvrirMois(int sessionId, SessionMois mois, DateTime maintenant, Bareme bareme)`).

- [ ] **Step 4 — Vert + héritage** : suite `flutter test test/domain` verte ; si un test hérité pinnaite le skip silencieux, l'adapter (il pinnaite le silence combattu par R9-c — le justifier dans le rapport).

- [ ] **Step 5 — Commit** `fix(66-T2): le mois s'ouvre au tarif de session; le blocage tarif est rapporte, pas avale`.

### Task 3 — Inscription : effet au mois suivant, refus si clôturée, aperçu règle 7 (R5, D1/D1bis/D1quater)

**Files:**
- Modify: `app/lib/domain/services/famille_service.dart:356-366` (`_inscrire`) et `inscrireFamilleDansSession:124`
- Modify: `app/lib/domain/errors.dart` (nouvelle erreur)
- Modify: `app/lib/presentation/pages/famille_form_page.dart:58,125-131` (aperçu S03)
- Modify: `app/lib/core/textes/app_texts.dart`
- Test: `app/test/domain/inscription_effet_66_test.dart` (créer) + adaptations dans `app/test/domain/famille_service_test.dart`

**Interfaces:**
- Consumes : `moisSuivant` / `premierDuMois` (`date_effects.dart`) ; `echeancierProvider(sessionId)` (sessions_controllers) pour l'aperçu ; helper `MembershipService.premierMoisNonOuvert(mois)` pour la règle 7.
- Produces : `class SessionTermineeError implements Exception { final String message; }` dans `errors.dart` (message : « La session {libellé} est clôturée — inscrivez la famille lors de la reconduction. ») ; effet d'inscription `debutEffet = moisSuivant(premierDuMois(dateDebut))` pour **tous** les chemins (`creerFamille`, `inscrireFamilleDansSession`).

- [ ] **Step 1 — Test rouge** : (a) session active 2025-2026, « aujourd'hui » = 26/12/2026 → `creerFamille(...)` → `adhesion.debutEffet == 2027-01-01` (et **plus** `2026-12-01`) ; (b) entrée datée au **1ᵉʳ du mois** (15 saisi le 01/11) → effet `2026-12-01` (toujours mois suivant) ; (c) `inscrireFamilleDansSession` sur session **clôturée** → `throwsA(isA<SessionTermineeError>())` ; (d) session active au terme dépassé → **autorisée** (arbitrage 26/12).

- [ ] **Step 2 — Échec** : `flutter test test/domain/inscription_effet_66_test.dart` → FAIL (a) et (c).

- [ ] **Step 3 — Implémenter** : `_inscrire` → `debutEffet: moisSuivant(premierDuMois(dateDebut))` ; `inscrireFamilleDansSession` charge la session et lève `SessionTermineeError` si `statut == cloturee` (le garde de `creerFamille` est déjà implicitement actif — vérifier et compléter) ; adapter les tests hérités de `famille_service_test.dart` qui attendaient le mois courant (liste exacte dans le rapport de tâche — mauvaise règle portée par l'héritage).

- [ ] **Step 4 — Aperçu S03** : dans `famille_form_page`, remplacer `effet = moisSuivant(horloge())` par la règle 7 : `max(moisSuivant(aujourd'hui), premier mois aVenir de echeancierProvider(session))` (si liste vide/chargement, rester sur `moisSuivant`) ; nouvelle ligne d'aperçu « Première facture : {mois} » via `AppTexts.premiereFactureLe(mois)` ; garder le tarif du mois d'effet (lecture `tarifAppliqueAu` de 6.5 si disponible, sinon tarif courant — ne pas inventer de nouvelle lecture).

- [ ] **Step 5 — Widget test S03** (dans le même fichier de test présentation existant de la 6.4 ou nouveau `app/test/presentation/famille_form_apercu_66_test.dart`) : session 2025 active, horloge déc. 2026 → l'écran affiche « Première facture : janvier 2027 » après saisie nom + 1 membre.

- [ ] **Step 6 — Suite complète + commit** `fix(66-T3): effet d'inscription au 1er du mois suivant; refus si session cloturee; apercu regle 7`.

### Task 4 — Familles toujours visibles + feuille « Inscrire à la session » (R2/R6)

**Files:**
- Modify: `app/lib/data/repositories/famille_repository_impl.dart` + contrat `famille_repository.dart` (lecture `watchFamillesHorsSession`)
- Modify: `app/lib/domain/services/famille_service.dart` (méthode passe-plat)
- Modify: `app/lib/presentation/familles_controllers.dart` (`famillesHorsSessionProvider`)
- Modify: `app/lib/presentation/pages/familles_page.dart` (chip + section)
- Modify: `app/lib/presentation/pages/famille_detail_page.dart` (menu ⋯ + bottom sheet patron 6.5)
- Modify: `app/lib/core/textes/app_texts.dart`
- Test: `app/test/presentation/familles_hors_session_66_test.dart` (créer)

**Interfaces:**
- Consumes : `inscrireFamilleDansSession(familleId:, sessionId:, dateDebut:)` (Task 3 : effet mois suivant, refus clôturée) ; `sessionCouranteProvider` ; patron bottom sheet de 6.5 (`showModalBottomSheet` + clés de test).
- Produces : `Stream<List<Famille>> watchFamillesHorsSession()` — familles `statut == active` **sans** adhesion cotisation `fin_effet IS NULL` (SQL LEFT JOIN, pas de N+1) ; `famillesHorsSessionProvider` (StreamProvider, ne filtre pas sur la session) ; clés `chip-familles-hors-session`, `liste-familles-hors-session`, `feuille-inscrire-session`, `bouton-inscrire-confirmer`.

- [ ] **Step 1 — Test rouge (widget)** : semer 2 familles dont 1 inscrite session active ; écran Familles → la famille inscrite est dans la liste principale, puce « Hors session (1) » visible, tap sur la puce → la famille hors session apparaît avec le libellé d'état. Deuxième cas : depuis la fiche de la famille hors session, menu ⋯ → « Inscrire à la session » → feuille → confirmer → relecture (`tester.runAsync`) : la famille est dans la liste de la session, adhesion `debutEffet` = mois suivant (règle Task 3).

- [ ] **Step 2 — Échec** : FAIL (provider/existence inexistants).

- [ ] **Step 3 — Implémentation data** : lecture drift `SELECT f.* FROM familles f LEFT JOIN adhesion_cotisations a ON a.famille_id = f.id AND a.fin_effet IS NULL WHERE f.statut = 'active' AND a.id IS NULL` (mêmes noms de tables que `famille_repository_impl.dart` existant) ; remonter au service (`watchFamillesHorsSession()` — sans paramètre de session : c'est un état global).

- [ ] **Step 4 — Implémentation UI** : `famillesHorsSessionProvider` ; dans `familles_page`, compteur dans l'en-tête de la section « Hors session (n) » **affiché seulement si non vide** (jamais de compteur muet) ; bottom sheet d'inscription : session cible = active (libellé + dates affichés), effet annoncé (« Première facture : {mois} », même calcul Task 3), garde « déjà inscrite » (OverlapError → message), succès → SnackBar + invalidateur `famillesSessionProvider`. Sur une session clôturée (aucune active) : la feuille explique (D2) et l'action reste « créer hors session » (D36, inchangé).

- [ ] **Step 5 — Vert + suite + commit** `feat(66-T4): familles hors session visibles + feuille inscrire a la session`.

### Task 5 — « Encaisser » sur le détail du mois (R3, D4ter)

**Files:**
- Modify: `app/lib/presentation/pages/ouvrir_mois_page.dart` (`MoisDetailPage`, l.64+)
- Modify: `app/lib/core/textes/app_texts.dart`
- Test: `app/test/presentation/mois_detail_encaisser_66_test.dart` (créer)

**Interfaces:**
- Consumes : `obligationsDuMoisProvider(sessionMoisId)` → `List<ObligationFamille>` (`familleId`, `familleNom`, `detail.obligation.statut/montantDue/montantPaye`) ; route existante `'/versement/nouveau?familleId='` (params parsés `routes.dart:232-241`).
- Produces : action d'en-tête `Key('bouton-encaisser-mois')` ouvrant la feuille `Key('feuille-encaisser-mois')` listant les familles qui doivent ce mois (`statut != solde && statut != annulee`, tri montant dû décroissant), chaque ligne = `Key('encaisser-famille-<familleId>')` → `push('/versement/nouveau?familleId=...')`.

- [ ] **Step 1 — Test rouge** : mois ouvert avec 2 obligations (une soldée, une partielle) ; ouvrir `MoisDetailPage` → tap `bouton-encaisser-mois` → la feuille liste **une seule** famille (la partielle) avec son nom et son reste dû ; tap sur la ligne → route versement ouverte avec la famille pré-choisie (vérifier via un `GoRouter` de test ou le widget `VersementPage` rendu avec `_familleId`).

- [ ] **Step 2 — Échec** puis **Step 3 — Implémentation** : `AppBar.actions` sur `MoisDetailPage` ; feuille = `showModalBottomSheet` consommant `obligationsDuMoisProvider(sessionMoisId)` (déjà stream : la feuille se rafraîchit seule après encaissement) ; libellés dans `AppTexts` (« Encaisser », « Familles qui doivent {mois} », « Tout est encaissé pour {mois} » quand liste vide).

- [ ] **Step 4 — Vert + suite + commit** `feat(66-T5): bouton Encaisser sur le detail du mois, liste des familles redevables`.

### Task 6 — Accueil parlant : statuts de mois, cause du blocage, fin du silence (R4/R8, D0ter, D1ter)

**Files:**
- Modify: `app/lib/presentation/pages/accueil_page.dart` (bloc « Mois ouverts » l.350+, bloc `_MoisEnCours` l.104+)
- Modify: `app/lib/presentation/ui_mapper.dart` (helper statut dérivé)
- Modify: `app/lib/presentation/ouverture_mois_controllers.dart` (exposer `moisSansTarif` du dernier `openMonth`)
- Modify: `app/lib/presentation/pages/ouvrir_mois_page.dart` (`OuvrirMoisCard`)
- Modify: `app/lib/core/textes/app_texts.dart`
- Test: `app/test/presentation/accueil_statuts_mois_66_test.dart` (créer)

**Interfaces:**
- Consumes : `echeancierProvider(sessionId)` ; `ResultatOuverture.moisSansTarif` (Task 2) ; route `'/mois/:id'`.
- Produces : `String statutMoisLabel(SessionMois mois, DateTime maintenant)` dans `ui_mapper.dart` → « Ouvert » / « À venir » / « Venu à terme » (dérivé : `aVenir` dont `debut` < maintenant) ; `moisSansTarifProvider` (dernier résultat d'automate en mémoire, liste vide par défaut) ; clés `statut-mois-<id>`, `ligne-mois-bloque`, `message-aucun-mois-ouvert`.

- [ ] **Step 1 — Test rouge** : (a) accueil avec mois ouverts + mois `aVenir` passés → chaque ligne de la liste des mois porte son libellé de statut et un tap mène au détail (route poussée) ; (b) mois `aVenir` sans aucun tarif (via Task 2 en base corrompue simulée) → la carte « Ce qui attend » nomme le mois et la cause (« aucun tarif ne couvre {mois} ») ; (c) aucune ouverture possible et aucun mois ouvert → le bloc « Mois en cours » affiche `message-aucun-mois-ouvert` au lieu de disparaître.

- [ ] **Step 2 — Échec** puis **Step 3 — Implémentation** : libellé dérivé via `statutMoisLabel` (jamais de nouveau statut persisté) ; `OuvrirMoisCard` : quand le provider `moisSansTarif` est non vide, afficher « {mois} attend son ouverture — aucun tarif ne couvre ce mois » + lien vers le tarif de la session (route existante S22) ; `_MoisEnCours` : `t == null || t.du.isZero` → Card message explicite (avec la cause si `moisSansTarif` non vide) au lieu de `SizedBox.shrink()` **uniquement quand une session active existe** (sinon écran d'appel existant inchangé).

- [ ] **Step 4 — Vert + suite complète + `dart analyze lib test` = 0 + commit** `feat(66-T6):accueil dit les statuts de mois, la cause du blocage, fin du silence`.

### Task 7 — Scénario terrain complet + version + APK

**Files:**
- Test: `app/test/domain/recomposition_terrain_66_test.dart` (créer)
- Modify: `app/pubspec.yaml` (version `1.5.0+6`)

**Interfaces:**
- Consumes : tout ce précède. Ne produit rien pour autrui.

- [ ] **Step 1 — Test rouge scénario opérateur** (horloge figée 27/12/2026) : créer brouillon session 01/07/2025 → 30/06/2026 ; tarif 5 000 Ar saisi le 20/12/2026 ; valider → `openMonth()` ouvre **12 mois** (rattrapage) et facture la famille inscrite (effet ≤ juillet) ; créer une famille « aujourd'hui » → inscrite, effet janvier 2027, non facturée avant ; versement famille 1 daté août 2025 → FIFO impute juillet-août ; crédit résiduel consommé à l'ouverture d'un mois ultérieur (déclencheur b non régressé).

- [ ] **Step 2 — Si rouge, corriger la cause (jamais le test) ; si vert immédiatement, le garder comme pin de non-régression** (le scénario est le contrat de non-régression des retours R1/R9/R5 du terrain).

- [ ] **Step 3 — Suite complète** `flutter test` (≥ 618 + nouveaux, tous verts) + `dart analyze lib test` = 0.

- [ ] **Step 4 — Version** `1.5.0+6` dans `app/pubspec.yaml` ; **APK** : `$env:JAVA_HOME='C:\Program Files\Java\jdk-21.0.2'; flutter build apk --release --target-platform android-arm64` ; renommer en `app\build\app-release-1.5.0.apk` ; livrer chemin + taille ; rappeler : désinstaller l'ancienne app **uniquement si** conflit de signature, sinon mise à jour directe (paquet `com.cotisation.cotisation`, données conservées).

- [ ] **Step 5 — Docs + commit final** : mettre à jour `RETOURS.md` (chaque R marqué « traité en 6.6 » avec le commit) et `task/README.md` (journal, ligne 📦 APK 1.5.0) ; commit `chore(66): version 1.5.0+6, APK, retours clos`.

---

## Self-Review (contrôleur)

1. **Couverture spec** : R9-a→T1 ; R9-b/c + D3→T2 ; R5/D1/D1bis/D1quater→T3 ; R2/R6/D4bis→T4 ; R3/D4ter→T5 ; R4/R8/D1ter/D0ter/D2/D5→T6 (+ D5 : aucune tâche ne réintroduit de commande manuelle — vérifié par T6 « ne pas ajouter ») ; R1/R7→T2+T6 (ouverture automatique + parole à l'écran) ; R0 hors lot. D0 (garde S22) : **déjà en place** (`_valuerDansLaSession`, `bareme_service.dart:46` refuse toute date hors bornes de session — vérifié 27/12) ; T1 n'a rien à ajouter, juste ne pas le casser ; Test de pin inclus dans T1 step 1 (brouillon/refus hors bornes est déjà pinné par la 6.4 — héritage à citer au rapport).
2. **Cohérence des types** : `moisSansTarif: List<DateTime>` (T2) consommé par `moisSansTarifProvider` (T6) ; `SessionTermineeError` (T3) consommé par la feuille T4 ; `obligationsDuMoisProvider` inchangé (T5) ; clés de test citées une fois, réutilisées telles quelles.
3 **Proportion** : 7 tâches, 1 scénario E2E final ; chaque tâche tient son cycle RED→vert→commit.
