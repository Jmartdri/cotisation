import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/textes/app_texts.dart';
import '../../core/theme/app_dims.dart';
import '../../domain/values/statuts.dart';
import '../active_session_provider.dart';
import '../sessions_controllers.dart';
import '../ui_mapper.dart';

/// Échéancier de la session courante : un mois par ligne, statut ouvert/à
/// venir. Le détail paiement arrive avec F4.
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
              "L'échéancier apparaît à la validation de la session.",
              textAlign: TextAlign.center,
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.only(top: AppSpacing.s),
          children: [
            for (final m in liste)
              Card(
                margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: ListTile(
                  leading: Icon(
                    m.statut == StatutSessionMois.ouvert
                        ? Icons.lock_open
                        : Icons.hourglass_empty,
                    color: m.statut == StatutSessionMois.ouvert
                        ? null
                        : Theme.of(context).disabledColor,
                  ),
                  title: Text(libelleMois(m, liste.length)),
                  subtitle: Text(
                    m.statut == StatutSessionMois.ouvert
                        ? 'Mois ouvert'
                        : "En attente d'ouverture",
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
