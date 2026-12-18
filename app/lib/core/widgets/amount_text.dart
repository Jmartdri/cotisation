import 'package:flutter/material.dart';

import '../format/app_formats.dart';
import '../theme/app_colors.dart';

/// Affiche un montant entier (D27). [solde] = true → couleur sémantique
/// vert (positif) / rouge (négatif) ; sinon couleur par défaut du thème.
class AmountText extends StatelessWidget {
  const AmountText(this.montant, {this.solde = false, super.key});

  final int montant;
  final bool solde;

  @override
  Widget build(BuildContext context) {
    final s = AppSemantiques.de(context);
    return Text(
      AppFormats.montant(montant),
      style: solde
          ? TextStyle(
              color: montant >= 0 ? s.entree : s.sortie,
              fontFeatures: const [FontFeature.tabularFigures()],
            )
          : null,
    );
  }
}
