# Index des Tâches — Cotisation Familiale

Découpé **par fonction = objectif métier** (F1–F4). Le transverse technique (fondations, accès, UI) est regroupé **à la fin** (T5) — à noter : la tâche 5.1 se déroule **en premier** malgré sa position.
Un document par tâche. Chaque document contient : Objectif métier, Dépendances, Travaux, Critères d'acceptation.

> **Source de vérité** : `README.md` (règles §3, workflows §4, exemples §5, décisions D1–D34, points ouverts §7).
> **Stratégie de test** : Unit Tests (Domaine/Logic) uniquement — voir `technical-feature.md`.

---

## Suivi d'implémentation

**Ce fichier est le tableau de bord d'avancement.** Règles de mise à jour :
1. Une tâche passe `⬜ → 🟡` **dès la première commit** qui l'implémente (ajouter la date et le lien commit dans le journal).
2. Une tâche passe `🟡 → ✅` **uniquement quand tous les critères d'acceptation (DoD) de son document sont vérifiés**, tests unitaires verts.
3. Une tâche `✅` ne revient en arrière que si un test DoD est cassé (le mentionner dans le journal).
4. Toute décision qui dévie du document (choix provisoire tranché autrement, etc.) est notée dans le journal **et** répercutée dans le document de la tâche.

**Légende** : ⬜ Non commencée · 🟡 En cours · ✅ Terminée (DoD vérifié) · ⛔ Bloquée (motif dans le journal)

**Avancement global : 4 / 15 (27 %)**

| ID | Tâche | Statut | Début | Fin | Commit(s) |
|----|-------|--------|-------|-----|-----------|
| 5.1 | Fondations : domaine + Drift/SQLite | ✅ | 17/12/2026 | 17/12/2026 | 1413788 |
| 1.1 | Cycle de vie d'une session | ✅ | 17/12/2026 | 17/12/2026 | ebc91fb |
| 1.2 | Barème versionné | ✅ | 17/12/2026 | 17/12/2026 | de2a2f5 |
| 2.1 | Familles & Personnes | ✅ | 17/12/2026 | 17/12/2026 | d810a17, 220fb4d |
| 2.2 | Mouvements de membres | ⬜ | — | — | — |
| 2.3 | Reconduction des familles | ⬜ | — | — | — |
| 3.1 | Ouverture de mois | ⬜ | — | — | — |
| 4.1 | Encaissements (Versement & FIFO) | ⬜ | — | — | — |
| 4.2 | Sorties de caisse | ⬜ | — | — | — |
| 4.3 | Ajustements & remboursement cotisation | ⬜ | — | — | — |
| 5.2 | Identité & accès local | ⬜ | — | — | — |
| 5.3 | Design System | ⬜ | — | — | — |
| 5.4 | Shell & sélecteur de session | ⬜ | — | — | — |
| 5.5 | State & Routing | ⬜ | — | — | — |
| 5.6 | Écrans métier | ⬜ | — | — | — |

### Journal d'avancement

| Date | Tâche | Événement |
|------|-------|-----------|
| 17/12/2026 | 2.1 | ✅ terminée, commits d810a17 + 220fb4d — 149 tests verts, **0 ligne manquante** sur les fichiers 2.1 (service + dépôt + modèles). `FamilleService` : `creerPersonne` indépendante, `creerFamille` **atomique** (famille + adhésion session + membres, garde règle 10), renommages famille/personne journalisés champ par champ (règle 31), sortie jamais suppression (D19). Horloge **injectée** (`values/horloge.dart`, fourni hors domaine) — le test d'architecture tient. Gardes D10 (index partiel) et D19 (trigger) vérifiées sur SQLite réel. |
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
| 1.1 — Cycle de vie d'une session | [1-1-cycle-vie-session.md](1-1-cycle-vie-session.md) | 5.1 | ✅ |
| 1.2 — Barème versionné | [1-2-bareme-versionne.md](1-2-bareme-versionne.md) | 1.1 | ✅ |

## F2 — Familles & Membres (cotisation solidaire)
*Objectif métier : qui cotise, quand ça compte, comment on change de session.*
| Tâche | Document | Dépend de | Statut |
|-------|----------|-----------|--------|
| 2.1 — Familles & Personnes | [2-1-familles-personnes.md](2-1-familles-personnes.md) | 5.1, 1.1 | ✅ |
| 2.2 — Mouvements de membres (moteur d'effet) | [2-2-membres-mouvements.md](2-2-membres-mouvements.md) | 2.1 | ⬜ |
| 2.3 — Reconduction des familles | [2-3-reconduction.md](2-3-reconduction.md) | 2.2, 1.1 | ⬜ |

## F3 — Facturation mensuelle
*Objectif métier : chaque 1er du mois, le dû de chaque famille naît, figé et définitif.*
| Tâche | Document | Dépend de | Statut |
|-------|----------|-----------|--------|
| 3.1 — Ouverture de mois | [3-1-ouverture-mois.md](3-1-ouverture-mois.md) | 1.2, 2.2 | ⬜ |

## F4 — Argent en caisse
*Objectif métier : encaisser et laisser le système lettrer ; sortir uniquement sur demande ; régulariser sans réécrire.*
| Tâche | Document | Dépend de | Statut |
|-------|----------|-----------|--------|
| 4.1 — Encaissements (Versement & FIFO) | [4-1-inbound-money.md](4-1-inbound-money.md) | 3.1 | ⬜ |
| 4.2 — Sorties de caisse (Decaissement, remboursement, contre-passation) | [4-2-outbound-money.md](4-2-outbound-money.md) | 4.1 | ⬜ |
| 4.3 — Ajustements & remboursement de cotisation | [4-3-adjustment-engine.md](4-3-adjustment-engine.md) | 4.1, 4.2 | ⬜ |

## T5 — Transverse (technique : fondations, accès, UI)
*Ce ne sont pas des objectifs métier ; ils sont listés à la fin mais 5.1 s'exécute en premier.*
| Tâche | Document | Dépend de | Statut |
|-------|----------|-----------|--------|
| 5.1 — Fondations : domaine + Drift/SQLite | [5-1-fondation-domaine-persistence.md](5-1-fondation-domaine-persistence.md) | — (**première à exécuter**) | ✅ |
| 5.2 — Identité & accès local | [5-2-acces-local.md](5-2-acces-local.md) | 5.1 | ⬜ |
| 5.3 — Design System | [5-3-design-system.md](5-3-design-system.md) | — (parallèle) | ⬜ |
| 5.4 — Shell global & sélecteur de session | [5-4-shell-navigation.md](5-4-shell-navigation.md) | 5.3, 5.2 | ⬜ |
| 5.5 — State & Routing (Riverpod/GoRouter) | [5-5-state-routing.md](5-5-state-routing.md) | 5.4 | ⬜ |
| 5.6 — Écrans métier | [5-6-ecrans-metier.md](5-6-ecrans-metier.md) | 5.5, F1–F4 | ⬜ |

---

## Ordre d'exécution réel

```
5.1 → F1 (1.1 → 1.2) → F2 (2.1 → 2.2 → 2.3) → F3 (3.1) → F4 (4.1 → 4.2 → 4.3)
5.3 (parallèle dès le départ) → 5.2 → 5.4 → 5.5 → 5.6 (après F1–F4)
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
| 31 | Corrections (contre-passation / ajustement / JournalAudit) | 5.1, 4.2, 4.3 |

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
| §4.9 Contre-passation refusée (D29) | 4.2 (DoD) | ⬜ |
| §5.1 Famille Rakoto | 3.1 + 4.1 (DoD) | ⬜ |
| §5.2 Transfert F→G | 2.2 (DoD) | ⬜ |
| §5.3 Remboursement partiel de cotisation | 4.3 (DoD) | ⬜ |
