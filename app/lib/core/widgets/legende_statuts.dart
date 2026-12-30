import 'package:flutter/material.dart';

import '../../presentation/ui_mapper.dart'
    show StatutEcheanceUi, libelleStatutEcheance;
import '../theme/app_dims.dart';
import 'status_chip.dart' show couleurStatutEcheance;

/// Légende des statuts d'échéance (D37/D44) : point coloré + mot, posée UNE
/// fois par liste, jamais la couleur seule. Le vocabulaire est celui de S28 —
/// fiche famille et échéancier disent le même mot pour la même couleur.
class LegendeStatuts extends StatelessWidget {
  const LegendeStatuts({required this.statuts, super.key});

  /// Sous-ensemble affiché (les états réellement présents dans la liste).
  final List<StatutEcheanceUi> statuts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.m,
        vertical: AppSpacing.s,
      ),
      child: Wrap(
        spacing: AppSpacing.m,
        runSpacing: AppSpacing.xs,
        children: [
          for (final statut in statuts)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: AppSizes.pointLegende,
                  height: AppSizes.pointLegende,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: couleurStatutEcheance(context, statut),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  libelleStatutEcheance(statut),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
        ],
      ),
    );
  }
}
