import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../composition/providers.dart';
import '../../core/format/app_formats.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/amount_text.dart';
import '../../core/widgets/section_card.dart';
import '../../data/datasources/database.dart' show TransactionEntry;
import '../../domain/values/motifs.dart';
import '../../domain/values/statuts.dart';
import '../caisse_controllers.dart';
import '../ecriture_detail_sheet.dart';
import '../ui_mapper.dart' show libelleMotifDecaissement, messageErreur;

/// S17 — Caisse (README_UI) : où est l'argent, toutes familles confondues.
/// Solde depuis l'origine (D37), entrées/sorties de la période, filtres
/// type + motifs, tap sur une écriture → S15. L'AppBar (shell) porte
/// « Décaisser » et l'export CSV de la période filtrée (A24).
class CaissePage extends ConsumerWidget {
  const CaissePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ledger = ref.watch(ledgerGlobalProvider);
    return ListView(
      children: [
        _entete(context, ref),
        const SizedBox(height: AppSpacing.s),
        _filtres(context, ref),
        const SizedBox(height: AppSpacing.s),
        ledger.when(
          loading: () => const LinearProgressIndicator(minHeight: 2),
          error: (e, _) => Text(messageErreur(e)),
          data: (_) => _journal(context, ref),
        ),
      ],
    );
  }

  // ----------------------------------------------------------------- entête

  Widget _entete(BuildContext context, WidgetRef ref) {
    final (entrees, sorties) = ref.watch(totauxPeriodeProvider);
    return SectionCard(
      titre: AppTexts.soldeDeCaisse,
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AmountText(ref.watch(soldeCaisseProvider), solde: true),
              const SizedBox(width: AppSpacing.s),
              Text(
                AppTexts.soldeOrigine,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          _ligneTotal(context, AppTexts.entreesPeriode, entrees, entree: true),
          _ligneTotal(context, AppTexts.sortiesPeriode, sorties, entree: false),
        ],
      ),
    );
  }

  Widget _ligneTotal(
    BuildContext context,
    String titre,
    int montant, {
    required bool entree,
  }) {
    final s = AppSemantiques.de(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs / 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(titre),
          Text(
            AppFormats.montant(montant),
            style: TextStyle(color: entree ? s.entree : s.sortie),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- filtres

  Widget _filtres(BuildContext context, WidgetRef ref) {
    final f = ref.watch(filtresCaisseProvider);
    final n = ref.read(filtresCaisseProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedButton<PeriodeCaisse>(
          key: const Key('segment-periode'),
          segments: const [
            ButtonSegment(
              value: PeriodeCaisse.ceMois,
              label: Text(AppTexts.periodeCeMois),
            ),
            ButtonSegment(
              value: PeriodeCaisse.session,
              label: Text(AppTexts.periodeChoixSession),
            ),
            ButtonSegment(
              value: PeriodeCaisse.personnalisee,
              label: Text(AppTexts.periodePersonnalisee),
            ),
          ],
          selected: {f.periode},
          onSelectionChanged: (v) => _choisirPeriode(ref, n, context, v.first),
        ),
        const SizedBox(height: AppSpacing.s),
        SegmentedButton<TypeEcriture>(
          key: const Key('segment-type'),
          segments: const [
            ButtonSegment(
              value: TypeEcriture.tout,
              label: Text(AppTexts.filtreTout),
            ),
            ButtonSegment(
              value: TypeEcriture.versements,
              label: Text(AppTexts.filtreVersements),
            ),
            ButtonSegment(
              value: TypeEcriture.decaissements,
              label: Text(AppTexts.filtreDecaissements),
            ),
          ],
          selected: {f.type},
          onSelectionChanged: (v) => n.setType(v.first),
        ),
        if (f.type != TypeEcriture.versements) ...[
          const SizedBox(height: AppSpacing.s),
          Wrap(
            spacing: AppSpacing.s,
            children: [
              for (final m in MotifDecaissement.values)
                FilterChip(
                  key: Key('motif-filtre-${m.name}'),
                  label: Text(libelleMotifDecaissement(m)),
                  selected: f.motifs.contains(m),
                  onSelected: (_) => n.toggleMotif(m),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _choisirPeriode(
    WidgetRef ref,
    FiltresCaisseNotifier n,
    BuildContext context,
    PeriodeCaisse cible,
  ) async {
    if (cible != PeriodeCaisse.personnalisee) {
      n.setPeriode(cible);
      return;
    }
    final a = ref.watch(horlogeProvider)();
    final choisies = await showDateRangePicker(
      context: context,
      firstDate: DateTime(a.year - 5),
      lastDate: a,
    );
    // Sans choix, on garde la période précédente : rien n'est fléché.
    if (choisies != null) n.setBornes(choisies.start, choisies.end);
  }

  // ----------------------------------------------------------------- journal

  Widget _journal(BuildContext context, WidgetRef ref) {
    final lignes = ref.watch(ledgerFiltreProvider);
    if (lignes.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.l),
        child: Text(AppTexts.aucuneEcriturePeriode),
      );
    }
    return Column(children: [for (final t in lignes) _ligne(context, ref, t)]);
  }

  Widget _ligne(BuildContext context, WidgetRef ref, TransactionEntry t) {
    final s = AppSemantiques.de(context);
    final entree = t.type == 'versement';
    final couleur = t.statut == StatutEcriture.annule
        ? null
        : (entree ? s.entree : s.sortie);
    final subtitle = [
      t.familleNom ?? '',
      AppFormats.date(t.date),
      if (t.motif != null) libelleMotifDecaissement(t.motif!),
    ].where((p) => p.isNotEmpty).join(' · ');
    return ListTile(
      key: Key('ecriture-${t.type}-${t.id}'),
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(entree ? Icons.call_received : Icons.call_made),
      title: Text(
        '${entree ? '+' : '−'}${AppFormats.montant(t.montant.value)}',
        style: couleur == null ? null : TextStyle(color: couleur),
      ),
      subtitle: Text(subtitle),
      trailing: t.statut == StatutEcriture.annule
          ? const Text(AppTexts.ecritureAnnulee)
          : null,
      onTap: () => showEcritureDetailSheet(context, ref, t),
    );
  }
}
