# Index des Tâches — Cotisation Familiale

Découpé **par fonction = objectif métier** (F1–F4). **Depuis le 17/12/2026, chaque feature livre sa tranche UI** : une tâche « finie » est utilisable à l'écran dans l'APK, pas seulement testée (voir « Restructuration UI » plus bas). Le transverse technique (fondations, accès, design system) reste regroupé en T5 — la tâche 5.1 se déroule **en premier** malgré sa position.
Un document par tâche. Chaque document contient : Objectif métier, Dépendances, Travaux, Critères d'acceptation.

> **Source de vérité** : `README.md` (règles §3, workflows §4, exemples §5, décisions D1–D34, points ouverts §7).
> **Stratégie de test** : Unit Tests (Domaine/Logic) + Widget Tests pour les tranches UI — voir `technical-feature.md`.
> **Build APK (règle du 18/12/2026)** : `flutter build apk --release --target-platform android-arm64` (avec `JAVA_HOME=C:\Program Files\Java\jdk-21.0.2`) **à chaque tâche qui change l'UI** (1.3 ✅, 2.4, 3.2, 4.4, 5.x UI). Les tâches moteur pures (2.2, 3.1, 4.1–4.3…) s'arrêtent aux tests verts — le build ne ferait que reproduire le même APK.

---

## Restructuration UI (décision du 17/12/2026)

Le plan d'origine empilait tout le moteur (F1→F4) puis habillait tout en fin de projet (5.3→5.6). Il est remplacé par la **tranche verticale** : chaque feature livre l'UI de son objectif métier, validée par un APK arm64 installé.

| Changement | Détail |
|---|---|
| **Nouvelles tâches** | [1.3 UI Sessions & Barème](1-3-ui-sessions-bareme.md), [2.4 UI Familles & Membres](2-4-ui-familles-membres.md), [3.2 UI Ouverture de Mois](3-2-ui-ouverture-mois.md), [4.4 UI Caisse](4-4-ui-caisse.md) |
| **Absorbées** | 5.4 Shell → 1.3 (shell minimal + sélecteur de session), complété en 2.4/4.4 ; 5.5 State & Routing → conventions livrées dès 1.3, étendues par chaque tranche ; 5.6 Écrans métier → réparti dans 1.3/2.4/3.2/4.4. Documents conservés en tête de file avec bandeau « absorbée ». |
| **Maintenues** | 5.3 Design System (juste avant 1.3, réduite : thème + composants partagés) ; 5.2 Identité (place libre, avant 4.4 de préférence) |
| **Ordre** | 2.2 → 2.3 → **5.3 → 1.3** (premier APK utilisable) → **2.4** → 3.1 → 3.2 → 4.1 → 4.2 → 4.3 → **4.4** → 5.2 |

---

## Suivi d'implémentation

**Ce fichier est le tableau de bord d'avancement.** Règles de mise à jour :
1. Une tâche passe `⬜ → 🟡` **dès la première commit** qui l'implémente (ajouter la date et le lien commit dans le journal).
2. Une tâche passe `🟡 → ✅` **uniquement quand tous les critères d'acceptation (DoD) de son document sont vérifiés**, tests unitaires verts.
3. Une tâche `✅` ne revient en arrière que si un test DoD est cassé (le mentionner dans le journal).
4. Toute décision qui dévie du document (choix provisoire tranché autrement, etc.) est notée dans le journal **et** répercutée dans le document de la tâche.

**Légende** : ⬜ Non commencée · 🟡 En cours · ✅ Terminée (DoD vérifié) · ⛔ Bloquée (motif dans le journal)

**Avancement global : 21 / 21 (100 %)** - la division 6 (conformité aux specs UI 20/12) ajoute 5 tâches.

| ID | Tâche | Statut | Début | Fin | Commit(s) |
|----|-------|--------|-------|-----|-----------|
| 5.1 | Fondations : domaine + Drift/SQLite | ✅ | 17/12/2026 | 17/12/2026 | 1413788 |
| 1.1 | Cycle de vie d'une session | ✅ | 17/12/2026 | 17/12/2026 | ebc91fb |
| 1.2 | Barème versionné | ✅ | 17/12/2026 | 17/12/2026 | de2a2f5 |
| 2.1 | Familles & Personnes (moteur) | ✅ | 17/12/2026 | 17/12/2026 | d810a17, 220fb4d |
| 2.2 | Mouvements de membres (moteur) | ✅ | 18/12/2026 | 18/12/2026 | 9bd806e |
| 2.3 | Reconduction des familles (moteur) | ✅ | 18/12/2026 | 18/12/2026 | 38f759d |
| 5.3 | Design System (réduit) | ✅ | 18/12/2026 | 18/12/2026 | 2041c50 |
| 1.3 | **UI Sessions & Barème** (1ʳᵉ app utilisable) | ✅ | 18/12/2026 | 18/12/2026 | 68407f8 |
| 2.4 | **UI Familles & Membres** | ✅ | 19/12/2026 | 19/12/2026 | d2e4d19 |
| 3.1 | Ouverture de mois (moteur) | ✅ | 18/12/2026 | 18/12/2026 | 504ec35 |
| 3.2 | **UI Ouverture de Mois** | ✅ | 18/12/2026 | 18/12/2026 | 8e2ae3e |
| 4.1 | Encaissements (Versement & FIFO) | ✅ | 19/12/2026 | 19/12/2026 | d814bfa |
| 4.2 | Sorties de caisse | ✅ | 20/12/2026 | 20/12/2026 | 8737875, c7aa651 |
| 4.3 | Ajustements & remboursement cotisation | ✅ | 20/12/2026 | 20/12/2026 | 8737875, c7aa651 |
| 4.4 | **UI Caisse** | ✅ | 20/12/2026 | 20/12/2026 | 184ed8a, 7ad3a23, c7aa651, 4e625da |
| 5.2 | Identité & accès local | ✅ | 20/12/2026 | 20/12/2026 | 10b7dff |
| 6.1 | [Accueil complet (S01)](6-1-accueil-complet.md) | ✅ | 22/12/2026 | 22/12/2026 | 1e2be2b, d337faf, 999d2ea, 79003cc |
| 6.2 | [Sauvegarde, restauration, partage (S26, A24/A25)](6-2-sauvegarde-partage.md) | ✅ | 21/12/2026 | 21/12/2026 | 51627d3 |
| 6.3 | [Audit & verrouillage (S25/S27, A26)](6-3-audit-verrou.md) | ✅ | 21/12/2026 | 22/12/2026 | cfdc47f, 18bbe3e, 35b196b, 052ce01, 97f5180, a40662a, 9385fd3, 6cb4df7, ebae70e, 7f9bb01, cf88e18, 1f30d3f, 4be0750 |
| 6.4 | [Sessions & personnes + polissage (S20–S24)](6-4-sessions-personnes.md) | ✅ | 22/12/2026 | 22/12/2026 | ba07ab8, bc31c66, 1c52873, 3eeef04, 307b812, 16dc899, e2e1df8, 6f82a63, 73f2ff8, 699f1a5, 4806731, 934688e, 787e911 |
| 6.5 | [Familles conformité spec (S02–S12)](6-5-familles-conformite-spec.md) | ✅ | 22/12/2026 | 22/12/2026 | dbc018d, bdf2cad, 2f5604a, ef6669d, 62f2af4, 9b0eeba, 588fe6a, ea4e85e, 8db30d6, a5c40e4 |

### Journal d'avancement

| Date | Tâche | Événement |
|------|-------|-----------|
| 22/12/2026 | 6.5 | ✅ **Familles conformes à la spec — 6.5 terminée** (commits `dbc018d` S02, `bdf2cad` S04, `2f5604a` S05–S06, `ef6669d`+`62f2af4` S07, `9b0eeba` S08–S10, `588fe6a` S11–S12, `ea4e85e` motif de résilience, `8db30d6` engagement M1, `a5c40e4` audit transactionnel M2). **S02** : recherche sur les membres (« Rakoto · +2 »), chips Toutes/En retard/Avec crédit/Sorties, tuiles à 3 chiffres, badge reconduite. **S04 hub** : 3 chiffres lus drift seuls + effet sur le dû + `MonthStrip`, onglets Mois·Membres·Argent, barre d'actions, état sortie. **S05–S06** : liste des mois famille (passé/à venir, calcul dépliable « effectif figé × tarif », « payé par ») et détail d'un mois. **S07** : service `corrigerMois` (baisse seule O6, remboursement transactionnel O7 sans FIFO) + feuille simulation live, garde crédit. **S08–S10** : événements d'adhésion, anciens membres, dernier membre → bascule S12 préremplie (la note 6.4 « sans redirection » est close), transfert double aperçu F/G, D36 interrupteur désactivé + explication. **S11** : ledger signé `LedgerRow` + filtre type, tap → S15 ; **S12** : 3 conséquences calculées en direct + `ConfirmSheet`. **Engagements d'audit (règle 31)** : **M1** — ajouter/retirer/transférer tracent chacun UNE ligne « Adhesion » (résumé lisible avec mois d'effet, auteur + date de commande en paramètres obligatoires) DANS la transaction d'adhésion — prouvé sur fakes et SQLite réel, crash après le point d'audit = ni adhésion ni ligne ; **M2** — l'audit de session (5 commandes), d'encaissement et de décaissement/remboursement vit dans la MÊME transaction (`transaction` ajouté au port `SessionRepository`, symétrie avec les quatre autres ports) ; 8 tests de rollback sur SQLite réel : crash après le point d'audit → ni écriture, ni ligne (rouge démontré avant correctif : le versement restait écrit sans ligne). **611 tests verts** (+15 sur ce lot), `dart analyze lib test` 0 issue, version **1.4.0+5**. Reste au contrôleur : relecture de branche, merge + push, APK arm64 (la dernière case DoD de la fiche se ferme à l'installation). |
| 22/12/2026 | 6.4 | ✅ **Sessions & personnes + polissage — 6.4 terminée** (commits `ba07ab8` migration v5 + port, `bc31c66` S24, `1c52873`+`3eeef04` règle 31, `307b812` S20, `16dc899` S22, `e2e1df8`+`6f82a63` S23, `73f2ff8` parité trigger v5, `699f1a5`/`4806731`/`934688e` polissage, `787e911` revue de branche C1 — la bascule d'ouverture de mois se journalise en lignes groupées dans la transaction du cycle + date d'audit tronquée (M3)). **Schéma v5** : colonne `personnes.coordonnees` (nullable), port + audit règle 31 — toute écriture de domaine passe au journal (avant/après), filtre Session de S25 branché. **S24** fiche personne : coordonnées modifiables **tracées** (ligne d'audit avant/après prouvée), familles **successives** avec périodes et motif de départ, « sans famille » affiché, jamais de suppression. **S20** (`/plus/sessions` refait) : carte session active (MonthStrip global, familles inscrites, dû mensuel lus drift), carte tarif avec historique dépliable, carte brouillon « N / M familles reconduites » → S23, **clôture manuelle A22** (`ConfirmSheet` récap mois/arriérés/crédits ; la date de fin passée ne clôture rien — D35 verrouillé en test). **S22** feuille changer-le-tarif : `MoneyKeypad`, « À partir de » = **mois non ouverts seulement** (premier présélectionné — l'écran ne peut pas promettre ce que le moteur refuserait), `ImpactPreview` écart × effectif + mention « les mois ouverts ne sont pas modifiés », bouton « Appliquer à partir de mai ». **S23** stepper ①②③ : cases alimentées **uniquement par le stream** des planifiées (aucun état local — quitter/revenir ne perd rien, prouvé), Tout cocher/décocher, repères arriéré/crédit par famille, réparamètres membres en lecture seule (ajout interdit en brouillon, explication affichée), récap chiffré → `ConfirmSheet` → session active + planifiées effectives au 1ᵉʳ mois (parcours DoD complet en widget test). Garde D19 assouplie **pour les seules adhésions `planifiee`** (trigger conditionnel — la décoche supprime son brouillon, une adhésion active/facturée reste intouchable, prouvé sur SQLite). **Polissage transverse (README_UI §1)** : `ImpactPreview` au-dessus du bouton d'écriture sur **tous** les gestes restants — S03 création (« Effet le 1ᵉʳ déc. · premier mois dû : décembre · têtes × tarif = total par mois », absent formulaire vide), S09 ajouter (tap = choisir, bouton écrit ; effet = celui que le moteur choisira, `premierMoisNonOuvert` en autorité partagée), S10 retirer (chips motif + aperçu « compte encore ce mois, 40 → 30 Ar » visible motif choisi seulement), S12 sortie (conséquences lues : mois dû en entier, arriérés `retardsFamillesProvider`, crédit `soldeFamilleProvider` — aucune dette ressaisie). Boutons-résultat patron N2 : « Ajouter Vojo » / « Retirer Rana » / « Créer la famille » (aucun montant saisi à ces gestes — le libellé reprend la personne engagée). Chiffres tabulaires **par héritage du thème** (`tnum` sur les 15 styles, verrous thème + `AmountText` + `ImpactPreview`) ; `estPremierDuMois` refuse tout 1ᵉʳ avec heure (verrou suivi 6.1). **533 tests verts** (+78 sur le lot), `dart analyze lib test` 0 issue, version **1.3.0+4**. Reste au contrôleur : relecture de branche, merge + push, APK arm64. Prochaine tâche : 6.5. |
| 22/12/2026 | 6.1 | ✅ **Accueil complet S01 — 6.1 terminée** (commits `1e2be2b` lectures drift, `d337faf` blocs S01, `999d2ea` carte brouillon + test d'intégration). **Quatre lectures drift nouvelles** — totaux agrégés par SQLite, zéro calcul en présentation : totaux du mois en cours (mois ouvert le plus récent, `null` sans mois ouvert), changements au 1ᵉʳ prochain (entrées/sorties + dû projeté = effectif × barème en vigueur), crédits des familles sorties, retards avec nom (lecture totale, ordre manque décroissant). **S01** : cinq blocs dans l'ordre de la spec, **chacun masqué quand sa lecture est vide — jamais de zéro mensonger** — mois en cours (dû en grand, « Encaissé X · Reste Y », barre + %, tap → `/familles?etat=retard`), changements au 1ᵉʳ prochain (« Au 1ᵉʳ janvier 2027 : +2 / −1 membres », « 1 240 → 1 280 Ar »), en retard (en-tête total + 5 lignes max + « Tout voir », ou « Toutes les familles sont à jour. » **seulement si un mois est ouvert**), crédits en attente (tap → `?etat=credit`), rappel de sauvegarde (> 7 j ou jamais faite, jamais de faux « il y a N jours »). Listes familles filtrables par requête `?etat=` (retard/crédit), filtre visible par puce « Filtré : … » réglable d'un tap. **Session brouillon** sélectionnée → carte « Continuer la reconduction » → `/plus/reconduction`, blocs métier masqués (pas de mois ouvert sur un brouillon). **Intégration FIFO sans reboot** : encaisser 20 000 via `VersementService` → la carte passe de « Encaissé 0 · Reste 500 » à « Encaissé 200 · Reste 300 » toute seule (watch drift live, aucun refresh manuel — prouvé en widget test). **455 tests verts** (+13 S01, +3 arrondi revue finale `79003cc` : compteur total des retards, échappatoire visible au filtre `?etat=`, rappel de sauvegarde rafraîchi après export, test brouillon avec données), `dart analyze lib test` 0 issue, version **1.2.0+3**. Reste au contrôleur : relecture de branche, merge + push, APK arm64. Prochaine tâche : 6.4. |
| 22/12/2026 | 6.3 | ✅ **6.3 close + cap version stable** — merge `339a1d9` poussé ; revue finale de branche avait bloqué (2 failles d'intégration : verrou non armé au démarrage à froid, porte démontée en plein déverrouillage) → corrigées `1f30d3f`+`4be0750` avec 2 tests en **ordre de production**, re-revue APPROVE, 433/433. APK corrigé `final-6.3.apk` 23,6 Mo (version 1.1.0+2). Ordonnance « jamais » paraphée : PIN exigé à chaque lancement, jamais ne gouverne que la reprise. **Décision partenaire** : ARB malgache **retiré** de la 6.4 (priority = version stable ; fiches 6.4 et analyse d'écarts à jour) ; **les trois derniers lots 6.1 → 6.4 → 6.5 sont lancés à la suite**, chacun sur sa branche avec merge + push + APK, objectif **version stable** avant toute feature non fondamentale. |
| 21/12/2026 | 6.3 | ✅ **Journal d'audit et verrouillage — 6.3 terminée** (commits `cfdc47f`+`18bbe3e` lecture journal, `35b196b`+`052ce01` S25, `97f5180` domaine verrou, `a40662a` déverrouiller+biométrie, `9385fd3` S27, `6cb4df7`+`ebae70e` garde, `7f9bb01` S26 sécurité, `cf88e18` polish, `1f30d3f`+`4be0750` revue finale — armement à froid, latch du garde, ordonnance jamais). **S25** `/plus/audit` : liste live date/objet/résumé/auteur, filtres objet+période+famille composables en ET — le filtre famille inclut les personnes des adhésions **passées** (`dateFin` non borné, règle 30) — tap → détail avant/après+motif, **lecture seule prouvée** (zéro INSERT/UPDATE au compteur de statements) ; entrée Plus non plus « bientôt ». **S27** : verrou dès le **premier lancement** (pose forcée PIN 4-6 chiffres, jamais de contournement), porte plein écran **au-dessus du navigateur** (remplace coque ET routes poussées), **verrou ≠ logout** (`deverrouiller()` relit la session sécurisée, jamais ne l'efface ; PIN oublié = changer le PIN avec l'ancien, ou réinstaller — pas de reset), biométrie `local_auth` derrière seam écrasable (opt-in S26, ligne absente si capteur indisponible), délais immédiat/1 min/5 min/jamais réglés dans S26 (jamais = pas de re-verrouillage à la reprise, PIN exigé à chaque lancement, réglage visible — ordonnance partenaire 22/12, README_UI S27). **Ordre exact** : après déverrouillage, rattrapage A23 terminé **avant** le premier rendu de S01 — vérifié à la peinture (« au premier texte d'accueil, le mois est déjà ouvert en base »). Note honnête S26 : le verrou gêne l'accès, il ne chiffre pas. **Inventaire règle 31 (honnête)** : sur ~38 écritures de ports dans `lib/domain/services`, seules **4** appellent `journaliser()` (nom famille, nom personne, sortie famille, sortie avec adhésion) ; **trous constatés : sessions, barèmes, ouverture/reconduction de mois, toutes écritures financières, et A11 coordonnées** (le nom est tracé, l'édition des coordonnées pas en ligne propre) — **non corrigés en 6.3, action reportée en 6.4**. Témoin qui tient : « renommage tracé en base (règle 31) » + variante personne (`famille_repository_test.dart`). **433 tests verts** (+75), `flutter analyze` 0 issue, APK arm64 **1.1.0+2** (premier bump commité ; le « 1.0.0+2 » de 6.2 n'avait jamais été commité). Incident appareil : la migration depuis la base d'une version antérieure a échoué à l'installation → **résolu par installation à neuf** (app offline, données de test). Prochain lot : 6.1/6.4/6.5. |
| 21/12/2026 | 6.2 | ✅ **Sauvegarde, restauration et partage — 6.2 terminée** (commit `51627d3`). Cadrage validé @JM 21/12 : ligne Opérateur S26 = **lecture seule** « Connecté : <nom> (rôle) » (comptes → S24/6.4, PIN → S27/6.3) ; Restaurer = **ConfirmSheet fort** (saisie exacte `REMPLACER`, non contournable au tap extérieur, Annuler explicite) ; CSV caisse : fichier écrit **puis feuille de partage ouverte**. **Noyau data (TDD)** : port `Savegarde` + `SavegardeDrift` — export par **`VACUUM INTO`** (lecture à chaud sûre, jamais copier le fichier ouvert), restauration close + copie, `derniereExport`/`marquerExport` en préférence locale ; tests DoD : **aller-retour export→restauration base neuve identique**, **export concurrent aux écritures** (restaurable, base d'origine intacte). `RecuTexte.formater` + `Partage` (reçu `.txt`, CSV `;` décimal FR) : **purs lecteurs**, zéro INSERT/UPDATE prouvé au compteur de statements d'intercepteur. **UI S26** (`/plus/reglages`, Plus n'est plus « bientôt ») : connecté lecture seule, « Exporter maintenant » + « Sauvegarde il y a N j » (jamais de faux « il y a N jours » sans export connu), Restaurer via file_picker → ConfirmSheet → port, **thème système/clair/sombre persisté et branché sur `MaterialApp.router`**, bloc technique (version `package_info_plus` + dernier rattrapage A9), **jamais de ligne langue MG** (N8). **Reçu S14** : bouton « Partager » → `Partage.formulerRecuDans` puis `partagerFichierProvider` (seam vers share_plus, écrasé en test). Piège reverrouillé : sous fake-async le channel d'un plugin **ne répond jamais** — la version est chargée hors du chemin d'affichage ( sinon `pumpAndSettle` fond en échec muet) ; hooks de test jamais actifs en prod. Plugins : `share_plus` 12.0.2, `file_picker` 11.0.3 (API **statique**), `package_info_plus` 9.0.1. **358 tests verts** (+17), `flutter analyze` 0 issue, APK arm64. Prochain lot : 6.3 (S25/S27, PIN), puis 6.1/6.4/6.5. |
| 20/12/2026 | 5.2 | ✅ **Identité & accès local — 5.2 terminée** (commit `10b7dff`). Moteur seul, sans écrans (S25/S27 restent en 6.3) : entité `Utilisateur` + rôles `operateur`/`gestionnaire`, table Drift `utilisateurs` (**migration v4** : recréation de `versements`/`decaissements` avec **FK auteur** — `PRAGMA foreign_keys = ON` découvert éteint par défaut, les FK du schéma étaient décoratives ; test de migration sur fichier SQLite posé en sqlite3 brut : données conservées, gardes D28/D19 recréées, AUTOINCREMENT aligné). Compte **gestionnaire seedé** en migration (arbitrage 20/12), sans PIN tant que S27 n'existe pas ; repli O1 : pas de PIN du tout dans l'app ⇒ cet utilisateur porte les écritures, dès qu'un PIN existe le login fait seul foi. **PIN** : `Pin` (4-6 chiffres, `toString` opaque), hash **PBKDF2-HMAC-SHA256** sel aléatoire 100 k itérations, enveloppe auto-descriptive `pbkdf2$sha256$n$sel$hash`, comparaison temps constant, PIN déjà pris refusé (le login adresse la personne par son PIN seul). `AuthRepository` (login/logout/currentUser) + `DepotUtilisateurs`, session dans `flutter_secure_storage` via **cache mémoire + write-through** (rehydratation dans `main` avant `runApp` — sous fake-async un appel plateforme ne répond JAMAIS : c'est ce qui fait fondre pumpAndSettle à 10 min aux tests widgets ; la lecture est désormais immédiate). `authControllerProvider` (AsyncNotifier, purge à la déconnexion, test `ProviderContainer`). **Garde de rôles au moteur** : `Authorisateur` (FutureOr — la garde attend la restauration au lieu de refuser à tort), validation de session + remboursement (les deux chemins : `rembourserCotisation` et `decaisser` à motif débitant le crédit) réservés `gestionnaire`, `RoleInsuffisantError` typée ; `GardeRole.exigerGestionnaire(null)` refuse le anonyme. `encaissePar`/`traitePar` des pages = utilisateur courant (l'O1 « 1 codé en dur » est fermé côté écritures). **341 tests verts** (+26), `flutter analyze` 0 issue. Prochain lot : 6.2 (P0 risque données), puis 6.3/6.1/6.4/6.5. |
| 20/12/2026 | 4.4 (S17) | ✅ **Écran Caisse — 4.4 terminée** (commit `4e625da`). Solde **D37** depuis l'origine (versements valides − décaissements valides, toutes familles), entrées/sorties de la période, sélecteur **Ce mois · Session · Personnalisée** (range picker), segment **Tout · Versements · Décaissements** + chips motif, `LedgerRow` avec nom de famille → S15. AppBar caisse : « **Décaisser** » (S18 sans famille pré-choisie) + **export CSV de la période** (A24, `;` décimal FR, exactement la vue filtrée à l'écran). Lecture nouvelle `watchTransactionsGlobales` (jointure nom famille ; `TransactionEntry` + familleId/familleNom). Deux bugs réels trouvés aux tests widget : `PopupMenuButton` à valeur null ne déclenche **jamais** `onSelected` (fermeture = non-sélection) ; l'export doit attendre la première émission du flux du journal. Fiche 4.4 relue **100 %** — seul geste D34 restant (`regulariser`, feuille **S07 « corriger le mois »**) manquait à toutes les fiches : versé en **6.5** (appartient à la fiche famille S05–S07). **315 tests verts** (+5), `flutter analyze` 0 issue. Prochain lot : 5.2, puis 6.x. |
| 20/12/2026 | arbitrages | ✅ **D37 tranchée avec @JM** : solde de caisse = Σ versements valides − Σ décaissements valides, toutes familles confondues depuis l'origine (les secours réduisent le solde sans toucher au crédit famille) → **S17 débloqué**, 4.4 attaquable. ✅ **D36 tranchée avec @JM** : famille hors session = ATTENDUE, interrupteur S03 présent mais désactivé avec explication, réintégration par reconduction → **6.5 débloquée**. APK release arm64 reconstruit après le lot 4.2/4.3 (`c7aa651`, 22,9 Mo). |
| 20/12/2026 | 4.2 + 4.3 | ✅ **Moteur des sorties + écrans associés** (commits `8737875` moteur, `c7aa651` UI + tests). Moteur : `DecaissementService` (motif obligatoire D26, plafond = crédit pour les deux motifs de remboursement, exécution même après sortie règle 23), `ContrePassationService` (D28/D29 : refus si crédit projeté `< 0`, exemple §4.9 reproduit à l'unité, « annuler et ressaisir » lié par `remplaceId`), `AdjustmentService` (D34 : jamais à la hausse, libération de l'excédent, `rembourseCotisation` atomique règle 26, tableau §5.3 reproduit). **Couverture lcov : 100 % des trois services** (38/38, 44/44, 118/118). UI : **S18** décaissement (motifs, bénéficiaires informatifs, simulation 3 lignes du remboursement de cotisation, session de rattachement lisible O1, bandeau arriéré non bloquant), **S15** détail d'écriture (aperçu d'annulation = rejeu FIFO **en lecture**, les promesses de l'écran sont ce que le service fera), **S16** refus avec décomposition du calcul et bouton unique « Enregistrer un reversement de X Ar », **S13 mode correction** (A3 : bandeau avant/après, garde D29 en mode correction), journal « Mouvements de caisse » sur la fiche famille (ligne → S15). Reprise S16 : go_router ne résout pas le `Future` d'un `push` remplacé par le reçu → **porte-commande à jeton** (la feuille de refus pose la commande, la route du reversement porte le jeton, seul ce reversement-là rejoue la commande — une commande abandonnée ne repart jamais). 310 tests verts, `flutter analyze` 0 issue. Reste 4.4 : **S17 caisse** (bloque sur **D37**). |
| 20/12/2026 | découpage | **Audit de couverture des deux specs UI** demandé par @JM : A1–A26 et S01–S27 croisés avec les tâches. Résultat : 4 manques → créés : [6.1 Accueil complet](6-1-accueil-complet.md) (S01), [6.2 Sauvegarde/partage](6-2-sauvegarde-partage.md) (**A24** reçu + **A25**, P0 risque données), [6.3 Audit & verrou](6-3-audit-verrou.md) (S25/S27, avec 5.2), [6.4 Sessions & personnes](6-4-sessions-personnes.md) (S20–S24 + polish N8), [6.5 Familles spec](6-5-familles-conformite-spec.md) (S02–S12, N3). 4.4 passe 🟡 (S13/S14 livrés par N2). Le découpage couvre maintenant formellement 100 % des deux docs ; restent les arbitrages **D36** (bloque S03/6.5) et **D37** (bloque S17/4.4). |
| 20/12/2026 | cap UI | ✅ **Deux specs UI ajoutées par @JM** : « Cotisation Familiale informations, actions et flux UI/UX » (G1–G7, A1–A26, F1–F10) et `README_UI.md` (écrans S01–S27). Analyse d'écarts complete dans `task/analyse-ecarts-ui.md` : le moteur est aligné (idempotence, transactions, barème, O4), le retard est dans les écrans. Arbitrages : **D35** clôture manuelle gagne sur A22 « automatique » (docs réécrits) ; **D36** famille hors session différée malgré la validation implicite de S03. Cap retenu : **N1 coque** (commit `184ed8a`) puis **N2 encaisser** (S13/S14). 264 tests verts. |
| 20/12/2026 | N2 encaisser | ✅ **S13 + S14 livrés** (commit `7ad3a23`, 273 tests verts). Formulaire plein écran : famille (recherche, filtres Récentes/En retard, manque affiché), payeur = dernier payeur sinon 1ᵉʳ membre, montant au pavé numérique (entiers, touche 000), suggestions « Solder N » / « 1 mois N », aperçu de ventilation **collé au pavé** et calculé par le **même FIFO que l'écriture** (exigence README_UI §1.6). Reçu = photographie figée (ventilation + crédit), partage différé viendra avec S26. **D38 verrouillé au service** : date > aujourd'hui = refus avant écriture (jour civil ; backfill de la veille OK). FAB « + Versement » sur Accueil/Caisse — la branche Familles garde « + Famille », l'encaissement y passe par la fiche (écart assumé avec README_UI §1.1 : deux FAB au même coin étaient impossibles). Reste du graphe : 4.2 contre-passation (S15/S16), solde réel Caisse (S17, D37), S07 enrichi, S26 partage. |
| 19/12/2026 | correctif | ✅ **arbitrages saisie des anciennes données** (commit `7630821`). 1) **Plus de clôture automatique** : `cloturerSessionsEchues` supprimé partout — `active → cloturee` est uniquement un acte manuel, README §4.1 actualisé (une session dont `date_fin` est passée reste traitable). 2) Cause racine de « aucun mois en attente ; tout est à jour » sans mois ouverts : l'automate ne tournait qu'au démarrage/changement de session — **la validation déclenche maintenant le rattrapage de suite** (session 2026 validée le 19/12 → 12 mois ouverts immédiatement, reproduit en test widget). 3) Suppression de brouillon blindée : un barème **ayant déjà facturé** → refus explicite. 4) Carte mois en attente : ne prétend plus « aucun barème ne couvre » que si c'est vrai. ⚠️ Règle d'usage pour la saisie ancienne : admettre les familles **avant** de valider (un mois ouvert ne se complète plus). 262 tests verts, analyze 0 issue, APK revu. |
| 19/12/2026 | correctif | ✅ **suppression des brouillons uniquement** (commit `1cf6955`, arbitrage utilisateur de la demande « supprimer une session et ses dépendances »). `supprimerBrouillon` : une session **validée ne se supprime jamais** (D19 — message explicite) ; un brouillon **peuplé de familles est refusé** (leurs adhésions sont protégées) ; sinon partent avec lui, en une transaction : échéancier + barème + session. Base : les triggers `sessions`/`baremes` passent en **régime brouillon** (même dérogation que `session_mois` depuis 1.1) — DELETE autorisé tant que la session est brouillon, interdit ensuite ; **migration schéma v2** recrée ces gardes sur les téléphones déjà installés, données conservées. UI : entrée « Supprimer » avec confirmation dans le menu des brouillons ; si la session supprimée était la sélection courante, elle est désélectionnée. **260 tests verts** (+7), analyze 0 issue, APK revu. |
| 19/12/2026 | correctif | ✅ **barème = prérequis du démarrage** (commit `954480f`, demande utilisateur « Enregistrer ne fonctionne tjs »). Le formulaire session porte le **montant de cotisation obligatoire** (pré-rempli à la correction du brouillon) ; `validerSession` refuse sans barème — le trou « session active sans barème → plus aucun barème possible » est fermé. **Saisie à l'identique = reprise de l'existant** (aucune nouvelle version, plus de refus « doit commencer après le 1er… » pour rien). Écran barème : date d'effet calculée (jamais sous le barème actif ni hors session) au lieu du 1ᵉʳ du mois courant aveugle ; **menu = historique utilisé seulement** (`watchHistoriqueUtilise` : actifs ou ayant facturé ≥ 1 mois). L'état « mois en attente de barème » reste pour les bases anciennes. **253 tests verts** (+7 contrat démarrage), analyze 0 issue, APK revu. |
| 19/12/2026 | 4.1 | ✅ terminée (commit `d814bfa`) — **cœur financier F4**, moteur pur (pas d'APK, règle du 18/12 ; les écrans caisse viennent en 4.4). `fifo_engine.dart` **100 % pur, 0 import base** : ordre mois le plus ancien (règle 17, inter-sessions vérifiée en base), mois ouvert uniquement (règle 16), `min(reste, dû net − payé)` (règle 19), `seq_fifo` **par versement** qui reprend son compteur à chaque passage (§5.1 : 1, 2, 3 sur trois mois). `VersementService` : `encaisser` (déclencheur a — versement + lettrage **une seule transaction**), `imputerCredit` (déclencheur b — branché à `onMoisOuvert` dans la composition : le crédit éponge l'ouverture du mois, y compris l'arriéré d'une autre session), `replayFifo` (remise à plat + rejeu canonique — outille la contre-passation de 4.2). Règle 14 : montant ≤ 0 refusé avant toute écriture. Port `EncaissementRepository` + impl Drift (cibles et versements lus via la vue `obligation_detail`, crédit via `solde_famille`, `watchImputations`). **246 tests verts** (+29) dont **§5.1 Rakoto reproduit de bout en bout** (95 → janvier soldé 40, crédit 55, Jean part le 20/01, février 30 soldé par crédit, mars partiel −5) et **property tests** : 5 invariants × 1000 scénarios aléatoires à graines figées. analyze 0 issue. |
| 19/12/2026 | 2.4 | ✅ terminée (commit `d2e4d19`) — **UI F2**, APK arm64 22,5 Mo. 5 écrans : **Familles** (3ᵉ onglet : recherche, solde coloré, pastille statut), formulaire famille (membres existants ou créés à la volée, atome règle 10), **fiche famille** (crédit, membres avec « comptera à partir du 1ᵉʳ… »/« ne compte plus depuis… », ajouter/retirer motivé/transférer, marquer sortie, renommage confirmé règle 31), **Annuaire** (création + renommage tracé), **Reconduction** (menu : cases à cocher session précédente + effectifs prévisionnels, validation en bloc §4.5). Transfert F→G = dialogue de destination (une écriture logique, pas d'écran séparé). Providers Drift réactifs ; **jointure membres⋈personnes en SQL** : un `asyncMap` de présentation se met en pause au démontage de l'écran et ne reprend jamais → `db.close()` ne revenait plus (trouvé au test widget, corrigé avant livraison). `FamilleRepository.watchMembresDeFamilleAvecNom` (+ fake). **217 tests verts** (+2 widget F2 bout en bout : création → effet 1ᵉʳ avril → retrait → transfert), analyze 0 issue. Différé : erreurs reconduction famille par famille (message atomique unique aujourd'hui). |
| 18/12/2026 | 3.2 | Suivi après clôture (`ee5ee50`, `9fc6c14`, `530a961`, **poussés**) — menu popup Paramétrages + entrée « Nouvelle session » ; **ouverture de mois 100 % automatique** : `openMonth()` au démarrage + à chaque changement de session (bouton « Ouvrir le mois » supprimé, carte = reflet réactif, mois sans barème expliqué) ; fix : `watchMoisEnRetard` filtrait sur l'heure système → horloge injectée dans `SessionRepositoryImpl` ; barème absent = mois non ouvert (jamais de mois à 0) ; `messageErreur` affiche la raison du domaine. 215 tests verts à la clôture de ce suivi. |
| 18/12/2026 | 1.3 | ✅ terminée (commit `68407f8`) — **première tranche UI du projet** : socle applicatif (vrai `main.dart`, `composition/providers.dart`, GoRouter + `AppShell` + `SessionSwitcher` persistant via `shared_preferences`), 4 écrans (`sessions_list`, `session_form`, `echeancier`, `bareme`), `ui_mapper` = seul point lecture des enums domaine. `SessionRepository.watchMoisDe` ajouté (port + impl + fakes). **172 tests verts** (dont 4 widget shell), `flutter analyze` 0 issue, grep zéro texte/couleur en dur hors `core/`. **APK arm64 release built (22,1 Mo)** → install testée sur l'appareil pour clôture finale. Reportés/ledgerés : détail dû-par-famille (→ F4), auteur/horodatage barème (→ identité 5.2). |
| 18/12/2026 | 2.2 | ✅ terminée (commit `9bd806e`) — `MembershipService` : entrée/sortie/transfert d'adhésion avec effet au 1er du mois suivant (règles 5-6, D30), transfert F→G en une seule opération sans écriture financière (`fin_effet` F = `debut_effet` G, règle 8, D15), événement tardif = max(1er suivant, premier mois non ouvert) (règle 7), dernier membre parti → famille `sortie` + adhésion `sortieFamille` + crédit en attente exposé (§4.6, règle 10, y compris après transfert), O3 = erreur explicite, jamais de réactivation. Queries `effectifAu` (D2) + `watchMembresActifs`. Port `FamilleRepository` +2 méthodes (impl Drift + fake). **187 tests verts** (13 service + 2 SQLite réel), `membership_service.dart` **0 ligne non couverte**, analyze 0 issue. Moteur pur : pas d'APK (règle build), le montant exact du crédit en attente vient en 3.x. |
| 18/12/2026 | 2.3 | ✅ terminée (commit `38f759d`) — `ReconductionService` : `reconduireFamille` / `reconduireEnBloc` **atomique** (§4.5.4), adhésion `planifiee` effet au 1er mois de la nouvelle session (règle 4, D8) // O4 pending ; `activerAdhesionsPlanifiees` = la bascule O4 pour l'automate 3.1 (garde temporelle au 1er du 1er mois, ancienne → `venueATerme` clôturée à la **veille** de l'effet, nouvelle → `active` : jamais deux actives, D10 vérifié sur SQLite réel via l'index partiel) ; `watchFamillesActives` = liste de reconduction (familles `sortie` jamais proposées, O3). Port +1 méthode (`adhesionsPlanifieesDeSession`). **198 tests verts** (9 service **0 ligne non couverte** + 2 SQLite réel), analyze 0 issue. Moteur pur : pas d'APK. |
| 18/12/2026 | 3.1 | ✅ terminée (commit `504ec35`) — `OuvertureMoisService.openMonth()` : l'automate central (D31). Cycle = bascule O4 (2.3) → clôtures échues (§4.1) → **mois dus ouverts dans l'ordre chronologique** (rattrapage du démarrage) ; **un mois = une transaction unique** (calculs hors transaction, base `READ UNCOMMITTED`). Par famille dont l'adhésion couvre le 1er (règle 12, fin exclusive) : `effectif au 1er × barème en vigueur` → `ObligationMensuelle` **figée** `en_attente` (D28, D31). Idempotence `moisEstOuvert` + index `ux_obligation_non_annulee`. La famille n'est factifiée qu'à partir de son **1er mois d'existence** (`debut_effet`). Hook `onMoisOuvert` = accroche exacte du FIFO crédit (branche 4.1, règle 18). `total_ajustements` **non stocké** (D34, vue `obligation_detail`). Nouveaux ports : `majMois`/`cloturerSessionsEchues` (session), `adhesionsCouvrantMois`/`adhesionsPlanifieesDeToutesSessions`/`moisEstOuvert`/`ouvrirMois` (famille) + `ObligationRepository` (+ impl Drift). **210 tests verts** (10 service **0 ligne non couverte** + 2 SQLite réel index unique), analyze 0 issue. Moteur pur : pas d'APK. |
| 18/12/2026 | 3.2 | ✅ terminée (commit `8e2ae3e`) — **UI F3**, premier APK arm64 (22,3 Mo) de la feature. Carte `OuvrirMoisCard` (route `/mois`) : liste les mois en retard de toutes les sessions actives, CTA **Ouvrir le mois** → confirmation → `openMonth()` → SnackBar résumé ; rattrapage multi-mois annoncé. `MoisDetailPage` (`/mois/:id`) : dû **net** par famille (vue `obligation_detail`), `ObligationStatusChip`, **total du mois** sommé sur les lignes affichées. `FamilleObligationsPage` (`/familles/:id/obligations`) : 12 derniers mois, récent d'abord. `AppShell` : **NavigationBar** 2 destinations (la navigation ne dépend plus de l'URL tapée). Nouveaux `StreamProvider` réactifs → listes à jour sans refresh. `AppDatabase.watchObligationsDuMois` + `watchObligationsByFamilleAvecNom`, port `SessionRepository.watchMoisEnRetard` (+ 3 fakes). **211 tests verts** (+1 widget test F3 de bout en bout : CTA → confirmation → dûs créés → détail → drill-down), analyze 0 issue. |
| 18/12/2026 | 5.3 | ✅ terminée (périmètre réduit, validé dans la restructuration) — thème Material 3 seed unique + `AppSemantiques` (ThemeExtension entree/sortie/attention/info par brightness), `AppSpacing/AppRadius/AppSizes`, `AppTexts` (libellés centralisés FR ; migration ARB possible sans toucher les écrans), `AppFormats` (entiers + Ar, dd/MM/yyyy, mois FR), 5 widgets de base (`SectionCard`, `StatusChip`, `AmountText`, `AppButton`, `EmptyState`). 19 tests core verts, suite 168/168, grep zéro `Color(0x…` hors `app_colors.dart`. Reportés et ledgerés : `TextTheme` complet + galerie `/gallery` (viendront avec le shell 1.3 qui apporte les routes). |
| 17/12/2026 | Plan | 🔀 **Restructuration UI** (validée par le partenaire) : une feature = moteur + UI utilisable dans l'APK. Création de 1.3 / 2.4 / 3.2 / 4.4 (tranches UI par feature) ; 5.4, 5.5 et 5.6 sont absorbées (bandeaux en tête de leurs documents) ; 5.3 maintenue mais réduite, just avant 1.3. Ordre réel : 2.2 → 2.3 → 5.3 → 1.3 → 2.4 → 3.1 → 3.2 → 4.1 → 4.2 → 4.3 → 4.4 → 5.2. Premier APK arm64 (compteur, signature debug) livré le 17/12 — ne contenait que le moteur : l'origine de la décision. |
| 17/12/2026 | 2.1 | ✅ terminée, commits d810a17 + 220fb4d — 149 tests verts, **0 ligne manquante** sur les fichiers 2.1 (service + dépôt + modèles). `FamilleService` : `creerPersonne` indépendante, `creerFamille` **atomique** (famille + adhésion session + membres, garde règle 10), renommages famille/personne journalisés champ par champ (règle 31), sortie jamais suppression (D19). Horloge **injectée** (`values/horloge.dart`, fourni hors domaine) — le test d'architecture tient. Gardes D10 (index partiel) et D19 (trigger) vérifiées sur SQLite réel. NB : tranche moteur seule ; l'écran correspondant est la tâche 2.4. |
| 17/12/2026 | 1.2 | ✅ terminée, commit de2a2f5 — 107 tests verts, 100 % couverture barème. Passage de témoin atomique (`temoin`), correction sur place en brouillon (jamais de DELETE, D19), sémantique `date_fin` **inclusive** (dernier jour du mois couvert) cohérente avec `SessionMois.fin`. |
| 17/12/2026 | 1.1 | ✅ terminée, commit ebc91fb — 79 tests verts ; couverture 100 % du cycle de vie (modèle, échéancier, service, dépôt). `cloturerSessionsEchues()` est déjà prête pour l'automate 3.1 ; trigger spécial `session_mois` : DELETE des mois toléré tant que la session est brouillon (régénération de l'échéancier), interdit dès la validation. |
| 17/12/2026 | 5.1 | ✅ terminée, commit 1413788 — 50 tests verts (domaine + gardes base + réactivité streams + architecture). Réserves : DoD « Web/WASM » à confirmer au premier build web ; `daos/`/`repositories/` livrés par les tâches qui les consomment. |
| 17/12/2026 | 5.1 | Écarts documentés : versions épinglées à Flutter 3.38 (riverpod 2.6.1, go_router 14.8, drift 2.31) ; `lib/data/repositories/` sera créé par la première tâche qui en a besoin (1.1) ; mappers/streams dans `database.dart` (`ObligationDetail`, `TransactionEntry`) ; période d'effet **vide** (`finEffet == debutEffet`) admise pour représenter la règle 9 ; vue `obligation_detail` ajoutée (dû net calculé réactif). |

### Blocages en cours

| Date | Tâche | Blocage | Attend quoi ? |
|------|-------|---------|---------------|
| — | — | — | — |

---

## F1 — Sessions & Périodes de cotisation
*Objectif métier : définir, valider et faire évoluer les périodes et les prix.*
| Tâche | Document | Dépend de | Statut |
|-------|----------|-----------|--------|
| 1.1 — Cycle de vie d'une session (moteur) | [1-1-cycle-vie-session.md](1-1-cycle-vie-session.md) | 5.1 | ✅ |
| 1.2 — Barème versionné (moteur) | [1-2-bareme-versionne.md](1-2-bareme-versionne.md) | 1.1 | ✅ |
| 1.3 — **UI Sessions & Barème** (1ʳᵉ app utilisable) | [1-3-ui-sessions-bareme.md](1-3-ui-sessions-bareme.md) | 5.3, 1.1, 1.2 | ✅ |

## F2 — Familles & Membres (cotisation solidaire)
*Objectif métier : qui cotise, quand ça compte, comment on change de session.*
| Tâche | Document | Dépend de | Statut |
|-------|----------|-----------|--------|
| 2.1 — Familles & Personnes (moteur) | [2-1-familles-personnes.md](2-1-familles-personnes.md) | 5.1, 1.1 | ✅ |
| 2.2 — Mouvements de membres (moteur d'effet) | [2-2-membres-mouvements.md](2-2-membres-mouvements.md) | 2.1 | ✅ |
| 2.3 — Reconduction des familles (moteur) | [2-3-reconduction.md](2-3-reconduction.md) | 2.2, 1.1 | ✅ |
| 2.4 — **UI Familles & Membres** | [2-4-ui-familles-membres.md](2-4-ui-familles-membres.md) | 1.3, 2.2, 2.3 | ✅ |

## F3 — Facturation mensuelle
*Objectif métier : chaque 1er du mois, le dû de chaque famille naît, figé et définitif.*
| Tâche | Document | Dépend de | Statut |
|-------|----------|-----------|--------|
| 3.1 — Ouverture de mois (moteur) | [3-1-ouverture-mois.md](3-1-ouverture-mois.md) | 1.2, 2.2 | ✅ |
| 3.2 — **UI Ouverture de Mois & Facturation** | [3-2-ui-ouverture-mois.md](3-2-ui-ouverture-mois.md) | 3.1, 2.4 | ✅ |

## F4 — Argent en caisse
*Objectif métier : encaisser et laisser le système lettrer ; sortir uniquement sur demande ; régulariser sans réécrire.*
| Tâche | Document | Dépend de | Statut |
|-------|----------|-----------|--------|
| 4.1 — Encaissements (Versement & FIFO) | [4-1-inbound-money.md](4-1-inbound-money.md) | 3.1 | ✅ |
| 4.2 — Sorties de caisse (Decaissement, remboursement, contre-passation) | [4-2-outbound-money.md](4-2-outbound-money.md) | 4.1 | ⬜ |
| 4.3 — Ajustements & remboursement de cotisation | [4-3-adjustment-engine.md](4-3-adjustment-engine.md) | 4.1, 4.2 | ⬜ |
| 4.4 — **UI Caisse** (+ tableau de bord) | [4-4-ui-caisse.md](4-4-ui-caisse.md) | 4.1–4.3, 3.2 | ✅ |

## T5 — Transverse (technique : fondations, accès, design system)
*Ce ne sont pas des objectifs métier ; ils sont listés à la fin mais 5.1 s'exécute en premier.*
| Tâche | Document | Dépend de | Statut |
|-------|----------|-----------|--------|
| 5.1 — Fondations : domaine + Drift/SQLite | [5-1-fondation-domaine-persistence.md](5-1-fondation-domaine-persistence.md) | — (**première à exécuter**) | ✅ |
| 5.2 — Identité & accès local | [5-2-acces-local.md](5-2-acces-local.md) | 5.1 | ⬜ |
| 5.3 — Design System (réduit : thème + composants) | [5-3-design-system.md](5-3-design-system.md) | — (**juste avant 1.3**) | ✅ |
| ~~5.4 — Shell global~~ | [5-4-shell-navigation.md](5-4-shell-navigation.md) | — | **absorbée par 1.3** |
| ~~5.5 — State & Routing~~ | [5-5-state-routing.md](5-5-state-routing.md) | — | **absorbée (dès 1.3)** |
| ~~5.6 — Écrans métier~~ | [5-6-ecrans-metier.md](5-6-ecrans-metier.md) | — | **répartie en 1.3/2.4/3.2/4.4** |

---

## Ordre d'exécution réel

```
5.1 → 1.1 → 1.2 → 2.1 → 2.2 → 2.3 → 5.3 → 1.3 (1ᵉʳ APK utilisable) → 2.4
    → 3.1 → 3.2 → 4.1 → 4.2 → 4.3 → 4.4 → 5.2
```

---

## Traçabilité README.md → Tâches

### Règles de gestion (§3)

| Règle | Contenu | Tâches |
|-------|---------|--------|
| 1 | Valider une session, dates figées | 1.1 |
| 2 | Barème versionné, 1er de mois, historique | 1.2 |
| 3 | Chevauchement interdit, 1 adhésion ACTIVE | 1.1, 2.1 |
| 4 | Reconduction, effet 1er mois nouvelle session | 2.3 |
| 5–6 | Mois d'effet, mois de l'événement dû en entier | 5.1, 2.2 |
| 7 | Événement tardif, max(), régularisation par ajustement | 2.2, 3.1, 4.3 |
| 8 | Transfert F→G, une opération, zéro argent | 2.2 |
| 9 | Cotisation solidaire | 2.2 |
| 10 | Sortie de la famille | 2.2 |
| 11–12 | Ouverture : dû figé, obligation = période d'effet | 3.1 |
| 13 | Pas d'arriéré rétroactif | 2.2 |
| 14–20 | Versement, imputation, FIFO, invariants, crédit ≥ 0 | 4.1 |
| 21–24 | Crédit, décaissement, motifs, plafonds | 4.2 |
| 25–26 | Ajustement, remboursement de cotisation | 4.3 |
| 27–29 | Résiliation famille | 2.2, 4.2 |
| 30 | Soft delete généralisé | 5.1 |
| 31 | Corrections (contre-passation / ajustement / JournalAudit) | 5.1, 4.2, 4.3, 2.4 |

### Décisions (D1–D34)

| Décisions | Sujet | Tâches |
|-----------|-------|--------|
| D1, D11, D33 | Versement vs Imputation, lettrage automatique | 4.1 |
| D2, D30 | Effectif au 1er, transaction claire | 5.1, 2.2, 3.1 |
| D3, D22 | Liquidation résiliation | 2.2, 4.2 |
| D4, D15 | Transfert sans mouvement d'argent | 2.2 |
| D5 | Pas d'arriéré rétroactif | 2.2 |
| D6, D16, D20 | Crédit famille, jamais forcé | 4.1, 4.2 |
| D7 | FIFO mois ouverts, inter-sessions | 4.1 |
| D8, D13 | Rollover, reconduction 100 % opérateur | 2.3 |
| D9 | Barème versionné | 1.2 |
| D10 | Une adhésion ACTIVE, pas de chevauchement | 1.1, 2.1, 5.1 |
| D12, D23, D24, D26 | Decaissement distinct, motif obligatoire | 5.1, 4.2 |
| D14 | Cotisation solidaire, dernier membre | 2.2 |
| D17, D19 | JournalAudit, soft delete | 5.1 |
| D18 | Ce qui est écrit fait foi (plafonds système) | 4.2 |
| D27 | Entiers sans virgule | 5.1 |
| D28 | Contre-passation, `remplaceId` | 5.1, 4.2 |
| D29 | Pas de solde négatif : refus + anomalie d'abord | 5.1, 4.1, 4.2 |
| D31 | Ouverture de mois idempotente | 3.1 |
| D32 | Deux motifs de remboursement plafonnés | 4.2 |
| D34 | Ajustement, libération vers crédit | 4.3 |

### Points ouverts & conflits (§7) — politique appliquée

| # | Traitement dans les tâches | Statut décision |
|---|---------------------------|-----------------|
| C1 | `remplaceId` provisoire (a), isolé dans une migration (5.1) | ⏳ provisoire |
| C2 | Stratégie injectable, option (b) par défaut, sans verrouiller le code (4.3) | ⏳ à trancher |
| O1 | Option (a) provisoire (session active), marqué `// O1 pending` (4.2) | ⏳ provisoire |
| O2 | Option (a) provisoire (toujours mois suivant), helper central (5.1, 2.2) | ⏳ provisoire |
| O3 | **Non implémenté** — erreur explicite, rien n'est inventé (2.2) | ⏳ à trancher |
| O4 | Statut `planifiee` provisoire, bascule par l'automate (2.3, 3.1) | ⏳ provisoire |
| O5 | Partiellement traité : `encaissePar`/`traitePar` = référence Utilisateur (5.2) | ⏳ partiel |
| O6 | Ajustement à la hausse refusé, défaut règle 25 (4.3) | ⏳ provisoire |
| O7 | Transaction atomique sans FIFO entre (1) et (2), test dédiée (4.3) | ⏳ provisoire |

> **Règle d'or** : aucune tâche n'invente de comportement sur un point ouvert. Tout choix provisoire est marqué en code (`// O4 pending`, etc.) et centralisé pour changer sans refactoriser. Quand un point est tranché : passer sa ligne à `✅ tranché (option X, date)`, mettre à jour la/les tâche(s) concernée(s) et logger dans le journal d'avancement.

### Exemples de référence — tests d'acceptation obligatoires

| Exemple README | Testé dans | Test écrit ? |
|----------------|-----------|--------------|
| §4.9 Contre-passation refusée (D29) | 4.2 (DoD) | ✅ |
| §5.1 Famille Rakoto | 3.1 + 4.1 (DoD) | ✅ |
| §5.2 Transfert F→G | 2.2 (DoD) | ✅ |
| §5.3 Remboursement partiel de cotisation | 4.3 (DoD) | ✅ |
