import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../composition/providers.dart';
import '../domain/models/session.dart';
import '../domain/values/statuts.dart';
import 'preferences_store.dart';

/// Session courante de l'opérateur : état global, tous les écrans s'y
/// abonnent. `null` = aucune sélection → guidage « créer une session ».
class ActiveSessionNotifier extends Notifier<int?> {
  @override
  int? build() {
    // Restauration unique : build tourne une fois à la première lecture,
    // avant que les écrans puissent appeler selectionner().
    return PreferencesStore.lireInt(clePreference);
  }

  void selectionner(int sessionId) {
    state = sessionId;
    PreferencesStore.ecrireInt(clePreference, sessionId);
  }

  /// Retire la sélection (session courante supprimée).
  void retirer() {
    state = null;
    PreferencesStore.ecrireInt(clePreference, null);
  }

  static const String clePreference = 'session_active_id';
}

final activeSessionProvider = NotifierProvider<ActiveSessionNotifier, int?>(
  ActiveSessionNotifier.new,
);

/// Toutes les sessions (stream Drift → réactif).
final sessionsProvider = StreamProvider<List<Session>>(
  (ref) => ref.watch(sessionRepositoryProvider).watchTout(),
);

/// Sessions du plus récent au plus ancien (ordre du sélecteur `< >`).
final sessionsClasseesProvider = Provider<List<Session>>((ref) {
  final liste = [...ref.watch(sessionsProvider).value ?? const <Session>[]];
  liste.sort((a, b) => b.dateDebut.compareTo(a.dateDebut));
  return liste;
});

/// Session courante résolue : sélection explicite (jamais clôturée), sinon la
/// session `active`. Si la sélection devient clôturée/supprimée en base, on
/// retombe automatiquement sur l'active — le sélecteur suit l'écran.
final sessionCouranteProvider = Provider<Session?>((ref) {
  final sessions = ref.watch(sessionsProvider).value;
  if (sessions == null) return null;
  final id = ref.watch(activeSessionProvider);
  if (id != null) {
    final choisie = sessions.where((s) => s.id == id).firstOrNull;
    if (choisie != null && choisie.statut != StatutSession.cloturee) {
      return choisie;
    }
  }
  return sessions.where((s) => s.statut == StatutSession.active).firstOrNull;
});
