# Tâche 5.1 — Fondations : Modèle de Domaine & Persistance

**Objectif** : Poser le socle technique sur lequel toutes les features métier s'appuient : entités Dart pur (invariants encapsulés) + schéma SQLite/Drift réactif. **À exécuter en premier**, même si elle est documentée en dernier (ce n'est pas un objectif métier).
**Transverse** — Infrastructure
**Dépend de** : — (première tâche de fait)
**Priorité** : P0
**Statut** : ✅ terminée le 17/12/2026 (50 tests verts)

---

## 1. Value Objects & enums (domaine pur, zéro import Flutter/Drift)

- [x] `Montant` — `int` strictement positif à la saisie ; dérivés `>= 0`. **Jamais de flottant** (D27)
- [x] `MoisCalendaire` — enum JANV…DECEMBRE
- [x] `PeriodeEffet(debutEffet, finEffet)` — `finEffet` exclusive, toujours un 1er de mois ; `couvre(premierDuMois)`. **Période vide admise** (`finEffet == debutEffet`) : c'est la représentation de la règle 9 (entré-sorti sans franchir un 1er → n'a jamais compté)
- [x] `moisSuivant(date)` — helper unique du mois d'effet (D30). **O2 provisoire** : toujours le mois suivant, même si daté du 1er (option a) — centralisé ici
- [x] Enums de statut : `StatutSession`, `StatutSessionMois (aVenir/ouvert)`, `StatutFamille (active/sortie)`, `StatutAdhesionCotisation (+planifiee — O4)`, `StatutObligation`, `StatutEcriture`, `StatutImputation`, `MotifDecaissement` (obligatoire, D26, avec booléen `debiteCredit`), `MotifFinAdhesion`
- [x] Erreurs métier typées (`errors.dart`) : `ValidationError`, `IllegalTransitionError`, `OverlapError`, `InsufficientCreditError` (avec `plafond`)

## 2. Entités immuables (README §2, champ à champ)

`Session`, `Barème`, `SessionMois`, `Personne`, `Famille`, `AdhesionFamille`, `AdhesionCotisation`, `ObligationMensuelle` (+ `montantDuNet` calculé), `Versement`, `Decaissement` (+ `DecaissementBeneficiaire`), `AjustementObligation`, `Imputation`, `JournalAudit`

- [x] Invariants encapsulés aux usines : montants saisis `> 0`, `finEffet` = 1er de mois exclusif, `dateDebut` barème = 1er de mois, `montantDue = barème × effectif`, lien contre-passation = **`remplaceId`** (C1 provisoire a)

## 3. Schéma Drift/SQLite + requêtes réactives

- [x] Une table par entité ; `solde_famille` = **vue, pas table** (crédit = Σ versements valides − Σ imputations valides − Σ décaissements valides motif remboursement)
- [x] Contraintes : UNIQUE partiels (adhésion ACTIVE par famille, barème actif par session, obligation non annulée, adhésion famille en cours par personne), PK compose `UNIQUE(session_id, sequence)`, FK `RESTRICT`, **trigger anti-DELETE** sur les 14 tables (D19)
- [x] Triggers **anti-UPDATE** des montants `Versement`/`Decaissement`/`Imputation`/`AjustementObligation` + du `montant_due`/`effectif`/`bareme_id` de l'obligation (D28/D31)
- [x] Trigger anti-chevauchement de sessions hors brouillon (règle 3, garde base)
- [x] Vue `obligation_detail` (ajout d'implémentation) : dû net calculé + famille + mois, pour les streams
- [x] Streams réactifs sur `AppDatabase` : `watchSoldeFamille`, `watchSoldesFamilles`, `watchObligationsByFamille` (FIFO `mois_debut` croissant), `watchTransactionsByFamille` (vue `transactions_famille`), `watchEffectifAu`
- [x] Helper **`journaliser(JournalAudit)`** (= « audite » du plan) — règle 31
- [x] **Note DDL** : C1 choix provisoire (a) → colonne `remplaceId` ; C2/O1 = logique, pas schéma. Si C1 bascule : migration dédiée isolée.

## Livrables (réalisé)

- `app/lib/domain/{values,models}/` + `app/lib/domain/errors.dart` — 0 import Flutter/Drift (test d'architecture)
- `app/lib/data/datasources/{database.dart, database.g.dart, converters.dart}`
- `app/test/` : 50 tests (domaine + schéma + réactivité + architecture)
- Écarts assumés : `daos/`/`repositories/` créés par la première tâche qui en consomme (1.1+) ; versions épinglées à Flutter 3.38 : drift 2.31 (`.map()` converters), riverpod 2.6.1, go_router 14.8

## Critères d'acceptation (DoD)

- [x] Aucune entité instanciable avec un montant saisi `<= 0` ; `Montant` est un `int`.
- [x] 0 import `flutter/` ou `drift/` dans `domain/` (test d'architecture).
- [~] Migration initiale OK sur le cible de tests (SQLite in-memory, Windows). **Web/WASM à confirmer au premier build web** (5.4+) — dérive notée au journal.
- [x] Deux adhésions `active` même famille → refus base (test).
- [x] `watchSoldeFamille` émet automatiquement après insertion d'un versement (test : 0 → 100).
- [x] `moisSuivant(31/01/2026) == 01/02/2026` + déc→janv + bissextile (tests).
