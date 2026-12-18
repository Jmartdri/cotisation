import 'package:flutter/material.dart';

import '../theme/app_dims.dart';

/// État vide réutilisable : message + action optionnelle (jamais d'écran nu).
class EmptyState extends StatelessWidget {
  const EmptyState({required this.message, this.action, super.key});

  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.inbox_outlined, size: AppSizes.iconeL),
            const SizedBox(height: AppSpacing.s),
            Text(message, textAlign: TextAlign.center),
            if (action != null) ...[
              const SizedBox(height: AppSpacing.m),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
