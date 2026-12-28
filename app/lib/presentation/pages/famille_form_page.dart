import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../composition/providers.dart';
import '../../core/format/app_formats.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/impact_preview.dart';
import '../../domain/models/personne.dart';
import '../../domain/values/date_effects.dart' show premierDuMois;
import '../../domain/values/statuts.dart';
import '../active_session_provider.dart' show sessionCouranteProvider;
import '../familles_controllers.dart';
import '../sessions_controllers.dart' show baremeCourantProvider;
import '../ui_mapper.dart';

/// Création d'une famille (2.4) : nom + membres existants (recherche
/// d'annuaire) ou création à la volée. Le moteur est atomique : un membre
/// refusé annule tout (règle 10) — l'écran affiche l'erreur telle quelle.
class FamilleFormPage extends ConsumerStatefulWidget {
  const FamilleFormPage({super.key});

  @override
  ConsumerState<FamilleFormPage> createState() => _FamilleFormPageState();
}

class _FamilleFormPageState extends ConsumerState<FamilleFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nom = TextEditingController();
  final _recherche = TextEditingController();
  final _choisis = <Personne>{};
  bool _enCours = false;

  /// D36 (tranchée 20/12) : « Inscrire à la session active », activé par
  /// défaut ; décoché, la famille naît hors session (réintégration par la
  /// reconduction). Jamais caché : désactivé avec explication quand aucune
  /// session active n'existe.
  bool _inscrire = true;

  @override
  void dispose() {
    _nom.dispose();
    _recherche.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final terme = _recherche.text.trim();
    final resultats = terme.isEmpty
        ? const AsyncValue<List<Personne>>.data([])
        : ref.watch(recherchePersonnesProvider(terme));
    // Aperçu d'effets (6.4) : tarif courant lu + premier mois facturé selon
    // la règle 7 (6.7) — max(1ᵉʳ du mois courant, premier mois non ouvert
    // de la session courante), la même autorité que le moteur. Formulaire
    // incomplet — pas de membre ou pas de tarif — aucune ligne à rendre, pas
    // de carte.
    final tarif = ref.watch(baremeCourantProvider)?.montant.value;
    // D36 : une session active existe-t-elle ? Sans elle l'interrupteur
    // reste visible mais désactivé — l'explication se lit, rien ne se cache.
    final session = ref.watch(sessionCouranteProvider);
    final sessionActive = session?.statut == StatutSession.active;
    // Échéancier en chargement ou tous les mois ouverts → null : la formule
    // retombe sur le 1ᵉʳ du mois courant (jamais d'aperçu inventé).
    final plancher = premierDuMois(ref.watch(horlogeProvider)());
    final nonOuvert = session?.id == null
        ? null
        : ref.watch(premierMoisNonOuvertProvider(session!.id!));
    final effet = nonOuvert != null && nonOuvert.isAfter(plancher)
        ? nonOuvert
        : plancher;
    final inscrire = sessionActive && _inscrire;
    return Scaffold(
      appBar: AppBar(title: const Text(AppTexts.nouvelleFamille)),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.m),
          children: [
            TextFormField(
              key: const Key('champ-nom-famille'),
              controller: _nom,
              decoration: const InputDecoration(labelText: AppTexts.nom),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? AppTexts.erreurRequis
                  : null,
            ),
            const SizedBox(height: AppSpacing.m),
            ListTile(
              key: const Key('interrupteur-inscrire-session'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text(AppTexts.inscrireSessionActive),
              subtitle: inscrire
                  ? null
                  : const Text(AppTexts.explicationHorsSession),
              trailing: Switch(
                value: inscrire,
                onChanged: sessionActive
                    ? (v) => setState(() => _inscrire = v)
                    : null,
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            TextFormField(
              key: const Key('champ-recherche-membre'),
              controller: _recherche,
              decoration: const InputDecoration(
                labelText: AppTexts.choisirPersonne,
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (_) => setState(() {}),
            ),
            _resultatsRecherche(terme, resultats),
            const SizedBox(height: AppSpacing.m),
            Text(
              AppTexts.membres,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (_choisis.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
                child: Text(AppTexts.choisirPersonne),
              ),
            for (final p in _choisis)
              Chip(
                label: Text(p.nomComplet),
                onDeleted: () => setState(() => _choisis.remove(p)),
              ),
            if (_choisis.isNotEmpty && tarif != null && inscrire)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.m),
                child: ImpactPreview(
                  // 6.6 (D1) : la carte annonce le PREMIER MOIS FACTURÉ
                  // (règle 7), plus « effet le 1er du mois prochain » peint à
                  // la date du jour ; le total reste têtes × tarif courant.
                  lignes: [
                    AppTexts.impactCreationFamille(
                      AppTexts.premiereFactureLe(effet),
                      _choisis.length,
                      AppFormats.montant(tarif).replaceFirst(' Ar', ''),
                      AppFormats.montant(_choisis.length * tarif),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.l),
            AppButton(
              key: const Key('bouton-enregistrer-famille'),
              label: AppTexts.creerLaFamille,
              variante: VarianteButton.primaire,
              onPressed: _enCours ? null : _enregistrer,
            ),
          ],
        ),
      ),
    );
  }

  Widget _resultatsRecherche(String terme, AsyncValue<List<Personne>> value) {
    if (terme.isEmpty) return const SizedBox.shrink();
    return value.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpacing.s),
        child: LinearProgressIndicator(),
      ),
      error: (e, _) => Text(messageErreur(e)),
      data: (personnes) => Column(
        children: [
          for (final p in personnes.where((p) => !_choisis.contains(p)))
            ListTile(
              dense: true,
              leading: const Icon(Icons.person_outline),
              title: Text(p.nomComplet),
              onTap: () => setState(() {
                _choisis.add(p);
                _recherche.clear();
              }),
            ),
          // Création à la volée si aucune personne ne porte ce nom exact.
          if (personnes.every(
            (p) => p.nomComplet.toLowerCase() != terme.toLowerCase(),
          ))
            ListTile(
              key: const Key('creer-personne-a-la-volee'),
              dense: true,
              leading: const Icon(Icons.person_add_alt),
              title: Text(AppTexts.creerPersonnePour(terme)),
              onTap: () => setState(() {
                _choisis.add(Personne.creer(nom: terme));
                _recherche.clear();
              }),
            ),
        ],
      ),
    );
  }

  Future<void> _enregistrer() async {
    if (!_formKey.currentState!.validate() || _choisis.isEmpty) return;
    setState(() => _enCours = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final service = ref.read(familleServiceProvider);
    final inscrire =
        ref.read(sessionCouranteProvider)?.statut == StatutSession.active &&
        _inscrire;
    try {
      // Membres « à la volée » : personne d'abord, puis la famille les référence.
      final ids = <int>[];
      for (final p in _choisis) {
        ids.add(
          p.id ?? await service.creerPersonne(nom: p.nom, prenom: p.prenom),
        );
      }
      if (inscrire) {
        await service.creerFamille(
          nom: _nom.text.trim(),
          membres: ids,
          dateEntree: null, // aujourd'hui : le moteur tranche (règles 4/5).
        );
      } else {
        // D36 : « ne pas inscrire » — la famille naît sans adhésion de
        // session, ses membres rattachés quand même (règle 5 d'effet).
        await service.creerFamilleHorsSession(
          nom: _nom.text.trim(),
          membres: ids,
        );
      }
      navigator.pop(true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
      if (mounted) setState(() => _enCours = false);
    }
  }
}
