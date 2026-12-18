# Tâche 5.3 — Design System (UI Foundation)

**Objectif** : Poser les fondations visuelles : **aucune valeur dure** (couleur, texte, spacing) dans les écrans à partir d'ici.
**Transverse** — UI
**Dépend de** : — (parallèle aux features métier)
**Priorité** : P1

---

## Travaux

### Thème Material 3
- [x] `ColorScheme` (seed color) + **couleurs sémantiques** en `ThemeExtension` : `entree` (vert : versements, crédits, solde), `sortie` (rouge : décaissements, annule), `attention` (orange : brouillon, partiel, en attente), `info` (bleu)
- [ ] `TextTheme` complet, light/dark — **reporté** : non consommé avant les écrans ; le thème par défaut Material 3 fait l'affaire jusqu'à 1.3.

### Constantes (no hardcoding)
- [x] `AppSpacing (xs=4, s=8, m=16, l=24, xl=32)`, `AppRadius`, `AppSizes`
- [x] `AppTexts` (libellés centralisés, français d'abord) : **tous les libellés** — migration i18n ARB plus tard (changer le corps, pas les écrans)
- [x] `AppFormats` : monétaire (`1 250 Ar`), dates (`dd/MM/yyyy`), mois

### Widgets de base — 1 composant = 1 fichier
- [x] `SectionCard`, `StatusChip` (statut → couleur sémantique + libellé `AppTexts`), `AmountText`, `AppButton` (primaire/secondaire/danger), `EmptyState`

### Structure & lints
- [ ] Arborescence `lib/{core,domain,data,presentation}/...` (cf. `technical-feature.md` §1.1 de technical.md)
- [ ] `analysis_options.yaml` strict

## Critères d'acceptation (DoD)

- [ ] Route dev `/gallery` : tous les composants, light + dark. — **reporté avec le shell** (la galerie a besoin des routes de 1.3 ; les composants sont prouvés par `test/core/widgets/widgets_test.dart`).
- [x] grep : zéro `Color(0x...)` hors `app_colors.dart` ; zéro padding littéral.
- [x] Changer la seed color change toute l'app sans toucher les écrans.
- [x] `AmountText` : `40 → « 40 Ar »`, `1250 → « 1 250 Ar »` (widget tests).
