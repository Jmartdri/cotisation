# Technical Specification: Cotisation Familiale (Flutter + Drift Edition)

## 1. Architecture Overview

### 1.1 Tech Stack
* **Core Logic (Domaine) :** **Dart** (Implémente le DDD & CQRS).
* **Interface (Présentation) :** **Flutter** (Material Design).
* **State Management :** **Riverpod** (Réactivité et injection de dépendances).
* **Navigation :** **GoRouter** (Routing déclaratif).
* **Persistence (Local-First) :** **Drift** (Abstraction SQLite en Dart, typée et réactive).
* **Target Platforms :** Desktop (Windows, macOS, Linux), Mobile (Android, iOS), Web (WASM).
* **Evolution (V2) :** Migration de la couche de persistance de Drift vers **Supabase**.

### 1.2 Architectural Patterns
* **DDD (Domain-Driven Design) :** Le domaine est isolé dans des modules Dart. Les entités (`Session`, `Famille`, `Obligation`) et les agrégats (`FamilleAggregate`) garantissent l'intégrité des invariants.
* **CQRS (Command Query Responsibility Segregation) :** 
    * **Commands (Domaine) :** Les actions qui modifient l'état (ex: `recordVersement`) sont des fonctions Dart. Elles valident les invariants avant de persister dans la base via Drift.
    * **Queries (Domaine/Interface) :** La lecture des données est orchestrée par le domaine Dart et exposée à l'interface via des `StreamProvider` ou `FutureProvider` de Riverpod.
* **Communication :** L'interface communique avec le domaine via les `Providers` de Riverpod.

---

## 2. Feature Partitioning & Task Roadmap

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

### 5.1 Global Layout (Structure de l'Application)
L'application utilise un layout hiérarchique pour séparer le contexte, la navigation et le focus métier.

* **Header (Top App Bar) :** Affiche le titre de la vue actuelle (ex: "Dashboard", "Gestion des Familles"). Synchronisé avec le routeur.
* **Navigation (Side/Bottom) :** 
    * **Desktop/Tablet :** `NavigationRail` (vertical, élégant).
    * **Mobile :** `NavigationBar` (horizontale, standard).
    * **Destinations :** Dashboard, Sessions, Familles, Transactions.
* **Session Selector (Le Focus) :** Un composant persistant (type `SegmentedButton` ou `Dropdown`) permettant de naviguer entre les sessions actives via un sélecteur `< Session Actuelle >`. Ce sélecteur pilote l'état global de l'application via Riverpod.

### 5.2 Component Library (Material Widgets)
* **Widgets de base :** Utilisation de `Card`, `DataTable`, `DatePicker`, `Dialog` et `FloatingActionButton`.
* **Design System :** Application stricte de Material 3 (ColorScheme, Typography).

### 5.3 State & Routing (Riverpod/GoRouter)
* **Routing :** `GoRouter` pour une navigation déclarative et la gestion des URLs (Web).
* **State Management :** `Riverpod` pour la réactivité et la gestion du cycle de vie des données.
* **Bridge :** `flutter_rust_bridge` pour l'interaction avec le domaine Rust.

### 5.4 Rust-Flutter Bridge (flutter_rust_bridge)
* [ ] Génération des bindings entre le domaine Rust et l'interface Flutter.

---

## 3. Quality Assurance (High Coverage Strategy)

### 3.1 Testing Pyramid
* **Unit Tests (Domaine/Logic) :** Couverture maximale sur la logique métier (calculs financiers, règles d'adhésion) via le package `test`.
* **Integration Tests (Drift/SQLite) :** Validation de la persistance et des contraintes de base de données.
* **Widget Tests (Flutter) :** Test des composants UI isolés.
* **E2E Tests (Integration Tests) :** Validation des workflows complets (ex: un utilisateur saisit un versement et voit le crédit se mettre à jour) via les outils de test Flutter.

### 3.2 Continuous Integration
* Pipeline CI (GitHub Actions) pour la compilation multi-target et l'exécution des tests à chaque commit.
