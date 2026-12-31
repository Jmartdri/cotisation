import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/format/app_formats.dart';
import '../core/textes/app_texts.dart';
import '../core/theme/app_dims.dart';
import '../domain/models/ligne_audit.dart';
import 'audit_controllers.dart';
import 'ui_mapper.dart';
import 'versement_controllers.dart' show famillesNommeesProvider;

/// S25 — Journal d'audit (README_UI) : qui a changé quoi. Filtres objet /
/// période / famille composables, liste réactive, tap → feuille détail en
/// lecture seule stricte (aucune écriture ne part jamais d'ici).
class AuditPage extends ConsumerStatefulWidget {
  const AuditPage({this.familleId, super.key});

  /// Filtre famille pré-appliqué (hub S04 → « Historique de la famille ») ;
  /// null = toutes les familles, comportement d'origine.
  final int? familleId;

  @override
  ConsumerState<AuditPage> createState() => _AuditPageState();
}

class _AuditPageState extends ConsumerState<AuditPage> {
  @override
  void initState() {
    super.initState();
    // Le filtre est un notifier global : l'appliquer APRÈS le premier build
    // (pas pendant initState, qui noierait le notify dans le build).
    final id = widget.familleId;
    if (id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(filtreAuditProvider.notifier).setFamille(id);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lignes = ref.watch(lignesAuditProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(AppTexts.journalAudit)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.m,
              AppSpacing.s,
              AppSpacing.m,
              0,
            ),
            child: _filtres(context, ref),
          ),
          const Divider(height: AppSpacing.m),
          Expanded(
            child: lignes.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(messageErreur(e))),
              data: (liste) => liste.isEmpty
                  ? const Center(child: Text(AppTexts.auditAucuneLigne))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.m,
                      ),
                      itemCount: liste.length,
                      itemBuilder: (context, i) => TuileAudit(ligne: liste[i]),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- filtres

  Widget _filtres(BuildContext context, WidgetRef ref) {
    final f = ref.watch(filtreAuditProvider);
    final n = ref.read(filtreAuditProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.s,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              AppTexts.auditFiltreObjet,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            for (final o in ObjetAudit.values)
              FilterChip(
                key: Key('filtre-objet-${o.name}'),
                label: Text(libelleObjetAudit(o)),
                selected: f.objet == o,
                onSelected: (_) => n.toggleObjet(o),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.s,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              AppTexts.auditFiltrePeriode,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            for (final p in PeriodeAudit.values)
              if (p != PeriodeAudit.toutes)
                FilterChip(
                  key: Key('filtre-periode-${p.name}'),
                  label: Text(_libellePeriode(p)),
                  selected: f.periode == p,
                  onSelected: (_) => n.togglePeriode(p),
                ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            Text(
              AppTexts.auditFiltreFamille,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(width: AppSpacing.s),
            ActionChip(
              key: const Key('filtre-famille'),
              avatar: const Icon(
                Icons.home_work_outlined,
                size: AppSizes.icone,
              ),
              label: Text(_familleChoisie(context, ref, f.familleId)),
              onPressed: () => _choisirFamille(context, ref),
            ),
          ],
        ),
      ],
    );
  }

  String _libellePeriode(PeriodeAudit p) => switch (p) {
    PeriodeAudit.ceMois => AppTexts.periodeCeMois,
    PeriodeAudit.session => AppTexts.periodeChoixSession,
    // « toutes » n'a pas de libellé : le chip est sauté à la peinture (la
    // période par défaut est l'absence de filtre). Atteindre ce bord serait
    // un bug d'appel, pas un cas à peindre.
    _ => throw StateError('libellé demandé pour une période sans chip'),
  };

  String _familleChoisie(BuildContext context, WidgetRef ref, int? familleId) {
    if (familleId == null) return AppTexts.auditFamilleToutes;
    final familles = ref.watch(famillesNommeesProvider).value ?? const [];
    return familles.where((x) => x.id == familleId).firstOrNull?.nom ??
        AppTexts.auditFamilleToutes;
  }

  /// Famille en bottom sheet (comme S13) : la liste est longue, un dropdown
  /// sous le clavier des chips ne serait pas atteignable. Chaque tuile
  /// applique le filtre puis ferme la feuille — pas de futur à attendre
  /// (piège fake-async).
  void _choisirFamille(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => const _FeuilleFamille(),
    );
  }

  // ------------------------------------------------------------------- liste

  /// Tuiles et feuille détail du journal vivent en widgets publics (`TuileAudit`,
  /// `ouvrirFeuilleAuditDetail`) : l'onglet Audit de la fiche famille repeint
  /// exactement la même présentation.
}

class _FeuilleFamille extends ConsumerWidget {
  const _FeuilleFamille();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final familles = ref.watch(famillesNommeesProvider).value ?? const [];
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.m),
            child: Text(
              AppTexts.auditChoisirFamille,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          ListTile(
            key: const Key('feuille-famille-toutes'),
            leading: const Icon(Icons.filter_alt_off_outlined),
            title: const Text(AppTexts.auditFamilleToutes),
            onTap: () {
              ref.read(filtreAuditProvider.notifier).setFamille(null);
              Navigator.of(context).pop();
            },
          ),
          for (final f in familles)
            ListTile(
              key: Key('feuille-famille-${f.id}'),
              leading: const Icon(Icons.home_work_outlined),
              title: Text(f.nom),
              onTap: () {
                ref.read(filtreAuditProvider.notifier).setFamille(f.id);
                Navigator.of(context).pop();
              },
            ),
        ],
      ),
    );
  }
}

class _FeuilleDetail extends StatelessWidget {
  const _FeuilleDetail({required this.ligne});

  final LigneAudit ligne;

  @override
  Widget build(BuildContext context) {
    final l = ligne;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppTexts.auditDetailTitre,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s),
            _ligne(
              context,
              AppTexts.auditDate,
              '${AppFormats.date(l.date)} '
              '${heureDeAudit(l.date)}',
            ),
            _ligne(
              context,
              AppTexts.auditFiltreObjet,
              '${l.objet} #${l.objetId}',
            ),
            if (l.champ != null) _ligne(context, AppTexts.libelle, l.champ!),
            if (l.valeurAvant != null)
              _ligne(context, AppTexts.auditAvant, l.valeurAvant!),
            if (l.valeurApres != null)
              _ligne(context, AppTexts.auditApres, l.valeurApres!),
            if (l.motif != null) _ligne(context, AppTexts.auditMotif, l.motif!),
            _ligne(context, AppTexts.auditAuteur, l.auteurNom),
            const SizedBox(height: AppSpacing.s),
            Text(
              AppTexts.auditLectureSeule,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const Key('bouton-fermer-detail'),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(AppTexts.fermer),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ligne(BuildContext context, String titre, String valeur) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs / 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(titre, style: Theme.of(context).textTheme.labelMedium),
        ),
        Expanded(child: Text(valeur)),
      ],
    ),
  );
}

String heureDeAudit(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Libellé FR de l'objet tracé, jamais la valeur brute de la base.
String libelleObjetAudit(ObjetAudit o) => switch (o) {
  ObjetAudit.famille => AppTexts.auditObjetFamille,
  ObjetAudit.personne => AppTexts.auditObjetPersonne,
  ObjetAudit.session => AppTexts.auditObjetSession,
  ObjetAudit.bareme => AppTexts.auditObjetBareme,
  ObjetAudit.mois => AppTexts.auditObjetMois,
  ObjetAudit.versement => AppTexts.auditObjetVersement,
  ObjetAudit.decaissement => AppTexts.auditObjetDecaissement,
  ObjetAudit.adhesion => AppTexts.auditObjetAdhesion,
  ObjetAudit.autre => AppTexts.auditObjetAutre,
};

/// Icône pour chaque objet tracé.
IconData iconObjetAudit(ObjetAudit o) => switch (o) {
  ObjetAudit.famille => Icons.home,
  ObjetAudit.personne => Icons.person,
  ObjetAudit.session => Icons.event_note,
  ObjetAudit.bareme => Icons.monetization_on,
  ObjetAudit.mois => Icons.calendar_today,
  ObjetAudit.versement => Icons.arrow_downward,
  ObjetAudit.decaissement => Icons.arrow_upward,
  ObjetAudit.adhesion => Icons.people,
  ObjetAudit.autre => Icons.info_outline,
};

/// Tuile d'une ligne d'audit (S25 et onglet Audit de la fiche famille) :
/// icône de l'objet, résumé en titre, objet · date · heure · auteur en
/// sous-titre, chevron en trailing (tap → feuille détail).
class TuileAudit extends StatelessWidget {
  const TuileAudit({required this.ligne, super.key});

  final LigneAudit ligne;

  @override
  Widget build(BuildContext context) => ListTile(
    key: Key('ligne-audit-${ligne.id}'),
    contentPadding: EdgeInsets.zero,
    leading: Icon(iconObjetAudit(objetAuditDepuis(ligne.objet))),
    title: Text(ligne.resume()),
    subtitle: Text(
      '${libelleObjetAudit(objetAuditDepuis(ligne.objet))} · '
      '${AppFormats.date(ligne.date)} '
      '${heureDeAudit(ligne.date)} · ${ligne.auteurNom}',
    ),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => ouvrirFeuilleAuditDetail(context, ligne),
  );
}

/// Feuille détail (lecture seule stricte) : avant / après / motif, date
/// complète, auteur. Les valeurs viennent de la ligne sous la main — pas de
/// relecture, pas de future, jamais un futur pendant que la feuille se pose.
Future<void> ouvrirFeuilleAuditDetail(BuildContext context, LigneAudit l) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FeuilleDetail(ligne: l),
    );
