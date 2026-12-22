import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../composition/providers.dart';
import '../../core/format/app_formats.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_dims.dart';
import '../../domain/models/personne.dart';
import '../personnes_controllers.dart';
import '../ui_mapper.dart';

/// S24 (6.4) — Fiche personne : identité, famille actuelle (ou « sans
/// famille »), succession des adhésions (règle 30 : rien ne s'efface) et
/// coordonnées éditées en feuille, écriture tracée (règle 31, même patron
/// que le renommage de l'annuaire). Aucune action de suppression : une
/// Personne ne se supprime pas.
class PersonneDetailPage extends ConsumerWidget {
  const PersonneDetailPage({super.key, required this.personneId});

  final int personneId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final personne = ref.watch(personneParIdProvider(personneId));
    return personne.when(
      // Pas de spinner en loading : l'indéterminé est une animation éternelle
      // et la relecture est immédiate (précédent S01 : `SizedBox.shrink()`).
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Center(child: Text(messageErreur(e))),
      data: (p) => p == null
          ? const Center(child: Text(AppTexts.personneIntrouvable))
          : _fiche(context, ref, p),
    );
  }

  Widget _fiche(BuildContext context, WidgetRef ref, Personne p) => ListView(
    padding: const EdgeInsets.all(AppSpacing.m),
    children: [
      Text(p.nomComplet, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: AppSpacing.m),
      _familleActuelle(ref),
      _coordonnees(context, ref, p),
      const SizedBox(height: AppSpacing.m),
      Text(
        AppTexts.adhesionsSuccessives,
        style: Theme.of(context).textTheme.titleMedium,
      ),
      _adhesions(ref),
    ],
  );

  Widget _familleActuelle(WidgetRef ref) => ListTile(
    key: const Key('famille-actuelle'),
    leading: const Icon(Icons.home_work_outlined),
    title: const Text(AppTexts.familleActuelle),
    subtitle: ref
        .watch(familleActuelleProvider(personneId))
        .when(
          loading: () => const Text(AppTexts.montantVide),
          error: (e, _) => Text(messageErreur(e)),
          data: (f) => f == null
              ? const Text(AppTexts.sansFamille, key: Key('sans-famille'))
              : Text(f.nom),
        ),
  );

  Widget _coordonnees(BuildContext context, WidgetRef ref, Personne p) =>
      ListTile(
        key: const Key('ligne-coordonnees'),
        leading: const Icon(Icons.contact_page_outlined),
        title: const Text(AppTexts.coordonnees),
        subtitle: Text(p.coordonnees ?? AppTexts.coordonneesAucune),
        trailing: const Icon(Icons.edit_outlined),
        onTap: () => _editerCoordonnees(context, ref, p),
      );

  Widget _adhesions(WidgetRef ref) => Column(
    key: const Key('liste-adhesions-successives'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      switch (ref.watch(adhesionsSuccessivesProvider(personneId))) {
        AsyncData(:final value) =>
          value.isEmpty
              ? const Text(AppTexts.adhesionsAucune)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [for (final l in value) _ligneAdhesion(l)],
                ),
        AsyncError(:final error) => Text(messageErreur(error)),
        _ => const SizedBox.shrink(),
      },
    ],
  );

  Widget _ligneAdhesion(AdhesionAvecFamille l) {
    final a = l.adhesion;
    final fin = a.periode.finEffet;
    final periode =
        '${AppFormats.date(a.periode.debutEffet)} → '
        '${fin == null ? AppTexts.periodeEnCours : AppFormats.date(fin)}';
    final motif = a.motifFin;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(l.familleNom),
      subtitle: Text(
        motif == null
            ? periode
            : '$periode · ${libelleMotifFinAdhesion(motif)}',
      ),
    );
  }

  /// Écriture tracée (règle 31) : la feuille ne fait que collecter la saisie
  /// (`pop` avec le texte), l'écriture et l'invalidation vivent ici — même
  /// patron que le renommage de l'annuaire (auteur + horloge lus avant
  /// l'attente de la feuille).
  Future<void> _editerCoordonnees(
    BuildContext context,
    WidgetRef ref,
    Personne p,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(familleServiceProvider);
    final maintenant = ref.read(horlogeProvider)();
    final saisie = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FeuilleCoordonnees(
        key: const Key('feuille-coordonnees'),
        initial: p.coordonnees,
      ),
    );
    if (saisie == null) return;
    try {
      await service.modifierCoordonnees(
        p.id!,
        saisie,
        auteur: service.auteur,
        date: maintenant,
      );
      ref.invalidate(personneParIdProvider(personneId));
      messenger.showSnackBar(
        const SnackBar(content: Text(AppTexts.coordonneesEnregistrees)),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  }
}

class _FeuilleCoordonnees extends StatefulWidget {
  const _FeuilleCoordonnees({super.key, this.initial});

  final String? initial;

  @override
  State<_FeuilleCoordonnees> createState() => _FeuilleCoordonneesState();
}

class _FeuilleCoordonneesState extends State<_FeuilleCoordonnees> {
  late final _saisie = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _saisie.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    // Le clavier ne doit pas manger le champ multigne.
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AppTexts.coordonnees,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            TextField(
              key: const Key('champ-coordonnees'),
              controller: _saisie,
              autofocus: true,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: AppTexts.coordonnees,
              ),
            ),
            Row(
              children: [
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(AppTexts.annuler),
                ),
                FilledButton(
                  key: const Key('bouton-enregistrer-coordonnees'),
                  onPressed: () => Navigator.of(context).pop(_saisie.text),
                  child: const Text(AppTexts.enregistrer),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
