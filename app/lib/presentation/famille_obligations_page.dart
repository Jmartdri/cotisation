import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/format/app_formats.dart';
import '../core/textes/app_texts.dart';
import '../core/theme/app_dims.dart';
import '../core/widgets/amount_text.dart';
import '../core/widgets/empty_state.dart';
import '../core/widgets/status_chip.dart';
import '../data/datasources/database.dart' show ObligationFamille;
import 'ouverture_mois_controllers.dart';
import 'ui_mapper.dart';

/// Drill-down famille : ses obligations des 12 derniers mois, du plus récent
/// au plus ancien (3.2).
class FamilleObligationsPage extends ConsumerWidget {
  const FamilleObligationsPage({required this.familleId, super.key});

  final int familleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final obligations = ref.watch(obligationsFamilleProvider(familleId));
    return obligations.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text(messageErreur(e))),
      data: (toutes) {
        final liste = toutes.take(12).toList();
        if (liste.isEmpty) {
          return const EmptyState(message: AppTexts.moisAucuneObligation);
        }
        return ListView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s),
          children: [for (final o in liste) _LigneObligation(obligation: o)],
        );
      },
    );
  }
}

/// Une ligne « mois + dû net + statut », réutilisée par le détail du mois.
class _LigneObligation extends StatelessWidget {
  const _LigneObligation({required this.obligation});

  final ObligationFamille obligation;

  @override
  Widget build(BuildContext context) {
    final o = obligation.detail.obligation;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: ListTile(
        onTap: () => context.push('/mois/${o.sessionMoisId}'),
        title: Text(AppFormats.mois(obligation.detail.moisDebut)),
        subtitle: Text(AppTexts.nbTetes(o.effectif)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AmountText(o.montantDuNet.value),
            const SizedBox(width: AppSpacing.xs),
            ObligationStatusChip(statutObligationUi(o.statut)),
          ],
        ),
      ),
    );
  }
}
