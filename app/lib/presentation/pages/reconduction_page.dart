import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../composition/providers.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/empty_state.dart';
import '../../domain/models/famille.dart';
import '../../domain/models/session.dart';
import '../active_session_provider.dart';
import '../ui_mapper.dart';

/// Session précédente de la courante : celle qui se termine le plus tard
/// avant son début (base de la reconduction §4.5).
Session? sessionPrecedente(List<Session> sessions, Session? courante) {
  if (courante == null) return null;
  final candidates =
      sessions
          .where(
            (s) =>
                s.id != courante.id && !s.dateFin.isAfter(courante.dateDebut),
          )
          .toList()
        ..sort((a, b) => b.dateFin.compareTo(a.dateFin));
  return candidates.firstOrNull;
}

/// Session la plus récente strictement antérieure à la courante, ou null.
final sessionPrecedenteProvider = Provider<Session?>((ref) {
  final liste = ref.watch(sessionsProvider).value;
  if (liste == null) return null;
  return sessionPrecedente(liste, ref.watch(sessionCouranteProvider));
});

/// Familles actives de la session précédente (candidates à la reconduction).
final famillesReconduisablesProvider = StreamProvider<List<Famille>>((ref) {
  final precedente = ref.watch(sessionPrecedenteProvider);
  if (precedente?.id == null) return Stream.value(const []);
  return ref
      .watch(reconductionServiceProvider)
      .watchFamillesActives(precedente!.id!);
});

/// Effectif prévisionnel d'une famille au 1ᵉʳ du mois courant.
final effectifPrevisionnelProvider = FutureProvider.family<int, int>((
  ref,
  familleId,
) {
  final maintenant = ref.watch(horlogeProvider)();
  return ref
      .watch(membershipServiceProvider)
      .effectifAu(familleId, DateTime(maintenant.year, maintenant.month));
});

/// Reconduction en bloc (§4.5, tâche 2.3 moteur / 2.4 UI) : cocher les
/// familles, valider — les adhésions sont planifiées au 1ᵉʳ de la session
/// courante et basculent par l'automate (O4).
class ReconductionPage extends ConsumerStatefulWidget {
  const ReconductionPage({super.key});

  @override
  ConsumerState<ReconductionPage> createState() => _ReconductionPageState();
}

class _ReconductionPageState extends ConsumerState<ReconductionPage> {
  final _selection = <int>{};
  bool _enCours = false;

  @override
  Widget build(BuildContext context) {
    final courante = ref.watch(sessionCouranteProvider);
    final precedente = ref.watch(sessionPrecedenteProvider);
    final familles = ref.watch(famillesReconduisablesProvider);
    if (courante == null) {
      return const Center(child: Text(AppTexts.aucuneSession));
    }
    if (precedente == null) {
      return const EmptyState(message: AppTexts.reconductionSansPrecedente);
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.m),
          child: Text(
            '${precedente.libelle} → ${courante.libelle}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        Expanded(
          child: familles.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text(messageErreur(e))),
            data: (liste) {
              if (liste.isEmpty) {
                return const EmptyState(message: AppTexts.reconductionAucune);
              }
              return ListView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
                children: [for (final f in liste) _ligne(f)],
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.m),
            child: AppButton(
              key: const Key('bouton-reconduire'),
              label: AppTexts.reconduireSelection,
              variante: VarianteButton.primaire,
              onPressed: (_selection.isEmpty || _enCours)
                  ? null
                  : () => _valider(courante),
            ),
          ),
        ),
      ],
    );
  }

  Widget _ligne(Famille f) {
    final effectif = ref.watch(effectifPrevisionnelProvider(f.id!));
    return CheckboxListTile(
      key: Key('reconduire-famille-${f.id}'),
      value: _selection.contains(f.id),
      onChanged: (on) => setState(() {
        if (on ?? false) {
          _selection.add(f.id!);
        } else {
          _selection.remove(f.id);
        }
      }),
      title: Text(f.nom),
      subtitle: effectif.when(
        loading: () => null,
        error: (e, _) => Text(messageErreur(e)),
        data: (n) => Text(AppTexts.nbTetes(n)),
      ),
    );
  }

  Future<void> _valider(Session courante) async {
    setState(() => _enCours = true);
    final service = ref.read(reconductionServiceProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final creees = await service.reconduireEnBloc(
        nouvelleSessionId: courante.id!,
        familleIds: _selection.toList(),
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            AppTexts.reconductionValidee.replaceAll(
              '\$familles',
              '${creees.length}',
            ),
          ),
        ),
      );
      setState(() {
        _selection.clear();
        _enCours = false;
      });
    } catch (e) {
      // Échec atomique : aucune adhésion créée (transaction), on affiche la
      // raison famille par famille telle que le moteur l'écrit.
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
      if (mounted) setState(() => _enCours = false);
    }
  }
}
