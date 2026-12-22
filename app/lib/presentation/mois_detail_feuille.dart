import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/format/app_formats.dart';
import '../core/textes/app_texts.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_dims.dart';
import '../core/widgets/status_chip.dart';
import '../data/datasources/database.dart' show MoisFamille, TransactionEntry;
import '../domain/values/montant.dart';
import '../domain/values/statuts.dart';
import 'ecriture_detail_sheet.dart';
import 'familles_controllers.dart';
import 'ouverture_mois_controllers.dart' show StatutObligationUi;
import 'ui_mapper.dart';

/// S06 (6.5) — feuille « détail d'un mois », lecture seule : en-tête mois +
/// pastille + trois chiffres Dû net · Payé · Manque (tous lus), calcul
/// dépliable avec effectif et tarif **figés sur l'obligation**, ajustements
/// (motif, date, auteur, remboursement lié), « payé par » (versements imputés,
/// tap → S15 existante) et bouton « Corriger ce mois » (désactivé dès que le
/// dû net est à 0 ; la feuille S07 se branche en tâche 4).
Future<void> showMoisDetailSheet(
  BuildContext context,
  WidgetRef ref,
  MoisFamille ligne,
) {
  // Un mois non facturé n'a rien à détailler (à venir = jamais cliquable).
  if (ligne.obligationId == null) return Future.value();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => MoisDetailFeuille(ligne: ligne),
  );
}

class MoisDetailFeuille extends ConsumerWidget {
  const MoisDetailFeuille({required this.ligne, super.key});

  final MoisFamille ligne;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final obligationId = ligne.obligationId!;
    final s = AppSemantiques.de(context);
    final theme = Theme.of(context);
    return SafeArea(
      child: ListView(
        key: const Key('feuille-mois-detail'),
        shrinkWrap: true,
        padding: EdgeInsets.all(AppSpacing.m),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  AppFormats.mois(ligne.debut),
                  style: theme.textTheme.titleLarge,
                ),
              ),
              ObligationStatusChip(_statutUi(ligne)),
            ],
          ),
          const SizedBox(height: AppSpacing.s),
          Padding(
            key: const Key('s06-trois-chiffres'),
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                Expanded(
                  child: _chiffre(
                    contexte: context,
                    titre: AppTexts.s06DuNet,
                    valeur: AppFormats.montant(ligne.duNet),
                  ),
                ),
                Expanded(
                  child: _chiffre(
                    contexte: context,
                    titre: AppTexts.s06Paye,
                    valeur: AppFormats.montant(ligne.paye),
                  ),
                ),
                Expanded(
                  child: _chiffre(
                    contexte: context,
                    titre: AppTexts.s06Manque,
                    valeur: AppFormats.montant(ligne.manque),
                    couleur: ligne.manque > 0 ? s.attention : null,
                  ),
                ),
              ],
            ),
          ),
          if (ligne.effectif != null &&
              ligne.tarifApplique != null &&
              ligne.duOrigine != null)
            ExpansionTile(
              key: const Key('s06-calcul'),
              tilePadding: EdgeInsets.zero,
              title: const Text(AppTexts.s06Calcul),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  // Effectif et tarif lus sur l'obligation (figés à
                  // l'ouverture, D31) — jamais le tarif du jour.
                  child: Text(
                    AppTexts.calculMois(
                      ligne.effectif!,
                      _sansUnite(AppFormats.montant(ligne.tarifApplique!)),
                      _sansUnite(AppFormats.montant(ligne.duOrigine!)),
                    ),
                  ),
                ),
              ],
            ),
          _ajustements(context, ref, obligationId),
          _payePar(context, ref, obligationId),
          const SizedBox(height: AppSpacing.m),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('bouton-corriger-mois'),
              // S07 (tâche 4) : brancher ici la feuille de correction
              // (`corrigerMois`, baisse seule). Aucun service inventé en T3 :
              // le bouton n'a pas d'action tant que S07 n'existe pas.
              // Désactivé quand le dû net est déjà à 0 (mois soldé ou annulé :
              // il n'y a plus rien à baisser).
              onPressed: ligne.duNet > 0 ? () {} : null,
              child: const Text(AppTexts.corrigerCeMois),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chiffre({
    required BuildContext contexte,
    required String titre,
    required String valeur,
    Color? couleur,
  }) {
    final theme = Theme.of(contexte);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titre, style: theme.textTheme.labelMedium),
        Text(
          valeur,
          style: theme.textTheme.titleMedium?.copyWith(
            color: couleur,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _ajustements(BuildContext context, WidgetRef ref, int obligationId) {
    final ajustements = ref.watch(ajustementsMoisProvider(obligationId));
    return ajustements.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Text(messageErreur(e)),
      data: (lignes) => lignes.isEmpty
          ? const SizedBox.shrink()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: AppSpacing.s),
                Text(
                  AppTexts.s06Ajustements,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                for (final a in lignes)
                  ListTile(
                    key: Key('ajustement-${a.id}'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${AppFormats.montant(a.montant)} · ${a.motif}',
                    ),
                    subtitle: Text(
                      '${AppFormats.date(a.date)} · ${a.auteurNom}',
                    ),
                    trailing: a.decaissementId == null
                        ? null
                        : TextButton(
                            key: Key('voir-remboursement-${a.id}'),
                            onPressed: () => showEcritureDetailSheet(
                              context,
                              ref,
                              TransactionEntry(
                                type: 'decaissement',
                                id: a.decaissementId!,
                                familleId: a.decaissementFamilleId!,
                                montant: Montant.derive(a.decaissementMontant!),
                                date: a.decaissementDate!,
                                statut:
                                    a.decaissementStatut ??
                                    StatutEcriture.valide,
                              ),
                            ),
                            child: const Text(AppTexts.voirRemboursement),
                          ),
                  ),
              ],
            ),
    );
  }

  Widget _payePar(BuildContext context, WidgetRef ref, int obligationId) {
    final payeurs = ref.watch(payeursDuMoisProvider(obligationId));
    return payeurs.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Text(messageErreur(e)),
      data: (lignes) => lignes.isEmpty
          ? const SizedBox.shrink()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: AppSpacing.s),
                Text(
                  AppTexts.s06PayePar,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                for (final p in lignes)
                  ListTile(
                    key: Key('s06-payeur-${p.versementId}'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(p.payeurNom),
                    subtitle: Text(AppFormats.date(p.date)),
                    trailing: Text('+${AppFormats.montant(p.part)}'),
                    // S15 (existante) sur le versement — la part imputée est
                    // affichée ici, le détail vient des lectures de S15.
                    onTap: () => showEcritureDetailSheet(
                      context,
                      ref,
                      TransactionEntry(
                        type: 'versement',
                        id: p.versementId,
                        familleId: p.familleId,
                        montant: Montant.derive(p.part),
                        date: p.date,
                        statut: StatutEcriture.valide,
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Statut affiché de l'obligation du mois (mêmes règles que la liste S05 :
/// statuts lus, aucun recalcul d'écran).
StatutObligationUi _statutUi(MoisFamille l) {
  if (l.annulee) return StatutObligationUi.annulee;
  if (l.manque <= 0) return StatutObligationUi.solde;
  return l.paye > 0 ? StatutObligationUi.partiel : StatutObligationUi.enAttente;
}

/// « 40 000 » sans le suffixe Ar (le calcul ne porte l'unité qu'une fois).
String _sansUnite(String montant) => montant.replaceFirst(' Ar', '');
