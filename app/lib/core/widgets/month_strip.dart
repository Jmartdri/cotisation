import 'package:flutter/material.dart';

import '../../domain/models/session_mois.dart';
import '../../domain/values/statuts.dart';
import '../format/app_formats.dart';
import '../textes/app_texts.dart';
import '../theme/app_dims.dart';

/// Frise horizontale compacte des mois d'une session (S20 ; réutilisée en 6.5).
///
/// Mois **ouvert** et **à venir** se distinguent par la couleur ET la forme
/// (puce pleine contre puce cerclée), doublés d'une légende textuelle : la
/// distinction ne repose jamais sur la seule couleur.
class MonthStrip extends StatelessWidget {
  const MonthStrip({required this.mois, super.key});

  /// Mois de la session, dans l'ordre de la frise (tri par séquence ici).
  final List<SessionMois> mois;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ordonnes = [...mois]
      ..sort((a, b) => a.sequence.compareTo(b.sequence));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final m in ordonnes)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: Tooltip(
                    message: AppFormats.mois(m.debut),
                    child: _Puce(
                      etiquette: AppTexts.moisCourt[m.debut.month - 1],
                      ouvert: m.statut == StatutSessionMois.ouvert,
                      plein: scheme.primaryContainer,
                      cernee: scheme.outlineVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            _Legende(
              couleur: scheme.primaryContainer,
              pleines: true,
              libelle: AppTexts.friseOuvert,
            ),
            const SizedBox(width: AppSpacing.s),
            _Legende(
              couleur: scheme.outline,
              pleines: false,
              libelle: AppTexts.friseAVenir,
            ),
          ],
        ),
      ],
    );
  }
}

/// Une pastille de mois : pleine et colorée si ouvert, cerclée si à venir.
class _Puce extends StatelessWidget {
  const _Puce({
    required this.etiquette,
    required this.ouvert,
    required this.plein,
    required this.cernee,
  });

  final String etiquette;
  final bool ouvert;
  final Color plein;
  final Color cernee;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: ouvert ? plein : null,
        border: ouvert ? null : Border.all(color: cernee),
        borderRadius: BorderRadius.circular(AppSpacing.s),
      ),
      child: Text(
        etiquette,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: ouvert ? scheme.onPrimaryContainer : scheme.outline,
        ),
      ),
    );
  }
}

/// Légende textuelle d'une pastille (accessibilité : pas de couleur seule).
class _Legende extends StatelessWidget {
  const _Legende({
    required this.couleur,
    required this.pleines,
    required this.libelle,
  });

  final Color couleur;
  final bool pleines;
  final String libelle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: pleines ? couleur : null,
            border: Border.all(color: couleur),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(libelle, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
