# Tâche 1.3 — UI Sessions & Barème (première app utilisable)

**Objectif métier** : Piloter les sessions et leurs barèmes **à l'écran** — l'app démarre, montre la vraie vie de F1, plus le compteur de démo.
**Feature** : F1 — Sessions & Périodes de cotisation (tranche UI ; moteur 1.1/1.2 ✅)
**Dépend de** : [5.3 Design System](5-3-design-system.md), [1.1 Cycle de vie](1-1-cycle-vie-session.md), [1.2 Barème](1-2-bareme-versionne.md)
**Priorité** : P0 — livre le socle applicatif (absorbe 5.4 Shell et 5.5 State & Routing ; voir README « Restructuration UI »)
**Fin de tâche** : APK arm64 installé, sessions et barème pilotables à l'écran.

---

## Socle applicatif (ex-5.4/5.5 — périmètre minimal pour cette tranche)

- [ ] Vrai `main.dart` : ProviderScope + ouverture `AppDatabase` (chemin fichier réel) + injection services dans Riverpod
- [ ] GoRouter : `/sessions`, `/sessions/:id` ; écran guidé « créer la première session » si aucune session
- [ ] Shell minimal : `AppBar` titre + sélecteur de session `< Session >` toujours visible (lit/écrit `activeSessionProvider`, survit au redémarrage, suit les streams Drift)
- [ ] Conventions Riverpod (cf. `state_management.md`) : StreamProvider pour les queries, AsyncNotifier pour les commandes, erreurs métier typées → SnackBar lisible, **aucun widget n'appelle Drift directement**

## Écrans Sessions (moteur 1.1)

- [ ] `sessions_list_screen.dart` : cartes + `StatusChip`, session active surlignée, FAB « Nouvelle session »
- [ ] `session_form` : création/édition brouillon (libellé, dates, nb mois) ; erreurs de chevauchement affichées en ligne
- [ ] `session_detail_screen.dart` : header (dates, statut, barème actif) + liste **échéancier** des mois (dû/statut, depuis la vue `obligation_detail`)
- [ ] Action « Valider la session » avec Dialog de confirmation (bascule brouillon → active, génération échéancier)

## Écrans Barème (moteur 1.2)

- [ ] `bareme_edit_sheet.dart` : montant entier > 0, date = 1er du mois sinon refus affiché ; correction en brouillon
- [ ] Historique du barème de la session (périodes, montants, qui, quand)

## Critères d'acceptation (DoD)

- [ ] APK arm64 : créer une session brouillon, définir son barème, la valider, parcourir l'échéancier — **entièrement à l'écran**.
- [ ] Session par défaut = active ; si aucune → guidage création. Sélecteur jamais masqué par le scroll.
- [ ] Insertion en base hors UI → l'écran abonné se met à jour sans refresh (widget test Stream → provider → widget).
- [ ] Chaque écran gère loading/empty/error via `AsyncValue.when()` ; zéro texte/couleur en dur (règle 5.3).
- [ ] `flutter analyze` 0 issue ; tests (unit + widget) verts.
