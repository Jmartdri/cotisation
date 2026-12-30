import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/textes/app_texts.dart';
import '../domain/values/motifs.dart';
import 'app_shell.dart';
import 'audit_page.dart';
import 'decaissement_page.dart';
import 'famille_obligations_page.dart';
import 'ouvrir_mois_page.dart';
import 'pages/accueil_page.dart';
import 'pages/annuaire_page.dart';
import 'pages/bareme_page.dart';
import 'pages/caisse_page.dart';
import 'pages/echeancier_page.dart';
import 'pages/famille_detail_page.dart';
import 'pages/famille_form_page.dart';
import 'pages/familles_page.dart';
import 'pages/plus_page.dart';
import 'pages/personne_detail_page.dart';
import 'pages/reconduction_page.dart';
import 'reglages_page.dart';
import 'pages/session_form_page.dart';
import 'pages/sessions_list_page.dart';
import 'versement_page.dart';

/// La pile de navigation est un plugin, pas un provider : le shell, les
/// écrans et les callbacks hors contexte (feuille modale, reprise après
/// erreur) passent par ce relais.
final navigateurProvider = Provider<Navigateur>((_) => Navigateur('/accueil'));

/// Relais de navigation hors contexte : empile hors du shell (push, écran
/// plein avec retour), bascule une racine du shell (go) ou remonte (pop).
class Navigateur {
  Navigateur(String depart) : _location = ValueNotifier(depart);

  final ValueNotifier<String> _location;
  GoRouter? _router;

  /// Lu par `GoRouter` : la localisation courante, changeable hors contexte.
  ValueListenable<String> get location => _location;

  void attacher(GoRouter router) => _router = router;

  void pousser(String route) {
    _location.value = route;
    _router?.push(route);
  }

  void aller(String racine) {
    // `go` remet la pile à plat : le chemin courant redevient la racine.
    _location.value = racine;
    _router?.go(racine);
  }

  void remonter() => _router?.pop();

  /// Position courante : tenue par `aller`, `pousser` et le `redirect` du
  /// routeur (tout chemin résolu y passe, `push` compris). La restauration
  /// s'en sert pour repartir à plat sur l'accueil.
  String get cheminCourant => _location.value;

  void signaler(String chemin) {
    if (_location.value != chemin) _location.value = chemin;
  }
}

/// Routes de l'app (README_UI §2). Coque à 4 branches à état conservé
/// (`StatefulShellRoute.indexedStack`) : Accueil · Familles · Caisse · Plus.
/// Tout le reste (formulaires, fiches, sous-écrans de Plus) est poussé hors
/// du shell, avec son propre Scaffold + AppBar de retour.
final goRouterProvider = Provider<GoRouter>((ref) {
  final navigateur = ref.watch(navigateurProvider);
  final router = GoRouter(
    initialLocation: '/accueil',
    // Les chemins d'avant la coque N1 restent valides (historique, tests).
    // `redirect` voit chaque chemin résolu : le relais y tient sa position
    // courante (les `push` aussi passent par ici).
    redirect: (_, state) {
      navigateur.signaler(state.uri.path);
      return switch (state.uri.path) {
        '/sessions' => '/plus/sessions',
        '/mois' => '/accueil',
        '/bareme' => '/plus/bareme',
        '/echeancier' => '/plus/echeancier',
        '/reconduction' => '/plus/reconduction',
        '/annuaire' => '/plus/personnes',
        _ => null,
      };
    },
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/accueil',
                pageBuilder: (_, _) =>
                    const NoTransitionPage(child: AccueilPage()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/familles',
                pageBuilder: (_, state) => NoTransitionPage(
                  child: FamillesPage(
                    // Cible de l'accueil : « ?etat=retard » / « ?etat=credit ».
                    filtreInitial: state.uri.queryParameters['etat'],
                  ),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/caisse',
                pageBuilder: (_, _) =>
                    const NoTransitionPage(child: CaissePage()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/plus',
                pageBuilder: (_, _) =>
                    const NoTransitionPage(child: PlusPage()),
              ),
            ],
          ),
        ],
      ),
      // Sous-écrans de Plus (plein écran, poussés hors shell).
      GoRoute(
        path: '/plus/sessions',
        builder: (context, _) => Scaffold(
          appBar: AppBar(
            title: const Text(AppTexts.sessions),
            actions: [
              // Réglages rattachés à la session courante (ex-menu du shell) :
              // un écran de réglage = une entrée.
              PopupMenuButton<String>(
                tooltip: AppTexts.parametrages,
                icon: const Icon(Icons.settings_outlined),
                onSelected: (route) => context.push(route),
                itemBuilder: (context) => [
                  for (final (route, icone, libelle) in [
                    ('/plus/bareme', Icons.payments_outlined, AppTexts.bareme),
                    (
                      '/plus/echeancier',
                      Icons.calendar_month_outlined,
                      AppTexts.echeancier,
                    ),
                    ('/plus/reconduction', Icons.sync, AppTexts.reconnaissance),
                  ])
                    PopupMenuItem(
                      value: route,
                      child: ListTile(
                        leading: Icon(icone),
                        title: Text(libelle),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                ],
              ),
              IconButton(
                tooltip: AppTexts.nouvelleSession,
                icon: const Icon(Icons.add),
                onPressed: () => context.push('/plus/sessions/nouvelle'),
              ),
            ],
          ),
          body: const SessionsListPage(),
        ),
      ),
      GoRoute(
        path: '/plus/sessions/nouvelle',
        builder: (_, _) => const SessionFormPage(),
      ),
      GoRoute(
        path: '/plus/sessions/:id/modifier',
        builder: (context, state) =>
            SessionFormPage(sessionId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/plus/bareme',
        builder: (_, _) => _ecran(AppTexts.bareme, const BaremePage()),
      ),
      GoRoute(
        path: '/plus/echeancier',
        builder: (_, _) => _ecran(AppTexts.echeancier, const EcheancierPage()),
      ),
      GoRoute(
        path: '/plus/reconduction',
        builder: (_, _) =>
            _ecran(AppTexts.reconnaissance, const ReconductionPage()),
      ),
      GoRoute(
        path: '/plus/reglages',
        builder: (_, _) =>
            _ecran(AppTexts.reglagesSauvegarde, const ReglagesPage()),
      ),
      GoRoute(path: '/plus/personnes', builder: (_, _) => const AnnuairePage()),
      // Fiche personne (S24) : plein écran, poussée depuis l'annuaire.
      GoRoute(
        path: '/plus/personnes/:id',
        builder: (context, state) => _ecran(
          AppTexts.personnes,
          PersonneDetailPage(
            personneId: int.parse(state.pathParameters['id']!),
          ),
        ),
      ),
      GoRoute(
        path: '/plus/audit',
        // Le hub famille (S04) pousse « /plus/audit?familleId=… » : le
        // journal arrive déjà filtré sur la famille.
        builder: (_, state) => AuditPage(
          familleId: int.tryParse(state.uri.queryParameters['familleId'] ?? ''),
        ),
      ),
      // F1 — encaisser : plein écran, hors shell ; le reçu photographie
      // l'enregistrement (extra = RecuArgs, jamais une nouvelle lecture).
      GoRoute(
        path: '/versement/nouveau',
        builder: (_, state) => VersementPage(
          familleId: int.tryParse(state.uri.queryParameters['familleId'] ?? ''),
          corrigeId: int.tryParse(state.uri.queryParameters['corrige'] ?? ''),
          reversement: int.tryParse(
            state.uri.queryParameters['reversement'] ?? '',
          ),
          commande: int.tryParse(state.uri.queryParameters['commande'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/versement/recu',
        builder: (_, state) => RecuPage(args: state.extra! as RecuArgs),
      ),
      // F4 — sortir : un seul formulaire, le motif décide du reste (S18).
      GoRoute(
        path: '/decaissement/nouveau',
        builder: (_, state) {
          final motifNom = state.uri.queryParameters['motif'];
          return DecaissementPage(
            familleId: int.tryParse(
              state.uri.queryParameters['familleId'] ?? '',
            ),
            motifInitial: motifNom == null
                ? null
                : MotifDecaissement.values.firstWhere(
                    (m) => m.name == motifNom,
                    orElse: () => MotifDecaissement.rembourseCredit,
                  ),
          );
        },
      ),
      // Fiches et détails.
      GoRoute(
        path: '/mois/:id',
        // `MoisDetailPage` porte son Scaffold : l'en-tête a une action
        // (« Encaisser », R3/D4ter), le patron `_ecran` ne suffit plus.
        builder: (_, state) => MoisDetailPage(
          sessionMoisId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/familles/nouvelle',
        builder: (_, _) => const FamilleFormPage(),
      ),
      GoRoute(
        path: '/familles/:id',
        // `FamilleDetailPage` porte son Scaffold (hub + AppBar propre, avec
        // le retour explicite « ← Familles », retour R12) — le patron
        // `_ecran` ferait une double barre.
        builder: (context, state) => FamilleDetailPage(
          familleId: int.parse(state.pathParameters['id']!),
          // T13 : la création mène ici avec le drapeau — l'inscription à la
          // session est l'étape suivante (la feuille dit elle-même quand
          // aucune session ne se propose).
          inscritMaintenant: state.uri.queryParameters['inscrire'] == '1',
          // Onglet demandé ; `?tab=argent` reste valable (ancien libellé).
          ongletInitial: state.uri.queryParameters['tab'],
        ),
      ),
      GoRoute(
        path: '/familles/:id/obligations',
        builder: (context, state) => _ecran(
          AppTexts.duesDeLaFamille,
          FamilleObligationsPage(
            familleId: int.parse(state.pathParameters['id']!),
          ),
        ),
      ),
    ],
  );
  navigateur.attacher(router);
  return router;
});

/// Patron des écrans poussés hors shell : Scaffold + AppBar avec retour.
Widget _ecran(String titre, Widget contenu) => Scaffold(
  appBar: AppBar(title: Text(titre)),
  body: contenu,
);
