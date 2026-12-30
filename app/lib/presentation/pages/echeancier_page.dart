import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/app_formats.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/status_chip.dart' show couleurStatutEcheance;
import '../../domain/models/session_mois.dart';
import '../active_session_provider.dart';
import '../sessions_controllers.dart';
import '../ui_mapper.dart';

/// S28 — tableau de contrôle de la session courante : une ligne par mois, du
/// plus récent à l'ancien ; le statut porte seulement un ruban de couleur
/// (légende en tête), montants et stats sont lus en base (D37/D38). Une
/// échéance ouverte s'ouvre en feuille : familles groupées par statut, jamais
/// de ligne hors couverture (règle 37).
class EcheancierPage extends ConsumerWidget {
  const EcheancierPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionCouranteProvider);
    if (session == null) {
      return const Center(child: Text(AppTexts.aucuneSession));
    }
    final mois = ref.watch(echeancierProvider(session.id!));
    return mois.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text(messageErreur(e))),
      data: (liste) {
        if (liste.isEmpty) {
          // Brouillon pas encore validé : l'échéancier se fige à la validation.
          return const Center(
            child: Text(
              AppTexts.echeancierFigeAValidation,
              textAlign: TextAlign.center,
            ),
          );
        }
        if (ref.watch(statsEcheancierProvider(session.id!)).value == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final lignes = ref.watch(tableauEcheancierProvider(session.id!));
        return Column(
          children: [
            const _Legende(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: AppSpacing.m),
                children: [
                  for (final l in lignes) _ligne(context, l, lignes.length),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _ligne(BuildContext context, LigneTableauEcheancier l, int total) {
    final ouvert = l.mois.estOuvert;
    return Card(
      key: Key('echeancier-mois-${l.mois.id}'),
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.m,
        vertical: AppSpacing.xs,
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: AppSizes.ruban,
              color: couleurStatutEcheance(context, l.statut),
            ),
            Expanded(
              child: ListTile(
                enabled: ouvert,
                onTap: ouvert ? () => _feuilleFamilles(context, l.mois) : null,
                title: Text(libelleMois(l.mois, total)),
                subtitle: ouvert ? _chiffres(context, l.stats) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chiffres(BuildContext context, StatsEcheanceMois s) {
    if (s.facturees == 0) {
      return const Text(AppTexts.moisAucuneObligation);
    }
    final theme = Theme.of(context);
    final petit = theme.textTheme.bodySmall;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.s,
          children: [
            Text(AppTexts.prevuEcheance(AppFormats.montant(s.prevu))),
            Text(AppTexts.percuEcheance(AppFormats.montant(s.percu))),
            Text(
              AppTexts.reliquatEcheance(AppFormats.montant(s.reliquat)),
              style: s.reliquat > 0
                  ? petit?.copyWith(fontWeight: FontWeight.bold)
                  : petit,
            ),
          ],
        ),
        Wrap(
          spacing: AppSpacing.s,
          children: [
            Text(AppTexts.tetesFactureesEcheance(s.tetes), style: petit),
            Text(
              AppTexts.famillesEcheance(
                s.facturees,
                s.soldees,
                s.partielles,
                s.enAttente,
                s.enRecouvrement,
              ),
              style: petit,
            ),
          ],
        ),
      ],
    );
  }

  void _feuilleFamilles(BuildContext context, SessionMois mois) {
    final pageContext = context;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (feuilleContext) => SafeArea(
        child: _FeuilleFamillesMois(
          mois: mois,
          onFamille: (familleId) {
            Navigator.of(feuilleContext).pop();
            pageContext.push('/familles/$familleId');
          },
        ),
      ),
    );
  }
}

/// Légende des statuts (D37) : point coloré + mot, posée une fois en haut de
/// l'écran — les lignes de mois ne portent que leur ruban.
class _Legende extends StatelessWidget {
  const _Legende();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      key: const Key('echeancier-legende'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.m,
        vertical: AppSpacing.s,
      ),
      child: Wrap(
        spacing: AppSpacing.m,
        runSpacing: AppSpacing.xs,
        children: [
          for (final statut in StatutEcheanceUi.values)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: AppSizes.pointLegende,
                  height: AppSizes.pointLegende,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: couleurStatutEcheance(context, statut),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  libelleStatutEcheance(statut),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Feuille de détail d'une échéance : familles groupées par statut, ordre
/// d'appel (à payer → partielles → en recouvrement → soldées → annulées) ;
/// tap famille → sa fiche.
class _FeuilleFamillesMois extends ConsumerWidget {
  const _FeuilleFamillesMois({required this.mois, required this.onFamille});

  final SessionMois mois;
  final void Function(int familleId) onFamille;

  static const _ordre = [
    StatutEcheanceUi.enAttente,
    StatutEcheanceUi.partiel,
    StatutEcheanceUi.enRecouvrement,
    StatutEcheanceUi.solde,
    StatutEcheanceUi.annulee,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final familles = ref.watch(famillesEcheanceProvider(mois.id!));
    return familles.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Text(messageErreur(e)),
      data: (liste) {
        final groupes = [
          for (final statut in _ordre)
            (
              statut: statut,
              lignes: liste.where((f) => f.statut == statut).toList(),
            ),
        ].where((g) => g.lignes.isNotEmpty).toList();
        return ListView(
          key: const Key('feuille-echeance-detail'),
          shrinkWrap: true,
          padding: const EdgeInsets.all(AppSpacing.m),
          children: [
            Text(
              AppTexts.detailEcheance(AppFormats.mois(mois.debut)),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s),
            if (liste.isEmpty)
              Text(AppTexts.moisAucuneObligation)
            else
              for (final g in groupes) ...[
                Padding(
                  key: Key('feuille-groupe-${g.statut.name}'),
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: Text(
                    libelleStatutEcheance(g.statut),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: couleurStatutEcheance(context, g.statut),
                    ),
                  ),
                ),
                for (final f in g.lignes)
                  ListTile(
                    key: Key('feuille-famille-${f.familleId}'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(f.nom),
                    subtitle: Text(_chiffresFamille(f)),
                    onTap: () => onFamille(f.familleId),
                  ),
              ],
          ],
        );
      },
    );
  }

  String _chiffresFamille(FamilleEcheance f) {
    if (f.annulee) return AppTexts.obligationAnnulee;
    final duEtPaye = AppTexts.moisDuEtPaye(
      AppFormats.montant(f.duNet),
      AppFormats.montant(f.paye),
    );
    return f.manque > 0
        ? '$duEtPaye · ${AppTexts.moisManque(AppFormats.montant(f.manque))}'
        : duEtPaye;
  }
}
