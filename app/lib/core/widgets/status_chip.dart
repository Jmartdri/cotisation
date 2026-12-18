import 'package:flutter/material.dart';

import '../textes/app_texts.dart';
import '../theme/app_colors.dart';

/// Pastille de statut : libellé lu dans [AppTexts], couleur sémantique.
class StatusChip extends StatelessWidget {
  const StatusChip(this.statut, {super.key});

  final StatutSessionUi statut;

  @override
  Widget build(BuildContext context) {
    final s = AppSemantiques.de(context);
    final couleur = switch (statut) {
      StatutSessionUi.brouillon => s.attention,
      StatutSessionUi.active => s.entree,
      StatutSessionUi.cloturee => s.info,
    };
    return Chip(
      label: Text(AppTexts.statutSession(statut)),
      backgroundColor: couleur,
      labelStyle: const TextStyle(color: AppColors.blanc),
    );
  }
}
