# Design 6.3 — Journal d'audit (S25) et verrouillage (S27, A26)

Date : 21/12/2026. Sources : `README_UI.md` S25/S27, `task/6-3-audit-verrou.md` (DoD),
`README.md` (règle 31, A23, A26, G6). Cadrage validé avec le partenaire ce jour :
**biométrie `local_auth` livrée dès ce lot** (repli PIN obligatoire), **réglage du délai
dans S26 dès ce lot**.

## Intent et pourquoi

- **S25** : « savoir qui a changé quoi » (G6, règle 31). La table `journal_audits` et le
  helper `journaliser()` existent (5.1) et sont alimentés par les renommages famille/
  personne et les sorties (5.1/2.x). **Aucune lecture n'existe** : l'écran est le premier
  consommateur. Sans lui, la traçabilité est écrite mais jamais consultable.
- **S27** : protéger l'app quand le téléphone circule (A26). Le moteur d'identité est livré
  (5.2 : PIN PBKDF2, `AuthRepository.login/logout/currentUser`, `AuthController`,
  `Authorisateur`). **Rien ne verrouille** : routes non gardées, coque montée sans
  identité, réglage Sécurité inert dans S26.

## Buts

1. S25 plein écran, lecture seule, filtres composables objet/période/famille, ligne
   date+objet+résumé+auteur **nom**, tap → détail avant/après + motif.
2. S27 plein écran : PIN 4–6 chiffres ou biométrie (`local_auth`, repli PIN obligatoire),
   exigé au lancement et à la reprise après le délai choisi (réglage S26 : immédiat /
   1 min / 5 min / jamais).
3. Après déverrouillage : **rattrapage A23 exécuté avant l'affichage de S01** (ordre exact).
4. S26 : la ligne Sécurité ouvre S27 (poser PIN, biométrie, délai) ; S26 dit honnêtement
   que le verrou gêne l'accès sans chiffrer la base.
5. Traçabilité complète vérifiée : toute écriture directe tracée (règle 31) ; trou trouvé
   (coordonnées A11) → consigné au journal pour 6.4, pas bricolé ici.

## Non-buts / anti-buts

- Le verrou **ne chiffre pas** la base (documenté dans S26). Anti-but : laisser croire à un
  chiffrement.
- S25 n'écrit **jamais** (lecture seule absolue). Anti-but : une action de correction dans
  l'écran.
- A11 (édition des coordonnées) **n'est pas** livré ici (fiche 6.4) ; la vérification de
  traçabilité 6.3 ne fait que le **détecter** et le journaliser.
- La biométrie n'est jamais une promesse : si le device ne l'a pas, la ligne n'apparaît
  pas, le PIN reste seul chemin. Anti-but : écran qui réclame un doigt inexistant.

## Contraintes

- **Fake-async** : tout channel de plugin ne répond jamais aux tests widgets (piège déjà
  documenté en 5.2/6.2). Toute interaction `local_auth`/secure-storage passe par un seam
  écrasé ; le code de production est testé par des implémentations réelles (data) + des
  fakes (domaine) + des fakes de seam (widgets).
- `journal_audits.auteur` est un id **sans FK** : l'affichage passe par `DepotUtilisateurs.parId`
  (nom joint, jamais l'id brut).
- La coque `AppShell` écoute `demarrageOuvertureProvider` (rattrapage A23). Le rattrapage
  doit vivre **derrière le verrou** : la coque n'est montée qu'une fois déverrouillée.
- `journaliser()` est déjà branché (règle 31) : `changerNomFamille`, `changerNomPersonne`,
  `marquerFamilleSortie`, `_sortieDeLaFamille`. Le 6.3 **ne rebranche rien** ; il ajoute la
  lecture.

## Le comment (décisions actées)

### S25 — Journal d'audit

- **Lecture data** : `JournalAuditRepository` (nouveau port) + impl Drift `watch(JournalFiltre)`
  (flux tri date desc) exposant les lignes avec auteur résolu (jointure `utilisateurs` par
  id → nom ; id inconnu → « (utilisateur supprimé) »). Filtre = objet (enum de chaîne libre
  de la table), période (bornes), famille (id) — les filtres se **composent**.
- **Résumé lisible** : « nom : Rakoto → Rakotoarivelo » construit depuis
  `champ/valeurAvant/valeurApres` ; champ nul → résumé d'opération seule (création,
  annulation, statut…), **aucune donnée inventée** quand un champ est nul.
- **Écran** (`/plus/audit`, entrée Plus activée) : liste (ListView), chips/selecteurs de
  filtres en tête, ligne = date · objet · résumé · auteur ; tap → `showModalBottomSheet`
  détail (avant / après / motif / auteur). Lecture seule, aucun bouton d'écriture.
- Textes FR dans `AppTexts` (même conventions que S26).

### S27 — Verrouillage

- **`Verrouillage` (domaine, sans plugin)** : modèle `DelaiVerrouillage {immediat, uneMinute,
  cinqMinutes, jamais}` + persistance (`PreferencesStore`, clé dédiée) ; `horlogeArrierePlan`
  injectable : à la reprise au-delà du délai (ou `immediat`) → verrouillé. « jamais » = jamais
  verrouillé **à la reprise** (le démarrage à froid arme toujours), réglage visible dans S26
  (pas d'impasse silencieuse).
- **Biométrie (`local_auth`, seam `BiomtrieProvider` overridable)** : disponibilité testée une
  fois (`canCheckBiometrics` + device supporté) ; si indisponible → ligne biométrie absente,
  PIN seul. La biométrie ne remplace pas le PIN : elle le complète (déverrouiller).
- **Écran S27** (`/verrouillage`) : plein écran ; si l'identité courante n'a pas de PIN
  (repli bootstrap 5.2) → pose du PIN obligatoire (4–6 chiffres, `definirPin`) ; sinon saisie
  du PIN → `AuthController.connexion` (mauvais PIN refusé, `PinIncorrectError`, hash intact),
  biométrie proposée si dispo ; déconnexion possible = re-verrouiller.
- **Garde de route** : `goRouterProvider.redirect` renvoie vers `/verrouillage` tant que
  `authControllerProvider` n'a pas d'utilisateur **ou** que le verrou est armé. La coque
  (avec le rattrapage A23 de `demarrageOuvertureProvider`) n'est montée qu'après
  déverrouillage → **ordre A23 avant S01 par construction**. Test d'ordre : après déverrouil-
  lation, le rattrapage tourne avant l'affichage de S01.
- **Cycle de vie** : `WidgetsBindingObserver` sur l'hôte du routeur (seam `AppLifecycle`) —
  `paused` horodaté, `resumed` consulte `Verrouillage`. Seam écrasé aux tests.
- **S26 Sécurité** : la carte devient active — ligne « Verrouillage par PIN » → S27, ség-
  ment du délai (immédiat/1 min/5 min/jamais) persisté, note honnête « le verrou gêne
  l'accès, il ne chiffre pas les données ». Jamais de fausse promesse biométrie.

### Traçabilité (règle 31, vérification)

- Inventaire des écritures directes (renommage famille/personne ✅ tracés) ; grep systé-
  matique des UPDATE d'entités nommées : **A11 coordonnées non tracées = trou trouvé** →
  journal 6.3, action reportée en 6.4 (la fiche 6.4 le dit).

## Tailles / architecture

- Port : `domain/repositories/journal_audit_repository.dart` ; impl : `data/repositories/
  journal_audit_repository_impl.dart` (lecture seule).
- Domaine verrou : `domain/verrou/` (modèle délai + services purs, sans plugin).
- Présentation : `presentation/audit_page.dart` (+ controllers), `presentation/verrou_page.dart`
  (+ `verrou_controllers.dart`, seam biométrie), réglage délai dans `reglages_page.dart`,
  garde dans `routes.dart`, cycle de vie dans `main.dart`.
- Plugins : `local_auth ^3.0.2` (ajouté — spike de résolution, à confirmer par le build
  arm64 ; minSdk/permissions Android si le build le réclame).

## Décisions tranchées avec le partenaire (21/12, après builder-check)

1. **Verrou dès le 1er lancement** : tout démarrage à froid arme le verrou, QUEL QUE SOIT le
   délai — « jamais » ne gouverne que le re-verrouillage à la reprise (README_UI S27 :
   « écran plein AU LANCEMENT et à la reprise après le délai choisi » ; ordonnance
   partenaire 22/12, corrige le parenthésage initial de ce doc). Premier lancement : S27 impose la **pose du PIN** 4-6 chiffres avant
   d'atteindre l'app. Le repli bootstrap 5.2 ne vit que le temps de cet écran — le DoD
   « redémarrage app → PIN exigé » est vrai par construction.
2. **Verrou ≠ logout** : le verrouillage n'appelle jamais `logout()` ; l'identité reste en
   stockage sécurisé. Ajout small au port 5.2 : `deverrouiller()` — rétablit la session de
   l'identité déjà connue après vérification **biométrique** (`local_auth.authenticate`).
   Le PIN déverrouille via `login(pin)` existant. Pas d'id en préférence claire.
3. **Rattrapage A23 terminé avant S01** : la transition de déverrouillage **attend la fin**
   du rattrapage (état transitoire « Ouverture des mois… »), puis S01 se peint. Le test
   d'ordre est déterministe : à la première peinture de S01, les mois rattrapés sont ouverts.
4. **Filtre famille S25 = famille + ses personnes (historique)** : lignes `objet='Famille'
   AND objetId=F` **plus** lignes `objet='Personne'` dont le membre a **appartenu** à F
   (jonction `adhesion_familles`, historique compris — règle 30). L'entrée « Historique de
   la famille » de S04 montrera l'histoire réelle, pas seulement les lignes de la famille.
5. **PIN oublié** : S27 mode réglages livre « **Changer le PIN** » (ancien PIN exigé →
   nouveau via `definirPin` existant). PIN oublié = réinstallation + restauration depuis
   sauvegarde (une install neuve repart en bootstrap) — c'est **dit dans S26**, aucune
   impasse silencieuse. Pas de reset sans ancien PIN (le téléphone en main ne doit pas
   permettre de retirer la protection).

## Choix du constructeur (marqués comme tels)

- **S27 en un seul écran paramétré** par mode : `porte` (plein écran, pas de retour, redirigé
  tant que verrouillé — pose ou saisie du PIN, biométrie si dispo) vs `reglages` (poussé
  depuis S26 avec retour : changer le PIN,Activer la biométrie, état du délai renvoyant à
  la carte S26). Le garde de route ne renvoie vers `/verrouillage` qu'en mode `porte`.
- Le verrouillage sur délai est **en mémoire** (horodatage `paused`, décision au `resumed`) ;
  seul le **démarrage à froid** arme toujours. Évite les faux positifs si Android tue le process.
- Les tests widgets existants qui bootent des pages directement (hors routeur) sont
  épargnés ; seuls les tests full-router passent par S27 (avec fake `authController`/verrou).

- Libellés exacts des filtres objet (dérivés des valeurs distinctes de `objet` en base,
  « Tous » en tête).
- Format de date/heure des lignes (mêmes helpers `AppFormats` que S26).
- Détails de la feuille de détail (ordre avant/après/motif) — conforme au libellé S25.
- Le nom d'auteur d'une ligne antérieure à la suppression d'un utilisateur : « (utilisateur
  supprimé) ».
