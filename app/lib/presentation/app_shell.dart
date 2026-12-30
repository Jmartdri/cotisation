import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/textes/app_texts.dart';
import '../core/theme/app_dims.dart';
import '../core/widgets/empty_state.dart';
import 'active_session_provider.dart';
import 'auth_controller.dart';
import 'caisse_controllers.dart' show exportCsvProvider;
import 'ouverture_mois_controllers.dart';
import 'session_switcher.dart';
import 'ui_mapper.dart' show messageErreur;
import 'verrou_controllers.dart';
import 'verrou_page.dart';

/// Destinations de la barre du bas (README_UI §1.1) : Accueil · Familles ·
/// Caisse · Plus, chaque branche conservant son état (indexedStack).
enum _Destination {
  accueil('/accueil', Icons.space_dashboard_outlined, AppTexts.accueil),
  familles('/familles', Icons.home_work_outlined, AppTexts.familles),
  caisse('/caisse', Icons.account_balance_wallet_outlined, AppTexts.caisse),
  plus('/plus', Icons.more_horiz, AppTexts.plus);

  const _Destination(this.route, this.icone, this.libelle);
  final String route;
  final IconData icone;
  final String libelle;
}

/// Shell racine (coque N1) : un Scaffold unique, barre du bas, contenu =
/// StatefulNavigationShell ; les écrans poussés vivent hors du shell.
///
/// Garde de session (6.7 T6) : porte fermée, coque MONTÉE mais éteinte (State survit) ;
/// levée, rattrapage A23 peint avant S01 — piloté par l'état, jamais une navigation post-frame.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  /// Le blanc n'existe qu'à la restauration à froid ; plus tard ce serait un
  /// login derrière la porte, et le peindre démonterait la porte en plein PIN.
  bool _identiteResolue = false;

  @override
  Widget build(BuildContext context) {
    final identite = ref.watch(authControllerProvider);
    if (!_identiteResolue) {
      if (identite.isLoading) {
        return const Scaffold(body: SizedBox.shrink());
      }
      _identiteResolue = true;
    }
    final verrou = ref.watch(controleurVerrouProvider);
    // Fenêtre login = connexion déjà lancée (verrou levé) mais identité pas
    // revenue : on tient la porte visible sans armer l'automate A23 en plein PIN.
    final fenetreLogin = !verrou && identite.isLoading;
    final porte = porteFermee(identite, verrou);
    if (porte || fenetreLogin) {
      return Stack(
        fit: StackFit.expand,
        children: [
          // Coque éteinte mais vivante : Focus (focus+clavier), Absorb+Ignore
          // (tap), Offstage (peinture). Le State survit, la peinture rejoue.
          Offstage(
            offstage: true,
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              descendantsAreFocusable: false,
              child: AbsorbPointer(
                absorbing: true,
                child: IgnorePointer(
                  ignoring: true,
                  child: widget.navigationShell,
                ),
              ),
            ),
          ),
          const Scaffold(
            body: SafeArea(child: VerrouPage(mode: VerrouMode.porte)),
          ),
        ],
      );
    }
    // Automate A23 : une passe au démarrage + une à chaque session courante.
    // Écouté ici, porte ouverte seulement : la coque éteinte ne le consomme pas.
    final ouverture = ref.watch(demarrageOuvertureProvider);
    if (ouverture.isLoading) {
      return const Scaffold(
        body: Center(child: Text(AppTexts.ouvertureEnCours)),
      );
    }
    ref.watch(verificationOuvertureProvider);
    final sessions = ref.watch(sessionsProvider).value;
    final chemin = GoRouterState.of(context).uri.path;
    final navigationShell = widget.navigationShell;
    return Scaffold(
      appBar: AppBar(
        title: Text(_titre(chemin)),
        automaticallyImplyLeading: false,
        // S17 : les deux commandes globales de la caisse vivent dans
        // l'AppBar ; l'export porte la période filtrée affichée (A24).
        actions: chemin == '/caisse' ? _actionsCaisse(context, ref) : null,
      ),
      // FAB « + Versement » (README_UI §1.1) : sur Accueil et Caisse. La
      // branche Familles garde son propre FAB « + Famille » (même coin) ;
      // l'encaissement y passe par la fiche famille (famille pré-choisie).
      floatingActionButton:
          navigationShell.currentIndex != 3 && navigationShell.currentIndex != 1
          ? FloatingActionButton.extended(
              key: const Key('fab-versement'),
              heroTag: null,
              onPressed: () => context.push('/versement/nouveau'),
              icon: const Icon(Icons.add),
              label: const Text(AppTexts.versement),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (i) {
          if (i != navigationShell.currentIndex) navigationShell.goBranch(i);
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
                // Sans aucune session, Accueil guide vers la création ;
                // les autres branches restent atteignables (annuaire…).
                null => const Center(child: CircularProgressIndicator()),
                [] when navigationShell.currentIndex == 0 => EmptyState(
                  message: AppTexts.guiderPremiereSession,
                  action: FilledButton(
                    onPressed: () => context.push('/plus/sessions/nouvelle'),
                    child: const Text(AppTexts.nouvelleSession),
                  ),
                ),
                _ => navigationShell,
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Actions S17 : « Décaisser » (S18, aucune famille pré-choisie) et export
/// CSV de la période filtrée (A24). L'export écrit dans le dossier de
/// l'app puis confirme par le nom du fichier — le partage viendra avec S26.
List<Widget> _actionsCaisse(BuildContext context, WidgetRef ref) => [
  TextButton.icon(
    key: const Key('action-decaisser'),
    icon: const Icon(Icons.call_made),
    label: const Text(AppTexts.decaisser),
    onPressed: () => context.push('/decaissement/nouveau'),
  ),
  // `value` non null : PopupMenuButton considère un résultat null comme une
  // fermeture sans sélection et n'appelle pas onSelected.
  PopupMenuButton<String>(
    key: const Key('menu-export-csv'),
    tooltip: AppTexts.exporterPeriodeCsv,
    icon: const Icon(Icons.file_download_outlined),
    onSelected: (_) async {
      final messenger = ScaffoldMessenger.of(context);
      try {
        final nom = await ref.read(exportCsvProvider)();
        messenger.showSnackBar(
          SnackBar(content: Text(AppTexts.exportCsvFait(nom))),
        );
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
      }
    },
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'csv', child: Text(AppTexts.exporterPeriodeCsv)),
    ],
  ),
];

String _titre(String chemin) => switch (chemin) {
  '/familles' => AppTexts.familles,
  '/caisse' => AppTexts.caisse,
  '/plus' => AppTexts.plus,
  _ => AppTexts.accueil,
};
