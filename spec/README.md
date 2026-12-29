# Documentation nettoyée — index et journal du tri

`spec/` ne contient plus que deux fichiers, **confrontés au code livré (1.5.0+6, schéma v5)** :

- **`specification.md`** — synthèse unique et à jour : contexte, principes, modèle v5,
  règles métier, cible 6.7 (non livrée), écrans/routes réels, stack réelle, état de
  livraison, choix par défaut, points ouverts.
- **`README.md`** — ce fichier : index, journal du tri et écarts doc ↔ code constatés.

Les documents d'origine **n'ont pas été modifiés et restent dans le dépôt** (racine,
`task/`, `docs/`, `.superpowers/`). Les copies qui avaient été faites dans `spec/` ont été
distillées dans `specification.md` puis supprimées : ce dossier est ignoré par git
(`spec/` dans `.gitignore`).

## Tri effectué (document par document)

| Document d'origine | Sort | Raison / valeur tirée |
|---|---|---|
| `README.md` | Référence historique conservée à la racine | Règles D1–D34, exemples, vocabulaire ; antérieur à 6.6 : règles d'effet remplacées dans `specification.md` §3.2. |
| `README_UI.md` | Référence historique conservée | Intention détaillée des écrans S01–S27, conventions UI reprises et corrigées ; les routes/écrans réels diffèrent (feuilles, onglets, routes legacy). |
| `Cotisation Familiale informations, actions et flux UI UX.md` | Référence de conception conservée | Groupes G1–G7, actions A1–A26, flux F1–F10 ; « pourquoi » du produit, pas une spec d'implémentation. |
| `technical-feature.md` | **Obsolète** — ne plus utiliser | Décrit un projet multi-plateforme (desktop/web), une migration V2 vers Supabase/Auth, des checklists non cochées. L'architecture réelle est dans `specification.md` §6. |
| `technical.md` | **Doublon obsolète** — ne plus utiliser | Quasi-copie de `technical-feature.md`, mêmes erreurs. |
| `state_management.md` | **Partiellement obsolète** — ne plus utiliser | Principes Riverpod/Drift encore vrais, mais mentionne « Rust/Dart » et des règles de scoping non vérifiées ; le flux réel est résumé dans `specification.md` §6. |
| `ANALYSE.md` | Vision hors périmètre distillée | Avis produit du 26/12 : pistes (relances, reçu envoyé, caisse du dimanche, rapports…) **non implémentées** ; reprises comme « hors périmètre » dans `specification.md` §1 et §7. |
| `RETOURS.md` | Contexte terrain distillé | R1–R9 clos par 6.6 ; R10 encore ouvert, ciblé par 6.7 non livré (`specification.md` §7). |
| `docs/TEST-EMULATEUR-2026-12-27.md` | Contexte terrain distillé | Détail du re-test 1.5.0+6 (R10) ; utile seulement pour la recette du lot 6.7. |
| `docs/superpowers/specs/*` (6.3, 6.6, 6.7) | Détail actif pour 6.7 uniquement | 6.3 et 6.6 sont livrés : l'essentiel est distillé ; la spec 6.7 non livrée reste la référence détaillée (`specification.md` §4 en est le résumé fidèle). |
| `docs/superpowers/plans/*` (6.1, 6.3–6.7) | Documents de travail historiques | Suivi d'exécution des lots passés ; seul le plan 6.7 garde un intérêt opérationnel tant qu'il n'est pas exécuté. |
| `task/` (fiches 1.1–6.5, `PLAN-6-2/6-3`, `analyse-ecarts-ui`, README) | Documents de travail historiques | Avancement passé, redondant avec les specs/plans ; aucune règle métier propre. |
| `.superpowers/sdd/*` (rapports de revue/progress, non versionné) | Documents de travail historiques | Traces de processus SDD des lots 6.5, sans valeur de référence. |
| `docs/screens/v2-*.png` | Conservés (hors Markdown) | Captures du re-test R10, nécessaires au lot 6.7. |

## Écarts doc ↔ code relevés (à ne pas réintroduire dans la doc)

- **Stack** : les anciennes synthèses annonçaient `intl`, `flutter_localizations`, des
  fichiers ARB et `dynamic_color` — **absents du code**. Les formats sont maison
  (`AppFormats` : `1 250 Ar` avec espace insécable, dates `dd/MM/yyyy`, mois
  `janvier 2026`) et le thème est `ColorScheme.fromSeed` avec une seed fixe.
- **Routes/écrans** : S05–S12, S15, S16 ne sont pas des routes dédiées ; ce sont des
  onglets de la fiche famille, des feuilles modales ou des pages poussées listées dans
  `specification.md` §5. Les redirections legacy existent (`/sessions`, `/mois`, etc.).
- **Comptes** : l'app n'est pas « sans compte ». Un `Utilisateur` seedé « Opérateur »
  (gestionnaire) existe ; rôles `operateur`/`gestionnaire` gardés côté commandes ; PIN
  obligatoire posé au premier lancement (PBKDF2), biométrie optionnelle, verrou global
  couvrant aussi les routes poussées (`GardeGlobal`).
- **Livré vs spécifié** : `1.5.0+6`, schéma v5. Le lot 6.7 (schéma v6, table
  `ObligationLigne`, `reconcilierLignes`, dates explicites) est **spécifié mais non
  implémenté** : `date_effects.dart` applique toujours `moisSuivant`.
- **Fonctions réelles peu/pas décrites dans les anciennes specs** : coordonnées des
  personnes (v5), fiche personne, export CSV caisse (séparateur `;`), sauvegarde
  `VACUUM INTO` / restauration avec confirmation `REMPLACER`, partage du reçu, sélecteur
  de session, recherche de familles, filtres de l'audit (objet/période/famille).
- **Aperçu produit** : les pistes d'`ANALYSE.md` (relances, reçu envoyé, poste du
  dimanche, rapports, etc.) n'ont aucun code ; elles restent hors périmètre.

## Points de vigilance

- Les documents d'origine se citent entre eux par leurs chemins d'origine ; `spec/` ne
  contient plus leurs copies.
- Avant de s'appuyer sur un document d'origine, vérifier sa date et le confronter à
  `specification.md` (source de vérité pour l'état livré).
