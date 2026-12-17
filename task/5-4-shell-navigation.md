# ⚠️ Tâche absorbée — voir [1.3 UI Sessions & Barème](1-3-ui-sessions-bareme.md)

Décision du 17/12/2026 : le plan passe à la **tranche verticale** (une feature = moteur + UI utilisable). Le shell global et le sélecteur de session de cette tâche sont absorbés par **1.3** (périmètre minimal : AppBar + sélecteur de session + routes F1). Les destinations Familles / Transactions viendront avec leurs tâches UI respectives (**2.4**, **4.4**). Le contenu ci-dessous reste valable comme référence de qualité (adaptatif, IndexedStack, réactivité du sélecteur) — il s'applique au shell livré en 1.3 et complété en 2.4/4.4.

---

# Tâche 5.4 — Shell Global & Sélecteur de Session

**Objectif** : Les 3 zones décidées : **Header (titre)** + **Navigation adaptative** + **Sélecteur de session toujours visible** `< Session >`.
**Transverse** — UI
**Dépend de** : [5.3 Design System](5-3-design-system.md), [5.2 Accès](5-2-acces-local.md)
**Priorité** : P0 (l'app entière vit dans ce shell)

---

## Travaux

### Shell adaptatif (`MainShell`)
- [ ] Mobile (< 600dp) : `NavigationBar` en bas ; Desktop/Tablette : `NavigationRail` ; drawer mobile si destinations excédentaires
- [ ] Destinations métier : **Tableau de bord / Sessions / Familles / Transactions**
- [ ] `parentShellRoute` GoRouter + `IndexedStack` (les onglets ne se reconstruisent pas entre eux)

### Header
- [ ] `AppBar` Material 3, titre piloté par la route courante
- [ ] Actions droites : utilisateur connecté, rôle, logout

### Sélecteur de session (toujours visible)
- [ ] Sous l'appBar : `[ < ] [ Nom de la session ] [ > ]` + tap = liste de toutes les sessions
- [ ] Lit/écrit `activeSessionProvider` (Riverpod) — **état global**, tous les écrans s'y abonnent
- [ ] Session par défaut = session `active` ; si aucune → écran guidé « créer une session »
- [ ] `StatusChip` de statut (brouillon/active/clôturée) ; survie au redémarrage
- [ ] 100 % réactif : si la session change en base (clôture automatique…), le sélecteur suit (Stream Drift)

## Critères d'acceptation (DoD)

- [ ] Mobile → barre en bas ; desktop → rail (tests par surfaceSize).
- [ ] Sélecteur visible sur **toutes** les pages internes, jamais masqué par le scroll.
- [ ] `<` / `>` changent de session → tous les écrans abonnés se mettent à jour sans re-navigation.
- [ ] Redémarrage → session active restaurée.
- [ ] Un seul `Scaffold` racine (aucun Scaffold dupliqué dans les enfants).
