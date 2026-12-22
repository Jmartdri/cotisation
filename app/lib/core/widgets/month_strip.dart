import 'package:flutter/material.dart';

import '../../domain/models/session_mois.dart';
import '../../domain/values/statuts.dart';
import '../format/app_formats.dart';
import '../textes/app_texts.dart';
import '../theme/app_colors.dart';
import '../theme/app_dims.dart';

/// Frise horizontale compacte des mois d'une session (S20 ; réutilisée en 6.5).
///
/// Mois **ouvert** et **à venir** se distinguent par la couleur ET la forme
/// (puce pleine contre puce cerclée), doublés d'une légende textuelle : la
/// distinction ne repose jamais sur la seule couleur.
///
/// Deux usages, un seul widget : [MonthStrip] (contrat S20 — liste de
/// `SessionMois`, clé `month-strip`, inchangé depuis 6.4) et [MonthStrip.etats]
/// (S04 famille — pastilles décrites par [PuceMois], clé posée par l'appelant).
class MonthStrip extends StatelessWidget {
  const MonthStrip({required this.mois, super.key}) : etats = null;

  /// Frise d'une FAMILLE (S04, 6.5) : une puce par mois, chaque puce portant
  /// son état lu (soldé / partiel / en attente / à venir / annulé) et sa
  /// légende. Le constructeur S20 reste l'API d'origine, non entamée.
  // ignore: use_super_parameters (constructeur nommé : « mois » se fixe ici,
  // l'API S20 doit rester inchangée)
  const MonthStrip.etats({required List<PuceMois> puces, super.key})
    : mois = const [],
      etats = puces;

  /// Mois de la session, dans l'ordre de la frise (tri par séquence ici).
  final List<SessionMois> mois;

  /// Pastilles décrites (usage famille) ; null pour la frise S20.
  final List<PuceMois>? etats;

  @override
  Widget build(BuildContext context) {
    final puces = etats;
    if (puces != null) return _friseEtats(context, puces);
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

  /// Frise famille : puce par mois (état textuel dans la puce, pas seulement
  /// en couleur) + légende des seuls états présents.
  Widget _friseEtats(BuildContext context, List<PuceMois> puces) {
    final presents = puces.map((p) => p.etat).toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final p in puces)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: Tooltip(
                    message: p.tooltip,
                    child: _PuceEtat(puce: p),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.s,
          runSpacing: AppSpacing.xs,
          children: [
            for (final etat in [
              EtatPuceMois.solde,
              EtatPuceMois.partiel,
              EtatPuceMois.enAttente,
              EtatPuceMois.aVenir,
              EtatPuceMois.annule,
            ])
              if (presents.contains(etat))
                Text(
                  _libelleEtat(etat),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
          ],
        ),
      ],
    );
  }

  static String _libelleEtat(EtatPuceMois etat) => switch (etat) {
    EtatPuceMois.solde => AppTexts.friseEtatSolde,
    EtatPuceMois.partiel => AppTexts.friseEtatPartiel,
    EtatPuceMois.enAttente => AppTexts.friseEtatEnAttente,
    EtatPuceMois.aVenir => AppTexts.friseEtatAVenir,
    EtatPuceMois.annule => AppTexts.friseEtatAnnule,
  };
}

/// État d'un mois vu par une famille (statut d'obligation lu + statut de
/// mois — aucune arithmétique inventée, le manque vient de la lecture).
enum EtatPuceMois { solde, partiel, enAttente, aVenir, annule }

/// Une pastille de la frise famille : label court, tooltip long, état,
/// complément textuel (le manque pour « partiel ») et tap optionnel.
class PuceMois {
  const PuceMois({
    required this.etiquette,
    required this.tooltip,
    required this.etat,
    this.complement,
    this.onTap,
  });

  /// Mois court (« janv. »).
  final String etiquette;

  /// Mois long (« janvier 2026 ») en tooltip.
  final String tooltip;

  final EtatPuceMois etat;

  /// Manque formaté pour l'état « partiel ».
  final String? complement;

  /// Tap → S06 du mois (branché en T3) ; null = pastille inerte (mois à venir).
  final VoidCallback? onTap;

  /// Texte de la pastille : l'état est lisible SANS la couleur.
  String get texte => switch (etat) {
    EtatPuceMois.solde => '$etiquette ✓',
    EtatPuceMois.partiel => '$etiquette ${complement ?? ''}'.trim(),
    EtatPuceMois.enAttente => '$etiquette …',
    EtatPuceMois.aVenir => '$etiquette ┄',
    EtatPuceMois.annule => '$etiquette ✗',
  };
}

/// Pastille d'état (frise famille) : texte + teinte sémantique, barrée si
/// annulée — la forme et le texte portent l'information.
class _PuceEtat extends StatelessWidget {
  const _PuceEtat({required this.puce});

  final PuceMois puce;

  @override
  Widget build(BuildContext context) {
    final s = AppSemantiques.de(context);
    final (couleur, pleine) = switch (puce.etat) {
      EtatPuceMois.solde => (s.entree, true),
      EtatPuceMois.partiel => (s.attention, true),
      EtatPuceMois.enAttente => (s.attention, false),
      EtatPuceMois.aVenir => (s.info, false),
      EtatPuceMois.annule => (s.sortie, false),
    };
    final theme = Theme.of(context);
    return InkWell(
      onTap: puce.onTap,
      borderRadius: BorderRadius.circular(AppSpacing.s),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: pleine ? couleur.withValues(alpha: 0.15) : null,
          border: Border.all(color: couleur.withValues(alpha: 0.6)),
          borderRadius: BorderRadius.circular(AppSpacing.s),
        ),
        child: Text(
          puce.texte,
          style: theme.textTheme.labelSmall?.copyWith(
            color: couleur,
            decoration: puce.etat == EtatPuceMois.annule
                ? TextDecoration.lineThrough
                : null,
          ),
        ),
      ),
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
