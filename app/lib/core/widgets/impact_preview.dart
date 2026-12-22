import 'package:flutter/material.dart';

import '../textes/app_texts.dart';
import '../theme/app_dims.dart';

/// Carte grise « Aperçu des effets » partagée (S22 ; généralisée en 6.5 aux
/// écrans S03/S09/S12) : titre, une ligne d'effet par texte, note fixe
/// optionnelle. Les [lignes] sont calculées par l'appelant — arithmétique
/// pure d'affichage, aucune écriture derrière ce widget.
class ImpactPreview extends StatelessWidget {
  const ImpactPreview({required this.lignes, this.note, super.key});

  /// Effets lisibles, dans l'ordre de lecture.
  final List<String> lignes;

  /// Rappel d'une règle fixe sous les lignes (ex. mois ouverts non modifiés).
  final String? note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: const Key('impact-preview'),
      color: theme.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppTexts.apercuEffets, style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            for (final ligne in lignes)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Text(ligne, style: theme.textTheme.bodyMedium),
              ),
            if (note != null)
              Text(
                note!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
