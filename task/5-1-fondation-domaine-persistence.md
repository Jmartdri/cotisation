# Tâche 5.1 — Fondations : Modèle de Domaine & Persistance

**Objectif** : Poser le socle technique sur lequel toutes les features métier s'appuient : entités Dart pur (invariants encapsulés) + schéma SQLite/Drift réactif. **À exécuter en premier**, même si elle est documentée en dernier (ce n'est pas un objectif métier).
**Transverse** — Infrastructure
**Dépend de** : — (première tâche de fait)
**Priorité** : P0

---

## 1. Value Objects & enums (domaine pur, zéro import Flutter/Drift)

- [ ] `Montant` — `int` strictement positif à la saisie ; dérivés `>= 0`. **Jamais de flottant** (D27)
- [ ] `MoisCalendaire` — enum JANV…DECEMBRE
- [ ] `PeriodeEffet(debutEffet, finEffet)` — `finEffet` exclusive, toujours un 1er de mois ; `couvre(premierDuMois)`
- [ ] `moisSuivant(date)` — helper unique du mois d'effet (D30). **O2 provisoire** : toujours le mois suivant, même si daté du 1er (option a) — centralisé ici
- [ ] Enums de statut : `StatutSession`, `StatutSessionMois (aVenir/ouvert)`, `StatutFamille (active/sortie)`, `StatutAdhesionCotisation (active/resilee/sortieFamille/venueATerme [+planifiee — O4])`, `StatutObligation (enAttente/partiel/solde/annulee)`, `StatutEcriture (valide/annule)`, `MotifDecaissement` (obligatoire, D26), `MotifFinAdhesion`

## 2. Entités immuables (README §2, champ à champ)

`Session`, `Barème`, `SessionMois`, `Personne`, `Famille`, `AdhesionFamille`, `AdhesionCotisation`, `ObligationMensuelle` (+ `montantDuNet` calculé), `Versement`, `Decaissement`, `DecaissementBeneficiaire`, `AjustementObligation`, `Imputation`, `JournalAudit`

- [ ] Invariants encapsulés aux usines : montants saisis `> 0`, `finEffet` = 1er de mois exclusif, `dateDebut` barème = 1er de mois, `montantDue = barème × effectif`, lien contre-passation = **`remplaceId`** (C1 provisoire a)

## 3. Schéma Drift/SQLite + DAOs réactifs

- [ ] Une table par entité ; `SoldeFamille` = **vue, pas table** : `crédit = Σ versements valides − Σ imputations valides − Σ décaissements valides motif remboursement` (toujours `>= 0`, D29)
- [ ] Contraintes : UNIQUE partiels (« une seule adhésion ACTIVE par famille », « UNIQUE(adhesionCotisationId, sessionMoisId) parmi non annulées »), FK `RESTRICT`, **aucun DELETE** (soft delete, D19)
- [ ] **Interdiction d'UPDATE** sur les montants de `Versement`, `Decaissement`, `Imputation`, `AjustementObligation` (D28)
- [ ] Streams réactifs : `watchSoldeFamille`, `watchObligationsByFamille` (ordre FIFO `SessionMois.debut` croissant, inter-sessions), `watchTransactionsByFamille`, `watchEffectifAu`
- [ ] `JournalAudit` : helper `audite(objet, id, operation, champ, avant, après, auteur, motif)` utilisé par toute modification directe (règle 31)
- [ ] **Note DDL** : le README liste C1–C2 et O1 comme bloquants pour le DDL. C1 a un choix provisoire (a) qui détermine la colonne `remplaceId` ; C2 et O1 sont de la logique, pas du schéma → le schéma peut être figé. Si C1 bascule, une migration dédiée isolée la change.

## Livrables

- `lib/domain/models/`, `lib/domain/values/`
- `lib/data/datasources/database.dart`, `lib/data/daos/`, `lib/data/repositories/`
- `test/domain/values/` + tests de réactivité des Streams

## Critères d'acceptation (DoD)

- [ ] Aucune entité instanciable avec un montant saisi `<= 0` ; `Montant` est un `int`.
- [ ] 0 import `flutter/` ou `drift/` dans `domain/` (test d'architecture).
- [ ] Migration initiale OK sur mobile, desktop et Web/WASM.
- [ ] Deux adhésions `active` même famille → refus base.
- [ ] `watchSoldeFamille` émet automatiquement après insertion d'un versement.
- [ ] `moisSuivant(31/01/2026) == 01/02/2026` (cas limites : déc→janv, bissextile).
