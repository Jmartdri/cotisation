# Tâche 6.1 — Accueil complet (S01)

**Objectif métier** : Répondre en un coup d'œil à « où en est-on ce mois-ci ? » et signaler ce qui demande une action (README_UI S01, données G5/G7, flux F2/F10).
**Feature** : N6 — Accueil (suit N1 coque `184ed8a`, N2 encaisser `7ad3a23`)
**Dépend de** : [Analyse d'écarts UI](analyse-ecarts-ui.md) ; le bloc « Rappel de sauvegarde » dépend de [6.2 Sauvegarde & partage](6-2-sauvegarde-partage.md) (le masquer tant que 6.2 n'existe pas)
**Priorité** : P1
**Fin de tâche** : APK arm64 — S01 conforme à la spec, blocs vides masqués.

---

## Travail

L'écran `accueil_page.dart` (livré en N1) a la carte session, la bannière d'ouverture (OuvrirMoisCard) et les mois ouverts. Ajouter les blocs manquants de S01, **dans l'ordre de la spec**, chacun masqué quand il est vide :

- [x] **Mois en cours** : dû total, encaissé, taux + barre de progression du mois ouvert le plus récent (requête : somme des `obligation_detail` des mois ouverts du mois courant vs somme lettrée). Tap → `/familles` filtrée « En retard ». *(livré `d337faf`, tap → `/familles?etat=retard`)*
- [x] **Changements au 1ᵉʳ prochain** : entrées, départs, résiliations prenant effet au 1ᵉʳ du mois suivant + effet sur le dû total (« Au 1ᵉʳ avril : +2 / −1 membres · 1 240 → 1 280 Ar »). Source : `adhesion_familles.debut_effet`/`fin` au 1ᵉʳ du mois prochain.
- [x] **En retard** : 5 familles max par manque décroissant (`watchRetardsFamilles` ✅ déjà écrits en N2) + lien « Tout voir ». *(livré via `watchRetardsAvecNom` — même sémantique, nom joint)*
- [x] **Crédits en attente** : familles **sorties** avec crédit > 0 (nombre + somme) ; tap → liste filtrée. Nouvelle lecture drift `watchCreditsSorties()` (jointure `solde_famille` × `familles.statut = 'sortie'`, `credit > 0`).
- [x] **Rappel de sauvegarde** : visible si dernière sauvegarde > 7 jours ou absente (lit la préférence posée par 6.2).
- [x] **États** : sans session active → carte « Créer une session » (déjà fait en N1) ; session **brouillon** sélectionnée → carte « Continuer la reconduction » vers `/plus/reconduction` ; tout à jour → « Toutes les familles sont à jour ».

## Critères d'acceptation (DoD)

- [x] Chaque bloc a un widget test : présent avec données, **absent** sans données (jamais de zéro mensonger).
- [x] « Encaissé 980 · Reste 260 » : reste = dû − encaissé, cohérent avec le FIFO (test d'intégration : encaisser via `VersementService` → l'accueil bouge sans refresh).
- [x] Aucun nouveau calcul métier dans la couche présentation : lectures drift ou services uniquement.
- [x] AsyncValue.when partout ; analyze 0 issue ; tests verts.
- [ ] APK arm64 livré — **restant, porté par le contrôleur** après merge (tous les autres critères vérifiés le 22/12/2026, 452 tests).
