# State Management & Reactivity Specification

This document defines how the application manages state, ensures reactivity, and handles the lifecycle of data using **Riverpod**, **Drift**, and **DDD/CQRS** principles.

## 1. Core Principles

* **Unidirectional Data Flow:** Data flows from the **Domain (Rust/Dart)** $\to$ **Database (Drift)** $\to$ **State (Riverpod)** $\to$ **UI (Flutter)**.
* **Single Source of Truth:** The SQLite database (via Drift) is the only source of truth. The UI does not hold its own independent state for business data; it observes the database.
* **Reactive Updates:** The UI must react automatically to database changes without manual refresh calls.

---

## 2. State Management Architecture

### 2.1 The Three Layers of State

| Layer | Responsibility | Tool |
| :--- | :--- | :--- |
| **Persistence Layer** | Physical storage and SQL execution. | **Drift (SQLite)** |
| **Domain Layer** | Business logic, invariants, and Command execution. | **Dart (DDD/CQRS)** |
| **Presentation Layer** | UI state, loading indicators, and user interaction. | **Riverpod** |

### 2.2 Reactive Data Flow (The "Stream" Pattern)
To ensure the UI is always in sync with the database, we use the following flow:
1. **Database Change:** A Command modifies a row in SQLite.
2. **Stream Emission:** Drift detects the change and emits a new event in its internal `Stream`.
3. **Provider Observation:** A Riverpod `StreamProvider` listens to this Drift stream.
4. **UI Rebuild:** The Flutter widget, watching the `StreamProvider`, rebuilds automatically.

---

## 3. Lifecycle & Scope Management

We use Riverpod's scoping capabilities to manage memory and-lifecycle efficiently.

### 3.1 Provider Scoping Rules

| Provider Type | Scope | Lifecycle | Use Case |
| :--- | :--- | :--- | :--- |
| **`Provider`** | Global | Lives for the lifetime of the app. | Database instances, Auth state, App configuration. |
| **`StreamProvider`** | Scoped/Global | Lives as long as the listener exists. | Real-time lists (e.    g., `watch_family_members`). |
| **`AsyncNotifier`** | Scoped | Lives as long as the UI component using it. | Commands (e.g., `addMember`, `recordVersement`). |
| **`autoDispose`** | Ephemeral | Destroyed immediately when no longer watched. | Temporary forms, search results, or detail views. |

### 3.2 Command Execution (CQRS Pattern)
Commands (actions that change state) must be handled by `AsyncNotifier`. This allows us for:
* **Loading States:** Automatically showing a spinner while the database is writing.
* **Error Handling:** Catching exceptions and exposing them to the UI via `AsyncValue.error`.
* **Atomicity:** Ensuring that a command either succeeds fully or fails without corrupting the state.

---

## 4. Implementation Standards

### 4.1 The "Command" Pattern (Example)
When an action is performed, we use an `AsyncNotifier` to manage the transition.

```dart
// Example: Handling a Versement command
class VersementController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() => null;

  Future<void> recordVersement({required int familleId, required int montant}) async {
    state = const AsyncLoading(); // UI shows loading
    state = await AsyncValue.guard(() async {
      final repository = ref.read(repositoryProvider);
      await repository.executeVersement(familleId, montant);
    });
  }
}
```

### 4.2 The "Query" Pattern (Example)
When displaying a list, we use a `StreamProvider` to ensure reactivity.

```dart
// Example: Watching a list of members
final membersProvider = StreamProvider.family<List<Member>, int>((ref, familleId) {
  final database = ref.watch(databaseProvider);
  return database.watchMembersByFamille(familleId); // Drift stream
});
```

### 4.3 UI Integration (The Widget)
Widgets should never manipulate data directly. They should only **watch** providers or **call** commands.

```dart
// Example: UI usage
Widget build(BuildContext context, WidgetRef ref) {
  final members = ref.watch(membersProvider(familleId));

  return members.when(
    data: (list) => ListView(children: list.map((m) => MemberTile(m)).toList()),
    loading: () => CircularProgressIndicator(),
    error: (err, stack) => Text('Error: $err'),
  );
}
```
