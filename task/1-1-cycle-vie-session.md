# Tâche 1.1 — Cycle de vie d'une Session

**Objectif métier** : Définir et piloter les périodes de cotisation (ce que l'opérateur valide, fige, puis clôture).
**Feature** : F1 — Sessions & Périodes de cotisation
**Dépend de** : [5.1 Fondations](5-1-fondation-domaine-persistence.md)
**Priorité** : P0
**Statut** : ✅ terminée le 17/12/2026 (commit ebc91fb — 79 tests verts, couverture 100 % domaine session)

---

## Ce que l'utilisateur doit pouvoir faire

1. Créer une session en **brouillon** (libellé, dates, nb de mois) → l'échéancier des mois se génère.
2. Corriger une session **tant qu'elle est brouillon** ; ne plus pouvoir toucher aux dates ensuite.
3. **Valider** la session (`brouillon → active`) — dates figées.
4. Voir l'échéancier mois par mois (Janvier → Décembre, séquence 1..n).
5. La session se **clôture** à sa date de fin (`active → cloturee`).

## Travaux

### Commands (domaine, CQRS) — `SessionService` (`domain/services/session_service.dart`)
- [x] `CreateSession(libelle, dateDebut, dateFin, nbMois)` → `brouillon` + génère les `SessionMois` (sequence 1..nbMois, enum mois, debut/fin, statut `a_venir`)
- [x] `UpdateSessionDraft(...)` — autorisé **uniquement** en `brouillon` (règle 1, §4.1) ; recale l'échéancier si les dates changent
- [x] `ValidateSession(id)` → `active`, dates figées ; garde `chevauchant()` avant bascule
- [x] `CloseSession(id)` → `cloturee` (déclenchée à `dateFin` par l'automate de la tâche 3.1, idempotent) — + `cloturerSessionsEchues(maintenant)` prêt pour 3.1

### Invariants (README §3.1, §4.1)
- [x] **Chevauchement de sessions interdit** (règle 3, D10) — refus commande (`OverlapError`) + garde base (trigger, testé)
- [x] `nbMois == écart de mois entre dateDebut et dateFin` (usine `Session.brouillon`)
- [x] Session active/clôturée : modification des dates rejetée (`IllegalTransitionError`)
- [x] Ordonnancement : `SessionMois.debut` croissant = ordre FIFO global (règle 17) — tri `sequence`/`debut` côté dépôt

## Livrables (réalisé)

- `domain/repositories/session_repository.dart` (port) · `domain/services/session_service.dart` · `data/repositories/session_repository_impl.dart`
- Trigger spécial `session_mois` : DELETE autorisé **tant que la session est brouillon** (régénération de l'échéancier), interdit dès la validation (D19)
- `test/domain/services/session_service_test.dart` (fake repo 100 % domaine) · `test/data/session_repository_test.dart` (bout-en-bout SQLite) · `test/domain/models/session_mois_test.dart`

## Critères d'acceptation (DoD)

- [x] Session 01/01/2026 × 12 mois → 12 `SessionMois` (JANV→DECEMBRE, sequence 1..12).
- [x] Double validation → erreur de transition illégale.
- [x] Modification dates session `active` → refus.
- [x] S2 `[06/2026..05/2027]` avec S1 `[01/2026..12/2026]` → **refusé** (chevauchement), le brouillon S2 reste intact.
- [x] Couverture unit tests cycle de vie : 100 % (`session.dart`, `session_mois.dart`, `session_service.dart`, dépôt : aucune ligne non couverte).
