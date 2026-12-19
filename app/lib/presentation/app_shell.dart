import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/textes/app_texts.dart';
import '../core/theme/app_dims.dart';
import '../core/widgets/empty_state.dart';
import 'active_session_provider.dart';
import 'ouverture_mois_controllers.dart';
import 'session_switcher.dart';

/// Destinations de la barre du bas : la barre est la navigation principale.
/// Libellé court (le nom du mois en détail s'affiche dans l'écran, pas ici).
enum _Destination {
  sessions('/sessions', Icons.groups, AppTexts.sessions),
  familles('/familles', Icons.home_work_outlined, AppTexts.familles),
  mois('/mois', Icons.event_available, AppTexts.mois);

  const _Destination(this.route, this.icone, this.libelle);
  final String route;
  final IconData icone;
  final String libelle;
}

int _destinationActive(String chemin) {
  if (chemin.startsWith('/mois')) return 2;
  if (chemin.startsWith('/familles')) return 1;
  return 0;
}

/// Entrées du menu « Paramétrages » (AppBar) : toute la configuration par
/// session. Un écran de réglage = une entrée ; on y ajoute les futurs
/// paramétrages (F4 : motifs, opérateur) sans toucher au shell.
enum _Parametrage {
  nouvelleSession(
    '/sessions/nouvelle',
    Icons.add_circle_outline,
    AppTexts.nouvelleSession,
  ),
  bareme('/bareme', Icons.payments_outlined, AppTexts.bareme),
  echeancier('/echeancier', Icons.calendar_month_outlined, AppTexts.echeancier),
  reconduction('/reconduction', Icons.sync, AppTexts.reconnaissance);

  const _Parametrage(this.route, this.icone, this.libelle);
  final String route;
  final IconData icone;
  final String libelle;
}

/// Shell racine : un seul Scaffold, AppBar titre de route, sélecteur de
/// session jamais masqué par le scroll (DoD 1.3), contenu = slot GoRouter.
class AppShell extends ConsumerWidget {
  const AppShell({required this.titre, required this.contenu, super.key});

  final String titre;
  final Widget contenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Déclenchement de l'automate (jamais de bouton) : une passe au démarrage
    // + une vérification à chaque changement de session courante. Les providers
    // ne tournent que s'ils sont écoutés, d'où le watch ici (shell = toujours
    // monté, au-dessus de toutes les routes).
    ref.watch(demarrageOuvertureProvider);
    ref.watch(verificationOuvertureProvider);
    final sessions = ref.watch(sessionsProvider).value;
    final chemin = GoRouterState.of(context).uri.path;
    return Scaffold(
      appBar: AppBar(
        title: Text(titre),
        automaticallyImplyLeading: false,
        actions: [
          PopupMenuButton<_Parametrage>(
            tooltip: AppTexts.parametrages,
            icon: const Icon(Icons.settings_outlined),
            onSelected: (p) {
              // Le formulaire est une route empilée hors shell : on la pousse
              // (retour = pop) ; les écrans de réglage sont dans le shell.
              if (p == _Parametrage.nouvelleSession) {
                context.push(p.route);
              } else if (chemin != p.route) {
                context.go(p.route);
              }
            },
            itemBuilder: (context) => [
              for (final p in _Parametrage.values)
                PopupMenuItem(
                  value: p,
                  child: ListTile(
                    leading: Icon(p.icone),
                    title: Text(p.libelle),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
            ],
          ),
        ],
      ),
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
