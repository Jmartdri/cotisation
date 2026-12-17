# Tâche 1.2 — Barème Versionné

**Objectif métier** : Fixer et faire évoluer le prix de la cotisation (par tête et par mois) sans jamais réécrire le passé.
**Feature** : F1 — Sessions & Périodes de cotisation
**Dépend de** : [1.1 Cycle de vie](1-1-cycle-vie-session.md)
**Priorité** : P0
**Statut** : ✅ terminée le 17/12/2026 (commit de2a2f5 — 107 tests verts, couverture 100 % domaine barème)

---

## Ce que l'utilisateur doit pouvoir faire

1. Définir le barème d'une session (montant/tête/mois).
2. Changer le montant **en cours de session** : l'ancien montant reste l'historique, le nouveau s'applique au mois de sa `date_debut`.
3. Consulter l'historique des montants d'une session.

## Travaux

### Commands — `BaremeService` (`domain/services/bareme_service.dart`)
- [x] `changerMontant(sessionId, montant, dateDebut)` — **passage de témoin atomique** (`BaremeRepository.temoin`) : l'ancien borne sa `dateFin` (dernier jour du mois précédent, inclusif) et passe `actif = false`, le nouveau naît au 1er de `dateDebut`. Montant d'origine **jamais modifié** (D9)
- [x] En `brouillon` : `definirBaremeBrouillon` — le barème est une ligne unique **corrigée sur place** (jamais supprimée, D19)

### Invariants (README §3.1 règle 2, D9)
- [x] `dateDebut` = **1er d'un mois** (usine `Bareme.creer`)
- [x] Périodes **non chevauchantes** : refus commande si le nouveau ne suit pas l'actif (`OverlapError`) + bornes de la session vérifiées ; garde base `ux_bareme_actif` (1 actif/session, testée)
- [x] **Un seul enregistrement actif à la fois** par session (index partiel + transaction qui désactive avant d'insérer)
- [x] Historique immuable (trigger anti-DELETE + montant figé) ; `bareme_id` tracé sur chaque obligation — posé par 3.1
- [x] Session **clôturée** : plus aucun changement (extension logique de D9)

### Queries
- [x] `baremeActif(sessionId)`
- [x] `baremeAppliqueAu(sessionId, premierDuMois)` — consommé par l'ouverture de mois (3.1)
- [x] `watchHistoriqueBaremes(sessionId)` → Stream (tri `dateDebut` croissant)

## Livrables (réalisé)

- `domain/repositories/bareme_repository.dart` · `domain/services/bareme_service.dart` · `data/repositories/bareme_repository_impl.dart`
- `Bareme.copyWith` ajouté (correction brouillon + retour d'id)
- Tests : `bareme_service_test.dart` (fakes, 100 % service), `bareme_repository_test.dart` (SQLite : témoin atomique, ux_bareme_actif, D19, watch), `bareme_test.dart` (modèle)

## Critères d'acceptation (DoD)

- [x] Barème débutant le 15 du mois → **refusé**.
- [x] Deux périodes qui se recoupent d'un seul jour → **refusé** (commande) ; deux actifs simultanés → **refusés base**.
- [x] Changement au 01/03 : `baremeAppliqueAu(01/02)` = ancien (clos au 28/02), `(01/03)` = nouveau.
- [x] L'ancien enregistrement reste consultable, montant d'origine intact.
- [x] Couverture unit tests : 100 % (service, modèle, dépôt — aucune ligne non couverte).

## Note d'implémentation

Sémantique retenue pour `date_fin` du barème : **inclusive** (dernier jour du mois couvert), cohérente avec `SessionMois.fin`. Le barème actif courant a `dateFin = null` = « toujours en vigueur » jusqu'au prochain témoin.
