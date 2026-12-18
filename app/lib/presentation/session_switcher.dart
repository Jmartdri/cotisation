import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/textes/app_texts.dart';
import '../core/theme/app_dims.dart';
import '../core/widgets/status_chip.dart';
import '../domain/models/session.dart';
import 'active_session_provider.dart';
import 'ui_mapper.dart';

/// Sélecteur `< Session >` toujours visible sous l'AppBar (DoD 1.3).
/// `<`/`>` parcourent les sessions ; le tap ouvre la liste complète.
class SessionSwitcher extends ConsumerWidget {
  const SessionSwitcher({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(sessionsClasseesProvider);
    final courante = ref.watch(sessionCouranteProvider);

    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: InkWell(
        onTap: sessions.isEmpty ? null : () => _liste(context, ref, sessions),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                tooltip: AppTexts.sessionPrecedente,
                onPressed: sessions.isEmpty
                    ? null
                    : () => _decale(ref, sessions, courante?.id, -1),
              ),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      courante?.libelle ?? AppTexts.aucuneSession,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    if (courante != null)
                      StatusChip(statutSessionUi(courante.statut)),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                tooltip: AppTexts.sessionSuivante,
                onPressed: sessions.isEmpty
                    ? null
                    : () => _decale(ref, sessions, courante?.id, 1),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _decale(
    WidgetRef ref,
    List<Session> sessions,
    int? idCourante,
    int delta,
  ) {
    final index = sessions.indexWhere((s) => s.id == idCourante);
    var cible = index == -1 ? 0 : index + delta;
    cible = ((cible % sessions.length) + sessions.length) % sessions.length;
    ref.read(activeSessionProvider.notifier).selectionner(sessions[cible].id!);
  }

  Future<void> _liste(
    BuildContext context,
    WidgetRef ref,
    List<Session> sessions,
  ) async {
    final idCourante = ref.read(sessionCouranteProvider)?.id;
    final choisie = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final s in sessions)
              ListTile(
                leading: Icon(
                  s.id == idCourante
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                ),
                title: Text(s.libelle),
                subtitle: StatusChip(statutSessionUi(s.statut)),
                onTap: () => Navigator.pop(context, s.id),
              ),
          ],
        ),
      ),
    );
    if (choisie != null) {
      ref.read(activeSessionProvider.notifier).selectionner(choisie);
    }
  }
}
