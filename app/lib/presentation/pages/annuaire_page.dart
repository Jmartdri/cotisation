import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../composition/providers.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_dims.dart';
import '../../domain/models/personne.dart';
import '../familles_controllers.dart';
import '../ui_mapper.dart';

/// Annuaire des personnes (2.4) : recherche, création, renommage tracé
/// (règle 31). Une Personne vit indépendamment de sa famille (2.1).
class AnnuairePage extends ConsumerStatefulWidget {
  const AnnuairePage({super.key});

  @override
  ConsumerState<AnnuairePage> createState() => _AnnuairePageState();
}

class _AnnuairePageState extends ConsumerState<AnnuairePage> {
  final _recherche = TextEditingController();

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final terme = _recherche.text.trim();
    final personnes = ref.watch(recherchePersonnesProvider(terme));
    return Scaffold(
      appBar: AppBar(title: const Text(AppTexts.annuairePersonnes)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.m,
              AppSpacing.s,
              AppSpacing.m,
              0,
            ),
            child: TextField(
              key: const Key('champ-recherche-personne'),
              controller: _recherche,
              decoration: const InputDecoration(
                labelText: AppTexts.recherche,
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: personnes.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(messageErreur(e))),
              data: (liste) => liste.isEmpty
                  ? const Center(child: Text(AppTexts.aucunePersonne))
                  : ListView.builder(
                      padding: const EdgeInsets.all(AppSpacing.m),
                      itemCount: liste.length,
                      itemBuilder: (context, i) => _ligne(liste[i]),
                    ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('bouton-nouvelle-personne'),
        heroTag: null,
        onPressed: _creer,
        icon: const Icon(Icons.person_add_alt),
        label: const Text(AppTexts.nouvellePersonne),
      ),
    );
  }

  Widget _ligne(Personne p) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: ListTile(
        key: Key('fiche-personne-${p.id}'),
        leading: const Icon(Icons.person_outline),
        title: Text(p.nomComplet),
        trailing: IconButton(
          key: Key('renommer-personne-${p.id}'),
          tooltip: AppTexts.renommer,
          icon: const Icon(Icons.drive_file_rename_outline),
          onPressed: () => _renommer(p),
        ),
        // Tap la ligne → fiche S24 (poussée hors shell).
        onTap: () => context.push('/plus/personnes/${p.id}'),
      ),
    );
  }

  Future<void> _creer() async {
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(familleServiceProvider);
    final nom = await _saisie(context, AppTexts.nouvellePersonne);
    if (nom == null || nom.trim().isEmpty) return;
    try {
      await service.creerPersonne(nom: nom.trim());
      ref.invalidate(recherchePersonnesProvider);
      messenger.showSnackBar(
        const SnackBar(content: Text(AppTexts.personneEnregistree)),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  }

  Future<void> _renommer(Personne p) async {
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(familleServiceProvider);
    final maintenant = ref.read(horlogeProvider)();
    final nom = await _saisie(
      context,
      AppTexts.renommerPersonne,
      initial: p.nom,
      warning: true,
    );
    if (nom == null || nom.trim().isEmpty) return;
    try {
      await service.changerNomPersonne(
        personneId: p.id!,
        nouveauNom: nom.trim(),
        auteur: service.auteur,
        date: maintenant,
      );
      ref.invalidate(recherchePersonnesProvider);
      messenger.showSnackBar(
        const SnackBar(content: Text(AppTexts.nomRenomme)),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  }
}

Future<String?> _saisie(
  BuildContext context,
  String titre, {
  String? initial,
  bool warning = false,
}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(titre),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('champ-nouveau-nom'),
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: AppTexts.nom),
          ),
          if (warning)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s),
              child: Text(
                AppTexts.confirmationRenommage,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(AppTexts.annuler),
        ),
        FilledButton(
          key: const Key('bouton-confirmer-renommage'),
          onPressed: () => Navigator.pop(context, controller.text),
          child: const Text(AppTexts.enregistrer),
        ),
      ],
    ),
  );
}
