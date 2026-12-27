import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/app_formats.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/section_card.dart';
import '../../core/widgets/status_chip.dart';
import '../../composition/providers.dart';
import '../../data/datasources/database.dart' show TotauxMoisEnCours;
import '../../domain/values/statuts.dart';
import '../accueil_controllers.dart';
import '../active_session_provider.dart';
import '../ouvrir_mois_page.dart';
import '../ouverture_mois_controllers.dart' show moisSansTarifProvider;
import '../sessions_controllers.dart' show echeancierProvider;
import '../ui_mapper.dart';

/// S01 — Accueil : carte de session, état d'ouverture des mois et les blocs
/// README_UI §S01 (mois en cours, changements au 1ᵉʳ prochain, en retard,
/// crédits en attente, rappel de sauvegarde). Chaque bloc se masque quand sa
/// lecture ne renvoie rien — jamais de zéro mensonger.
class AccueilPage extends ConsumerWidget {
  const AccueilPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionCouranteProvider);
    if (session == null) {
      return const Center(child: Text(AppTexts.aucuneSession));
    }
    final sessionId = session.id!;
    // Un brouillon n'a pas de mois ouvert : les blocs métier sont masqués au
    // profit de la reprise de reconduction (les lectures de mois n'ont pas
    // de sens sur cet état).
    final brouillon = session.statut == StatutSession.brouillon;
    // Lecture unique partagée : le bloc « mois en cours » la peint, le bloc
    // « changements » en reprend le dû comme point de départ de la projection.
    final totaux = ref.watch(totauxMoisEnCoursProvider(sessionId));
    return ListView(
      children: [
        SectionCard(
          titre: AppTexts.sessionDuJour,
          enfant: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      session.libelle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  StatusChip(statutSessionUi(session.statut)),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${AppFormats.date(session.dateDebut)} — '
                '${AppFormats.date(session.dateFin)} · '
                '${AppTexts.nbMois(session.nbMois)}',
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.m),
        const OuvrirMoisCard(),
        if (brouillon)
          const _ReconductionBrouillon()
        else ...[
          _MoisEnCours(totaux: totaux),
          _ChangementsProchains(totaux: totaux),
          _EnRetard(sessionId: sessionId),
          const _CreditsSorties(),
        ],
        const _RappelSauvegarde(),
        _MoisOuverts(sessionId: sessionId),
      ],
    );
  }
}

/// État « session brouillon » de S01 : reprendre la reconduction entamée,
/// seule action qui a du sens tant que la session n'est pas validée.
class _ReconductionBrouillon extends StatelessWidget {
  const _ReconductionBrouillon();

  @override
  Widget build(BuildContext context) => Card(
    key: const Key('carte-reconduction'),
    margin: const EdgeInsets.symmetric(vertical: AppSpacing.s),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push('/plus/reconduction'),
      child: const ListTile(
        leading: Icon(Icons.sync),
        title: Text(AppTexts.continuerReconduction),
        trailing: Icon(Icons.chevron_right),
      ),
    ),
  );
}

/// Bloc S01.2 « Mois en cours » : dû en grand, encaissé/reste et barre de
/// progression. Sans mois ouvert mais avec une session active, il **parle**
/// (6.6 T6, R9-c) : message explicite + cause si des mois attendent sans
/// tarif, au lieu de disparaître en silence. Zéro dû sur un mois ouvert →
/// toujours absent (jamais de zéro mensonger).
class _MoisEnCours extends ConsumerWidget {
  const _MoisEnCours({required this.totaux});

  final AsyncValue<TotauxMoisEnCours?> totaux;

  @override
  Widget build(BuildContext context, WidgetRef ref) => totaux.when(
    loading: () => const SizedBox.shrink(),
    error: (_, _) => const SizedBox.shrink(),
    data: (t) {
      if (t == null) {
        // Session active, aucun mois ouvert : la cause (mois échus sans
        // aucun tarif) est reprise ici, pas seulement dans la carte.
        final sansTarif =
            ref.watch(moisSansTarifProvider).valueOrNull ?? const <DateTime>[];
        return Card(
          key: const Key('message-aucun-mois-ouvert'),
          margin: const EdgeInsets.symmetric(vertical: AppSpacing.s),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppTexts.aucunMoisOuvertMessage,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (sansTarif.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    AppTexts.moisBloqueSansTarif(
                      AppFormats.mois(sansTarif.first),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }
      if (t.du.isZero) return const SizedBox.shrink();
      // Ratio d'affichage uniquement (le métier reste dans la lecture SQL).
      final progression = t.encaisse.value / t.du.value;
      return Card(
        key: const Key('bloc-mois-en-cours'),
        margin: const EdgeInsets.symmetric(vertical: AppSpacing.s),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.go('/familles?etat=retard'),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${AppFormats.mois(t.debutMois)} · ${AppTexts.aEncaisser}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.s),
                Text(
                  AppFormats.montant(t.du.value),
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  AppTexts.encaisseReste(
                    AppFormats.montant(t.encaisse.value),
                    AppFormats.montant(t.reste.value),
                  ),
                ),
                const SizedBox(height: AppSpacing.s),
                LinearProgressIndicator(value: progression),
                const SizedBox(height: AppSpacing.xs),
                Text('${(progression * 100).round()} %'),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Bloc S01.3 : membres entrant/sortant au 1ᵉʳ du mois suivant et dû projeté
/// depuis le dû du mois en cours (aucun mois ouvert → ligne mouvements seule).
class _ChangementsProchains extends ConsumerWidget {
  const _ChangementsProchains({required this.totaux});

  final AsyncValue<TotauxMoisEnCours?> totaux;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(changementsProchainsProvider)
      .when(
        loading: () => const SizedBox.shrink(),
        error: (_, _) => const SizedBox.shrink(),
        data: (c) {
          if (c.vide) return const SizedBox.shrink();
          final mois = premierDuMoisSuivant(ref.watch(horlogeProvider)());
          final duAvant = totaux.valueOrNull?.du;
          return SectionCard(
            key: const Key('bloc-changements'),
            titre: AppTexts.changementsProchainsTitre,
            enfant: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppTexts.au1erProchain(
                    AppFormats.mois(mois),
                    c.entrees,
                    c.sorties,
                  ),
                ),
                if (duAvant != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    AppTexts.projectionDu(
                      AppFormats.montant(duAvant.value),
                      AppFormats.montant(c.duApres.value),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      );
}

/// Bloc S01.4 : familles en retard, en-tête compteur TOTAL et « Tout voir ».
/// Seules les 5 premières lignes sont peintes — plafonnement d'affichage,
/// pas métier (la lecture rend tous les retards). Liste vide = verdict
/// « tout à jour » seulement si un mois est ouvert ; sinon rien (pas de
/// verdict sans mois ouvert).
class _EnRetard extends ConsumerWidget {
  const _EnRetard({required this.sessionId});

  final int sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(retardsTopProvider)
      .when(
        loading: () => const SizedBox.shrink(),
        error: (_, _) => const SizedBox.shrink(),
        data: (liste) {
          if (liste.isEmpty) {
            final totaux = ref.watch(totauxMoisEnCoursProvider(sessionId));
            if (!totaux.hasValue || totaux.value == null) {
              return const SizedBox.shrink();
            }
            // Suivi 6.1 (6.5) : zéro retard ne prouve rien sans population —
            // le verdict ne se dit que si le mois ouvert a ≥ 1 famille inscrite.
            if ((ref.watch(famillesInscritesProvider(sessionId)).value ?? 0) ==
                0) {
              return const SizedBox.shrink();
            }
            return const SectionCard(
              key: Key('bloc-en-retard'),
              titre: AppTexts.enRetard,
              enfant: Text(AppTexts.toutesFamillesAJour),
            );
          }
          return SectionCard(
            key: const Key('bloc-en-retard'),
            titre: AppTexts.enRetardCompteur(liste.length),
            enfant: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final r in liste.take(5))
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: Row(
                      children: [
                        Expanded(child: Text(r.nom)),
                        Text(
                          '${AppFormats.montant(r.manque.value)} '
                          '${AppTexts.manqueLabel}',
                        ),
                      ],
                    ),
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => context.go('/familles?etat=retard'),
                    child: const Text(AppTexts.toutVoir),
                  ),
                ),
              ],
            ),
          );
        },
      );
}

/// Bloc S01.5 : familles sorties avec crédit en attente ; tap → liste
/// filtrée sur les soldes.
class _CreditsSorties extends ConsumerWidget {
  const _CreditsSorties();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(creditsSortiesProvider)
      .when(
        loading: () => const SizedBox.shrink(),
        error: (_, _) => const SizedBox.shrink(),
        data: (liste) {
          if (liste.isEmpty) return const SizedBox.shrink();
          final resume = AppTexts.creditsSortiesResume(
            liste.length,
            AppFormats.montant(ref.watch(creditsSortiesTotalProvider)),
          );
          return SectionCard(
            key: const Key('bloc-credits-sorties'),
            titre: AppTexts.creditsSortiesTitre,
            enfant: InkWell(
              onTap: () => context.go('/familles?etat=credit'),
              child: Text(resume),
            ),
          );
        },
      );
}

/// Bloc S01.6 : rappel hebdomadaire de sauvegarde, jamais de faux
/// « il y a N jours » sans horodatage.
class _RappelSauvegarde extends ConsumerWidget {
  const _RappelSauvegarde();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(aSauvegarderProvider)
      .when(
        loading: () => const SizedBox.shrink(),
        error: (_, _) => const SizedBox.shrink(),
        data: (aSauvegarder) {
          if (!aSauvegarder) return const SizedBox.shrink();
          final ms = ref.watch(derniereExportProvider).valueOrNull;
          final sousTitre = ms == null
              ? AppTexts.sauvegardeJamais
              : AppTexts.sauvegardeIlYA(
                  ref
                      .watch(horlogeProvider)()
                      .difference(DateTime.fromMillisecondsSinceEpoch(ms))
                      .inDays,
                );
          return Card(
            key: const Key('bloc-rappel-sauvegarde'),
            margin: const EdgeInsets.symmetric(vertical: AppSpacing.s),
            child: ListTile(
              leading: const Icon(Icons.backup_outlined),
              title: const Text(AppTexts.sauvegardeAFaire),
              subtitle: Text(sousTitre),
              trailing: TextButton(
                onPressed: () => context.push('/plus/reglages'),
                child: const Text(AppTexts.faire),
              ),
            ),
          );
        },
      );
}

/// Liste des mois de la session (6.6 T6, R4) : chaque ligne porte son statut
/// **dérivé** (ouvert · à venir · venu à terme, D1ter) et mène à son détail
/// (S06). Aucune commande manuelle « Ouvrir le mois » (D5) : l'appui carte
/// est le seul geste.
class _MoisOuverts extends ConsumerWidget {
  const _MoisOuverts({required this.sessionId});

  final int sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mois = ref.watch(echeancierProvider(sessionId));
    return mois.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Text(messageErreur(e)),
      data: (liste) {
        if (liste.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.l),
            child: Text(AppTexts.moisAucunOuvert),
          );
        }
        final maintenant = ref.watch(horlogeProvider)();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppTexts.moisOuvertsTitre,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s),
            for (final m in liste)
              Card(
                margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: ListTile(
                  title: Text(AppFormats.mois(m.debut)),
                  subtitle: Row(
                    children: [
                      Text(AppTexts.nbMois(m.sequence)),
                      const SizedBox(width: AppSpacing.s),
                      Text(
                        statutMoisLabel(m, maintenant),
                        key: Key('statut-mois-${m.id}'),
                      ),
                    ],
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/mois/${m.id}'),
                ),
              ),
          ],
        );
      },
    );
  }
}
