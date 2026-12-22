import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/app_formats.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/status_chip.dart';
import '../../domain/models/session.dart';
import '../../domain/values/statuts.dart';
import '../active_session_provider.dart';
import '../auth_controller.dart' show auteurIdCourant;
import '../../composition/providers.dart';
import '../sessions_controllers.dart';
import '../ui_mapper.dart';

/// Liste de toutes les sessions : sélection, édition brouillon, validation,
/// clôture. C'est le point d'entrée quand aucune session n'est active.
class SessionsListPage extends ConsumerWidget {
  const SessionsListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(sessionsClasseesProvider);
    final couranteId = ref.watch(sessionCouranteProvider)?.id;

    return ListView(
      padding: const EdgeInsets.only(top: AppSpacing.s),
      children: [
        for (final s in sessions)
          Card(
            margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            color: s.id == couranteId
                ? Theme.of(context).colorScheme.secondaryContainer
                : null,
            child: ListTile(
              title: Text(s.libelle),
              subtitle: Text(
                AppTexts.periodeSession(
                  AppFormats.date(s.dateDebut),
                  AppFormats.date(s.dateFin),
                  s.nbMois,
                ),
              ),
              trailing: StatusChip(statutSessionUi(s.statut)),
              onTap: () {
                if (s.id != null) {
                  ref.read(activeSessionProvider.notifier).selectionner(s.id!);
                }
              },
              onLongPress: () => _actions(context, ref, s),
            ),
          ),
        const SizedBox(height: AppSpacing.l),
      ],
    );
  }

  Future<void> _actions(
    BuildContext context,
    WidgetRef ref,
    Session session,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (session.estBrouillon) ...[
              ListTile(
                leading: const Icon(Icons.edit),
                title: const Text(AppTexts.modifier),
                onTap: () => Navigator.pop(context, 'modifier'),
              ),
              ListTile(
                leading: const Icon(Icons.check_circle),
                title: const Text(AppTexts.valider),
                onTap: () => Navigator.pop(context, 'valider'),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text(AppTexts.supprimer),
                onTap: () => Navigator.pop(context, 'supprimer'),
              ),
            ],
            if (session.statut == StatutSession.active)
              ListTile(
                leading: const Icon(Icons.lock),
                title: const Text(AppTexts.cloturer),
                onTap: () => Navigator.pop(context, 'cloturer'),
              ),
          ],
        ),
      ),
    );
    if (!context.mounted || action == null || session.id == null) return;

    switch (action) {
      case 'modifier':
        context.push('/plus/sessions/${session.id}/modifier');
      case 'valider':
        _valider(context, ref, session.id!);
      case 'cloturer':
        _cloturer(context, ref, session.id!);
      case 'supprimer':
        _supprimer(context, ref, session.id!);
    }
  }

  Future<void> _supprimer(BuildContext context, WidgetRef ref, int id) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: const Text(AppTexts.confirmerSuppressionBrouillon),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(AppTexts.annuler),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(AppTexts.supprimer),
          ),
        ],
      ),
    );
    if (confirme != true || !context.mounted) return;
    try {
      await ref
          .read(sessionServiceProvider)
          .supprimerBrouillon(
            id,
            auteur: auteurIdCourant(ref),
            date: ref.read(horlogeProvider)(),
          );
      // Si la session supprimée était la sélection courante, on la retire.
      if (ref.read(sessionCouranteProvider)?.id == id) {
        ref.read(activeSessionProvider.notifier).retirer();
      }
      if (context.mounted) _snack(context, AppTexts.brouillonSupprime);
    } catch (e) {
      if (context.mounted) _snack(context, messageErreur(e));
    }
  }

  Future<void> _valider(BuildContext context, WidgetRef ref, int id) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: const Text(AppTexts.confirmerValidationSession),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(AppTexts.annuler),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(AppTexts.valider),
          ),
        ],
      ),
    );
    if (confirme != true || !context.mounted) return;
    try {
      await ref
          .read(sessionServiceProvider)
          .validerSession(
            id,
            auteur: auteurIdCourant(ref),
            date: ref.read(horlogeProvider)(),
          );
      // Rattrapage immédiat (arbitrage 19/12/2026) : valider une session
      // déclenche l'automate dans la foulée — l'onglet Mois n'attend plus un
      // redémarrage de l'app. Erreurs silencieuses : les listes se recalculent
      // d'elles-mêmes (même politique qu'au démarrage).
      try {
        await ref.read(ouvertureMoisServiceProvider).openMonth();
      } catch (_) {}
      if (context.mounted) {
        _snack(context, AppTexts.sessionValidee);
      }
    } catch (e) {
      if (context.mounted) _snack(context, messageErreur(e));
    }
  }

  Future<void> _cloturer(BuildContext context, WidgetRef ref, int id) async {
    try {
      await cloturerSessionCommand(ref, id);
      if (context.mounted) _snack(context, AppTexts.sessionCloturee);
    } catch (e) {
      if (context.mounted) _snack(context, messageErreur(e));
    }
  }

  void _snack(BuildContext context, String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));
}
