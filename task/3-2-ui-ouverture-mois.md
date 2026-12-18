# Tâche 3.2 — UI Ouverture de Mois & Facturation

**Statut : ✅ terminée** (commit code `8e2ae3e`, 18/12/2026) — premier APK de F3.

**Objectif métier** : Ouvrir le mois de cotisation à l'écran et voir qui doit quoi.
**Feature** : F3 — Facturation mensuelle (tranche UI ; moteur 3.1 ✅ à sa livraison)
**Dépend de** : [3.1 Ouverture de mois](3-1-ouverture-mois.md), [2.4 UI Familles & Membres](2-4-ui-familles-membres.md)
**Priorité** : P0
**Fin de tâche** : bouton « Ouvrir le mois » à l'écran + vu des dûs par famille et par mois.

---

## Écrans

- [x] Carte « Mois en attente d'ouverture » (`OuvrirMoisCard`, écran `/mois`) : action **Ouvrir le mois** avec confirmation (dialog) puis résumé (familles facturées). Rattrapage multi-mois annoncé (« N mois attendent leur ouverture »).
- [x] `MoisDetailPage` (route `/mois/:id`) : dû par famille (**dû net** de la vue `obligation_detail`), statut via `ObligationStatusChip` (en attente / partielle / soldée / annulée), **total du mois** calculé sur les mêmes lignes que la liste.
- [x] Mois déjà ouvert → carte « Aucun mois en attente : tout est à jour » (la commande `ouvrirMoisCommand` reste idempotente côté moteur ; l'écran ne propose rien à ouvrir). Erreurs → `messageErreur` en SnackBar (jamais d'écran rouge).
- [x] Drill-down famille : `FamilleObligationsPage` (route `/familles/:id/obligations`) = 12 derniers mois, du plus récent (vue `watchObligationsByFamilleAvecNom`).

## Critères d'acceptation (DoD)

- [x] Ouverture de mois à l'écran → obligations créées atomiquement, listes à jour sans refresh. `ouverture_mois_32_test` : CTA → confirmation → SnackBar « Ouverture terminée / 1 famille » → détail `/mois/:id` liste Rakoto 20 000 Ar. Le détail est un `StreamProvider` sur la vue Drift : il se ressert dès l'écriture, sans refresh manuel.
- [x] Impossible d'ouvrir deux fois le même mois : la commande appelle `openMonth()` idempotent (garde `moisEstOuvert` + index unique) ; l'écran masque le CTA dès qu'il n'y a plus de mois en retard.
- [x] Totaux écran == totaux base : `totalDuNet` somme `montantDuNet` des lignes affichées (vue `obligation_detail`) ; montants rendus **uniquement** via `AmountText`.
- [x] AsyncValue.when partout (carte, détail mois, drill-down) ; zéro montant hardcodé ; analyze **0 issue** ; **211 tests verts** ; APK arm64 livré.

## Notes d'implémentation (18/12/2026)

- Nouveaux écrans `lib/presentation/ouvrir_mois_page.dart` (carte + page liste + détail mois) et `famille_obligations_page.dart` ; controllers `ouverture_mois_controllers.dart` (`moisEnRetardProvider`, `obligationsDuMoisProvider`, `obligationsFamilleProvider`, `ouvrirMoisCommand`, `totalDuNet`, `statutObligationUi`).
- `AppShell` : **NavigationBar** 2 destinations (Sessions / Mois) — la navigation ne dépend plus de l'URL tapée.
- Ports vus : `SessionRepository.watchMoisEnRetard()` (stream des mois `aVenir` dont le 1er est atteint, sessions actives) + `AppDatabase.watchObligationsDuMois` / `watchObligationsByFamilleAvecNom` (vue avec nom de famille). `ObligationStatusChip` ajouté à `status_chip.dart`.
- Textes F3 dans `AppTexts` (aucune chaîne en dur dans les écrans).

