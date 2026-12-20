import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/app_formats.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/amount_text.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/status_chip.dart';
import '../../domain/models/famille.dart';
import '../active_session_provider.dart';
import '../familles_controllers.dart';
import '../ui_mapper.dart';

/// Liste des familles de la session courante (2.4) : recherche par nom,
/// crédit coloré, accès fiche. Créer/annuaire = actions hautes.
class FamillesPage extends ConsumerStatefulWidget {
  const FamillesPage({super.key});

  @override
  ConsumerState<FamillesPage> createState() => _FamillesPageState();
}

class _FamillesPageState extends ConsumerState<FamillesPage> {
  String _terme = '';

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionCouranteProvider);
    if (session == null) {
      return const Center(child: Text(AppTexts.aucuneSession));
    }
    final familles = ref.watch(famillesSessionProvider);
    final soldes = ref.watch(soldesFamillesProvider).value ?? const {};
    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.m,
              AppSpacing.s,
              AppSpacing.m,
              0,
            ),
            child: Row(
              children: [
                Expanded(
                  child: SearchBar(
                    key: const Key('recherche-familles'),
                    hintText: AppTexts.recherche,
                    elevation: const WidgetStatePropertyAll(0),
                    onChanged: (v) => setState(() => _terme = v),
                  ),
                ),
                IconButton(
                  key: const Key('ouverture-annuaire'),
                  tooltip: AppTexts.annuairePersonnes,
                  icon: const Icon(Icons.people_outline),
                  onPressed: () => context.push('/plus/personnes'),
                ),
              ],
            ),
          ),
          Expanded(
            child: familles.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(messageErreur(e))),
              data: (liste) {
                final filtrees = _terme.isEmpty
                    ? liste
                    : liste
                          .where(
                            (f) => f.nom.toLowerCase().contains(
                              _terme.trim().toLowerCase(),
                            ),
                          )
                          .toList();
                if (liste.isEmpty) {
                  return EmptyState(
                    message: AppTexts.aucuneFamille,
                    action: _boutonCree(),
                  );
                }
                if (filtrees.isEmpty) {
                  return const Center(child: Text(AppTexts.aucunePersonne));
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(AppSpacing.m),
                  itemCount: filtrees.length,
                  itemBuilder: (context, i) =>
                      _ligne(filtrees[i], soldes[filtrees[i].id] ?? 0),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('bouton-nouvelle-famille'),
        heroTag: null,
        onPressed: () => context.push('/familles/nouvelle'),
        icon: const Icon(Icons.add),
        label: const Text(AppTexts.nouvelleFamille),
      ),
    );
  }

  Widget _boutonCree() => TextButton.icon(
    key: const Key('bouton-nouvelle-famille-vide'),
    onPressed: () => context.push('/familles/nouvelle'),
    icon: const Icon(Icons.add),
    label: const Text(AppTexts.nouvelleFamille),
  );

  Widget _ligne(Famille f, int credit) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: ListTile(
        title: Row(
          children: [
            Expanded(child: Text(f.nom)),
            FamilleStatusChip(statutFamilleUi(f.statut)),
          ],
        ),
        subtitle: Text(AppFormats.date(f.dateCreation)),
        trailing: AmountText(credit, solde: true),
        onTap: () => context.push('/familles/${f.id}'),
      ),
    );
  }
}
