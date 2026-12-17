# ⚠️ Tâche absorbée — voir les tâches UI par feature

Décision du 17/12/2026 : passage à la **tranche verticale** (une feature = moteur + UI utilisable dans l'APK). Les écrans de cette tâche sont répartis :

| Ci-dessous | Désormais livré par |
|---|---|
| 5.6.b — Sessions & Barème | [1.3 UI Sessions & Barème](1-3-ui-sessions-bareme.md) |
| 5.6.c — Familles & Membres (dont tab reconduction) | [2.4 UI Familles & Membres](2-4-ui-familles-membres.md) |
| Facturation mensuelle (dûs, ouverture de mois) | [3.2 UI Ouverture de Mois](3-2-ui-ouverture-mois.md) |
| 5.6.a — Tableau de bord (solde, crédits, arriérés) + 5.6.d — Transactions | [4.4 UI Caisse](4-4-ui-caisse.md) |

Les critères de qualité ci-dessous (AsyncValue.when, zéro hardcode, pas d'overflow 360/1440dp) restent la **définition commune du « fini »** pour chacune de ces tâches.

---

# Tâche 5.6 — Écrans Métier (Feature Screens)

**Objectif** : Livrer les écrans finis, construits **uniquement** avec le design system (5.3), dans le shell (5.4), alimentés par les providers (5.5). 1 écran = 1 fichier ; 1 composant réutilisable = 1 fichier.
**Transverse** — UI
**Dépend de** : [5.5 State & Routing](5-5-state-routing.md) + Features F1–F4
**Priorité** : P1 — 4 sous-tâches livrables indépendamment

---

## 5.6.a — Tableau de bord
- [ ] `dashboard_screen.dart` : 3 cartes (`Solde caisse`, `Crédits en attente`, `Arriérés`) via `Row/Grid [ SummaryCard ×3 ]`
- [ ] Centre d'alertes : sessions en brouillon, « crédit X en attente » de familles sorties (D20), mois en attente d'ouverture
- [ ] `FAB` « Nouveau versement »

## 5.6.b — Sessions & Barème (F1, F2-reconduction)
- [ ] `sessions_list_screen.dart` : Cards + `StatusChip`, session active surlignée
- [ ] `session_detail_screen.dart` : header (dates, barème actif, bouton modifier si brouillon) + `TabBar` [**Échéancier** (`ListTile` par mois : dû/payé/statut) | **Familles** (reconduction : cases à cocher + membres, validation en bloc — §4.5)]
- [ ] `bareme_edit_sheet.dart` (`BottomSheet` : montant int > 0, date = 1er de mois sinon refus)
- [ ] FAB contextuel « Valider la session » avec `Dialog` de confirmation

## 5.6.c — Familles & Membres (F2)
- [ ] `familles_list_screen.dart` : `SearchBar` + `ListTile` (nom, effectif, solde coloré)
- [ ] `famille_detail_screen.dart` : `Column [ Header (nom, statut, crédit), MembresSection, ObligationsSection, TransactionsSection ]`
- [ ] Actions : ajouter membre / transférer (écran unique F→G) / retirer / résilier — `PopupMenuButton`
- [ ] `member_form_sheet.dart` (autocomplete personne existante ou création)
- [ ] Remboursement : `BottomSheet` avec **simulation crédit avant → après libération → après remboursement** (règle 26)

## 5.6.d — Transactions (F4)
- [ ] `transactions_screen.dart` : timeline, icônes vertes (entrées) / rouges (sorties), filtre motif
- [ ] `versement_form_screen.dart` : famille → payeur → montant `int > 0` → date (`showDatePicker`) → référence (§4.2, 1 écran)
- [ ] `decaissement_form_screen.dart` : motif **obligatoire** (`DropdownButtonFormField`) ; motif remboursement → plafond crédit affiché + refus en ligne ; bénéficiaires optionnels (chips)
- [ ] `transaction_detail_screen.dart` : écriture + imputations liées + bouton « Contre-passer » (affiche le motif de refus D29 si bloqué — §4.9)

## Critères d'acceptation (DoD)

- [ ] Chaque écran gère les 4 états `AsyncValue` via `.when()` (loading/error/empty/data).
- [ ] Zéro texte/couleur/padding en dur (grep, cf. 5.3).
- [ ] Versement validé → solde du dashboard + liste transactions actualisés **sans refresh manuel** (test d'intégration du flux complet).
- [ ] `rembourseCredit` > crédit : impossible à valider (validation en ligne).
- [ ] Aucun RenderFlex overflow à 360dp et 1440dp (widget tests).
