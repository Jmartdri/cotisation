import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../composition/providers.dart';
import '../../core/format/app_formats.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/confirm_sheet.dart';
import '../../core/widgets/month_strip.dart';
import '../../core/widgets/statut_session.dart';
import '../../core/widgets/status_chip.dart';
import '../../domain/models/session.dart';
import '../../domain/values/statuts.dart';
import '../active_session_provider.dart';
import '../auth_controller.dart' show auteurIdCourant;
import '../familles_controllers.dart' show soldesFamillesProvider;
import '../sessions_controllers.dart';
import '../tarif_feuille.dart';
import '../ui_mapper.dart';
import '../versement_controllers.dart' show retardsFamillesProvider;
import 'reconduction_page.dart' show sessionPrecedente;

/// S20 — pilotage de la session en cartes : active (frise, effectif, dû),
/// tarif par tête, brouillon de reconduction, puis clôturées en lecture
/// seule. La clôture est un **acte manuel** (A22/D35) : le bouton n'existe
/// que sur la session active, aucun déclenchement par la date.
class SessionsListPage extends ConsumerWidget {
  const SessionsListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(sessionsClasseesProvider);
    final active = sessions
        .where((s) => s.statut == StatutSession.active && s.id != null)
        .firstOrNull;
    final brouillon = sessions
        .where((s) => s.statut == StatutSession.brouillon && s.id != null)
        .firstOrNull;
    final cloturees = sessions
        .where((s) => s.statut == StatutSession.cloturee)
        .toList();

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.s),
      children: [
        if (sessions.isEmpty)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.l),
            child: Text(AppTexts.aucuneSession),
          ),
        if (active != null) ...[
          _CarteSessionActive(
            session: active,
            onSnack: (message) => _snack(context, message),
          ),
          _CarteTarif(sessionId: active.id!),
        ],
        if (brouillon != null)
          _CarteBrouillon(
            session: brouillon,
            onAction: (action) =>
                _actionBrouillon(context, ref, action, brouillon),
          ),
        if (cloturees.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.l,
              bottom: AppSpacing.xs,
            ),
            child: Text(
              AppTexts.sessionsCloturees,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          for (final s in cloturees)
            Card(
              key: Key('ligne-session-cloturee-${s.id}'),
              margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              clipBehavior: Clip.antiAlias,
              child: RubanStatut(
                couleur: couleurStatutSession(
                  context,
                  statutSessionUi(s.statut),
                ),
                enfant: ListTile(
                  title: Text(s.libelle),
                  subtitle: Text(
                    AppTexts.periodeSession(
                      AppFormats.date(s.dateDebut),
                      AppFormats.date(s.dateFin),
                      s.nbMois,
                    ),
                  ),
                  trailing: StatusChip(statutSessionUi(s.statut)),
                  // Lecture seule : un détail, jamais le menu d'actions.
                  onTap: () => _detailCloturee(context, s),
                ),
              ),
            ),
        ],
        const SizedBox(height: AppSpacing.l),
        FilledButton.icon(
          key: const Key('bouton-nouvelle-session'),
          icon: const Icon(Icons.add),
          label: const Text(AppTexts.nouvelleSession),
          onPressed: () => context.push('/plus/sessions/nouvelle'),
        ),
        const SizedBox(height: AppSpacing.l),
      ],
    );
  }

  void _actionBrouillon(
    BuildContext context,
    WidgetRef ref,
    String action,
    Session session,
  ) {
    final id = session.id!;
    switch (action) {
      case 'reconduction':
        // L'assistant travaille sur la session courante : basculer la
        // sélection sur le brouillon avant d'ouvrir S23.
        ref.read(activeSessionProvider.notifier).selectionner(id);
        context.push('/plus/reconduction');
      case 'modifier':
        context.push('/plus/sessions/$id/modifier');
      case 'valider':
        _valider(context, ref, id);
      case 'supprimer':
        _supprimer(context, ref, id);
    }
  }

  /// Détail lecture seule d'une session clôturée : récap figé, aucune action.
  Future<void> _detailCloturee(BuildContext context, Session session) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.l),
            child: Column(
              key: const Key('detail-session-cloturee'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        session.libelle,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    StatusChip(statutSessionUi(session.statut)),
                  ],
                ),
                const SizedBox(height: AppSpacing.s),
                Text(
                  AppTexts.periodeSession(
                    AppFormats.date(session.dateDebut),
                    AppFormats.date(session.dateFin),
                    session.nbMois,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Future<void> _supprimer(BuildContext context, WidgetRef ref, int id) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: const Text(AppTexts.confirmerSuppressionBrouillon),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(AppTexts.annuler),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(AppTexts.supprimer),
          ),
        ],
      ),
    );
    if (confirme != true || !context.mounted) return;
    try {
      await ref
          .read(sessionServiceProvider)
          .supprimerBrouillon(
            id,
            auteur: auteurIdCourant(ref),
            date: ref.read(horlogeProvider)(),
          );
      // Si la session supprimée était la sélection courante, on la retire.
      if (ref.read(sessionCouranteProvider)?.id == id) {
        ref.read(activeSessionProvider.notifier).retirer();
      }
      if (context.mounted) _snack(context, AppTexts.brouillonSupprime);
    } catch (e) {
      if (context.mounted) _snack(context, messageErreur(e));
    }
  }

  Future<void> _valider(BuildContext context, WidgetRef ref, int id) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: const Text(AppTexts.confirmerValidationSession),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(AppTexts.annuler),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(AppTexts.valider),
          ),
        ],
      ),
    );
    if (confirme != true || !context.mounted) return;
    try {
      await ref
          .read(sessionServiceProvider)
          .validerSession(
            id,
            auteur: auteurIdCourant(ref),
            date: ref.read(horlogeProvider)(),
          );
      // Rattrapage immédiat (arbitrage 19/12/2026) : valider une session
      // déclenche l'automate dans la foulée — l'onglet Mois n'attend plus un
      // redémarrage de l'app. Erreurs silencieuses : les listes se recalculent
      // d'elles-mêmes (même politique qu'au démarrage).
      try {
        await ref.read(ouvertureMoisServiceProvider).openMonth();
      } catch (_) {}
      if (context.mounted) {
        _snack(context, AppTexts.sessionValidee);
      }
    } catch (e) {
      if (context.mounted) _snack(context, messageErreur(e));
    }
  }

  void _snack(BuildContext context, String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));
}

/// Carte « Session active » : frise des mois, effectif inscrit, dû mensuel,
/// et bouton de clôture manuelle avec récap (A22).
class _CarteSessionActive extends ConsumerWidget {
  const _CarteSessionActive({required this.session, required this.onSnack});

  final Session session;
  final void Function(String message) onSnack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = session.id!;
    final theme = Theme.of(context);
    final maintenant = ref.watch(horlogeProvider)();
    return Card(
      key: const Key('carte-session-active'),
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.s),
      clipBehavior: Clip.antiAlias,
      child: RubanStatut(
        couleur: couleurStatutSession(context, statutSessionUi(session.statut)),
        enfant: Padding(
          padding: const EdgeInsets.all(AppSpacing.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      session.libelle,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  StatusChip(statutSessionUi(session.statut)),
                ],
              ),
              Text(
                AppTexts.periodeSession(
                  AppFormats.date(session.dateDebut),
                  AppFormats.date(session.dateFin),
                  session.nbMois,
                ),
                style: theme.textTheme.bodySmall,
              ),
              // 30/12 : active expirée = avertissement distinct, même texte
              // que l'accueil (« terminée depuis le … — à clôturer »).
              if (sessionTermee(session, maintenant)) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  AppTexts.sessionTermeeDepuis(
                    AppFormats.date(session.dateFin),
                  ),
                  key: const Key('alerte-session-termee'),
                  style: TextStyle(
                    color: AppSemantiques.de(context).sortie,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.s),
              ref
                  .watch(echeancierProvider(id))
                  .when(
                    data: (mois) =>
                        MonthStrip(key: const Key('month-strip'), mois: mois),
                    // Pas de spinner : le chargement ne doit jamais bloquer
                    // `pumpAndSettle` (piège fake-async hérité de 6.1).
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => const SizedBox.shrink(),
                  ),
              ref
                  .watch(effectifInscritProvider(id))
                  .when(
                    data: (n) => Text(AppTexts.famillesInscrites(n)),
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => const SizedBox.shrink(),
                  ),
              ref
                  .watch(duMensuelProvider(id))
                  .when(
                    data: (v) =>
                        Text(AppTexts.duMensuel(AppFormats.montant(v))),
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => const SizedBox.shrink(),
                  ),
              const SizedBox(height: AppSpacing.s),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  // Le seul bouton de clôture de l'écran (jamais sur brouillon
                  // ni clôturée) — A22 : déclenchement uniquement par l'humain.
                  key: const Key('bouton-cloturer'),
                  icon: const Icon(Icons.lock_outline),
                  label: const Text(AppTexts.cloturer),
                  onPressed: () => _confirmerCloture(context, ref, id),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmerCloture(
    BuildContext context,
    WidgetRef ref,
    int id,
  ) async {
    final confirme = await showConfirmSheet(
      context,
      titre: AppTexts.cloturerSessionTitre,
      recap: _RecapCloture(sessionId: id),
      boutonConfirmer: AppTexts.cloturer,
      sheetKey: const Key('confirm-sheet-cloture'),
    );
    if (confirme != true || !context.mounted) return;
    try {
      // La commande signe l'audit (T3) : rien à tracer ici.
      await cloturerSessionCommand(ref, id);
      if (context.mounted) onSnack(AppTexts.sessionCloturee);
    } catch (e) {
      if (context.mounted) onSnack(messageErreur(e));
    }
  }
}

/// Récap de la feuille de clôture : mois ouverts, arriéré, crédits. Les
/// totaux arriéré/crédit sont des **folds purement d'affichage** sur les
/// lectures globales existantes (pas de nouvelle lecture SQL dédiée — les
/// sommes ne portent aucune décision métier).
class _RecapCloture extends ConsumerWidget {
  const _RecapCloture({required this.sessionId});

  final int sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nbOuverts = ref
        .watch(echeancierProvider(sessionId))
        .value
        ?.where((m) => m.estOuvert)
        .length;
    final arriere = ref
        .watch(retardsFamillesProvider)
        .value
        ?.fold<int>(0, (t, r) => t + r.manque.value);
    final credits = ref
        .watch(soldesFamillesProvider)
        .value
        ?.entries
        .where((e) => e.value > 0)
        .fold<int>(0, (t, e) => t + e.value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (nbOuverts != null) Text(AppTexts.clotureRecapMois(nbOuverts)),
        if (arriere != null)
          Text(AppTexts.clotureRecapArriere(AppFormats.montant(arriere))),
        if (credits != null)
          Text(AppTexts.clotureRecapCredits(AppFormats.montant(credits))),
      ],
    );
  }
}

/// Carte « Tarif par tête » : montant en vigueur, bouton vers la feuille S22
/// (`ouvrirFeuilleTarif`) et historique dépliable.
class _CarteTarif extends ConsumerWidget {
  const _CarteTarif({required this.sessionId});

  final int sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    // Montant en vigueur de la session courante (Provider existant : le
    // plus récent des barèmes utilisés, jamais une version abandonnée).
    final courant = ref.watch(baremeCourantProvider);
    return Card(
      key: const Key('carte-tarif'),
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.s),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppTexts.tarifParTete, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              courant == null
                  ? AppTexts.montantVide
                  : AppTexts.tarifDepuis(
                      AppFormats.montant(courant.montant.value),
                      AppFormats.mois(courant.dateDebut),
                    ),
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.s),
            OutlinedButton.icon(
              icon: const Icon(Icons.payments_outlined),
              label: const Text(AppTexts.changerTarif),
              onPressed: () => ouvrirFeuilleTarif(context, ref, sessionId),
            ),
            ref
                .watch(historiqueBaremeProvider(sessionId))
                .when(
                  data: (liste) => ExpansionTile(
                    title: const Text(AppTexts.historique),
                    children: [
                      for (final b in liste)
                        ListTile(
                          title: Text(
                            AppTexts.tarifHistoriqueLigne(
                              AppFormats.montant(b.montant.value),
                              AppFormats.date(b.dateDebut),
                              b.dateFin == null
                                  ? null
                                  : AppFormats.date(b.dateFin!),
                            ),
                          ),
                        ),
                    ],
                  ),
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => const SizedBox.shrink(),
                ),
          ],
        ),
      ),
    );
  }
}

/// Carte « Brouillon » : compteur de reconduction et accès à l'assistant S23.
class _CarteBrouillon extends ConsumerWidget {
  const _CarteBrouillon({required this.session, required this.onAction});

  final Session session;
  final void Function(String action) onAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = session.id!;
    final theme = Theme.of(context);
    final precedente = sessionPrecedente(
      ref.watch(sessionsClasseesProvider),
      session,
    );
    return Card(
      key: const Key('carte-brouillon-reconduction'),
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.s),
      clipBehavior: Clip.antiAlias,
      child: RubanStatut(
        couleur: couleurStatutSession(context, statutSessionUi(session.statut)),
        enfant: Padding(
          padding: const EdgeInsets.all(AppSpacing.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      session.libelle,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  StatusChip(statutSessionUi(session.statut)),
                  PopupMenuButton<String>(
                    tooltip: AppTexts.modifier,
                    icon: const Icon(Icons.more_vert),
                    onSelected: onAction,
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        // 30/12 : le gros bouton « Continuer » de la carte a
                        // laissé place à cette entrée du menu ⋯ (mêmes effets).
                        value: 'reconduction',
                        child: Text(AppTexts.continuerReconduction),
                      ),
                      PopupMenuItem(
                        value: 'modifier',
                        child: Text(AppTexts.modifier),
                      ),
                      PopupMenuItem(
                        value: 'valider',
                        child: Text(AppTexts.valider),
                      ),
                      PopupMenuItem(
                        value: 'supprimer',
                        child: Text(AppTexts.supprimer),
                      ),
                    ],
                  ),
                ],
              ),
              if (precedente?.id != null)
                _CompteurReconduction(
                  brouillonId: id,
                  precedenteId: precedente!.id!,
                  libelle: session.libelle,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ligne « {libellé} · {reconduites} / {total} familles reconduites ».
class _CompteurReconduction extends ConsumerWidget {
  const _CompteurReconduction({
    required this.brouillonId,
    required this.precedenteId,
    required this.libelle,
  });

  final int brouillonId;
  final int precedenteId;
  final String libelle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(
          reconduitesBrouillonProvider((
            brouillonId: brouillonId,
            precedenteId: precedenteId,
          )),
        )
        .when(
          data: (c) =>
              Text(AppTexts.reconduitesResume(libelle, c.reconduites, c.total)),
          loading: () => const SizedBox.shrink(),
          error: (_, _) => const SizedBox.shrink(),
        );
  }
}
