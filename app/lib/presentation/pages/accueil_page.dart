import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/app_formats.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/section_card.dart';
import '../../core/widgets/status_chip.dart';
import '../../domain/values/statuts.dart';
import '../active_session_provider.dart';
import '../ouvrir_mois_page.dart';
import '../sessions_controllers.dart' show echeancierProvider;
import '../ui_mapper.dart';

/// S01 — Accueil (version N1) : carte de session, état d'ouverture des mois
/// (ex-onglet Mois, fondu ici par la spec README_UI) et mois ouverts.
/// Les blocs « mois en cours », « en retard » et « crédits en attente »
/// suivront en N6.
class AccueilPage extends ConsumerWidget {
  const AccueilPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionCouranteProvider);
    if (session == null) {
      return const Center(child: Text(AppTexts.aucuneSession));
    }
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
        const SizedBox(height: AppSpacing.m),
        _MoisOuverts(sessionId: session.id!),
      ],
    );
  }
}

/// Liste des mois ouverts de la session, chacun menant à son détail (S06).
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
    );
  }
}
