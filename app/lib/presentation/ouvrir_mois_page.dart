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
import 'ouverture_mois_controllers.dart';
import 'ui_mapper.dart';

/// Carte « Mois en attente d'ouverture » (3.2 + 30/12) : **pur état**, jamais
/// un bouton, **restreint à la session affichée** — la file de l'automate A23
/// reste globale, la carte non. MASQUÉE quand rien n'attend (plus de « tout
/// est à jour » muet : l'accueil ne montre que ce qui agit). Si un mois reste
/// ici alors qu'un barème le couvre, l'automate l'ouvrira à sa prochaine
/// passe ; sans barème, on l'explique et on renvoie vers Barème.
class OuvrirMoisCard extends ConsumerWidget {
  const OuvrirMoisCard({required this.sessionId, super.key});

  final int sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enRetard = ref.watch(moisEnRetardProvider);
    return enRetard.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => SectionCard(
        titre: AppTexts.moisEnRetardTitre,
        enfant: Text(messageErreur(e)),
      ),
      data: (toutes) {
        final mois = toutes.where((m) => m.sessionId == sessionId).toList();
        if (mois.isEmpty) return const SizedBox.shrink();
        final prochain = mois.first;
        final couvert =
            ref.watch(baremeCouvreMoisProvider(prochain)).value ?? true;
        // D0ter : quand AUCUN tarif de la session ne peut ouvrir le mois
        // (moisSansTarif de l'automate, complété par la relecture SQL), la
        // carte nomme le mois et la cause, et renvoie vers le tarif S22.
        final sansTarif =
            ref.watch(moisSansTarifProvider).valueOrNull ?? const <DateTime>[];
        final bloque = sansTarif.contains(prochain.debut);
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
              if (bloque) ...[
                const SizedBox(height: AppSpacing.s),
                Text(
                  AppTexts.moisBloqueSansTarif(AppFormats.mois(prochain.debut)),
                  key: const Key('ligne-mois-bloque'),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => context.push('/plus/bareme'),
                    child: const Text(AppTexts.lienTarifSession),
                  ),
                ),
              ],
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

/// Détail du mois : dû par famille (dû net de la vue), statut, total du mois.
/// En-tête : action « Encaisser » (R3, D4ter) — le geste de clôture du mois,
/// qui ouvre la liste des familles qui doivent ce mois, chaque ligne menant
/// au versement pré-rempli. Aucune saisie directe depuis l'en-tête.
class MoisDetailPage extends ConsumerWidget {
  const MoisDetailPage({required this.sessionMoisId, super.key});

  final int sessionMoisId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final obligations = ref.watch(obligationsDuMoisProvider(sessionMoisId));
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppTexts.moisDetail),
        // Un mois `aVenir` n'a aucune obligation (elles naissent à
        // l'ouverture) : le bouton n'apparaît que quand la liste des
        // obligations est rendue et non vide — donc sur un mois ouvert.
        actions: [
          if ((obligations.value?.isNotEmpty ?? false))
            TextButton(
              key: const Key('bouton-encaisser-mois'),
              onPressed: () => _feuilleEncaisser(
                context,
                obligations.value!.first.detail.moisDebut,
              ),
              child: const Text(AppTexts.encaisser),
            ),
        ],
      ),
      body: obligations.when(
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
                              AmountText(
                                o.detail.obligation.montantDuNet.value,
                              ),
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
      ),
    );
  }

  /// Feuille « Encaisser » (patron 6.5) : liste réactive des redevables du
  /// mois — le provider stream est le même que celui de la page, la feuille
  /// se rafraîchit donc seule après chaque encaissement.
  void _feuilleEncaisser(BuildContext context, DateTime moisDebut) {
    final pageContext = context;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (feuilleContext) => SafeArea(
        child: _FeuilleEncaisserMois(
          sessionMoisId: sessionMoisId,
          moisDebut: moisDebut,
          onFamille: (familleId) {
            Navigator.of(feuilleContext).pop();
            pageContext.push('/versement/nouveau?familleId=$familleId');
          },
        ),
      ),
    );
  }
}

/// Lignes = familles dont l'obligation du mois n'est ni soldée ni annulée,
/// triées du plus gros reste dû au plus petit (on encaisse les urgences
/// d'abord). Vide → le mois le dit (« Tout est encaissé pour {mois} »).
class _FeuilleEncaisserMois extends ConsumerWidget {
  const _FeuilleEncaisserMois({
    required this.sessionMoisId,
    required this.moisDebut,
    required this.onFamille,
  });

  final int sessionMoisId;
  final DateTime moisDebut;
  final void Function(int familleId) onFamille;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final obligations = ref.watch(obligationsDuMoisProvider(sessionMoisId));
    return Padding(
      key: const Key('feuille-encaisser-mois'),
      padding: const EdgeInsets.all(AppSpacing.m),
      child: obligations.when(
        loading: () => const SizedBox.shrink(),
        error: (e, _) => Text(messageErreur(e)),
        data: (liste) {
          final redevables =
              [
                for (final o in liste)
                  if (o.detail.obligation.statut != StatutObligation.solde &&
                      o.detail.obligation.statut != StatutObligation.annulee)
                    o,
              ]..sort(
                (a, b) => b.detail.obligation.resteDu.value.compareTo(
                  a.detail.obligation.resteDu.value,
                ),
              );
          final mois = AppFormats.mois(moisDebut);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppTexts.famillesQuiDoivent(mois),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.s),
              if (redevables.isEmpty)
                Text(AppTexts.toutEstEncaisse(mois))
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final o in redevables)
                        ListTile(
                          key: Key('encaisser-famille-${o.familleId}'),
                          title: Text(o.familleNom),
                          trailing: AmountText(
                            o.detail.obligation.resteDu.value,
                          ),
                          onTap: () => onFamille(o.familleId),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
