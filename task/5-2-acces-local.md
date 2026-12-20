# Tâche 5.2 — Identité & Accès Local

**Objectif** : Savoir **qui saisit** — les écritures financières (`encaisse_par`, `traite_par`) référencent un utilisateur réel, plus de texte libre (ferme une partie du point O5).
**Transverse** — Accès
**Dépend de** : [5.1 Fondations](5-1-fondation-domaine-persistence.md)
**Priorité** : P1

---

## Travaux

- [x] Entité `Utilisateur(id, nom, role, createdAt)` + table Drift — migration v4, compte gestionnaire seedé sans PIN (arbitrage 20/12), S27 (6.3) posera les PIN
- [x] Interface domaine `AuthRepository` : `login(pin) / logout() / currentUser()` — la V2 Supabase branchera sa propre implémentation sans toucher au domaine (+ `DepotUtilisateurs` pour la gestion des comptes par S24/S27)
- [x] PIN/mot de passe haché (`crypto` + `flutter_secure_storage`), jamais en clair — PBKDF2-HMAC-SHA256, sel 16 o, 100 k itérations, enveloppe auto-descriptive, comparaison temps constant
- [x] Session locale persistée (survit au redémarrage) — keystore via cache mémoire + rehydratation dans `main` avant `runApp` (un appel plateforme sous fake-async ne répond jamais ; la lecture doit être immédiate)
- [x] `authControllerProvider` (`AsyncNotifier`) : `unauthenticated / authenticated / loading`
- [x] `logout()` = purge des providers scopés utilisateur (cf. `state_management.md` §3.1) — l'identité courante est purgée ; les providers scopés ajoutés plus tard s'invalideront au même point
- [x] Rôles minimaux : `operateur` (saisie), `gestionnaire` (validation session, remboursements) — garde au niveau des Commands (`Authorisateur` injecté, `RoleInsuffisantError` typée ; la garde attend la restauration de session au lieu de refuser à tort)

## Critères d'acceptation (DoD)

- [x] PIN jamais stocké en clair (test d'inspection base).
- [x] `encaissePar`/`traitePar` = id utilisateur ( FK, plus de texte libre) — refonte des deux tables en v4 + `PRAGMA foreign_keys = ON` (sinon les FK SQLite sont décoratives) ; l'O1 « 1 codé en dur » est fermé côté écritures (repli bootstrap tant qu'aucun PIN n'existe).
- [x] Command interdite au rôle insuffisant → erreur métier typée.
- [x] Logout purge l'état (test `ProviderContainer`).
