import 'package:flutter/material.dart';

import '../textes/app_texts.dart';
import '../theme/app_colors.dart';
import '../../presentation/ouverture_mois_controllers.dart'
    show StatutObligationUi;
import '../../presentation/ui_mapper.dart' show StatutEcheanceUi;

/// Pastille de statut : libellé lu dans [AppTexts], couleur sémantique.
/// Pastille de statut session : libellé lu dans [AppTexts], couleur sémantique.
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

/// Pastille de statut d'obligation (en attente / partielle / soldée / annulée).
/// Pastille de statut de famille (active / sortie).
class FamilleStatusChip extends StatelessWidget {
  const FamilleStatusChip(this.statut, {super.key});

  final StatutFamilleUi statut;

  @override
  Widget build(BuildContext context) {
    final s = AppSemantiques.de(context);
    final couleur = switch (statut) {
      StatutFamilleUi.active => s.entree,
      StatutFamilleUi.sortie => s.sortie,
    };
    return Chip(
      label: Text(AppTexts.statutFamille(statut)),
      backgroundColor: couleur,
      labelStyle: const TextStyle(color: AppColors.blanc),
    );
  }
}

class ObligationStatusChip extends StatelessWidget {
  const ObligationStatusChip(this.statut, {super.key});

  final StatutObligationUi statut;

  @override
  Widget build(BuildContext context) {
    final s = AppSemantiques.de(context);
    final (couleur, libelle) = switch (statut) {
      StatutObligationUi.enAttente => (
        s.attention,
        AppTexts.obligationEnAttente,
      ),
      StatutObligationUi.partiel => (s.info, AppTexts.obligationPartielle),
      StatutObligationUi.solde => (s.entree, AppTexts.obligationSoldee),
      StatutObligationUi.annulee => (s.sortie, AppTexts.obligationAnnulee),
    };
    return Chip(
      label: Text(libelle),
      backgroundColor: couleur,
      labelStyle: const TextStyle(color: AppColors.blanc),
    );
  }
}

/// S28 — couleur du statut d'échéance (point de légende et ruban de ligne,
/// jamais de fond) : le rouge « sortie » est au recouvrement, l'annulée s'éteint
/// en gris (elle ne réclame plus rien).
Color couleurStatutEcheance(BuildContext context, StatutEcheanceUi statut) {
  final s = AppSemantiques.de(context);
  final theme = Theme.of(context);
  return switch (statut) {
    StatutEcheanceUi.aVenir => theme.disabledColor,
    StatutEcheanceUi.enAttente => s.attention,
    StatutEcheanceUi.partiel => s.info,
    StatutEcheanceUi.solde => s.entree,
    StatutEcheanceUi.enRecouvrement => s.sortie,
    StatutEcheanceUi.annulee => theme.colorScheme.outline,
  };
}
