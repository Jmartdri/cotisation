import 'package:flutter/material.dart';

import '../textes/app_texts.dart';
import '../theme/app_dims.dart';

/// Feuille de confirmation partagée (A22 et suivants) : titre, récap libre
/// (un `ConsumerWidget` est bienvenu — ses streams se résolvent dans la
/// feuille), puis Annuler / bouton d'action explicite.
///
/// Retourne `true` seulement quand l'opérateur confirme ; `null` si la feuille
/// est fermée sans geste.
Future<bool?> showConfirmSheet(
  BuildContext context, {
  required String titre,
  required Widget recap,
  required String boutonConfirmer,
  Key? sheetKey,
}) => showModalBottomSheet<bool>(
  context: context,
  isScrollControlled: true,
  builder: (context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.l),
      child: Column(
        key: sheetKey,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titre, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s),
          recap,
          const SizedBox(height: AppSpacing.m),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text(AppTexts.annuler),
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(boutonConfirmer),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  ),
);
