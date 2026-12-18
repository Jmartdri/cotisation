# Tâche 1.3 — UI Sessions & Barème (première app utilisable)

**Objectif métier** : Piloter les sessions et leurs barèmes **à l'écran** — l'app démarre, montre la vraie vie de F1, plus le compteur de démo.
**Feature** : F1 — Sessions & Périodes de cotisation (tranche UI ; moteur 1.1/1.2 ✅)
**Dépend de** : [5.3 Design System](5-3-design-system.md), [1.1 Cycle de vie](1-1-cycle-vie-session.md), [1.2 Barème](1-2-bareme-versionne.md)
**Priorité** : P0 — livre le socle applicatif (absorbe 5.4 Shell et 5.5 State & Routing ; voir README « Restructuration UI »)
**Fin de tâche** : APK arm64 installé, sessions et barème pilotables à l'écran.

---

## Socle applicatif (ex-5.4/5.5 — périmètre minimal pour cette tranche)

- [x] Vrai `main.dart` : `ProviderScope` + `AppDatabase` + `PreferencesStore.initialiser()` ; `composition/providers.dart` injecte DB/repos/services/`horlogeProvider` dans Riverpod.
- [x] GoRouter (`presentation/routes.dart`) : `/sessions`, `/echeancier`, `/bareme` dans un `ShellRoute` ; `/sessions/nouvelle` et `/sessions/:id/modifier` hors shell ; écran guidé « créer la première session » si aucune session (`AppShell` EmptyState + CTA).
- [x] Shell (`presentation/app_shell.dart`) : `AppBar` titre de route + `SessionSwitcher` (`< Session >`) **hors zone scrollable** → jamais masqué ; lit/écrit `activeSessionProvider`, survit au redémarrage (`shared_preferences`), suit les streams Drift (`sessionCouranteProvider` retombe sur l'active si la sélection est clôturée/supprimée).
- [x] Conventions Riverpod (`state_management.md`) : `StreamProvider`/`StreamProvider.family` pour les queries, fonctions de commande minces → service, erreurs `DomainError` → SnackBar lisible (`messageErreur`), **aucun widget n'appelle Drift directement** (tout passe par les providers).

## Écrans Sessions (moteur 1.1)

- [x] `pages/sessions_list_page.dart` : cartes + `StatusChip`, session courante surlignée, CTA « Nouvelle session », actions longues (Modifier / Valider / Clôturer).
- [x] `pages/session_form_page.dart` : création/édition brouillon (libellé, date début, nb mois → dateFin calculée) ; erreurs de chevauchement/`ValidationError` en SnackBar.
- [x] `pages/echeancier_page.dart` : échéancier de la session courante — un mois par ligne (nom + rang `n/total` + statut ouvert/en attente), via `watchMoisDe` (stream). **Reporté à F4** : le détail « dû par famille » (vue `obligation_detail`) — c'est de la collecte, pas de la session ; l'écran reste la liste des mois.
- [x] Action « Valider la session » avec `AlertDialog` de confirmation (bascule brouillon → active, génération échéancier).

## Écrans Barème (moteur 1.2)

- [x] `pages/bareme_page.dart` : montant en vigueur + saisie (entier > 0, refus sinon) ; date = 1ᵉʳ du mois courant (helper central), brouillon → correction sur place, actif → nouveau barème ; **report mineur** : le sélecteur de mois cible est fixé au mois courant (le choix d'un 1ᵉʳ de mois futur vient avec l'échéancier interactif F4).
- [x] Historique du barème de la session (périodes, montants, actif). **Report** : « qui / quand » (auteur/horodatage) — l'UI lit l'historique Drift ; le champ auteur dépend de l'identité (O1/5.2), pas encore branché.

## Critères d'acceptation (DoD)

- [x] APK arm64 : créer une session brouillon, définir son barème, la valider, parcourir l'échéancier — **entièrement à l'écran**. *(APK release arm64 built 22,1 Mo ; install sur l'appareil = clôture visuelle à confirmer par l'utilisateur)*
- [x] Session par défaut = active ; si aucune → guidage création. Sélecteur jamais masqué par le scroll (prouvé `test/presentation/shell_13_test.dart`).
- [x] Insertion en base hors UI → l'écran abonné se met à jour sans refresh (widget test : `creerSessionActive()` via le service → `pumpWidget` → le switcher affiche la session).
- [x] Chaque écran gère loading/empty/error via `AsyncValue.when()` ; zéro texte/couleur en dur hors `core/` (règle 5.3).
- [x] `flutter analyze` 0 issue ; tests verts (172, dont 4 widget shell 1.3).

## Journal d'exécution (18/12/2026)

- Fichiers créés : `composition/providers.dart`, `presentation/{routes,app_shell,session_switcher,active_session_provider,sessions_controllers,ui_mapper,preferences_store}.dart`, `presentation/pages/{sessions_list,echeancier,bareme,session_form}_page.dart` ; `main.dart` remplacé ; dépendance `shared_preferences` ajoutée.
- `SessionRepository.watchMoisDe` ajouté (port + impl Drift + fakes de test) pour l'échéancier réactif.
- Choix : `ui_mapper.dart` = **seul** point où l'UI lit un enum domaine (`statutSessionUi`, `messageErreur`, `libelleMois`).
- Reportés et ledgerés (sans bloquer la tranche) : détail dû-par-famille (→ F4), auteur/horodatage du barème (→ identité 5.2), choix de mois cible du barème (→ échéancier interactif F4).
