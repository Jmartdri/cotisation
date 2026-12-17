# Tâche 5.2 — Identité & Accès Local

**Objectif** : Savoir **qui saisit** — les écritures financières (`encaisse_par`, `traite_par`) référencent un utilisateur réel, plus de texte libre (ferme une partie du point O5).
**Transverse** — Accès
**Dépend de** : [5.1 Fondations](5-1-fondation-domaine-persistence.md)
**Priorité** : P1

---

## Travaux

- [ ] Entité `Utilisateur(id, nom, role, createdAt)` + table Drift
- [ ] Interface domaine `AuthRepository` : `login(pin) / logout() / currentUser()` — la V2 Supabase branchera sa propre implémentation sans toucher au domaine
- [ ] PIN/mot de passe haché (`crypto` + `flutter_secure_storage`), jamais en clair
- [ ] Session locale persistée (survit au redémarrage)
- [ ] `authControllerProvider` (`AsyncNotifier`) : `unauthenticated / authenticated / loading`
- [ ] `logout()` = purge des providers scopés utilisateur (cf. `state_management.md` §3.1)
- [ ] Rôles minimaux : `operateur` (saisie), `gestionnaire` (validation session, remboursements) — garde au niveau des Commands

## Critères d'acceptation (DoD)

- [ ] PIN jamais stocké en clair (test d'inspection base).
- [ ] `encaissePar`/`traitePar` = id utilisateur ( FK, plus de texte libre).
- [ ] Command interdite au rôle insuffisant → erreur métier typée.
- [ ] Logout purge l'état (test `ProviderContainer`).
