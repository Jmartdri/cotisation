# Pilotage sessions & personnes S20–S24 + règle 31 (6.4) — Plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** finir le pilotage de la session à l'écran (S20 cartes + clôture A22, S22 changer le tarif, S23 assistant de reconduction complet), la vie des personnes (S24 coordonnées + fiche), et honorer la règle 31 : chaque écriture du domaine laisse une ligne d'audit.

**Architecture :** migration Drift v5 (colonne `personnes.coordonnees`) testée sur fichier posé ; élargissement de `ObjetAudit` (stockage texte, pas de migration de la table journal) ; écritures auditées dans les SERVICES (jamais la présentation) ; refonte de `/plus/sessions` en cartes + feuille S22 + stepper S23 sur les moteurs existants (`session_service`, `bareme_service`, `reconduction_service`) ; un widget partagé nouveau (`MonthStrip`, `ImpactPreview`, `ConfirmSheet`) posé au premier usage et réutilisé en 6.5.

**Tech Stack :** Flutter, Riverpod, Drift (SQLite, `schemaVersion` 4 → 5), go_router. Tests : `flutter_test`, `drift/native` mémoire + **fichier temporaire posé pour la migration**, coque de `test/presentation/coque_test_helper.dart`.

**Spec :** `README_UI.md` §S20-S24 + fiche `task/6-4-sessions-personnes.md` (l'ARB malgache en est retiré — décision partenaire 22/12).

## Global Constraints

- Toute écriture tracée passe par `journaliser()` au niveau service avec objet typé, résumé « champ : avant → après » et auteur = session courante (pattern `famille_service`/`membership_service`, tâches 5.1/5.2).
- Clôture = **acte manuel** (A22/D35) : jamais déclenchée par la date ; le bouton n'existe que sur session `active`.
- Un changement de tarif ne touche **aucun** mois ouvert : la feuille S22 ne propose que des mois `àVenir`.
- Brouillon de reconduction : chaque coche/décoche est persistée immédiatement (le moteur rejoue); quitter ne perd rien.
- Migration v5 : test sur **fichier SQLite posé** (créer la base v4 par la voie normale, la refermer, la rouvrir avec la classe v5, vérifier colonne + données intactes) — précédent incident de migration sur l'appareil du partenaire.
- Chaînes via `AppTexts` (français), montants via `AppFormats.montant` ; `AsyncValue.when` partout ; `dart analyze lib test` 0.
- Pièges fake-async hérités (6.3/6.1) : semis dans le corps du test, boot `coqueDeverrouillee`, fin `coquePropre`, aucune pré-résolution avant `pumpWidget` pour les tests de rendu initial ; les fichiers `generated_plugin_registrant*` restent hors commits.
- Version : pas de bump dans les tâches ; bump 1.3.0+4 au commit docs final.

## Review Focus

- **Migration v5 sur données réelles** : une base v4 avec personnes/familles/versements doit s'ouvrir en v5 sans perte ni collision (le scénario de l'incident du téléphone) — test T1.
- **Clôture manuelle** : faire passer l'horloge au-delà de `date_fin` ne clôture rien (assertion d'absence de régression D35 à l'écran : aucun bouton/effet automatique) ; après clôture, la session devient lecture seule — test T4.
- **Coche/décoche idempotente** : cocher puis décocher une famille en brouillon ne laisse **aucune** adhésion `planifiée` orpheline (la nouvelle API d'annulation doit être prouvée, y compris audit) — test T6.
- **Tarif hors mois ouverts** : la liste « à partir de » de S22 est vide d'mois ouverts même si l'horloge les traverse pendant la session ouverte — test T5 ; le moteur ne réécrit pas les obligations existantes (déjà prouvé au moteur 1.2, l'écran ne doit pas proposer le contraire).
- **Audit complet** : chaque opération d'écriture de 6.4 produit SA ligne (session, barème, clôture, reconduction, coordonnées) — un test par opération, lu par le port de lecture de la 6.3 ; rien de ce que S25 filtre comme « Session » ne vient d'une autre source.

---

### Task 1 — Migration v5 `personnes.coordonnees` + port + audit S24 (domaine)

**Files:**
- Modify: `app/lib/data/datasources/database.dart` (`schemaVersion` 5, colonne `coordonnees` sur `Personnes`, `onUpgrade` v4→v5 `ALTER TABLE … ADD COLUMN coordonnees TEXT`), `app/lib/domain/models/personne.dart`, `app/lib/domain/repositories/famille_repository.dart`, `app/lib/data/repositories/famille_repository_impl.dart`, `app/lib/domain/services/famille_service.dart`
- Test: `app/test/data/migration_v5_test.dart` (créé), extensions dans `app/test/data/famille_repository_test.dart` et `app/test/domain/famille_service_test.dart`

**Interfaces:**
- Consumes : helper de semis `famille_repository_impl` existant ; `journaliser()` (pattern renommage personne, règle 31) ; `LigneAudit` (objet `personne`, résumé « coordonnées : avant → après », avant/après).
- Produit : `Personne.coordonnees` (`String?`) ; `FamilleRepository.majCoordonnees(int personneId, String? coordonnees)` ; `FamilleService.modifierCoordonnees(int personneId, String? coordonnees)` (gère le tracé : ligne d'audit avant/après, motif optionnel ; no-op silencieux si identique) ; `Stream`/`Future` lecture `adhesionsSuccessivesDePersonne(int personneId)` → `List<AdhesionFamille>` triées (toutes, y compris closes) exposée par le repository pour la fiche S24.

- [ ] **Step 1 — Test migration rouge** : `migration_v5_test.dart` — créer une base **v4** (construire `AppDatabase` avec `schemaVersion` forçable via un constructeur de test dédié OU ouvrir le fichier avec la base courante après avoir simulé le downgrade par `PRAGMA user_version = 4` ; trancher selon ce que `drift` permet proprement ici et l'écrire dans le rapport), y insérer personne + famille + un versement, `close()`, réouvrir avec la base v5 courante, assert : colonne présente (`SELECT coordonnees FROM personnes` renvoie NULL), données intactes, `user_version == 5`.
- [ ] **Step 2 — Implémenter** colonne + `onUpgrade`. Run : migration + suite `test/data` vertes.
- [ ] **Step 3 — Tests rouges port + service** : `majCoordonnees` écrit et relit ; `modifierCoordonnees` (a) écrit + (b) journalise une ligne objet personne « coordonnées : Rakoto → 03xx » avec auteur, (c) value inchangée → aucune ligne d'audit, (d) lecture `adhesionsSuccessivesDePersonne` renvoie les périodes triées incluant les adhésions closes avec motif.
- [ ] **Step 4 — Implémentation** ; suite data+domaine verte ; analyze 0.
- [ ] **Step 5 — Commit** : `git add app/lib app/test; git commit -m "6.4: migration v5 coordonnees personnes + port + audit regle 31"`

---

### Task 2 — S24 Personnes (écran)

**Files:**
- Create: `app/lib/presentation/pages/personne_detail_page.dart`, `app/test/presentation/personnes_s24_test.dart`
- Modify: `app/lib/presentation/pages/annuaire_page.dart` (tap → fiche), `app/lib/presentation/routes.dart` (route `/plus/personnes/:id`), `app/lib/core/textes/app_texts.dart`, controllers dans `app/lib/presentation/familles_controllers.dart` ou fichier `personnes_controllers.dart` (au choix de l'implémenteur, le nommer dans le rapport)

**Interfaces:**
- Consumes : T1 (`modifierCoordonnees`, `adhesionsSuccessivesDePersonne`) ; `recherchePersonnesProvider` (existant) ; lecture famille-courante d'une personne (existe — vérifier le nom exact dans `familles_controllers.dart`/repository ; sinon ajouter `familleActuelleDePersonne(int)` au repository en T1 si trouvé manquant).
- Produit : route `/plus/personnes/:id` ; clés `feuille-coordonnees`, `champ-coordonnees`, `liste-adhesions-successives`, `sans-famille`.

- [ ] **Step 1 — Tests rouges** (`personnes_s24_test.dart`) : 1) liste → tap une personne → fiche avec nom, famille actuelle, adhésions successives avec périodes et motif de départ (semis : 2 familles successives) ; 2) personne sans famille → « sans famille » visible ; 3) édition coordonnées : tap la ligne → feuille (`feuille-coordonnees`) → saisie → enregistrer → fiche mise à jour SANS reboot + une ligne d'audit « coordonnées : … → … » lisible par le port `JournalAuditRepository` de la 6.3 ; 4) aucune action « supprimer » nulle part dans la fiche.
- [ ] **Step 2 — Implémentation** ; cible verte ; analyze 0.
- [ ] **Step 3 — Commit** : `git commit -am "6.4: S24 fiche personne (coordonnees tracees, familles successives)"`

---

### Task 3 — Règle 31 : étendre l'audit à toutes les écritures restantes

**Files:**
- Modify: `app/lib/domain/values/ligne_audit.dart` (enum `ObjetAudit` + `session`, `bareme`, `mois`, `versement`, `decaissement` — stockage texte, mapping `deLibelle` complété, aucun changement de table), `app/lib/domain/services/session_service.dart`, `bareme_service.dart`, `ouverture_mois_service.dart`, `versement_service.dart`, `decaissement_service.dart`, `adjustment_service.dart`, `contre_passation_service.dart`, `reconduction_service.dart`, `membership_service.dart` (toutes les écritures **non encore tracées**), + `app/lib/presentation/audit_page.dart` si la liste des filtres objet est énumérée ailleurs que l'enum.
- Test : un fichier par service touché dans `app/test/domain/` (extensions des fichiers existants).

**Interfaces:**
- Consumes : `journaliser()` (repository famille ou port dédié — suivre le pattern existant) ; auteur = session de travail (helper des services qui tracent déjà).
- Produit : chaque opération de la liste ci-dessous écrit EXACTEMENT une ligne d'audit typée. L'enum élargi alimente le filtre S25 (mettre à jour les libellés du filtre).

**Opérations à tracer (inventaire 6.3, ~34 écritures, regroupées par opération) :**
- session : `creerSession`, `modifierBrouillon`, `validerSession`, `supprimerBrouillon`, `cloturerSession`
- barème : `definirBaremeBrouillon`, `changerMontant`
- mois : ouverture de mois (`ouverture_mois_service`, y compris rattrapage — une ligne par mois ouvert, résumé « mois de mars ouvert : N cotisations »)
- finance : versement validé, contre-passation, écriture caisse, décaissement, remboursement (A12), régularisation (`regulariser`), correction d'obligation
- reconduction : `reconduireFamille`/`reconduireEnBloc`, `activerAdhesionsPlanifiees`, annulation de coche (T6 ajoutera la sienne — lui réserver la place, ne pas tracer ce qui n'existe pas encore)
- résumé « champ : avant → après » quand typé, sinon résumé d'événement lisible (« Session 2026 validée », « Tarif 10 → 12 Ar à partir de mai »).

- [ ] **Step 1 — Tests rouges** : dans chaque fichier de test de service, après l'opération, lire le journal via le port et assert la ligne (objet, résumé contenant les valeurs, auteur non nul). Échec attendu : aucune ligne.
- [ ] **Step 2 — Implémentation** (brancher `journaliser()` dans chaque service, transaction conservée : l'audit est écrit dans la MÊME transaction que l'écriture).
- [ ] **Step 3 — S25** : les nouveaux objets apparaissent dans le filtre objet de `audit_page.dart` (assert widget test : le filtre propose « Session » et une ligne de session créée est visible filtrée).
- [ ] **Step 4 — Suite complète + analyze 0** ; commit : `git commit -am "6.4: regle 31 - audit de toutes les ecritures restantes (sessions, baremes, mois, finance)"`

---

### Task 4 — S20 Sessions et tarif (refonte `/plus/sessions`)

**Files:**
- Modify: `app/lib/presentation/pages/sessions_list_page.dart` (refondu en cartes), `app/lib/presentation/sessions_controllers.dart` (ajouter les providers de lecture), `app/lib/core/widgets/month_strip.dart` (créé, partagé), `app_texts.dart`
- Test: `app/test/presentation/sessions_s20_test.dart`

**Interfaces:**
- Consumes : `sessionsProvider`/`sessionCouranteProvider`/`echeancierProvider`/`historiqueBaremeProvider`/`baremeCourantProvider` (existants) ; `sessionServiceProvider.cloturerSession` ; lecture « familles inscrites » et « dû mensuel total » de la session active → nouvelles lectures drift dans `database.dart` : `watchEffectifInscrit(sessionId)` (COUNT adhésions de cotisation actives) et `watchDuMensuel(sessionId)` (effectif × barème en vigueur, SQL, même forme que `du_apres` de `watchChangementsAu1erProchain` — factoriser si naturel) ; `watchFamillesReconduites(sessionBrouillonId)` (reconduites / actives de la session précédente, carte brouillon).
- Produit : clés `carte-session-active`, `carte-tarif`, `carte-brouillon-reconduction`, `bouton-cloturer`, `month-strip` ; widget `MonthStrip(mois: List<SessionMois>)` publie (clé + rendu ouvert/à venir) pour la 6.5.

- [ ] **Step 1 — Tests rouges** : 1) session active → carte avec libellé/période/MonthStrip (mois ouverts vs à venir distingués visuellement — assertion sur le widget MonthStrip rendu, 2 ouverts + 1 à venir au semis), familles inscrites et dû mensuel = valeurs du semis ; 2) carte tarif « {montant} depuis {mois} » + historique dépliable (2 versions semées → 2 lignes après tap) + bouton « Changer le tarif » (existe S22 → route/feuille poussée, contenu testé T5) ; 3) brouillon de reconduction semé → `carte-brouillon-reconduction` « Session 2027 · 2 / 3 familles reconduites » + bouton Continuer → `/plus/reconduction` ; 4) `bouton-cloturer` absent sur brouillon et clôturée, présent sur active ; tap → `ConfirmSheet` récap (mois ouverts / arriérés / crédits — valeurs du semis) → confirmer → statut clôturée + la liste clôturée est en lecture seule (plus d'actions) ; 5) horloge avancée au-delà de `dateFin` + pump → toujours `active`, pas de popup de clôture (D35).
- [ ] **Step 2 — Implémentation** ; cible verte ; suite + analyze.
- [ ] **Step 3 — Commit** : `git commit -am "6.4: S20 cartes session/tarif/brouillon + cloture manuelle A22 avec recap"`

---

### Task 5 — S22 Changer le tarif (feuille)

**Files:**
- Create: `app/lib/presentation/tarif_feuille.dart`, `app/lib/core/widgets/impact_preview.dart`, `app/test/presentation/tarif_s22_test.dart`
- Modify: `app/lib/presentation/sessions_controllers.dart` (provider des mois **non ouverts**), `app_texts.dart`

**Interfaces:**
- Consumes : `baremeService.changerMontant(sessionId, montant, dateDebut)` (existant — vérifier la signature exacte) ; `echeancierProvider` ; `MoneyKeypad` (existant) ; `baremeService.baremeActif`.
- Produit : `ouvrirFeuilleTarif(context, ref, sessionId)` (pousse la feuille) ; `ImpactPreview(lignes: [...])` widget réutilisable (carte grise, liste de lignes « effet le… », clé `impact-preview`) ; clés `feuille-tarif`, `liste-mois-cible`, `bouton-appliquer`.

- [ ] **Step 1 — Tests rouges** : 1) la liste « à partir de » ne contient QUE les mois `àVenir` (semis : 2 ouverts + 3 à venir → 3 choix, premier présélectionné) ; 2) `ImpactPreview` affiche « Tarif 10 → 12 Ar à partir de mai : +2 Ar × N membres = +M Ar par mois » avec les valeurs du semis (le calcul « +2 × N » est rendu depuis `watchEffectifInscrit` + ancien/nouveau montants — arithmétique d'aperçu autorisée, elle ne touche aucune dette) ; 3) mention fixe « Les mois déjà ouverts ne sont pas modifiés. » visible ; 4) tap Appliquer → `changerMontant` appelé (nouveau barème en vigueur à la date choisie, vérifié par relecture `baremeAppliqueAu`) + snack de résultat reprenant le résultat (« Tarif appliqué à partir de mai ») + **aucune obligation de mois ouvert modifiée** (assertion de non-régression : montants des obligations du mois ouvert identiques avant/après).
- [ ] **Step 2 — Implémentation** ; commit : `git commit -am "6.4: S22 feuille changer-le-tarif avec ImpactPreview"`

---

### Task 6 — S23 Assistant de reconduction (stepper + déchoir + récap)

**Files:**
- Modify: `app/lib/domain/repositories/reconduction_repository.dart` + impl + `reconduction_service.dart` (annulation de coche), `app/lib/presentation/pages/reconduction_page.dart` (stepper), controllers associés
- Test: `app/test/domain/reconduction_service_test.dart` (extension), `app/test/presentation/reconduction_s23_test.dart` (créé ou refondu)

**Interfaces:**
- Consumes : `reconduireFamille`, `watchFamillesActives(sessionPrecedenteId)`, `activerAdhesionsPlanifiees`, `sessionService.validerSession` ; soldes familles (arriérés/crédit par famille : `watchRetardsFamilles` + `watchSoldesFamilles`, existants) ; `AdhesionCotisation` statut `planifiee`.
- Produit : `ReconductionService.annulerReconduction(int familleId, int sessionId)` — supprime l'adhésion `planifiee` de cette famille pour cette session (erreur typée si elle n'est pas planifiée ; JAMAIS sur une adhésion active) + ligne d'audit (objet adhésion/session, « Famille X retirée de la reconduction ») ; exposée au provider pour l'écran.

- [ ] **Step 1 — Test service rouge** : cocher (reconduireFamille) puis `annulerReconduction` → plus aucune adhésion planifiée pour la famille ; annuler deux fois → erreur typée la seconde ; annuler sur adhésion active → refus + aucune suppression ; lignes d'audit des deux gestes.
- [ ] **Step 2 — Implémentation service** (repository `supprimerPlanifiee` + service + audit) ; cible verte.
- [ ] **Step 3 — Tests écran rouges** : 1) stepper ① Session ② Familles ③ Récap navigable ; ② liste des familles actives de la session précédente (sorties absentes — semer une sortie), coche → ligne d'audit + persistance : quitter la page (`go /accueil`) et revenir → la coche est restée ; décoche → la planifiée a disparu (relecture) ; « Tout cocher »/« Tout décocher » ; repères « arriérés » / « crédit » rendus par famille ; « Modifier » → feuille membres (cases, « + Ajouter ») : ajouter un membre au brouillon = adhésion famille planifiée ? — **tranché** : la feuille membres du brouillon manipule les adhésions FAMILLE (`adhesion_familles`) avec effet au 1ᵉʳ de la nouvelle session via `membership_service` existant si le moteur l'accepte en futur, sinon désactiver l'ajout avec explication, et le consigner dans le rapport ; ③ récap : familles, effectif total, dû mensuel estimé (effectif × tarif), crédits/arriérés reportés (valeurs du semis) ; « Valider la session » → `ConfirmSheet` « Les dates seront figées… » → valider → session `active` + adhésions `planifiée` effectives au 1ᵉʳ mois (DoD fiche : parcours complet en widget test).
- [ ] **Step 4 — Implémentation écran** ; suite complète + analyze ; commit : `git commit -am "6.4: S23 stepper de reconduction avec decoche persistante et recap"`

---

### Task 7 — Polissage transverse + docs

**Files:**
- Modify: `famille_form_page.dart` (S03), feuilles membres S09/S10, `famille_detail/resilier` S12 (trouvé sous le nom réel — chercher la feuille de résiliation), + montants partout (`AmountText`/`AppButton`), docs (`task/6-4-sessions-personnes.md`, `task/README.md` 20/21, `app/pubspec.yaml` 1.3.0+4)
- Test: extensions des tests existants concernés

- [ ] **Step 1 — ImpactPreview généralisé** : S03 (création), S09 ajouter/retirer, S12 résiliation affichent le widget `impact-preview` AU-DESSUS du bouton d'écriture (un widget test par écran : l'aperçu est visible avant de valider, absent quand le formulaire est vide/ invalide).
- [ ] **Step 2 — Boutons-résultat** : les boutons d'écriture restants reprennent le résultat (« Enregistrer 60 000 Ar ») — patron N2 généralisé ; un test par écran modifié.
- [ ] **Step 3 — Chiffres tabulaires** : le style des montants (`AmountText`/`AppFormats` rendus) utilise des chiffres tabulaires (fontFeature `tnum`) — test de thème/composant.
- [ ] **Step 4 — Docs** : fiche cochée, journal 20/21, version `1.3.0+4` ; commit séparé `docs 6.4: …`.

---

## après la branche (contrôleur, hors tâches)

Suite complète + analyze sur HEAD → relecture indépendante (focus : migration v5, clôture D35, idempotence coche/décoche, audit par opération) → merge master + push → APK arm64 (`JAVA_HOME=C:\Program Files\Java\jdk-21.0.2`, `flutter build apk --release --target-platform android-arm64`) → livrer chemin + taille, rappeler désinstallation préalable.
