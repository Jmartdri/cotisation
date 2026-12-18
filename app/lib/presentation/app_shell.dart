import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/textes/app_texts.dart';
import '../core/theme/app_dims.dart';
import '../core/widgets/empty_state.dart';
import 'active_session_provider.dart';
import 'session_switcher.dart';

/// Shell racine : un seul Scaffold, AppBar titre de route, sélecteur de
/// session jamais masqué par le scroll (DoD 1.3), contenu = slot GoRouter.
class AppShell extends ConsumerWidget {
  const AppShell({required this.titre, required this.contenu, super.key});

  final String titre;
  final Widget contenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(sessionsProvider).value;
    return Scaffold(
      appBar: AppBar(title: Text(titre), automaticallyImplyLeading: false),
      body: Column(
        children: [
          const SessionSwitcher(),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
              child: switch (sessions) {
                null => const Center(child: CircularProgressIndicator()),
                [] => EmptyState(
                  message: AppTexts.guiderPremiereSession,
                  action: FilledButton(
                    onPressed: () => context.push('/sessions/nouvelle'),
                    child: const Text(AppTexts.nouvelleSession),
                  ),
                ),
                _ => contenu,
              },
            ),
          ),
        ],
      ),
    );
  }
}
