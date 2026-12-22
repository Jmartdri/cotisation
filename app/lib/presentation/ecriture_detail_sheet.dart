import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../composition/providers.dart';
import '../core/format/app_formats.dart';
import '../core/textes/app_texts.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_dims.dart';
import '../data/datasources/database.dart';
import '../domain/errors.dart';
import '../domain/repositories/encaissement_repository.dart';
import 'auth_controller.dart' show auteurIdCourant;
import 'ui_mapper.dart';

/// Ce que l'opérateur décide sur la feuille de détail (S15).
enum _Action { annulerVersement, corrigerVersement, annulerDecaissement }

/// Effets calculés d'une annulation de versement (ConfirmSheet S15) : le
/// rejeu FIFO est rejoué **à l'identique en lecture** (même glouton, mois le
/// plus ancien d'abord) — la confirmation ne promet jamais que ce que le
/// service fera.
class ApercuAnnulation {
  const ApercuAnnulation({
    required this.creditAvant,
    required this.creditApres,
    required this.lettresDefaites,
    required this.moisPerdus,
  });

  final int creditAvant;
  final int creditApres;
  final int lettresDefaites;

  /// Mois dont le payé reculerait, avec le manque après opération.
  final List<({DateTime mois, int manqueApres})> moisPerdus;
}

Future<ApercuAnnulation> apercuAnnulationVersement(
  AppDatabase db,
  EncaissementRepository caisse,
  VersementDetail versement,
) async {
  final familleId = versement.familleId;
  final creditAvant = await caisse.soldeFamille(familleId);
  final lettres = await caisse.lettresValidesDeVersement(versement.id);
  final totalVersements = await caisse.totalVersementsValides(familleId);
  final remboursements = await caisse.totalRemboursements(familleId);
  var disponible = totalVersements - versement.montant - remboursements;
  if (disponible < 0) disponible = 0;
  final moisPerdus = <({DateTime mois, int manqueApres})>[];
  final etat = await db.etatMoisOuverts(familleId);
  for (final m in etat) {
    final payeApres = m.duNet < disponible ? m.duNet : disponible;
    disponible -= payeApres;
    if (payeApres < m.paye) {
      moisPerdus.add((mois: m.mois, manqueApres: m.duNet - payeApres));
    }
  }
  return ApercuAnnulation(
    creditAvant: creditAvant,
    creditApres: disponible,
    lettresDefaites: lettres,
    moisPerdus: moisPerdus,
  );
}

/// S15 — feuille de détail d'une écriture (README_UI S15) : consultation,
/// annulation confirmée par effets calculés, correction, et chemin guidé S16
/// en cas de refus D29.
Future<void> showEcritureDetailSheet(
  BuildContext context,
  WidgetRef ref,
  TransactionEntry entry,
) async {
  final db = ref.read(databaseProvider);
  final action = await showModalBottomSheet<_Action>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => FutureBuilder(
      future: entry.type == 'versement'
          ? db.detailVersement(entry.id)
          : db.detailDecaissement(entry.id),
      builder: (context, snap) {
        if (!snap.hasData || snap.data == null) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final v = snap.data;
        return v is VersementDetail
            ? _VersementDetailSheet(versement: v)
            : _DecaissementDetailSheet(decaissement: v as DecaissementDetail);
      },
    ),
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case _Action.annulerVersement:
      final v = await db.detailVersement(entry.id);
      if (v == null || !context.mounted) return;
      await _annulerVersement(context, ref, v);
    case _Action.corrigerVersement:
      final v = await db.detailVersement(entry.id);
      if (v == null || !context.mounted) return;
      context.push(
        Uri(
          path: '/versement/nouveau',
          queryParameters: {
            'familleId': '${v.familleId}',
            'corrige': '${v.id}',
          },
        ).toString(),
      );
    case _Action.annulerDecaissement:
      await _annulerDecaissement(context, ref, entry.id);
  }
}

Future<void> _annulerVersement(
  BuildContext context,
  WidgetRef ref,
  VersementDetail versement,
) async {
  final db = ref.read(databaseProvider);
  final caisse = ref.read(encaissementRepositoryProvider);
  final messenger = ScaffoldMessenger.of(context);
  final apercu = await apercuAnnulationVersement(db, caisse, versement);
  if (!context.mounted) return;
  final motif = await _confirmerAnnulation(
    context,
    effets: [
      AppTexts.lettresDefaites(AppFormats.montant(apercu.lettresDefaites)),
      for (final m in apercu.moisPerdus)
        AppTexts.moisTouche(
          AppFormats.mois(m.mois),
          AppFormats.montant(m.manqueApres),
        ),
      AppTexts.creditProjeteLigne(
        AppFormats.montant(apercu.creditAvant),
        AppFormats.montant(apercu.creditApres),
      ),
    ],
  );
  if (motif == null || !context.mounted) return;
  Future<void> executer() => ref
      .read(contrePassationServiceProvider)
      .annulerVersement(
        versementId: versement.id,
        motif: motif,
        auteur: auteurIdCourant(ref),
        date: ref.read(horlogeProvider)(),
      );
  try {
    await executer();
    messenger.showSnackBar(
      const SnackBar(content: Text(AppTexts.ecritureAnnuleeConfirme)),
    );
  } on InsufficientCreditError catch (e) {
    if (!context.mounted) return;
    await showRefusSoldeNegatifSheet(
      context,
      ref,
      projete:
          e.projete ??
          CreditProjete(
            versements: 0,
            imputations: 0,
            remboursements: e.plafond ?? 0,
          ),
      familleId: versement.familleId,
      reprise: executer,
    );
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
  }
}

Future<void> _annulerDecaissement(
  BuildContext context,
  WidgetRef ref,
  int decaissementId,
) async {
  final db = ref.read(databaseProvider);
  final messenger = ScaffoldMessenger.of(context);
  final d = await db.detailDecaissement(decaissementId);
  if (d == null || !context.mounted) return;
  final credit = await ref
      .read(encaissementRepositoryProvider)
      .soldeFamille(d.familleId);
  if (!context.mounted) return;
  final motif = await _confirmerAnnulation(
    context,
    effets: [
      if (d.motif.debiteCredit)
        AppTexts.creditProjeteLigne(
          AppFormats.montant(credit),
          AppFormats.montant(credit + d.montant),
        ),
      if (d.ajustementMois != null)
        AppTexts.annuleAussiAjustement(AppFormats.mois(d.ajustementMois!)),
    ],
  );
  if (motif == null || !context.mounted) return;
  try {
    await ref
        .read(contrePassationServiceProvider)
        .annulerDecaissement(
          decaissementId: decaissementId,
          motif: motif,
          auteur: auteurIdCourant(ref),
          date: ref.read(horlogeProvider)(),
        );
    messenger.showSnackBar(
      const SnackBar(content: Text(AppTexts.ecritureAnnuleeConfirme)),
    );
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
  }
}

/// ConfirmSheet S15 : liste des effets calculés + motif facultatif.
Future<String?> _confirmerAnnulation(
  BuildContext context, {
  required List<String> effets,
}) {
  final controller = TextEditingController();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.m,
        right: AppSpacing.m,
        top: AppSpacing.m,
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom + AppSpacing.m,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppTexts.confirmerAnnulation,
            style: Theme.of(sheetContext).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.s),
          for (final e in effets)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Row(
                children: [
                  const Icon(Icons.remove_circle_outline, size: 16),
                  const SizedBox(width: AppSpacing.s),
                  Expanded(
                    child: Text(
                      e,
                      style: Theme.of(sheetContext).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.s),
          TextField(
            key: const Key('champ-motif-annulation'),
            controller: controller,
            decoration: const InputDecoration(
              label: Text(AppTexts.motifFacultatif),
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: const Text(AppTexts.annuler),
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: FilledButton(
                  key: const Key('bouton-confirmer-annulation'),
                  onPressed: () =>
                      Navigator.pop(sheetContext, controller.text.trim()),
                  child: const Text(AppTexts.annuler),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// S16 — commande interrompue en attente : fermeture posée sur le reversement
/// proposé, identifiée par un jeton transmis avec la route. go_router ne
/// résout pas le `Future` d'un `push` quand l'écran est remplacé (S13 →
/// reçu) : c'est l'enregistrement du reversement qui rejoue la commande, et
/// le jeton garantit qu'une commande abandonnée ne repart jamais.
class CommandeEnAttente {
  const CommandeEnAttente(this.jeton, this.executer);

  final int jeton;
  final Future<void> Function() executer;
}

class CommandeEnAttenteNotifier extends Notifier<CommandeEnAttente?> {
  int _dernierJeton = 0;

  @override
  CommandeEnAttente? build() => null;

  /// Publie [commande] et rend le jeton à glisser dans la route du
  /// reversement.
  int poser(Future<void> Function() commande) {
    _dernierJeton += 1;
    state = CommandeEnAttente(_dernierJeton, commande);
    return _dernierJeton;
  }

  /// Rend la commande du [jeton] demandé (ou null) et vide le porte-commande.
  Future<void> Function()? consommer(int jeton) {
    final enCours = state;
    if (enCours == null || enCours.jeton != jeton) return null;
    state = null;
    return enCours.executer;
  }
}

final commandeEnAttenteProvider =
    NotifierProvider<CommandeEnAttenteNotifier, CommandeEnAttente?>(
      CommandeEnAttenteNotifier.new,
    );

/// S16 — refus du solde négatif (D29) : détail du calcul + **une seule**
/// action principale, le reversement, après quoi la commande interrompue
/// reprend toute seule.
Future<void> showRefusSoldeNegatifSheet(
  BuildContext context,
  WidgetRef ref, {
  required CreditProjete projete,
  required int familleId,
  required Future<void> Function() reprise,
}) async {
  final aReverse = projete.remboursements > 0
      ? projete.remboursements
      : -projete.credit;
  final sortie = await showModalBottomSheet<bool>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.error_outline,
              color: AppSemantiques.de(sheetContext).sortie,
            ),
            const SizedBox(height: AppSpacing.s),
            Text(
              AppTexts.refusSoldeTitre,
              style: Theme.of(sheetContext).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s),
            _DetailRefus(projete: projete),
            const SizedBox(height: AppSpacing.m),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('bouton-reversement'),
                onPressed: () => Navigator.pop(sheetContext, true),
                child: Text(
                  AppTexts.boutonReversement(AppFormats.montant(aReverse)),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(sheetContext, false),
                child: const Text(AppTexts.fermer),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  if (sortie != true || !context.mounted) return;
  // Le reversement est un versement prérempli (S13) ; la commande
  // interrompue est exécutée par l'enregistrement de ce versement
  // (README_UI S16), le `push` seul ne prévenant pas le retour.
  final messenger = ScaffoldMessenger.of(context);
  final jeton = ref.read(commandeEnAttenteProvider.notifier).poser(() async {
    try {
      await reprise();
      messenger.showSnackBar(
        const SnackBar(content: Text(AppTexts.ecritureAnnuleeConfirme)),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  });
  // La route pushée n'avertit jamais de sa fermeture (remplacement par le
  // reçu) : on ne l'attend pas, la reprise est portée par le porte-commande.
  unawaited(
    context.push(
      Uri(
        path: '/versement/nouveau',
        queryParameters: {
          'familleId': '$familleId',
          'reversement': '$aReverse',
          'commande': '$jeton',
        },
      ).toString(),
    ),
  );
}

class _DetailRefus extends StatelessWidget {
  const _DetailRefus({required this.projete});

  final CreditProjete projete;

  @override
  Widget build(BuildContext context) {
    final sortie = AppSemantiques.de(context).sortie;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          children: [
            _ligne(AppTexts.refusVersementsApresCorr, projete.versements),
            _ligne(AppTexts.refusImputations, -projete.imputations),
            _ligne(AppTexts.refusRemboursements, -projete.remboursements),
            const Divider(),
            _ligne(AppTexts.refusCreditObtenu, projete.credit, couleur: sortie),
          ],
        ),
      ),
    );
  }

  Widget _ligne(String titre, int montant, {Color? couleur}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(titre),
        Text(
          AppFormats.montant(montant.abs()),
          style: TextStyle(
            color: couleur,
            fontWeight: couleur == null ? null : FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

// ------------------------------------------------------------------ S15 vues

class _VersementDetailSheet extends StatelessWidget {
  const _VersementDetailSheet({required this.versement});

  final VersementDetail versement;

  @override
  Widget build(BuildContext context) {
    final valide = versement.estValide;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.m),
      shrinkWrap: true,
      children: [
        Text(
          AppFormats.montant(versement.montant),
          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700),
        ),
        Text(versement.familleNom),
        Text('${AppTexts.payeur} : ${versement.payeurNom ?? '—'}'),
        Text(AppFormats.date(versement.date)),
        if (versement.transactionRef != null)
          Text('${AppTexts.reference} : ${versement.transactionRef}'),
        Text(
          valide ? AppTexts.ecritureValide : AppTexts.ecritureAnnulee,
          style: TextStyle(
            color: valide
                ? AppSemantiques.de(context).entree
                : AppSemantiques.de(context).sortie,
          ),
        ),
        if (versement.remplaceId != null)
          Text('${AppTexts.remplaceEcriture} n° ${versement.remplaceId}'),
        if (versement.remplaceParId != null)
          Text('${AppTexts.remplaceePar} n° ${versement.remplaceParId}'),
        if (versement.ventilation.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s),
          const Text(AppTexts.ventilationTitre),
          for (final l in versement.ventilation)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(AppFormats.mois(l.mois)),
                Text('+${AppFormats.montant(l.montant)}'),
              ],
            ),
        ],
        if (valide) ...[
          const SizedBox(height: AppSpacing.m),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('action-annuler-versement'),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text(AppTexts.annuler),
                  onPressed: () =>
                      Navigator.pop(context, _Action.annulerVersement),
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: FilledButton.tonalIcon(
                  key: const Key('action-corriger-versement'),
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(AppTexts.annulerEtRessaisir),
                  onPressed: () =>
                      Navigator.pop(context, _Action.corrigerVersement),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _DecaissementDetailSheet extends StatelessWidget {
  const _DecaissementDetailSheet({required this.decaissement});

  final DecaissementDetail decaissement;

  @override
  Widget build(BuildContext context) {
    final d = decaissement;
    final valide = d.estValide;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.m),
      shrinkWrap: true,
      children: [
        Text(
          AppFormats.montant(d.montant),
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            color: AppSemantiques.de(context).sortie,
          ),
        ),
        Text(d.familleNom),
        Text('${AppTexts.motif} : ${libelleMotifDecaissement(d.motif)}'),
        Text(AppFormats.date(d.date)),
        if (d.sessionLibelle != null)
          Text('${AppTexts.sessionLabel} : ${d.sessionLibelle}'),
        if (d.beneficiaires.isNotEmpty)
          Wrap(
            spacing: AppSpacing.xs,
            children: [for (final n in d.beneficiaires) Chip(label: Text(n))],
          ),
        if (d.note != null) Text(d.note!),
        Text(
          valide ? AppTexts.ecritureValide : AppTexts.ecritureAnnulee,
          style: TextStyle(
            color: valide
                ? AppSemantiques.de(context).entree
                : AppSemantiques.de(context).sortie,
          ),
        ),
        if (valide) ...[
          const SizedBox(height: AppSpacing.m),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('action-annuler-decaissement'),
              icon: const Icon(Icons.delete_outline),
              label: const Text(AppTexts.annuler),
              onPressed: () =>
                  Navigator.pop(context, _Action.annulerDecaissement),
            ),
          ),
        ],
      ],
    );
  }
}
