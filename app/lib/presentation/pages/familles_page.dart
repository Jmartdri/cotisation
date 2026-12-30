import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/app_formats.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/status_chip.dart';
import '../../domain/models/famille.dart';
import '../../domain/values/statuts.dart';
import '../active_session_provider.dart';
import '../familles_controllers.dart';
import '../sessions_controllers.dart' show baremeCourantProvider;
import '../ui_mapper.dart';
import '../versement_controllers.dart' show retardsFamillesProvider;

/// S02 — Liste des familles conforme (6.5) : chips de filtre à choix unique
/// (`?etat=` arrive sur la chip présélectionnée — la puce-filtre 6.1 est
/// absorbée), recherche instantanée sur le nom de famille **et** les membres,
/// tuiles à trois chiffres, compteur de population dans l'AppBar, tri nom ou
/// reste dû décroissant. Tous les chiffres viennent des lectures.
class FamillesPage extends ConsumerStatefulWidget {
  const FamillesPage({super.key, this.filtreInitial});

  final String? filtreInitial;

  @override
  ConsumerState<FamillesPage> createState() => _FamillesPageState();
}

/// Chips de filtre S02 : choix unique ; les trois premières excluent les
/// sorties (« Avec crédit » les inclut — un crédit de sortie s'éteint, il
/// doit rester trouvable).
enum _Filtre { toutes, retard, credit, sorties }

_Filtre _filtreDepuisCible(String? etat) => switch (etat) {
  'retard' => _Filtre.retard,
  'credit' => _Filtre.credit,
  _ => _Filtre.toutes,
};

class _FamillesPageState extends ConsumerState<FamillesPage> {
  String _terme = '';
  late _Filtre _filtre = _filtreDepuisCible(widget.filtreInitial);
  bool _triParResteDu = false;

  /// 6.6 (R2) : la section « Hors session » se déplie depuis sa puce ; la
  /// puce elle-même n'existe que quand des familles attendent (jamais de
  /// compteur muet).
  bool _horsSessionOuvert = false;

  @override
  void didUpdateWidget(FamillesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // `go` vers la branche avec une nouvelle cible réactualise le widget sans
    // recréer l'état : la chip correspondante est présélectionnée (le retour
    // par onglet rejoue le filtre — honnête, la chip l'affiche).
    if (widget.filtreInitial != oldWidget.filtreInitial &&
        widget.filtreInitial != null) {
      setState(() => _filtre = _filtreDepuisCible(widget.filtreInitial));
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionCouranteProvider);
    // 6.7 T5 (#1) : plus de court-circuit muet « Aucune session ». La page
    // vit sans session : les familles hors session restent lisibles (elles ne
    // doivent jamais disparaître, R2), une bannière explique et mène à la
    // création. Les chiffres qui exigent une session (retard, tarif) sont
    // absents, jamais peints à zéro.
    final familles = ref.watch(famillesSessionProvider);
    final soldes =
        ref.watch(soldesFamillesProvider).value ?? const <int, int>{};
    final manques = session == null
        ? const <int, int>{}
        : <int, int>{
            for (final r
                in ref.watch(retardsFamillesProvider).value ?? const [])
              r.familleId: r.manque.value,
          };
    final membres =
        ref.watch(membresParFamilleProvider).value ??
        const <int, List<String>>{};
    final tarif = session == null
        ? 0
        : ref.watch(baremeCourantProvider)?.montant.value ?? 0;
    final brouillon = ref.watch(brouillonRecentProvider);
    final reconduites =
        ref.watch(reconduitesBrouillonIdsProvider).value ?? const <int>{};
    // 6.6 (R2) : familles hors session — jamais muettes, jamais comptées à
    // vide. La liste vient d'une seule lecture SQL (LEFT JOIN, pas de N+1).
    final horsSession =
        ref.watch(famillesHorsSessionProvider).value ?? const <Famille>[];
    return Scaffold(
      appBar: AppBar(
        // Compteur de POPULATION (marbre « 42 familles ») : total de la
        // session, jamais la liste filtrée. Sans session, la liste est vide :
        // le compteur lit 0, jamais un nombre peint à la main.
        title: Text(
          familles.hasValue
              ? AppTexts.compteurFamilles(familles.requireValue.length)
              : '',
          key: const Key('compteur-familles'),
        ),
        actions: [_boutonTri()],
      ),
      body: Column(
        children: [
          if (session == null) _bandeauSansSession(),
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
          _chips(),
          if (horsSession.isNotEmpty) _sectionHorsSession(horsSession, soldes),
          Expanded(
            child: familles.when(
              loading: () => const SizedBox.shrink(),
              error: (e, _) => Center(child: Text(messageErreur(e))),
              data: (liste) {
                if (liste.isEmpty) {
                  return EmptyState(
                    message: AppTexts.aucuneFamilleVide,
                    action: session == null
                        ? _boutonCreerSession()
                        : _boutonCree(),
                  );
                }
                final lignes = _lignes(
                  liste,
                  soldes: soldes,
                  manques: manques,
                  membres: membres,
                );
                if (lignes.isEmpty) {
                  return const Center(
                    child: Text(AppTexts.aucuneFamilleRecherche),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(AppSpacing.m),
                  itemCount: lignes.length,
                  itemBuilder: (context, i) {
                    final l = lignes[i];
                    return FamilyTile(
                      famille: l.famille,
                      titre: l.parMembre
                          ? '${l.famille.nom} · +${l.membres.length}'
                          : l.famille.nom,
                      manque: l.manque,
                      credit: l.credit,
                      sousTitre: AppTexts.membresEtTarif(
                        l.membres.length,
                        AppFormats.montant(tarif),
                      ),
                      reconduiteLibelle:
                          brouillon != null &&
                              reconduites.contains(l.famille.id)
                          ? AppTexts.reconduitePour(brouillon.libelle)
                          : null,
                      onTap: () => context.push('/familles/${l.famille.id}'),
                    );
                  },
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

  /// Chips de filtre à choix unique ; la sélection est visible (ChoiceChip).
  /// 6.7 T5 (#1) : sans session, les filtres qui exigent une session (retard,
  /// crédit — chiffres calculés par session) sont absents, jamais présents et
  /// vides : on ne propose pas un filtre dont rien ne peut sortir.
  Widget _chips() {
    final session = ref.watch(sessionCouranteProvider);
    final options = <(Key, String, _Filtre)>[
      (const Key('chip-filtre-toutes'), AppTexts.filtreToutes, _Filtre.toutes),
      if (session != null)
        (const Key('chip-filtre-retard'), AppTexts.enRetard, _Filtre.retard),
      if (session != null)
        (
          const Key('chip-filtre-credit'),
          AppTexts.filtreAvecCredit,
          _Filtre.credit,
        ),
      (
        const Key('chip-filtre-sorties'),
        AppTexts.filtreSorties,
        _Filtre.sorties,
      ),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.m,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        key: const Key('chips-filtre-familles'),
        children: [
          for (final (cle, libelle, valeur) in options)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.s),
              child: ChoiceChip(
                key: cle,
                label: Text(libelle),
                selected: _filtre == valeur,
                onSelected: (_) => setState(() => _filtre = valeur),
              ),
            ),
        ],
      ),
    );
  }

  /// 6.6 (R2) — section « Hors session (n) » : la puce existe seulement quand
  /// des familles attendent (le compteur muet est le péché originel combattu) ;
  /// le tap déplie les tuiles, chacune menant à la fiche famille existante.
  Widget _sectionHorsSession(List<Famille> familles, Map<int, int> soldes) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.s),
                child: ChoiceChip(
                  key: const Key('chip-familles-hors-session'),
                  label: Text(AppTexts.horsSessionCompteur(familles.length)),
                  selected: _horsSessionOuvert,
                  onSelected: (_) =>
                      setState(() => _horsSessionOuvert = !_horsSessionOuvert),
                ),
              ),
            ],
          ),
        ),
        if (_horsSessionOuvert)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: ListView(
              key: const Key('liste-familles-hors-session'),
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
              children: [
                for (final f in familles)
                  FamilyTile(
                    famille: f,
                    titre: f.nom,
                    manque: 0,
                    credit: soldes[f.id] ?? 0,
                    sousTitre: AppTexts.explicationHorsSession,
                    onTap: () => context.push('/familles/${f.id}'),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  /// Menu de tri léger : nom (défaut) ou reste dû décroissant.
  Widget _boutonTri() => PopupMenuButton<String>(
    key: const Key('bouton-tri-familles'),
    tooltip: AppTexts.triTooltip,
    icon: const Icon(Icons.sort),
    initialValue: _triParResteDu ? 'reste' : 'nom',
    onSelected: (v) => setState(() => _triParResteDu = v == 'reste'),
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'nom', child: Text(AppTexts.triNom)),
      PopupMenuItem(
        value: 'reste',
        child: Text(AppTexts.triResteDuDecroissant),
      ),
    ],
  );

  /// Recherche (nom de famille OU membres) puis filtre de la chip, puis tri.
  /// Aucun calcul : le manque et le crédit viennent des lectures.
  List<
    ({
      Famille famille,
      int manque,
      int credit,
      List<String> membres,
      bool parMembre,
    })
  >
  _lignes(
    List<Famille> liste, {
    required Map<int, int> soldes,
    required Map<int, int> manques,
    required Map<int, List<String>> membres,
  }) {
    final terme = _terme.trim().toLowerCase();
    final lignes =
        <
          ({
            Famille famille,
            int manque,
            int credit,
            List<String> membres,
            bool parMembre,
          })
        >[];
    for (final f in liste) {
      final noms = membres[f.id] ?? const <String>[];
      final parNom = f.nom.toLowerCase().contains(terme);
      final parMembre =
          !parNom && noms.any((n) => n.toLowerCase().contains(terme));
      if (terme.isNotEmpty && !parNom && !parMembre) continue;
      final manque = manques[f.id] ?? 0;
      final credit = soldes[f.id] ?? 0;
      final passeFiltre = switch (_filtre) {
        _Filtre.toutes => f.statut != StatutFamille.sortie,
        _Filtre.retard => f.statut != StatutFamille.sortie && manque > 0,
        _Filtre.credit => credit > 0,
        _Filtre.sorties => f.statut == StatutFamille.sortie,
      };
      if (!passeFiltre) continue;
      lignes.add((
        famille: f,
        manque: manque,
        credit: credit,
        membres: noms,
        parMembre: parMembre,
      ));
    }
    lignes.sort(
      _triParResteDu
          ? (a, b) => a.manque != b.manque
                ? b.manque.compareTo(a.manque)
                : a.famille.nom.compareTo(b.famille.nom)
          : (a, b) => a.famille.nom.compareTo(b.famille.nom),
    );
    return lignes;
  }

  /// 6.7 T5 (#1) : bannière « Aucune session » — la page vit sans session ;
  /// elle explique l'état et mène à la création (plus d'écran mort).
  Widget _bandeauSansSession() {
    final s = AppSemantiques.de(context);
    return Container(
      key: const Key('bandeau-aucune-session'),
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.m,
        AppSpacing.s,
        AppSpacing.m,
        0,
      ),
      padding: const EdgeInsets.all(AppSpacing.s),
      color: s.info.withValues(alpha: 0.12),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: s.info),
          const SizedBox(width: AppSpacing.s),
          Expanded(
            child: Text(
              '${AppTexts.aucuneSession} — ${AppTexts.guiderPremiereSession}',
            ),
          ),
          TextButton.icon(
            key: const Key('bouton-creer-session'),
            onPressed: () => context.push('/plus/sessions/nouvelle'),
            icon: const Icon(Icons.add),
            label: const Text(AppTexts.nouvelleSession),
          ),
        ],
      ),
    );
  }

  /// Action de l'état vide SANS session : créer la session d'abord (la famille
  /// a besoin d'une session pour être inscrite), plus qu'un bouton famille.
  Widget _boutonCreerSession() => TextButton.icon(
    key: const Key('bouton-creer-session-vide'),
    onPressed: () => context.push('/plus/sessions/nouvelle'),
    icon: const Icon(Icons.add),
    label: const Text(AppTexts.nouvelleSession),
  );

  Widget _boutonCree() => TextButton.icon(
    key: const Key('bouton-nouvelle-famille-vide'),
    onPressed: () => context.push('/familles/nouvelle'),
    icon: const Icon(Icons.add),
    label: const Text(AppTexts.nouvelleFamille),
  );
}

/// Tuile S02 à trois chiffres (marbre) : initiale en avatar, nom, sous-titre
/// « {n} membres · {tarif}/mois » ; à droite le **reste dû** ambre si > 0,
/// sinon la coche « à jour », et une pastille bleue si crédit > 0.
class FamilyTile extends StatelessWidget {
  const FamilyTile({
    required this.famille,
    required this.titre,
    required this.manque,
    required this.credit,
    required this.sousTitre,
    required this.onTap,
    this.reconduiteLibelle,
    super.key,
  });

  final Famille famille;

  /// Nom de famille, ou « {nom} · +{n} » quand seul un membre correspond.
  final String titre;
  final int manque;
  final int credit;
  final String sousTitre;

  /// Libellé « Reconduite pour {brouillon} » si la famille est planifiée
  /// dans le brouillon de session suivante (O4).
  final String? reconduiteLibelle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = AppSemantiques.de(context);
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          child: Text(famille.nom.isEmpty ? '?' : famille.nom[0].toUpperCase()),
        ),
        title: Row(
          children: [
            Expanded(child: Text(titre)),
            if (famille.statut != StatutFamille.active)
              FamilleStatusChip(statutFamilleUi(famille.statut)),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(sousTitre),
            if (reconduiteLibelle != null)
              Text(
                reconduiteLibelle!,
                key: Key('badge-reconduite-${famille.id}'),
                style: theme.textTheme.bodySmall?.copyWith(color: s.attention),
              ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (manque > 0)
              Text(
                AppFormats.montant(manque),
                style: TextStyle(
                  color: s.attention,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              )
            else
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle_outline, size: 18, color: s.entree),
                  const SizedBox(width: AppSpacing.xs),
                  const Text(AppTexts.aJour),
                ],
              ),
            if (credit > 0)
              Container(
                key: Key('pastille-credit-${famille.id}'),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: 0,
                ),
                decoration: BoxDecoration(
                  color: s.info.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.m),
                ),
                child: Text(
                  AppFormats.montant(credit),
                  style: theme.textTheme.bodySmall?.copyWith(color: s.info),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
