import 'package:flutter/material.dart';

enum VarianteButton { primaire, secondaire, danger }

/// Bouton canonical : seule la variante change, jamais les couleurs en dur.
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.variante,
    this.onPressed,
    super.key,
  });

  final String label;
  final VarianteButton variante;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final child = Text(label);
    return switch (variante) {
      VarianteButton.primaire => FilledButton(
        onPressed: onPressed,
        child: child,
      ),
      VarianteButton.secondaire => OutlinedButton(
        onPressed: onPressed,
        child: child,
      ),
      VarianteButton.danger => FilledButton.tonal(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.errorContainer,
          foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
        ),
        child: child,
      ),
    };
  }
}
