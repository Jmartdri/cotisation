import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/textes/app_texts.dart';
import '../core/theme/app_dims.dart';
import '../core/widgets/empty_state.dart';
import 'active_session_provider.dart';
import 'session_switcher.dart';

/// Destinations de la barre du bas : la barre est la navigation principale.
/// Libellé court (le nom du mois en détail s'affiche dans l'écran, pas ici).
enum _Destination {
  sessions('/sessions', Icons.groups, AppTexts.sessions),
  mois('/mois', Icons.event_available, AppTexts.mois);

  const _Destination(this.route, this.icone, this.libelle);
  final String route;
  final IconData icone;
  final String libelle;
}

int _destinationActive(String chemin) {
  if (chemin.startsWith('/mois')) return 1;
  return 0;
}

/// Shell racine : un seul Scaffold, AppBar titre de route, sélecteur de
/// session jamais masqué par le scroll (DoD 1.3), contenu = slot GoRouter.
class AppShell extends ConsumerWidget {
  const AppShell({required this.titre, required this.contenu, super.key});

  final String titre;
  final Widget contenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(sessionsProvider).value;
    final chemin = GoRouterState.of(context).uri.path;
    return Scaffold(
      appBar: AppBar(title: Text(titre), automaticallyImplyLeading: false),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _destinationActive(chemin),
        onDestinationSelected: (i) {
          final cible = _Destination.values[i].route;
          if (_destinationActive(chemin) != i) context.go(cible);
        },
        destinations: [
          for (final d in _Destination.values)
            NavigationDestination(icon: Icon(d.icone), label: d.libelle),
        ],
      ),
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
