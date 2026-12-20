import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/textes/app_texts.dart';
import '../../core/theme/app_dims.dart';

/// Lignes du menu Plus (S19) ; une ligne « bientôt » ouvre un écran qui
/// n'existe pas encore et reste désactivée.
class _Entree {
  const _Entree(this.route, this.icone, this.libelle, {this.bientot = false});

  final String route;
  final IconData icone;
  final String libelle;
  final bool bientot;
}

const _entrees = [
  _Entree('/plus/sessions', Icons.groups, AppTexts.sessionsEtTarif),
  _Entree('/plus/personnes', Icons.badge_outlined, AppTexts.personnes),
  _Entree(
    '',
    Icons.receipt_long_outlined,
    AppTexts.journalAudit,
    bientot: true,
  ),
  _Entree(
    '',
    Icons.settings_outlined,
    AppTexts.reglagesSauvegarde,
    bientot: true,
  ),
];

/// S19 — Plus : accès aux fonctions rares (sessions, personnes, journal,
/// réglages). L'ancien menu « Paramétrages » de l'AppBar y est fondu.
class PlusPage extends ConsumerWidget {
  const PlusPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
      children: [
        for (final e in _entrees)
          Card(
            margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: ListTile(
              leading: Icon(e.icone),
              title: Text(e.libelle),
              subtitle: e.bientot
                  ? const Text(AppTexts.bientotDisponible)
                  : null,
              trailing: e.bientot ? null : const Icon(Icons.chevron_right),
              enabled: !e.bientot,
              onTap: e.bientot ? null : () => context.push(e.route),
            ),
          ),
      ],
    );
  }
}
