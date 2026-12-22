import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../composition/providers.dart';
import '../../core/format/app_formats.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/confirm_sheet.dart';
import '../../core/widgets/empty_state.dart';
import '../../domain/errors.dart';
import '../../domain/models/famille.dart';
import '../../domain/models/session.dart';
import '../active_session_provider.dart';
import '../auth_controller.dart' show auteurIdCourant;
import '../familles_controllers.dart'
    show membresAvecNomProvider, soldesFamillesProvider;
import '../sessions_controllers.dart' show historiqueBaremeProvider;
import '../ui_mapper.dart';
import '../versement_controllers.dart' show retardsFamillesProvider;

/// Session précédente de la courante : celle qui se termine le plus tard
/// avant son début (base de la reconduction §4.5).
Session? sessionPrecedente(List<Session> sessions, Session? courante) {
  if (courante == null) return null;
  final candidates =
      sessions
          .where(
            (s) =>
                s.id != courante.id && !s.dateFin.isAfter(courante.dateDebut),
          )
          .toList()
        ..sort((a, b) => b.dateFin.compareTo(a.dateFin));
  return candidates.firstOrNull;
}

/// Session la plus récente strictement antérieure à la courante, ou null.
final sessionPrecedenteProvider = Provider<Session?>((ref) {
  final liste = ref.watch(sessionsProvider).value;
  if (liste == null) return null;
  return sessionPrecedente(liste, ref.watch(sessionCouranteProvider));
});

/// Familles actives de la session précédente (candidates à la reconduction).
final famillesReconduisablesProvider = StreamProvider<List<Famille>>((ref) {
  final precedente = ref.watch(sessionPrecedenteProvider);
  if (precedente?.id == null) return Stream.value(const []);
  return ref
      .watch(reconductionServiceProvider)
      .watchFamillesActives(precedente!.id!);
});

/// État coché = **état en base** : familles ayant une adhésion cotisation
/// `planifiee` dans la session cible. Aucune sélection locale : quitter la
/// page et revenir retrouve les coches (chaque geste est persisté sitôt posé).
final reconduitesIdsProvider = StreamProvider.family<List<int>, int>(
  (ref, sessionId) =>
      ref.watch(databaseProvider).watchReconduitesBrouillonIds(sessionId),
);

/// Effectif prévisionnel d'une famille au 1ᵉʳ du mois courant.
final effectifPrevisionnelProvider = FutureProvider.family<int, int>((
  ref,
  familleId,
) {
  final maintenant = ref.watch(horlogeProvider)();
  return ref
      .watch(membershipServiceProvider)
      .effectifAu(familleId, DateTime(maintenant.year, maintenant.month));
});

/// S23 — assistant de reconduction en trois étapes (① Session · ② Familles ·
/// ③ Récap, A20/A21) : chaque coche/décoche est **persistée immédiatement**
/// (le moteur rejoue, quitter ne perd rien) ; la validation du brouillon
/// passe par `ConfirmSheet` puis `validerSession` (audit dans le service).
class ReconductionPage extends ConsumerStatefulWidget {
  const ReconductionPage({super.key});

  @override
  ConsumerState<ReconductionPage> createState() => _ReconductionPageState();
}

class _ReconductionPageState extends ConsumerState<ReconductionPage> {
  static const _cercles = ['①', '②', '③'];

  int _etape = 0;
  bool _enCours = false;

  @override
  Widget build(BuildContext context) {
    final courante = ref.watch(sessionCouranteProvider);
    if (courante == null) {
      return const Center(child: Text(AppTexts.aucuneSession));
    }
    return Column(
      children: [
        _barreEtapes(context),
        Expanded(
          child: switch (_etape) {
            0 => _etapeSession(courante),
            1 => _etapeFamilles(courante),
            _ => _etapeRecap(courante),
          },
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.m),
            child: _barreActions(courante),
          ),
        ),
      ],
    );
  }

  // --- Barre d'étapes (navigable dans les deux sens) --------------------------

  Widget _barreEtapes(BuildContext context) {
    final labels = [
      AppTexts.etapeSession,
      AppTexts.etapeFamilles,
      AppTexts.etapeRecap,
    ];
    final theme = Theme.of(context);
    return Padding(
      key: const Key('stepper-reconduction'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.m,
        vertical: AppSpacing.s,
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.m),
            Expanded(
              child: InkWell(
                key: Key('etape-$i'),
                onTap: () => setState(() => _etape = i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: Text(
                    '${_cercles[i]} ${labels[i]}',
                    textAlign: TextAlign.center,
                    style: i == _etape
                        ? theme.textTheme.titleMedium
                        : theme.textTheme.bodyMedium,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _barreActions(Session courante) {
    switch (_etape) {
      case 0:
        return AppButton(
          key: const Key('bouton-etape-suivant'),
          label: AppTexts.continuer,
          variante: VarianteButton.primaire,
          onPressed: () => setState(() => _etape = 1),
        );
      case 1:
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const Key('bouton-etape-precedente'),
                onPressed: () => setState(() => _etape = 0),
                child: const Text(AppTexts.precedent),
              ),
            ),
            const SizedBox(width: AppSpacing.s),
            Expanded(
              child: AppButton(
                key: const Key('bouton-etape-suivant'),
                label: AppTexts.suivant,
                variante: VarianteButton.primaire,
                onPressed: () => setState(() => _etape = 2),
              ),
            ),
          ],
        );
      default:
        // La validation n'a de sens que sur un brouillon (l'assistant ouvert
        // sur une session active reconduit directement : rien à valider).
        if (!courante.estBrouillon) return const SizedBox.shrink();
        return AppButton(
          key: const Key('bouton-valider-session'),
          label: AppTexts.validerLaSession,
          variante: VarianteButton.primaire,
          onPressed: _enCours ? null : () => _valider(courante),
        );
    }
  }

  // --- ① Session ----------------------------------------------------------------

  Widget _etapeSession(Session courante) {
    final precedente = ref.watch(sessionPrecedenteProvider);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.m),
      children: [
        if (precedente != null) ...[
          _blocSession(precedente),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Icon(Icons.arrow_downward),
          ),
        ],
        _blocSession(courante),
      ],
    );
  }

  Widget _blocSession(Session s) {
    final theme = Theme.of(context);
    return Card(
      key: Key('bloc-session-${s.id}'),
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.libelle, style: theme.textTheme.titleMedium),
            Text(
              AppTexts.periodeSession(
                AppFormats.date(s.dateDebut),
                AppFormats.date(s.dateFin),
                s.nbMois,
              ),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  // --- ② Familles -----------------------------------------------------------------

  Widget _etapeFamilles(Session courante) {
    if (ref.watch(sessionPrecedenteProvider) == null) {
      return const EmptyState(message: AppTexts.reconductionSansPrecedente);
    }
    final cochees =
        ref.watch(reconduitesIdsProvider(courante.id!)).value ?? const <int>[];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  AppTexts.recapFamillesReconduites(cochees.length),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              TextButton(
                key: const Key('bouton-tout-cocher'),
                onPressed: _enCours ? null : () => _toutCocher(courante),
                child: const Text(AppTexts.toutCocher),
              ),
              TextButton(
                key: const Key('bouton-tout-decocher'),
                onPressed: _enCours ? null : () => _toutDecocher(courante),
                child: const Text(AppTexts.toutDecocher),
              ),
            ],
          ),
        ),
        Expanded(
          child: ref
              .watch(famillesReconduisablesProvider)
              .when(
                // Pas de spinner : un indicateur infini ne répond jamais sous
                // fake-async et le chargement ne doit rien bloquer.
                loading: () => const SizedBox.shrink(),
                error: (e, _) => Center(child: Text(messageErreur(e))),
                data: (liste) {
                  if (liste.isEmpty) {
                    return const EmptyState(
                      message: AppTexts.reconductionAucune,
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.m,
                    ),
                    children: [
                      for (final f in liste)
                        _ligne(f, courante, cochees.contains(f.id)),
                    ],
                  );
                },
              ),
        ),
      ],
    );
  }

  Widget _ligne(Famille f, Session courante, bool cochee) {
    final effectif = ref.watch(effectifPrevisionnelProvider(f.id!));
    final arriere = ref
        .watch(retardsFamillesProvider)
        .value
        ?.where((r) => r.familleId == f.id)
        .fold<int>(0, (t, r) => t + r.manque.value);
    final credit = ref.watch(soldesFamillesProvider).value?[f.id];
    return CheckboxListTile(
      key: Key('reconduire-famille-${f.id}'),
      value: cochee,
      // La bascule écrit tout de suite (coche = planifiée en base) ; le
      // direct-refresh du stream repeint la case — aucun état local ici.
      onChanged: _enCours ? null : (_) => _basculer(courante, f.id!, !cochee),
      title: Row(
        children: [
          Expanded(child: Text(f.nom)),
          IconButton(
            key: Key('modifier-famille-${f.id}'),
            icon: const Icon(Icons.edit_outlined),
            tooltip: AppTexts.modifier,
            onPressed: () => _feuilleMembres(f),
          ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          effectif.when(
            loading: () => const SizedBox.shrink(),
            error: (e, _) => Text(messageErreur(e)),
            data: (n) => Text(AppTexts.nbTetes(n)),
          ),
          if ((arriere ?? 0) > 0)
            Text(AppTexts.repereArriere(AppFormats.montant(arriere!))),
          if ((credit ?? 0) > 0)
            Text(AppTexts.repereCredit(AppFormats.montant(credit!))),
        ],
      ),
    );
  }

  /// Bascule d'une coche. Les refus « déjà inscrite » / « aucune reconduction
  /// en attente » sont des états déjà atteints (course de rafraîchissement) :
  /// le stream porte la vérité, ce n'est pas un échec à afficher.
  Future<void> _basculer(Session cible, int familleId, bool coche) async {
    final service = ref.read(reconductionServiceProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (coche) {
        await service.reconduireFamille(
          familleId: familleId,
          nouvelleSessionId: cible.id!,
        );
      } else {
        await service.annulerReconduction(
          familleId: familleId,
          sessionId: cible.id!,
          auteur: auteurIdCourant(ref),
          date: ref.read(horlogeProvider)(),
        );
      }
    } on ValidationError catch (e) {
      final dejaVu =
          e.message.contains('déjà inscrite') ||
          e.message.toLowerCase().contains('reconduction en attente');
      if (!dejaVu) {
        messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  }

  /// « Tout cocher » : le bloc atomique ne porte que les familles non encore
  /// cochées (les déjà planifiées seraient un doublon refusé par le moteur).
  Future<void> _toutCocher(Session cible) async {
    final liste = ref.read(famillesReconduisablesProvider).value ?? const [];
    final cochees =
        ref.read(reconduitesIdsProvider(cible.id!)).value ?? const <int>[];
    final aFaire = liste
        .map((f) => f.id!)
        .where((id) => !cochees.contains(id))
        .toList();
    if (aFaire.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(reconductionServiceProvider)
          .reconduireEnBloc(nouvelleSessionId: cible.id!, familleIds: aFaire);
    } catch (e) {
      // Échec atomique : aucune famille à moitié reconduite.
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  }

  /// « Tout décocher » : annulation famille par famille (une transaction et
  /// une ligne d'audit par famille) ; un refus n'arrête pas les autres.
  Future<void> _toutDecocher(Session cible) async {
    final cochees = [
      ...ref.read(reconduitesIdsProvider(cible.id!)).value ?? const <int>[],
    ];
    if (cochees.isEmpty) return;
    final service = ref.read(reconductionServiceProvider);
    final messenger = ScaffoldMessenger.of(context);
    for (final id in cochees) {
      try {
        await service.annulerReconduction(
          familleId: id,
          sessionId: cible.id!,
          auteur: auteurIdCourant(ref),
          date: ref.read(horlogeProvider)(),
        );
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
      }
    }
  }

  /// Feuille membres en **lecture seule** : le moteur attache l'adhésion
  /// membre à la session courante de la famille, jamais au brouillon —
  /// l'ajout reste dans la fiche de la famille (ruling contrôleur 6.4).
  Future<void> _feuilleMembres(Famille f) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _FeuilleMembres(famille: f),
  );

  // --- ③ Récap ---------------------------------------------------------------------

  Widget _etapeRecap(Session courante) {
    final familles =
        ref.watch(famillesReconduisablesProvider).value ?? const <Famille>[];
    final cochees =
        ref.watch(reconduitesIdsProvider(courante.id!)).value ?? const <int>[];
    final retenues = familles.where((f) => cochees.contains(f.id)).toList();
    final effectifTotal = retenues.fold<int>(
      0,
      (t, f) => t + (ref.watch(effectifPrevisionnelProvider(f.id!)).value ?? 0),
    );
    // Tarif du brouillon : le barème le plus récent de la session cible.
    final historique =
        ref.watch(historiqueBaremeProvider(courante.id!)).value ?? const [];
    final tarif = historique.isEmpty
        ? 0
        : historique
              .reduce((a, b) => a.dateDebut.isAfter(b.dateDebut) ? a : b)
              .montant
              .value;
    final retards = ref.watch(retardsFamillesProvider).value ?? const [];
    final soldes = ref.watch(soldesFamillesProvider).value ?? const {};
    final arriere = retenues.fold<int>(
      0,
      (t, f) =>
          t +
          retards
              .where((r) => r.familleId == f.id)
              .fold<int>(0, (s, r) => s + r.manque.value),
    );
    final credits = retenues.fold<int>(
      0,
      (t, f) =>
          t + (soldes[f.id] != null && soldes[f.id]! > 0 ? soldes[f.id]! : 0),
    );
    final theme = Theme.of(context);
    return ListView(
      key: const Key('recap-reconduction'),
      padding: const EdgeInsets.all(AppSpacing.m),
      children: [
        Text(courante.libelle, style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.s),
        Text(AppTexts.recapFamillesReconduites(retenues.length)),
        Text(AppTexts.recapEffectifTotal(effectifTotal)),
        Text(AppTexts.recapDuEstime(AppFormats.montant(effectifTotal * tarif))),
        Text(AppTexts.recapArrieresReportes(AppFormats.montant(arriere))),
        Text(AppTexts.recapCreditsReportes(AppFormats.montant(credits))),
      ],
    );
  }

  // --- Validation ---------------------------------------------------------------------

  Future<void> _valider(Session courante) async {
    setState(() => _enCours = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final confirme = await showConfirmSheet(
        context,
        titre: AppTexts.validerLaSession,
        recap: const Text(AppTexts.confirmerValidationSession),
        boutonConfirmer: AppTexts.valider,
        sheetKey: const Key('confirm-sheet-valider-session'),
      );
      if (confirme != true) return;
      // La commande signe l'audit (T3) : rien à tracer ici.
      await ref
          .read(sessionServiceProvider)
          .validerSession(
            courante.id!,
            auteur: auteurIdCourant(ref),
            date: ref.read(horlogeProvider)(),
          );
      // Rattrapage immédiat comme en S20 : les mois déjà échus s'ouvrent dans
      // la foulée ; erreurs silencieuses, les listes se recalculent seules.
      try {
        await ref.read(ouvertureMoisServiceProvider).openMonth();
      } catch (_) {}
      messenger.showSnackBar(
        const SnackBar(content: Text(AppTexts.sessionValidee)),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }
}

/// Membres de la famille, en lecture seule : la liste est réactive, l'ajout
/// est désactivé avec son explication (S23 ne touche pas aux membres).
class _FeuilleMembres extends ConsumerWidget {
  const _FeuilleMembres({required this.famille});

  final Famille famille;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membres = ref.watch(membresAvecNomProvider(famille.id!));
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.l),
        child: Column(
          key: const Key('feuille-membres-reconduction'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${famille.nom} · ${AppTexts.membres}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  key: const Key('bouton-fermer-membres'),
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            Flexible(
              child: membres.when(
                loading: () => const SizedBox.shrink(),
                error: (e, _) => Text(messageErreur(e)),
                data: (liste) => ListView(
                  shrinkWrap: true,
                  children: [
                    for (final m in liste.where((m) => m.adhesion.estEnCours))
                      ListTile(
                        key: Key('membre-${m.adhesion.id}'),
                        title: Text(m.nom),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            OutlinedButton.icon(
              key: const Key('bouton-ajouter-membre'),
              icon: const Icon(Icons.add),
              label: const Text(AppTexts.ajouterMembrePlus),
              // Désactivé volontairement : voir la mention ci-dessous.
              onPressed: null,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              AppTexts.membreAjoutBrouillonInterdit,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
