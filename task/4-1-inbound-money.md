# Tâche 4.1 — Encaissements (Versement & Imputation FIFO)

**Objectif métier** : L'opérateur **encaisse**, le système **lettre**. On saisit un montant, le système décide sur quels mois il s'applique — jamais l'inverse.
**Feature** : F4 —Argent en caisse (encaisser, décaisser, régulariser)
**Dépend de** : [3.1 Ouverture de mois](3-1-ouverture-mois.md)
**Priorité** : P0 — cœur financier

---

## Objectif

Implémenter l'encaissement (`Versement`) et le **lettrage automatique FIFO** (`Imputation`), avec calcul réactif du crédit famille.

## Travaux

### 1. Command `RecordVersement(familleId, payeurId, montant, date, ref, encaissePar)`
- [x] `montant > 0`, jamais de négatif, jamais de type remboursement (règle 14)
- [x] Écrit la ligne `Versement` (statut `valide`), **jamais modifiée après** (D28)
- [x] Déclenche l'imputation FIFO immédiate (**déclencheur a**) dans la même transaction

### 2. Algorithme FIFO (`fifo_engine.dart` — pur, testable seul)
- [x] Cible : obligations `enAttente` ou `partiel` de la famille dont le mois est **ouvert** uniquement (règle 16) ; `solde` et `annulee` ignorées
- [x] Ordre : `SessionMois.debut` croissant, **y compris entre sessions** (arriéré des sessions précédentes épongé d'abord, règle 17)
- [x] Montant par obligation : `min(resteDisponible, montantDuNet − montantPaye)` (règle 19)
- [x] Crée les lignes `Imputation(versementId, obligationId, montant, seqFifo)` ; maj `montantPaye` et statut : `solde` si `montantPaye == montantDuNet`, sinon `partiel`
- [x] Reliquat non absorbé → **crédit famille** (vue `SoldeFamille`, jamais une table)
- [x] Rejouable : `replayFifo(familleId)` annule les imputations valides et les recrée — utilisé par la contre-passation (4.2)

### 3. Branchement du déclencheur b
- [x] Brancher `onMonthOpened` (tâche 3.1) : à l'ouverture d'un mois, imputer le crédit disponible (versements les plus anciens d'abord)

### 4. Queries
- [x] `watchSoldeFamille(familleId)` (crédit réactif, vue SQL Drift, `>= 0`)
- [x] `watchImputations(obligationId)` → Stream

### 5. Invariants (tests de propriété avec `test` + générateurs aléatoires)
- [x] `Σ imputations valides d'un versement ≤ montant du versement`
- [x] `montantPaye == Σ imputations valides de l'obligation ≤ montantDuNet`
- [x] `crédit = Σ versements valides − Σ imputations valides − Σ remboursements valides ≥ 0`

## Règles métier de référence (README.md)

- §3.4 règles 14–20 — §4.2 workflow — §5.1 exemple Rakoto
- D1, D6, D7, D11, D28, D29, D31, D33

## Livrables

- `lib/domain/services/financial/versement_service.dart`
- `lib/domain/services/financial/fifo_engine.dart` (sans I/O, 100 % pur)
- Unit tests dont **property-based tests** des invariants

## Critères d'acceptation (DoD)

- [x] Exemple §5.1 reproduit : 95 Ar le 12/01 → janvier soldé (40), février soldé par crédit (30), mars partiel −5 ; imputations 40+30+25 = 95, `seqFifo` 1,2,3.
- [x] Un versement n'impute **jamais** un mois `a_venir` (non ouvert).
- [x] Arriéré session 1 épongé avant les obligations de la session 2 (test multi-sessions).
- [x] L'ouverture d'un mois consomme le crédit existant automatiquement (déclencheur b).
- [x] Property tests : sur 1000 scénarios aléatoires, les 3 invariants tiennent toujours.
- [x] `fifo_engine` : 0 import base de données ; couverture 100 %.
