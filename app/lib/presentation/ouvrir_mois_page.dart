import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/format/app_formats.dart';
import '../core/textes/app_texts.dart';
import '../core/theme/app_dims.dart';
import '../core/widgets/amount_text.dart';
import '../core/widgets/empty_state.dart';
import '../core/widgets/section_card.dart';
import '../core/widgets/status_chip.dart';
import '../domain/values/statuts.dart';
import 'active_session_provider.dart';
import 'ouverture_mois_controllers.dart';
import 'sessions_controllers.dart' show echeancierProvider;
import 'ui_mapper.dart';

/// Carte « Mois en attente d'ouverture » (3.2) : **pur état**, jamais un bouton.
/// L'automate tourne au démarrage, à chaque changement de session et après
/// validation. Si un mois reste ici alors qu'un barème le couvre, l'automate
/// l'ouvrira à sa prochaine passe ; sans barème, on l'explique et on renvoie
/// vers Barème, au lieu de proposer un clic.
class OuvrirMoisCard extends ConsumerWidget {
  const OuvrirMoisCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enRetard = ref.watch(moisEnRetardProvider);
    return enRetard.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => SectionCard(
        titre: AppTexts.moisEnRetardTitre,
        enfant: Text(messageErreur(e)),
      ),
      data: (mois) {
        if (mois.isEmpty) {
          return const SectionCard(
            titre: AppTexts.moisEnRetardTitre,
            enfant: Text(AppTexts.moisEnRetardAucun),
          );
        }
        final prochain = mois.first;
        final couvert =
            ref.watch(baremeCouvreMoisProvider(prochain)).value ?? true;
        return SectionCard(
          titre: AppTexts.moisEnRetardTitre,
          enfant: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                mois.length == 1
                    ? AppTexts.moisEnRetardUn(prochain.debut)
                    : AppTexts.moisEnRetardPlusieurs(mois.length),
              ),
              if (!couvert) ...[
                const SizedBox(height: AppSpacing.s),
                const Text(AppTexts.moisEnAttenteBareme),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Page « Mois » : l'état d'attente (automatique) + les mois ouverts récents,
/// chacun menant à son détail (3.2).
class OuvrirMoisPage extends ConsumerWidget {
  const OuvrirMoisPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionCouranteProvider);
    if (session == null) {
      return const Center(child: Text(AppTexts.aucuneSession));
    }
    final mois = ref.watch(echeancierProvider(session.id!));
    return ListView(
      children: [
        const OuvrirMoisCard(),
        const SizedBox(height: AppSpacing.m),
        mois.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text(messageErreur(e)),
          data: (liste) {
            final ouverts = liste
                .where((m) => m.statut == StatutSessionMois.ouvert)
                .toList();
            if (ouverts.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(AppSpacing.l),
                child: Text(AppTexts.moisAucunOuvert),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppTexts.moisOuvertsTitre,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.s),
                for (final m in ouverts)
                  Card(
                    margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                    child: ListTile(
                      title: Text(AppFormats.mois(m.debut)),
                      subtitle: Text(AppTexts.nbMois(m.sequence)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/mois/${m.id}'),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Détail du mois : dû par famille (dû net de la vue), statut, total du mois.
class MoisDetailPage extends ConsumerWidget {
  const MoisDetailPage({required this.sessionMoisId, super.key});

  final int sessionMoisId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final obligations = ref.watch(obligationsDuMoisProvider(sessionMoisId));
    return obligations.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text(messageErreur(e))),
      data: (liste) {
        if (liste.isEmpty) {
          return const EmptyState(message: AppTexts.moisAucuneObligation);
        }
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.m),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppTexts.totalDuMois,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  AmountText(totalDuNet(liste)),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s),
                children: [
                  for (final o in liste)
                    Card(
                      margin: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      child: ListTile(
                        title: Text(o.familleNom),
                        subtitle: Text(
                          AppTexts.nbTetes(o.detail.obligation.effectif),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AmountText(o.detail.obligation.montantDuNet.value),
                            const SizedBox(width: AppSpacing.xs),
                            ObligationStatusChip(
                              statutObligationUi(o.detail.obligation.statut),
                            ),
                          ],
                        ),
                        onTap: () => context.push(
                          '/familles/${o.familleId}/obligations',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
