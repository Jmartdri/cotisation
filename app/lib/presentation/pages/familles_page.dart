import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/app_formats.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/amount_text.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/datasources/database.dart' show RetardFamille;
import '../../domain/models/famille.dart';
import '../active_session_provider.dart';
import '../familles_controllers.dart';
import '../ui_mapper.dart';
import '../versement_controllers.dart' show retardsFamillesProvider;

/// Liste des familles de la session courante (2.4) : recherche par nom,
/// crédit coloré, accès fiche. Créer/annuaire = actions hautes.
/// `filtreInitial` (cible de l'accueil, `?etat=`) restreint la liste :
/// `retard` = familles en retard, `credit` = familles à solde positif.
class FamillesPage extends ConsumerStatefulWidget {
  const FamillesPage({super.key, this.filtreInitial});

  final String? filtreInitial;

  @override
  ConsumerState<FamillesPage> createState() => _FamillesPageState();
}

class _FamillesPageState extends ConsumerState<FamillesPage> {
  String _terme = '';
  late String? _filtre = widget.filtreInitial;

  @override
  void didUpdateWidget(FamillesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // `go` vers la branche avec une nouvelle cible réactualise le widget sans
    // recréer l'état : la cible de l'accueil est reprise ici.
    if (widget.filtreInitial != oldWidget.filtreInitial) {
      setState(() => _filtre = widget.filtreInitial);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionCouranteProvider);
    if (session == null) {
      return const Center(child: Text(AppTexts.aucuneSession));
    }
    final familles = ref.watch(famillesSessionProvider);
    final soldes = ref.watch(soldesFamillesProvider).value ?? const {};
    final retards = ref.watch(retardsFamillesProvider).value ?? const [];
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
          if (_filtre != null)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.m,
                vertical: AppSpacing.xs,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ActionChip(
                  key: const Key('puce-filtre-actif'),
                  avatar: const Icon(Icons.close, size: 18),
                  label: Text(_libelleFiltre),
                  onPressed: () {
                    setState(() => _filtre = null);
                    // Purger la query : sinon le retour par onglet rejoue
                    // « ?etat= » et remet le filtre.
                    context.go('/familles');
                  },
                ),
              ),
            ),
          Expanded(
            child: familles.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(messageErreur(e))),
              data: (liste) {
                final filtrees = _appliquerCible(
                  _terme.isEmpty
                      ? liste
                      : liste
                            .where(
                              (f) => f.nom.toLowerCase().contains(
                                _terme.trim().toLowerCase(),
                              ),
                            )
                            .toList(),
                  soldes: soldes,
                  retards: retards,
                );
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

  /// Libellé de la puce d'échappatoire (français, AppTexts) : nomme la cible
  /// du filtre `?etat=` en cours.
  String get _libelleFiltre => switch (_filtre) {
    'credit' => AppTexts.filtreActifCredit,
    _ => AppTexts.filtreActifRetard,
  };

  /// Cible venue de l'accueil (`?etat=`) : sans paramètre, liste inchangée.
  /// Le flux des retards n'est pas encore résolu → rien à lister plutôt
  /// qu'une liste complète non filtrée trompeuse.
  List<Famille> _appliquerCible(
    List<Famille> liste, {
    required Map<int, int> soldes,
    required List<RetardFamille> retards,
  }) => switch (_filtre) {
    'retard' => [
      for (final f in liste)
        if (retards.any((r) => r.familleId == f.id)) f,
    ],
    'credit' => [
      for (final f in liste)
        if ((soldes[f.id] ?? 0) > 0) f,
    ],
    _ => liste,
  };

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
