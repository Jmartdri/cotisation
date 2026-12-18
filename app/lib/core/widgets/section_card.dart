import 'package:flutter/material.dart';

import '../theme/app_dims.dart';

/// Carte de section : titre + contenu, spacing/rayon centralisés.
class SectionCard extends StatelessWidget {
  const SectionCard({required this.titre, required this.enfant, super.key});

  final String titre;
  final Widget enfant;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.s),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titre, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.s),
            enfant,
          ],
        ),
      ),
    );
  }
}
