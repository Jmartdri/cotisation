import 'package:flutter/material.dart';

import '../theme/app_dims.dart';

/// Pavé numérique sans décimale (README_UI §1.5) : les montants sont des
/// entiers d'ariary (D27), la touche `000` accélère la saisie des gros
/// montants. Le parent garde la chaîne saisie et borne la longueur.
class MoneyKeypad extends StatelessWidget {
  const MoneyKeypad({
    required this.onDigit,
    required this.onBackspace,
    super.key,
  });

  /// Reçoit '0'..'9' ou '000'.
  final void Function(String digits) onDigit;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    const rangees = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['000', '0', null],
    ];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final rangee in rangees)
              Row(
                children: [
                  for (final touche in rangee)
                    Expanded(
                      child: touche == null
                          ? IconButton(
                              iconSize: 28,
                              tooltip: 'Effacer',
                              icon: const Icon(Icons.backspace_outlined),
                              onPressed: onBackspace,
                            )
                          : InkWell(
                              onTap: () => onDigit(touche),
                              child: SizedBox(
                                height: 56,
                                child: Center(
                                  child: Text(
                                    touche,
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
