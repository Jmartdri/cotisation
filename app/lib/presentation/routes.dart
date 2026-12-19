import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/textes/app_texts.dart';
import 'app_shell.dart';
import 'famille_obligations_page.dart';
import 'ouvrir_mois_page.dart';
import 'pages/annuaire_page.dart';
import 'pages/bareme_page.dart';
import 'pages/echeancier_page.dart';
import 'pages/famille_detail_page.dart';
import 'pages/famille_form_page.dart';
import 'pages/familles_page.dart';
import 'pages/reconduction_page.dart';
import 'pages/session_form_page.dart';
import 'pages/sessions_list_page.dart';

/// Routes de l'app (GoRouter). Le shell enveloppe les écrans stables (barre
/// du bas) ; formulaires et fiches ont leur propre Scaffold + AppBar avec
/// retour et sont poussés hors du shell.
final goRouterProvider = Provider<GoRouter>(
  (_) => GoRouter(
    initialLocation: '/sessions',
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(titre: _titre(state.uri.path), contenu: child),
        routes: [
          GoRoute(
            path: '/sessions',
            pageBuilder: (_, _) =>
                const NoTransitionPage(child: SessionsListPage()),
          ),
          GoRoute(
            path: '/echeancier',
            pageBuilder: (_, _) =>
                const NoTransitionPage(child: EcheancierPage()),
          ),
          GoRoute(
            path: '/bareme',
            pageBuilder: (_, _) => const NoTransitionPage(child: BaremePage()),
          ),
          GoRoute(
            path: '/mois',
            pageBuilder: (_, _) =>
                const NoTransitionPage(child: OuvrirMoisPage()),
          ),
          GoRoute(
            path: '/familles',
            pageBuilder: (_, _) =>
                const NoTransitionPage(child: FamillesPage()),
          ),
          GoRoute(
            path: '/reconduction',
            pageBuilder: (_, _) =>
                const NoTransitionPage(child: ReconductionPage()),
          ),
          GoRoute(
            path: '/mois/:id',
            pageBuilder: (context, state) => NoTransitionPage(
              child: MoisDetailPage(
                sessionMoisId: int.parse(state.pathParameters['id']!),
              ),
            ),
          ),
          GoRoute(
            path: '/familles/:id/obligations',
            pageBuilder: (context, state) => NoTransitionPage(
              child: FamilleObligationsPage(
                familleId: int.parse(state.pathParameters['id']!),
              ),
            ),
          ),
        ],
      ),
      // Pages autonomes (Scaffold + AppBar avec retour), poussées hors shell.
      GoRoute(
        path: '/sessions/nouvelle',
        builder: (_, _) => const SessionFormPage(),
      ),
      GoRoute(
        path: '/sessions/:id/modifier',
        builder: (context, state) =>
            SessionFormPage(sessionId: int.parse(state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/familles/nouvelle',
        builder: (_, _) => const FamilleFormPage(),
      ),
      GoRoute(path: '/annuaire', builder: (_, _) => const AnnuairePage()),
      GoRoute(
        path: '/familles/:id',
        builder: (context, state) => Scaffold(
          appBar: AppBar(title: const Text(AppTexts.familles)),
          body: FamilleDetailPage(
            familleId: int.parse(state.pathParameters['id']!),
          ),
        ),
      ),
    ],
  ),
);

String _titre(String chemin) => switch (chemin) {
  '/echeancier' => AppTexts.echeancier,
  '/bareme' => AppTexts.bareme,
  '/mois' => AppTexts.moisEnRetard,
  '/familles' => AppTexts.familles,
  '/reconduction' => AppTexts.reconnaissance,
  _ when chemin.startsWith('/mois/') => AppTexts.moisDetail,
  _ when chemin.contains('/obligations') => AppTexts.duesDeLaFamille,
  _ => AppTexts.sessions,
};
