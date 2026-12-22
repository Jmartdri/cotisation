import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../composition/providers.dart';
import '../../core/format/app_formats.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/impact_preview.dart';
import '../../core/widgets/month_strip.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/datasources/database.dart'
    show MoisFamille, RetardFamille, TransactionEntry;
import '../../domain/models/adhesion_famille.dart';
import '../../domain/models/famille.dart';
import '../../domain/services/membership_service.dart' show MembershipService;
import '../../domain/values/date_effects.dart' show moisSuivant, premierDuMois;
import '../../domain/values/motifs.dart';
import '../../domain/values/statuts.dart';
import '../active_session_provider.dart' show sessionCouranteProvider;
import '../ecriture_detail_sheet.dart';
import '../familles_controllers.dart';
import '../mois_detail_feuille.dart';
import '../ouverture_mois_controllers.dart' show StatutObligationUi;
import '../sessions_controllers.dart'
    show baremeCourantProvider, echeancierProvider;
import '../ui_mapper.dart';
import '../versement_controllers.dart' show retardsFamillesProvider;

/// S04 — Fiche famille en HUB (6.5) : en-tête à trois chiffres (lectures
/// seules), frise des mois de la famille, bandeau de changements à venir,
/// onglets Mois · Membres · Argent, barre d'actions fixe (Versement ·
/// + Membre · ⋯). Famille sortie : en-tête grisé, bandeaux date et crédit
/// en attente, « + Membre » masqué, Versement conservé (recouvrement).
/// Consultation éternelle (D19).
class FamilleDetailPage extends ConsumerWidget {
  const FamilleDetailPage({required this.familleId, super.key});

  final int familleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(familleDetailProvider(familleId));
    return detail.when(
      // Loading → rien (contrat 6.5 : jamais de spinner sous pumpAndSettle).
      loading: () => const Scaffold(body: SizedBox.shrink()),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text(AppTexts.familles)),
        body: Center(child: Text(messageErreur(e))),
      ),
      data: (d) => _hub(context, ref, d.famille),
    );
  }

  Widget _hub(BuildContext context, WidgetRef ref, Famille famille) {
    final sortie = !famille.estActive;
    final credit = ref.watch(soldeFamilleProvider(familleId));
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Expanded(
              child: Text(
                famille.nom,
                style: sortie
                    ? const TextStyle(
                        color: Colors.grey,
                        fontWeight: FontWeight.w500,
                      )
                    : null,
              ),
            ),
            FamilleStatusChip(statutFamilleUi(famille.statut)),
          ],
        ),
      ),
      body: DefaultTabController(
        length: 3,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.m),
                children: [
                  _entete(context, ref, famille, credit),
                  if (sortie) _bandeauSortie(context, ref),
                  if (sortie) _bandeauCreditSortie(context, credit),
                  _friseFamille(context, ref),
                  _bandeauChangements(context, ref),
                ],
              ),
            ),
            TabBar(
              tabs: const [
                Tab(key: Key('onglet-mois'), text: AppTexts.ongletMois),
                Tab(key: Key('onglet-membres'), text: AppTexts.ongletMembres),
                Tab(key: Key('onglet-argent'), text: AppTexts.ongletArgent),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _ongletMois(context, ref),
                  _ongletMembres(context, ref, famille),
                  _ongletArgent(context, ref),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _barreActions(context, ref, famille, credit),
    );
  }

  // ------------------------------------------------------------- en-tête S04

  /// Trois chiffres lus (D29/D34, aucune arithmétique d'écran) : reste dû
  /// (ambre si > 0), crédit (bleu si > 0), cotisation mensuelle avec le
  /// sous-titre « {n} × {tarif} » (effectif actuel — règle 12).
  Widget _entete(
    BuildContext context,
    WidgetRef ref,
    Famille famille,
    AsyncValue<int> credit,
  ) {
    final sortie = !famille.estActive;
    final s = AppSemantiques.de(context);
    final solde = credit.value;
    final retards = ref.watch(retardsFamillesProvider);
    final resteDu = retards.hasValue
        ? retards.requireValue
              .where((r) => r.familleId == familleId)
              .fold<int>(0, (t, r) => t + r.manque.value)
        : null;
    final effectif = ref.watch(effectifFamilleProvider(familleId));
    final tarif = ref.watch(baremeCourantProvider)?.montant.value;
    final mensuel = effectif.hasValue && tarif != null
        ? effectif.requireValue * tarif
        : null;
    return Card(
      // Famille sortie : en-tête grisé (marbre A7), plus que le passé.
      color: sortie
          ? Theme.of(context).colorScheme.surfaceContainerHighest
          : null,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          key: const Key('entete-trois-chiffres'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppFormats.date(famille.dateCreation)),
            const SizedBox(height: AppSpacing.s),
            Row(
              children: [
                Expanded(
                  child: _chiffre(
                    contexte: context,
                    titre: AppTexts.resteDu,
                    valeur: resteDu == null
                        ? null
                        : AppFormats.montant(resteDu),
                    couleur: (resteDu ?? 0) > 0 ? s.attention : null,
                  ),
                ),
                Expanded(
                  child: _chiffre(
                    contexte: context,
                    titre: AppTexts.credit,
                    valeur: solde == null ? null : AppFormats.montant(solde),
                    couleur: (solde ?? 0) > 0 ? s.info : null,
                  ),
                ),
                Expanded(
                  child: _chiffre(
                    contexte: context,
                    titre: AppTexts.parMois,
                    valeur: mensuel == null
                        ? null
                        : AppFormats.montant(mensuel),
                    sousTitre: effectif.hasValue && tarif != null
                        ? AppTexts.cotisationSousTitre(
                            effectif.requireValue,
                            _sansUnite(AppFormats.montant(tarif)),
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chiffre({
    required BuildContext contexte,
    required String titre,
    String? valeur,
    Color? couleur,
    String? sousTitre,
  }) {
    final theme = Theme.of(contexte);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titre, style: theme.textTheme.labelMedium),
        Text(
          valeur ?? AppTexts.montantVide,
          style: theme.textTheme.titleMedium?.copyWith(
            color: couleur,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        if (sousTitre != null)
          Text(sousTitre, style: theme.textTheme.bodySmall),
      ],
    );
  }

  // -------------------------------------------------- frise des mois famille

  /// Une pastille par mois de la session (états lus — voir `watchMoisFamille`) ;
  /// le tap pousse S06 (branché T3), les mois non facturés restent inertes.
  Widget _friseFamille(BuildContext context, WidgetRef ref) {
    final lignes = ref.watch(moisFamilleProvider(familleId));
    return lignes.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Text(messageErreur(e)),
      data: (mois) {
        if (mois.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
          child: MonthStrip.etats(
            key: const Key('month-strip-famille'),
            puces: [for (final m in mois) _puce(context, ref, m)],
          ),
        );
      },
    );
  }

  PuceMois _puce(BuildContext context, WidgetRef ref, MoisFamille l) {
    final etat = !l.facturee
        ? (l.statutMois == StatutSessionMois.aVenir
              ? EtatPuceMois.aVenir
              : EtatPuceMois.enAttente)
        : l.annulee
        ? EtatPuceMois.annule
        : l.manque <= 0
        ? EtatPuceMois.solde
        : l.paye > 0
        ? EtatPuceMois.partiel
        : EtatPuceMois.enAttente;
    return PuceMois(
      etiquette: AppTexts.moisCourt[l.debut.month - 1],
      tooltip: AppFormats.mois(l.debut),
      etat: etat,
      complement: etat == EtatPuceMois.partiel
          ? AppFormats.montant(l.manque)
          : null,
      // Tap → S06 (feuille détail du mois, T3) ; un mois non facturé (à
      // venir) n'a rien à détailler — pastille inerte, jamais un crash.
      onTap: l.facturee
          ? () => showMoisDetailSheet(context, ref, l, familleId: familleId)
          : null,
    );
  }

  // ------------------------------------------------ bandeaux (sortie, futur)

  /// Bandeau « Famille sortie le {date} » — date LUE (départ de la dernière
  /// tête, §4.6) ; « Réactiver » n'existe pas (O3 non tranché, A7).
  Widget _bandeauSortie(BuildContext context, WidgetRef ref) {
    final date = ref.watch(dateSortieFamilleProvider(familleId));
    final texte = date.value != null
        ? AppTexts.familleSortieLe(AppFormats.date(date.value!))
        : AppTexts.familleSortie;
    return _bandeau(
      cle: const Key('bandeau-sortie'),
      icone: Icons.logout,
      couleur: AppSemantiques.de(context).sortie,
      texte: texte,
    );
  }

  /// Bandeau bleu « Crédit {m} en attente » + bouton Rembourser (S18,
  /// motif `rembourse_credit`) — le crédit d'une famille sortie s'éteint,
  /// il doit rester remboursable (jamais perdu).
  Widget _bandeauCreditSortie(BuildContext context, AsyncValue<int> credit) {
    final c = credit.value;
    if (c == null || c <= 0) return const SizedBox.shrink();
    final s = AppSemantiques.de(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Container(
        key: const Key('bandeau-credit-sortie'),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: s.info.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadius.m),
        ),
        child: Row(
          children: [
            Icon(Icons.savings_outlined, size: AppSizes.icone, color: s.info),
            const SizedBox(width: AppSpacing.s),
            Expanded(
              child: Text(
                AppTexts.creditEnAttenteBandeau(AppFormats.montant(c)),
              ),
            ),
            FilledButton.tonal(
              key: const Key('bouton-rembourser-credit'),
              onPressed: () => context.push(
                '/decaissement/nouveau?familleId=$familleId'
                '&motif=rembourseCredit',
              ),
              child: const Text(AppTexts.rembourser),
            ),
          ],
        ),
      ),
    );
  }

  /// Bandeau des changements à venir (masqué sans mouvement de membres) :
  /// « Au 1ᵉʳ {mois} : {±n} membres → {nouveau mensuel} par mois » — effectif
  /// et tarif projetus LUS (`watchChangementsFamilleAu1er`).
  Widget _bandeauChangements(BuildContext context, WidgetRef ref) {
    final changements = ref.watch(changementsFamilleProvider(familleId));
    final c = changements.value;
    if (c == null || c.vide) return const SizedBox.shrink();
    final session = ref.watch(sessionCouranteProvider);
    if (session?.id == null) return const SizedBox.shrink();
    final premier = MembershipService.premierMoisNonOuvert(
      ref.watch(echeancierProvider(session!.id!)).value ?? const [],
    );
    if (premier == null) return const SizedBox.shrink();
    return _bandeau(
      cle: const Key('bandeau-changements'),
      icone: Icons.info_outline,
      couleur: AppSemantiques.de(context).info,
      texte: AppTexts.bandeauChangementsFamille(
        AppFormats.mois(premier),
        AppTexts.deltaMembres(c.entrees, c.sorties),
        AppFormats.montant(c.duApres),
      ),
    );
  }

  Widget _bandeau({
    required Key cle,
    required IconData icone,
    required Color couleur,
    required String texte,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Row(
        key: cle,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, size: AppSizes.icone, color: couleur),
          const SizedBox(width: AppSpacing.s),
          Expanded(child: Text(texte)),
        ],
      ),
    );
  }

  // -------------------------------------------------------------- les onglets

  /// Onglet Mois (S05) : les mois de la session pour cette famille, **du plus
  /// récent à l'ancien** — sous-titre « {dû net} · {effectif figé} membres »,
  /// payé avec mini-barre proportionnelle, `StatusPill` ; à venir = ligne
  /// pointillée non cliquable ; annulé = libellé barré. Tap → S06.
  Widget _ongletMois(BuildContext context, WidgetRef ref) {
    final lignes = ref.watch(moisFamilleProvider(familleId));
    return lignes.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Center(child: Text(messageErreur(e))),
      data: (mois) => ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          for (final l in mois.reversed)
            if (l.facturee)
              _ligneMois(context, ref, l)
            else if (l.statutMois == StatutSessionMois.aVenir)
              _ligneAVenir(context, l)
            else
              ListTile(
                key: Key('ligne-mois-${l.sessionMoisId}'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(AppFormats.mois(l.debut)),
                subtitle: Text(AppTexts.obligationEnAttente),
                trailing: const ObligationStatusChip(
                  StatutObligationUi.enAttente,
                ),
                // Mois ouvert non encore facturé : rien à détailler.
                onTap: null,
              ),
        ],
      ),
    );
  }

  /// Ligne d'un mois facturé : valeurs lues (`watchMoisFamille`), annulée
  /// barrée, tap → feuille S06.
  Widget _ligneMois(BuildContext context, WidgetRef ref, MoisFamille l) {
    return ListTile(
      key: Key('ligne-mois-${l.sessionMoisId}'),
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(
        AppFormats.mois(l.debut),
        style: l.annulee
            ? const TextStyle(decoration: TextDecoration.lineThrough)
            : null,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppTexts.moisEffectif(AppFormats.montant(l.duNet), l.effectif ?? 0),
          ),
          if (!l.annulee)
            Row(
              children: [
                Text(AppTexts.moisPaye(AppFormats.montant(l.paye))),
                const SizedBox(width: AppSpacing.s),
                Expanded(
                  child: SizedBox(
                    height: 6,
                    child: LinearProgressIndicator(
                      key: Key('mini-barre-${l.sessionMoisId}'),
                      value: l.duNet > 0
                          ? (l.paye / l.duNet).clamp(0.0, 1.0)
                          : 1.0,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
      trailing: ObligationStatusChip(_statutObligationUi(l)),
      onTap: () => showMoisDetailSheet(context, ref, l, familleId: familleId),
    );
  }

  /// Ligne d'un mois **à venir** (marbre S05) : pointillée, texte « Ouvre le
  /// 1ᵉʳ {mois} », **non cliquable** — il n'existe encore rien à détailler.
  Widget _ligneAVenir(BuildContext context, MoisFamille l) {
    return Padding(
      key: Key('ligne-mois-${l.sessionMoisId}'),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  AppFormats.mois(l.debut),
                  style: const TextStyle(color: Colors.grey),
                ),
              ),
              const Text('┄', style: TextStyle(color: Colors.grey)),
            ],
          ),
          Text(AppTexts.moisOuvreLe(AppFormats.mois(l.debut))),
          const SizedBox(height: AppSpacing.xs),
          SizedBox(
            height: 3,
            child: CustomPaint(
              key: Key('pointille-mois-${l.sessionMoisId}'),
              painter: _TraceurPointilles(
                AppSemantiques.de(context).info.withValues(alpha: 0.7),
              ),
            ),
          ),
        ],
      ),
    );
  }

  StatutObligationUi _statutObligationUi(MoisFamille l) {
    if (l.annulee) return StatutObligationUi.annulee;
    if (l.manque <= 0) return StatutObligationUi.solde;
    return l.paye > 0
        ? StatutObligationUi.partiel
        : StatutObligationUi.enAttente;
  }

  /// Onglet Membres : la liste existante (S08 complet en T5) — tap = choisir,
  /// menu de ligne = retirer/transférer (gestes tracés 6.4).
  Widget _ongletMembres(BuildContext context, WidgetRef ref, Famille famille) {
    final membres = ref.watch(membresAvecNomProvider(familleId));
    return membres.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Center(child: Text(messageErreur(e))),
      data: (lignes) => ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          if (lignes.isEmpty) Text(AppTexts.aucunePersonne),
          for (final l in lignes)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(l.nom),
              subtitle: Text(
                _statutMembre(l.adhesion, _premierDuMoisCourant(ref)),
              ),
              trailing: l.adhesion.estEnCours && famille.estActive
                  ? _actionsMembre(context, ref, famille, l)
                  : null,
            ),
        ],
      ),
    );
  }

  /// Onglet Argent : ledger sobre via `transactionsFamilleProvider` (S11
  /// complet en T6) ; tap = feuille de détail S15 (existante).
  Widget _ongletArgent(BuildContext context, WidgetRef ref) {
    final lignes = ref.watch(transactionsFamilleProvider(familleId));
    return lignes.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Center(child: Text(messageErreur(e))),
      data: (transactions) => transactions.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(AppSpacing.m),
              children: [Text(AppTexts.aucunMouvement)],
            )
          : ListView.builder(
              padding: const EdgeInsets.all(AppSpacing.m),
              itemCount: transactions.length,
              itemBuilder: (context, i) {
                final t = transactions[i];
                return ListTile(
                  key: Key('mouvement-${t.type}-${t.id}'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    t.type == 'versement'
                        ? Icons.call_received
                        : Icons.call_made,
                  ),
                  title: Text(
                    '${t.type == 'versement' ? '+' : '−'}'
                    '${AppFormats.montant(t.montant.value)}',
                  ),
                  subtitle: Text(_ligneSecondaire(t)),
                  trailing: t.statut == StatutEcriture.annule
                      ? const Text(AppTexts.ecritureAnnulee)
                      : null,
                  onTap: () => showEcritureDetailSheet(context, ref, t),
                );
              },
            ),
    );
  }

  String _ligneSecondaire(TransactionEntry t) {
    final partes = <String>[
      AppFormats.date(t.date),
      if (t.type == 'decaissement' && t.motif != null)
        libelleMotifDecaissement(t.motif!),
    ];
    return partes.join(' · ');
  }

  // ------------------------------------------------- barre d'actions fixe

  /// [ Versement ] [ + Membre ] [ ⋯ ] — sortie : + Membre masqué, Versement
  /// conservé (recouvrement d'arriérés, A7).
  Widget _barreActions(
    BuildContext context,
    WidgetRef ref,
    Famille famille,
    AsyncValue<int> credit,
  ) {
    return Material(
      elevation: 8,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const Key('bouton-versement'),
                  // Ce geste est aussi la reprise de saisie après un refus
                  // (S16) : un key pour le retrouver.
                  icon: const Icon(Icons.call_received),
                  label: const Text(AppTexts.versement),
                  onPressed: () =>
                      context.push('/versement/nouveau?familleId=$familleId'),
                ),
              ),
              if (famille.estActive) ...[
                const SizedBox(width: AppSpacing.s),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('bouton-ajouter-membre'),
                    icon: const Icon(Icons.person_add_alt),
                    label: const Text(AppTexts.boutonMembre),
                    onPressed: () => _feuilleAjoutMembre(context),
                  ),
                ),
              ],
              const SizedBox(width: AppSpacing.s),
              _menuFamille(context, ref, famille, credit),
            ],
          ),
        ),
      ),
    );
  }

  /// S09 (feuille) : l'ajout de membre 6.4 (recherche → tap = choisir →
  /// aperçu lu → bouton qui écrit) est lancé depuis la barre d'actions.
  void _feuilleAjoutMembre(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.m,
            right: AppSpacing.m,
            top: AppSpacing.s,
            bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.s,
          ),
          child: SingleChildScrollView(
            child: _AjoutMembre(familleId: familleId),
          ),
        ),
      ),
    );
  }

  /// Menu ⋯ : Rembourser le crédit (S18 — MASQUÉ si crédit = 0) · Décaisser
  /// un secours (S18) · Modifier le nom (feuille tracée existante) · Résilier
  /// (S12, comportement actuel conservé) · Historique de la famille (S25
  /// filtré).
  Widget _menuFamille(
    BuildContext context,
    WidgetRef ref,
    Famille famille,
    AsyncValue<int> credit,
  ) {
    final aDuCredit = (credit.value ?? 0) > 0;
    return PopupMenuButton<String>(
      key: const Key('menu-plus-famille'),
      tooltip: AppTexts.historique,
      icon: const Icon(Icons.more_vert),
      onSelected: (v) => switch (v) {
        'rembourser' => context.push(
          '/decaissement/nouveau?familleId=$familleId&motif=rembourseCredit',
        ),
        'secours' => context.push('/decaissement/nouveau?familleId=$familleId'),
        'renommer' => _renommer(context, ref, famille),
        'sortie' => _marquerSortie(context, ref, famille),
        'historique' => context.push('/plus/audit?familleId=$familleId'),
        _ => null,
      },
      itemBuilder: (context) => [
        if (aDuCredit)
          const PopupMenuItem(
            key: Key('menu-rembourser-credit'),
            value: 'rembourser',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.savings_outlined),
              title: Text(AppTexts.motifRembourseCredit),
            ),
          ),
        const PopupMenuItem(
          key: Key('menu-decaisser-secours'),
          value: 'secours',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.volunteer_activism_outlined),
            title: Text(AppTexts.decaisserUnSecours),
          ),
        ),
        const PopupMenuItem(
          key: Key('renommer-famille'),
          value: 'renommer',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.drive_file_rename_outline),
            title: Text(AppTexts.renommer),
          ),
        ),
        if (famille.estActive)
          const PopupMenuItem(
            key: Key('marquer-sortie'),
            value: 'sortie',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.logout),
              title: Text(AppTexts.marquerSortie),
            ),
          ),
        const PopupMenuItem(
          key: Key('menu-historique-famille'),
          value: 'historique',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.receipt_long_outlined),
            title: Text(AppTexts.historiqueDeLaFamille),
          ),
        ),
      ],
    );
  }

  String _statutMembre(AdhesionFamille a, DateTime premier) {
    if (a.compteAu(premier)) return AppTexts.compteCeMois;
    if (!a.estEnCours && a.periode.finEffet != null) {
      return AppTexts.membreNeComptePlusLe(a.periode.finEffet!);
    }
    return AppTexts.membreComptera(a.periode.debutEffet);
  }

  Widget _actionsMembre(
    BuildContext context,
    WidgetRef ref,
    Famille famille,
    MembreAvecNom l,
  ) {
    return PopupMenuButton<String>(
      key: Key('actions-membre-${l.adhesion.id}'),
      onSelected: (v) {
        if (v == 'retirer') {
          _retirer(context, ref, l);
        } else if (v == 'transfert') {
          _transfere(context, ref, famille, l);
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'retirer',
          child: ListTile(
            dense: true,
            leading: const Icon(Icons.person_remove_outlined),
            title: const Text(AppTexts.retirerMembre),
          ),
        ),
        PopupMenuItem(
          value: 'transfert',
          child: ListTile(
            dense: true,
            leading: const Icon(Icons.swap_horiz),
            title: const Text(AppTexts.transfertMembre),
          ),
        ),
      ],
    );
  }

  DateTime _premierDuMoisCourant(WidgetRef ref) {
    final maintenant = ref.read(horlogeProvider)();
    return DateTime(maintenant.year, maintenant.month);
  }

  // --- Aperçus d'impact 6.4 (lectures réelles, aucune dette ressaisie) -------

  /// Conséquences S12 (README) : le mois courant est dû en entier ; les
  /// arriérés viennent de la lecture des retards, le crédit du solde famille.
  List<String> _lignesSortie(WidgetRef ref, int familleId) {
    final lignes = <String>[
      AppTexts.sortieDernierMoisDu(
        AppFormats.mois(premierDuMois(ref.watch(horlogeProvider)())),
      ),
    ];
    final arriere =
        (ref.watch(retardsFamillesProvider).value ?? const <RetardFamille>[])
            .where((r) => r.familleId == familleId)
            .fold<int>(0, (t, r) => t + r.manque.value);
    if (arriere > 0) {
      lignes.add(AppTexts.sortieArrieres(AppFormats.montant(arriere)));
    }
    final credit = ref.watch(soldeFamilleProvider(familleId)).value;
    if (credit != null && credit > 0) {
      lignes.add(AppTexts.sortieCredit(AppFormats.montant(credit)));
    }
    if (arriere == 0 && (credit ?? 0) == 0) {
      lignes.add(AppTexts.sortieSansSolde);
    }
    return lignes;
  }

  /// Effet d'un retrait (règle 6, celle de `retirerMembre`) : le membre
  /// compte encore ce mois-ci ; du mensuel avant/après = têtes lues × tarif
  /// courant. Dernier membre → la famille sera résiliée (§4.6).
  List<String> _lignesRetrait(WidgetRef ref, MembreAvecNom l) {
    final tarif = ref.watch(baremeCourantProvider)?.montant.value ?? 0;
    final maintenant = ref.watch(horlogeProvider)();
    final premier = premierDuMois(maintenant);
    final membres = ref.watch(membresAvecNomProvider(l.adhesion.familleId));
    final compte = membres.value == null
        ? 0
        : _effectifCourant(membres.value!, premier);
    final apres = compte <= 1 ? 0 : compte - 1;
    return [
      AppTexts.impactRetraitMembre(
        AppFormats.mois(premier),
        AppTexts.effetLe(moisSuivant(maintenant)),
        _sansUnite(AppFormats.montant(compte * tarif)),
        _sansUnite(AppFormats.montant(apres * tarif)),
      ),
      if (compte <= 1) AppTexts.impactDernierMembre,
    ];
  }

  // --- Actions (chacune confirmée : DoD 2.4) --------------------------------

  Future<void> _renommer(
    BuildContext context,
    WidgetRef ref,
    Famille famille,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(familleServiceProvider);
    final maintenant = ref.read(horlogeProvider)();
    final nom = await _saisieNom(
      context,
      titre: AppTexts.renommerFamille,
      initial: famille.nom,
      warning: true,
    );
    if (nom == null || nom.trim().isEmpty) return;
    try {
      await service.changerNomFamille(
        familleId: famille.id!,
        nouveauNom: nom.trim(),
        auteur: service.auteur,
        date: maintenant,
      );
      messenger.showSnackBar(
        const SnackBar(content: Text(AppTexts.nomRenomme)),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  }

  /// S12 — La confirmation rend ce que la sortie IMPLIQUE (README : dernier
  /// mois dû, arriérés à recouvrer, crédit en attente), recalculée en direct
  /// depuis les lectures réelles — jamais une dette ressaisie à la main.
  Future<void> _marquerSortie(
    BuildContext context,
    WidgetRef ref,
    Famille famille,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(familleServiceProvider);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(AppTexts.marquerSortie),
        content: Consumer(
          builder: (context, ref, _) =>
              ImpactPreview(lignes: _lignesSortie(ref, famille.id!)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(AppTexts.annuler),
          ),
          FilledButton(
            key: const Key('bouton-confirmer'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(AppTexts.marquerSortie),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await service.marquerFamilleSortie(famille.id!);
      messenger.showSnackBar(
        const SnackBar(content: Text(AppTexts.familleSortieMarquee)),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  }

  /// S09 retirer — la feuille de retrait rend l'effet du départ (le membre
  /// compte encore ce mois-ci, plus à partir du 1ᵉʳ suivant — règle 6, celle
  /// de `retirerMembre`/`ResultatSortie`) AU-DESSUS du bouton, et n'apparaît
  /// qu'une fois le motif choisi (formulaire incomplet → pas d'aperçu).
  Future<void> _retirer(
    BuildContext context,
    WidgetRef ref,
    MembreAvecNom l,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(membershipServiceProvider);
    final motif = await _feuilleRetrait(context, l);
    if (motif == null) return;
    try {
      final r = await service.retirerMembre(
        adhesionId: l.adhesion.id!,
        motifFin: motif,
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            r.creditEnAttente
                ? '${AppTexts.membreRetire} ${AppTexts.credit}.'
                : AppTexts.membreRetire,
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  }

  Future<MotifFinAdhesion?> _feuilleRetrait(
    BuildContext context,
    MembreAvecNom l,
  ) {
    MotifFinAdhesion? choisi;
    return showDialog<MotifFinAdhesion>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, rejoue) => AlertDialog(
          title: const Text(AppTexts.retirerMembre),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.nom),
              const SizedBox(height: AppSpacing.s),
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  for (final (motif, libelle) in const [
                    (MotifFinAdhesion.retrait, AppTexts.motifRetrait),
                    (MotifFinAdhesion.autre, AppTexts.motifAutre),
                  ])
                    FilterChip(
                      key: Key('motif-${motif.name}'),
                      label: Text(libelle),
                      selected: choisi == motif,
                      onSelected: (_) => rejoue(() => choisi = motif),
                    ),
                ],
              ),
              if (choisi != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s),
                  child: Consumer(
                    builder: (context, ref, _) =>
                        ImpactPreview(lignes: _lignesRetrait(ref, l)),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(AppTexts.annuler),
            ),
            FilledButton(
              key: const Key('bouton-confirmer-retrait'),
              onPressed: choisi == null
                  ? null
                  : () => Navigator.pop(dialogContext, choisi),
              child: Text(AppTexts.retirerMembreNom(l.nom)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _transfere(
    BuildContext context,
    WidgetRef ref,
    Famille famille,
    MembreAvecNom l,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(membershipServiceProvider);
    // `future` et non `value` : la liste peut ne pas encore être chargée si
    // seule cette fiche est ouverte (personne n'écoute le flux en amont).
    final List<Famille> familles;
    try {
      familles = await ref.read(famillesSessionProvider.future);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
      return;
    }
    final cibles = familles
        .where((f) => f.id != famille.id && f.estActive)
        .toList();
    if (cibles.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text(AppTexts.aucuneFamille)),
      );
      return;
    }
    if (!context.mounted) return;
    final vers = await showDialog<Famille>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text(AppTexts.familleVers),
        children: [
          for (final f in cibles)
            SimpleDialogOption(
              key: Key('destination-transfert-${f.id}'),
              onPressed: () => Navigator.pop(context, f),
              child: Text(f.nom),
            ),
        ],
      ),
    );
    if (vers == null) return;
    try {
      await service.transfererMembre(
        personneId: l.adhesion.personneId,
        familleDeId: famille.id!,
        familleVersId: vers.id!,
      );
      messenger.showSnackBar(
        const SnackBar(content: Text(AppTexts.membreTransfere)),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  }
}

/// Bloc d'ajout (S09, tâche 7) : recherche d'annuaire, tap = choisir ;
/// l'`ImpactPreview` du mois d'effet choisi par le moteur (règles 5/7 —
/// `MembershipService.ajouterMembre` : 1ᵉʳ du mois suivant, glissant au
/// premier mois non ouvert) se peint AU-DESSUS du bouton, qui reprend la
/// personne engagée. Rien n'est écrit avant le bouton. Une fois écrit, la
/// feuille se referme (l'ajout est dans la liste des membres, plus bas).
class _AjoutMembre extends ConsumerStatefulWidget {
  const _AjoutMembre({required this.familleId});

  final int familleId;

  @override
  ConsumerState<_AjoutMembre> createState() => _AjoutMembreState();
}

class _AjoutMembreState extends ConsumerState<_AjoutMembre> {
  final _recherche = TextEditingController();
  int? _choisiId;
  String? _choisiNom;
  bool _enCours = false;

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  /// Le mois d'effet que le moteur choisira (mêmes lectures que lui, même
  /// autorité : `premierMoisNonOuvert` vient de son code, pas d'un calcul
  /// d'écran).
  DateTime? _moisEffet(WidgetRef ref) {
    final session = ref.watch(sessionCouranteProvider);
    if (session?.id == null) return null;
    final mois = ref.watch(echeancierProvider(session!.id!)).value;
    if (mois == null) return null;
    final plancher = moisSuivant(ref.watch(horlogeProvider)());
    final nonOuvert = MembershipService.premierMoisNonOuvert(mois);
    return nonOuvert != null && nonOuvert.isAfter(plancher)
        ? nonOuvert
        : plancher;
  }

  @override
  Widget build(BuildContext context) {
    final terme = _recherche.text.trim();
    final tarif = ref.watch(baremeCourantProvider)?.montant.value;
    final effet = _moisEffet(ref);
    final membres = ref.watch(membresAvecNomProvider(widget.familleId));
    final compte = membres.value == null
        ? null
        : _effectifCourant(membres.value!, _premierCourant());
    // Aperçu = formulaire complet : personne choisie + lectures disponibles.
    final apercu =
        _choisiId != null && tarif != null && effet != null && compte != null;
    return Column(
      children: [
        TextField(
          key: const Key('champ-ajouter-membre'),
          controller: _recherche,
          decoration: const InputDecoration(
            labelText: AppTexts.choisirPersonne,
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (terme.isNotEmpty)
          ref
              .watch(recherchePersonnesProvider(terme))
              .when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text(messageErreur(e)),
                data: (personnes) => Column(
                  children: [
                    for (final p in personnes)
                      ListTile(
                        key: Key('ajouter-personne-${p.id}'),
                        dense: true,
                        leading: const Icon(Icons.person_add_alt),
                        title: Text(p.nomComplet),
                        onTap: () => setState(() {
                          _choisiId = p.id;
                          _choisiNom = p.nomComplet;
                          _recherche.clear();
                        }),
                      ),
                    if (personnes.isEmpty)
                      ListTile(
                        key: const Key('creer-personne-a-la-volee'),
                        dense: true,
                        leading: const Icon(Icons.person_add_alt),
                        title: Text(AppTexts.creerPersonnePour(terme)),
                        onTap: () => _creerEtChoisir(terme),
                      ),
                  ],
                ),
              ),
        if (apercu)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
            child: ImpactPreview(
              lignes: [
                AppTexts.impactAjoutMembre(
                  AppTexts.effetLe(effet),
                  _sansUnite(AppFormats.montant(compte * tarif)),
                  _sansUnite(AppFormats.montant((compte + 1) * tarif)),
                ),
              ],
            ),
          ),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const Key('bouton-confirmer-ajouter-membre'),
            onPressed: _choisiId != null && !_enCours ? _ajouter : null,
            child: Text(
              _choisiNom == null
                  ? AppTexts.ajouterMembre
                  : AppTexts.ajouterMembreNom(_choisiNom!),
            ),
          ),
        ),
      ],
    );
  }

  DateTime _premierCourant() {
    final maintenant = ref.read(horlogeProvider)();
    return premierDuMois(maintenant);
  }

  /// Création à la volée (formulaire famille) : la personne est inscrite à
  /// l'annuaire aussitôt (comme avant), puis choisie — l'adhésion attend le
  /// bouton.
  Future<void> _creerEtChoisir(String nom) async {
    final annuaire = ref.read(familleServiceProvider);
    final id = await annuaire.creerPersonne(nom: nom);
    ref.invalidate(recherchePersonnesProvider);
    if (!mounted) return;
    setState(() {
      _choisiId = id;
      _choisiNom = nom;
      _recherche.clear();
    });
  }

  Future<void> _ajouter() async {
    final personneId = _choisiId;
    if (personneId == null || _enCours) return;
    final service = ref.read(membershipServiceProvider);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _enCours = true);
    try {
      final a = await service.ajouterMembre(
        familleId: widget.familleId,
        personneId: personneId,
      );
      _recherche.clear();
      setState(() {
        _choisiId = null;
        _choisiNom = null;
        _enCours = false;
      });
      // L'écriture est faite : la feuille se referme, le membre rejoint la
      // liste (l'ajout à la chaîne repasse par « + Membre »).
      if (mounted) Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(content: Text(AppTexts.membreComptera(a.periode.debutEffet))),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
      if (mounted) setState(() => _enCours = false);
    }
  }
}

/// Têtes comptant pour le mois dont le 1ᵉʳ est [premier] (définition D2 du
/// moteur, sur les adhésions lues).
int _effectifCourant(List<MembreAvecNom> lignes, DateTime premier) =>
    lignes.where((l) => l.adhesion.compteAu(premier)).length;

/// « 16 000 » sans le suffixe Ar (une ligne d'aperçu ne porte l'unité
/// qu'une fois).
String _sansUnite(String montant) => montant.replaceFirst(' Ar', '');

/// Tirets horizontaux (marbre S05) : le mois à venir se reconnaît à sa forme,
/// pas seulement à son texte.
class _TraceurPointilles extends CustomPainter {
  const _TraceurPointilles(this.couleur);

  final Color couleur;

  @override
  void paint(Canvas canvas, Size size) {
    final trait = Paint()
      ..color = couleur
      ..strokeWidth = 1.5;
    const tiret = 6.0;
    const espace = 4.0;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += tiret + espace) {
      final fin = x + tiret < size.width ? x + tiret : size.width;
      canvas.drawLine(Offset(x, y), Offset(fin, y), trait);
    }
  }

  @override
  bool shouldRepaint(_TraceurPointilles ancien) => ancien.couleur != couleur;
}

Future<String?> _saisieNom(
  BuildContext context, {
  required String titre,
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
          child: const Text(AppTexts.valider),
        ),
      ],
    ),
  );
}
