# UI/UX Design Specification: Cotisation Familiale (Flutter + Drift Edition)

## 1. Design Philosophy
L'interface doit refléter la rigueur du modèle de données tout en restant intuitive pour l'utilisateur. L'accent est mis sur la clarté des montants, la distinction des flux (entrées vs sorties) et la réactivité immédiate.

### 1.1 Principes de Développement UI
Pour garantir une application maintenable, performante et élégante, les règles suivantes s'appliquent :

* **Organisation par Composants (Atomic Design) :** 
    * Séparation stricte entre la logique et la présentation.
    * Les éléments visiques sont découpés en widgets réutilisables.
    * Un composant ne doit faire qu'une seule chose.
* **Layout & Structure :**
    * Utilisation systématique des widgets de mise en page : `Column` (vertical), `Row` (horizontal), `Stack` (superposition), `Padding` et `SizedBox` pour l'espacement.
    * Utilisation de `ListTile` pour les listes simples et `Card` pour regrouper des informations liées.
    * Utilisation de `Tab` ou `SegmentedButton` pour les changements de vues au sein d'un même écran.
* **Standardisation (No Hardcoding) :**
    * **Thématisation :** Utilisation exclusive de `Theme.of(context)` pour les couleurs (`colorScheme`), la typographie (`textTheme`) et les formes.
    * **Espacement :** Utilisation d'une classe de constantes (ex: `AppSpacing`) pour garantir une cohérence visuelle (ex: `AppSpacing.small = 8.0`, `AppSpacing.medium = 16.0`).
    * **Textes :** Pas de chaînes de caractères en dur dans les widgets. Utilisation de constantes ou de fichiers de localisation.
* **Réutilisabilité :** 
    * Création de composants génériques (boutons, champs de saisie, cartes d'information) pour éviter la duplication de code.
    * Chaque composant doit être indépendant de son contexte d'utilisation.

---

## 2. Architecture de l'Interface (Folder Structure)

L'application suit une structure modulaire pour séparer la logique de présentation de la logique métier.

```text
lib/
├── core/
│   ├── constants/          # AppSpacing, AppColors, AppTextStyles
│   ├── theme/              # Définition du ThemeData (Material 3)
│   └── utils/              # Helpers (formatage monétaire, dates)
├── domain/                 # Logique métier (DDD)
│   ├── models/             # Entités (Session, Famille, Obligation)
│   └── repositories/       # Interfaces pour la persistance
├── data/                   # Implémentation technique
│   ├── datasources/        # SQLite (Drift)
│   └── repositories/       # Implémentation des repositories
├── presentation/           # Interface Utilisateur
│   ├── providers/          # Riverpod (Gestion de l'état)
│   ├── routing/            # GoRouter (Navigation)
│   ├── screens/            # Pages complètes (Dashboard, SessionDetail)
│   └── widgets/            # Composants réutilisables (CustomButton, InfoCard)
└── main.dart               # Point d'entrée
```

---

## 3. Feature Partitioning & Task Roadmap

### Feature 1: Core Domain & Identity
*Objectif : Implémenter les entités de base et la gestion des utilisateurs via Supabase Auth.*

* **Task 1.1: Domain Modeling (Dart)**
    * [ ] Définition des types (Enums pour les statuts, Classes pour les entités).
    * [ ] Implémentation des invariants métier (ex: `montant > 0`).
* **Task 1.2: Persistence Layer (Drift/SQLite)**
    * [ ] Définition du schéma de base de données (Tables, Relations).
    * [ ] Implémentation des DAOs (Data Access Objects) pour le CRUD.
* **Task 1.3: Identity & Access (Flutter/Riverpod)**
    * [ ] Command: `login`, `register`, `logout`.
    * [ ] Gestion de la session utilisateur via Supabase Auth.

### Feature 2: Session & Barème Management
*Objectif : Gérer le cycle de vie des sessions et la versionnalisation des tarifs.*

* **Task 2.1: Session Lifecycle (Domain/Drift)**
    * [ ] Command: `createSession` (statut `brouillon`).
    * [ ] Command: `validateSession` (passage à `active`, figage des dates).
    * [ ] Command: `closeSession`.
* **Task 2.2: Barème Versioning (Domain/Drift)**
    * [ ] Command: `updateBarème` (gestion des périodes non-chevauchantes).

### Feature 3: Family & Membership (The "Effect" Engine)
*Objectif : Gérer les adhésions et le calcul des effectifs avec la règle du "1er du mois suivant".*

* **Task 3.1: Membership Logic (Domain/Drift)**
    * [ ] Command: `addMember` (calcul du `debut_effet`).
    * [ ] Command: `transferMember` (A $\to$ B, gestion de l'unicité).
    * [ ] Command: `exitFamily` (gestion du dernier membre).
* **Task 3.2: Monthly Opening (Domain/Drift)**
    * [ ] Task: Implémentation de la création automatique des `ObligationMensuelle`.

### Feature 4: Financial Engine (The Core)
*Objectif : Le cœur transactionnel (FIFO, Imputations, Décaissements).*

* **Task 4.1: Inbound Money (Versement & Imputation)**
    * [ ] Command: `recordVersement` (déclenche l'imputation automatique).
    * [ ] Logic: Implémentation de l'algorithme FIFO (Imputation).
* **Task 4.2: Outbound Money (Décaissement & Remboursement)**
    * [ ] Command: `recordDecaissement` (gestion des motifs).
    * [ ] Command: `requestRemboursement` (gestion de l'ajustement et du décaissement lié).
* **Task 4.3: Adjustment Engine (Domain/Drift)**
    * [ ] Command: `applyAdjustment` (réduction du dû et libération du crédit).

### Feature 5: UI & UX (Flutter/Material)
*Objectif : Interface riche, fluide et conforme aux standards Material.*

* **Task 5.1: UI Foundation (Flutter/Material)**
    * [ ] Setup du projet Flutter.
    * [ ] Mise en place du Design System (Material 3, ColorScheme, Typography).
* **Task 5.2: Component Library (Material Widgets)**
    * [ ] Création des composants : DataTables, DatePickers, Dialogs, FloatingActionButton.
* **Task 5.3: State & Routing (Riverpod/GoRouter)**
    * [ ] Configuration de `GoRouter` pour la navigation.
    * [ ] Implémentation des `Providers` pour la réactivité de l'UI.

---

## 4. Quality Assurance (High Coverage Strategy)

### 4.1 Testing Pyramid
* **Unit Tests (Domaine/Logic) :** Couverture maximale sur la logique métier (calculs financiers, règles d'adhésion) via le package `test`.
* **Integration Tests (Drift/SQLite) :** Validation de la persistance et des contraintes de base de données.
* **Widget Tests (Flutter) :** Test des composants UI isolés.
* **E2E Tests (Integration Tests) :** Validation des workflows complets (ex: un utilisateur saisit un versement et voit le crédit se mettre à jour) via les outils de test Flutter.

### 4.2 Continuous Integration
* Pipeline CI (GitHub Actions) pour la compilation multi-target et l'exécution des tests à chaque commit.
