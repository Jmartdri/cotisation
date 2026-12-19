import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../composition/providers.dart';
import '../../core/format/app_formats.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/amount_text.dart';
import '../../core/widgets/app_button.dart';
import '../../domain/models/bareme.dart';
import '../../domain/models/session.dart';
import '../active_session_provider.dart';
import '../sessions_controllers.dart';
import '../ui_mapper.dart';

/// Barème de la session courante : montant en vigueur + historique.
/// Brouillon → correction sur place ; active → nouveau barème au 1ᵉʳ du mois
/// choisi (jamais de rétroactif : les mensualités déjà figées ne bougent pas).
class BaremePage extends ConsumerWidget {
  const BaremePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionCouranteProvider);
    if (session == null) {
      return const Center(child: Text(AppTexts.aucuneSession));
    }
    final historique = ref.watch(historiqueBaremeProvider(session.id!));
    final courant = ref.watch(baremeCourantProvider);

    return historique.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text(messageErreur(e))),
      data: (liste) => ListView(
        padding: const EdgeInsets.only(top: AppSpacing.s),
        children: [
          Card(
            child: ListTile(
              title: const Text(AppTexts.montantEnVigueur),
              trailing: courant != null
                  ? AmountText(courant.montant.value)
                  : const Text(AppTexts.montantVide),
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          if (liste.isNotEmpty) ...[
            Text(
              AppTexts.historique,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final b in liste.reversed)
              ListTile(
                dense: true,
                title: AmountText(b.montant.value),
                subtitle: Text(_periodeBareme(b)),
                trailing: b.actif
                    ? const Icon(Icons.check_circle, size: AppSizes.icone)
                    : null,
              ),
          ],
          const SizedBox(height: AppSpacing.l),
          AppButton(
            label: courant == null
                ? AppTexts.definirBareme
                : AppTexts.nouveauMontant,
            variante: VarianteButton.primaire,
            onPressed: () => _saisie(context, ref, session),
          ),
          const SizedBox(height: AppSpacing.l),
        ],
      ),
    );
  }

  String _periodeBareme(Bareme b) => AppTexts.periodeBareme(
    AppFormats.date(b.dateDebut),
    b.dateFin == null ? null : AppFormats.date(b.dateFin!),
  );

  Future<void> _saisie(
    BuildContext context,
    WidgetRef ref,
    Session session,
  ) async {
    final controleur = TextEditingController();
    final montant = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AppTexts.montantDeCotisation),
        content: TextField(
          key: const Key('champ-montant'),
          controller: controleur,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: AppTexts.montant,
            helperText: AppTexts.aideMontantBareme,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(AppTexts.annuler),
          ),
          FilledButton(
            onPressed: () {
              final v = int.tryParse(controleur.text.trim());
              if (v != null && v > 0) Navigator.pop(context, v);
            },
            child: const Text(AppTexts.enregistrer),
          ),
        ],
      ),
    );
    if (montant == null || !context.mounted) return;

    try {
      // Date d'effet = 1ᵉʳ du mois courant, mais jamais en deçà du barème
      // actif ni hors de la session : le « mois courant » brut faisait
      // échouer l'enregistrement sans explication pour une session ancienne.
      final maintenant = ref.read(horlogeProvider)();
      final premierSession = DateTime(
        session.dateDebut.year,
        session.dateDebut.month,
      );
      final dernierMois = DateTime(session.dateFin.year, session.dateFin.month);
      DateTime effet = DateTime(maintenant.year, maintenant.month);
      if (session.estBrouillon) {
        effet = premierSession;
      } else {
        final courant = ref.read(baremeCourantProvider);
        if (courant != null && !effet.isAfter(courant.dateDebut)) {
          effet = DateTime(courant.dateDebut.year, courant.dateDebut.month + 1);
        }
        if (effet.isAfter(dernierMois)) effet = dernierMois;
        if (effet.isBefore(premierSession)) effet = premierSession;
      }
      await definirBaremeCommand(
        ref,
        sessionId: session.id!,
        montant: montant,
        dateDebut: effet,
        sessionBrouillon: session.estBrouillon,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppTexts.baremeEnregistre)),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(messageErreur(e))));
      }
    }
  }
}
