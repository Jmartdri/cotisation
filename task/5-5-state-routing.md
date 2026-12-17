# ⚠️ Tâche absorbée — voir [1.3 UI Sessions & Barème](1-3-ui-sessions-bareme.md)

Décision du 17/12/2026 : passage à la **tranche verticale**. Le câblage Riverpod/GoRouter de cette tâche est livré par **1.3** (premières routes + conventions d'état) puis étendu par **2.4** (routes familles), **3.2** (mois) et **4.4** (transactions). Le contenu ci-dessous reste la référence de conventions (state_management.md) applicable dès 1.3.

---

# Tâche 5.5 — State & Routing (Riverpod / GoRouter)

**Objectif** : Câbler l'état et la navigation selon `state_management.md` : routes gardées, providers scopés, Streams Drift branchés.
**Transverse** — UI
**Dépend de** : [5.4 Shell](5-4-shell-navigation.md)
**Priorité** : P0

---

## Travaux

### GoRouter
- [ ] Routes : `/login` (hors shell) ; shell : `/dashboard`, `/sessions`, `/sessions/:id`, `/familles`, `/familles/:id`, `/transactions`, `/transactions/versement`, `/transactions/decaissement`
- [ ] `redirect` : non authentifié → `/login` ; authentifié sur `/login` → `/dashboard`
- [ ] Titres de route centralisés (alimentent l'AppBar) ; deep-links Web (URL partageable sur WASM)

### Conventions Riverpod (cf. state_management.md)
- [ ] `Provider` globaux : database, authRepository, services domaine
- [ ] `StreamProvider(.family)` : toute Query (familles, obligations, solde, transactions) — `autoDispose` sauf globaux/auth
- [ ] `AsyncNotifier(Provider)` : tout Command handler (`SessionController`, `FamilleController`, `VersementController`, `DecaissementController`, `AdjustmentController`)
- [ ] Erreurs métier typées (`InsufficientCreditError`, `OverlapError`…) → messages via `AppTexts`, jamais d'écran rouge
- [ ] Règle : **aucun widget n'appelle Drift directement** (uniquement via providers)

### Performance & lifecycle
- [ ] `select()` contre les rebuilds inutiles
- [ ] `keepAlive` interdit sauf justification commentée
- [ ] `ProviderObserver` (debug) sur les providers en échec

## Critères d'acceptation (DoD)

- [ ] Route protégée sans auth → redirect `/login` (test).
- [ ] Insertion base hors UI → l'écran abonné se met à jour sans refresh (test Stream → provider → widget).
- [ ] Erreur métier → `SnackBar` lisible.
- [ ] Logout → providers scopés invalidés (test `ProviderContainer`).
