import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../composition/providers.dart';
import '../../core/format/app_formats.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/impact_preview.dart';
import '../../core/widgets/ledger_row.dart';
import '../../core/widgets/legende_statuts.dart';
import '../../core/widgets/month_strip.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/datasources/database.dart'
    show MoisFamille, TransactionEntry;
import '../../domain/models/famille.dart';
import '../../domain/models/session.dart';
import '../../domain/services/famille_service.dart' show FamilleDetail;
import '../../domain/services/membership_service.dart' show MembershipService;
import '../../domain/values/date_effects.dart' show dateOnly, premierDuMois;
import '../../domain/values/motifs.dart';
import '../../domain/values/statuts.dart';
import '../active_session_provider.dart'
    show sessionCouranteProvider, sessionsClasseesProvider, sessionsProvider;
import '../audit_page.dart' show TuileAudit;
import '../auth_controller.dart' show auteurIdCourant;
import '../caisse_controllers.dart' show TypeEcriture;
import '../corriger_mois_feuille.dart';
import '../ecriture_detail_sheet.dart';
import '../familles_controllers.dart';
import '../mois_detail_feuille.dart';
import '../personnes_controllers.dart' show familleActuelleProvider;
import '../resiliation_feuille.dart';
import '../sessions_controllers.dart'
    show baremeCourantProvider, echeancierProvider;
import '../ui_mapper.dart';
import '../versement_controllers.dart' show retardsFamillesProvider;

/// S04 — Fiche famille en HUB (6.5) : en-tête à trois chiffres (lectures
/// seules), frise des mois de la famille, bandeau de changements à venir,
/// onglets Mois · Membres · Transactions · Audit, barre d'actions fixe
/// (Versement · + Membre · ⋯). Famille sortie : en-tête grisé, bandeaux date,
/// crédit en attente, « + Membre » masqué, Versement conservé (recouvrement).
/// Consultation éternelle (D19).
class FamilleDetailPage extends ConsumerStatefulWidget {
  const FamilleDetailPage({
    required this.familleId,
    this.inscritMaintenant = false,
    this.ongletInitial,
    super.key,
  });

  final int familleId;

  /// Onglet demandé par l'URL (`?tab=`) : `mois` (défaut), `membres`,
  /// `transactions` — `argent` accepté par compatibilité (ancien libellé) —
  /// ou `audit`. Une valeur inconnue tombe sur Mois, jamais un crash.
  final String? ongletInitial;

  /// Index de l'onglet demandé (ordre : Mois · Membres · Transactions · Audit).
  int get indexOngletInitial => switch (ongletInitial) {
    'membres' => 1,
    'transactions' || 'argent' => 2,
    'audit' => 3,
    _ => 0,
  };

  /// T13 (terrain 29/12) : la création de famille mène ici avec le drapeau
  /// posé — l'adhésion à la session est l'étape suivante (la feuille se pose
  /// UNE fois, dès la première donnée lue ; pas de session → la feuille le
  /// dit elle-même).
  final bool inscritMaintenant;

  @override
  ConsumerState<FamilleDetailPage> createState() => _FamilleDetailPageState();
}

class _FamilleDetailPageState extends ConsumerState<FamilleDetailPage> {
  bool _etapePosee = false;

  int get familleId => widget.familleId;

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(familleDetailProvider(familleId));
    if (widget.inscritMaintenant && detail.hasValue && !_etapePosee) {
      // L'étape se pose UNE fois, sur la donnée lue (jamais sur un flux vide).
      _etapePosee = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _feuilleInscrireSession(
            context,
            ref,
            familleLue: detail.value!.famille,
          );
        }
      });
    }
    return detail.when(
      // Loading → rien (contrat 6.5 : jamais de spinner sous pumpAndSettle).
      loading: () => const Scaffold(body: SizedBox.shrink()),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text(AppTexts.familles)),
        body: Center(child: Text(messageErreur(e))),
      ),
      data: (d) => _hub(context, ref, d),
    );
  }

  Widget _hub(BuildContext context, WidgetRef ref, FamilleDetail detail) {
    final famille = detail.famille;
    final sortie = !famille.estActive;
    // 6.6 (R6) : la feuille « Inscrire à la session » se propose tant que la
    // famille n'a AUCUNE adhésion cotisation ouverte (fin d'effet NULL) —
    // famille hors session ou sortie qui revient, même chemin (D4bis).
    final sansAdhesionOuverte = detail.adhesionsCotisation.every(
      (a) => a.periode.finEffet != null,
    );
    final credit = ref.watch(soldeFamilleProvider(familleId));
    return Scaffold(
      appBar: AppBar(
        // Retour explicite vers la liste (retour R12) : après une création,
        // « revenir aux familles » ne doit pas dépendre du seul geste système.
        leading: TextButton.icon(
          key: const Key('bouton-retour-familles'),
          onPressed: () => context.go('/familles'),
          icon: const Icon(Icons.arrow_back),
          label: const Text(AppTexts.retourFamilles),
        ),
        leadingWidth: 132,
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
        length: 4,
        initialIndex: widget.indexOngletInitial,
        // R12 : la section haute vit à sa hauteur naturelle (deux `Expanded`
        // réservaient la moitié de l'écran pour une famille hors session) ;
        // la frise et les bandeaux défilent, les onglets restent épinglés.
        child: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            SliverPadding(
              padding: const EdgeInsets.all(AppSpacing.m),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _entete(context, ref, famille, credit),
                  if (sortie) _bandeauSortie(context, ref),
                  if (sortie) _bandeauCreditSortie(context, credit),
                  _friseFamille(context, ref),
                  _bandeauChangements(context, ref),
                ]),
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _TabBarPersistant(
                TabBar(
                  tabs: const [
                    Tab(key: Key('onglet-mois'), text: AppTexts.ongletMois),
                    Tab(
                      key: Key('onglet-membres'),
                      text: AppTexts.ongletMembres,
                    ),
                    Tab(
                      key: Key('onglet-transactions'),
                      text: AppTexts.ongletTransactions,
                    ),
                    Tab(key: Key('onglet-audit'), text: AppTexts.ongletAudit),
                  ],
                ),
              ),
            ),
          ],
          body: TabBarView(
            children: [
              _ongletMois(context, ref, famille),
              _ongletMembres(context, ref, famille),
              _ongletArgent(context, ref),
              _ongletAudit(context, ref),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _barreActions(
        context,
        ref,
        famille,
        credit,
        sansAdhesionOuverte,
      ),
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

  /// Onglet Mois (S05, refonte R12/D44) : une ligne par mois, du plus récent à
  /// l'ancien — sous-titre « {dû net} · {effectif figé} membres », payé avec
  /// mini-barre proportionnelle. Le statut ne se peint plus en pastille-texte :
  /// ruban de couleur + légende commune avec S28 (même mot, même couleur) ; à
  /// venir = ligne pointillée non cliquable ; annulé = libellé barré. Tap → S06.
  Widget _ongletMois(BuildContext context, WidgetRef ref, Famille famille) {
    final lignes = ref.watch(moisFamilleProvider(familleId));
    return lignes.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Center(child: Text(messageErreur(e))),
      data: (mois) {
        // D38 : famille sortie (ou résiliée) avec mois non soldé → la ligne
        // est « en recouvrement », pas « en attente ».
        final sortie = !famille.estActive;
        StatutEcheanceUi statutDe(MoisFamille l) {
          if (!l.facturee) return StatutEcheanceUi.enAttente;
          if (l.annulee) return StatutEcheanceUi.annulee;
          if (l.manque <= 0) return StatutEcheanceUi.solde;
          if (sortie) return StatutEcheanceUi.enRecouvrement;
          return l.paye > 0
              ? StatutEcheanceUi.partiel
              : StatutEcheanceUi.enAttente;
        }

        final presents = <StatutEcheanceUi>{
          for (final l in mois)
            if (l.facturee)
              statutDe(l)
            else if (l.statutMois == StatutSessionMois.aVenir)
              StatutEcheanceUi.aVenir
            else
              StatutEcheanceUi.enAttente,
        };
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.m),
          children: [
            LegendeStatuts(
              key: const Key('mois-legende'),
              statuts: [
                for (final s in StatutEcheanceUi.values)
                  if (presents.contains(s)) s,
              ],
            ),
            for (final l in mois.reversed)
              if (l.facturee)
                _ligneMois(context, ref, l, statutDe(l))
              else if (l.statutMois == StatutSessionMois.aVenir)
                _ligneAVenir(context, l)
              else
                // Mois ouvert non encore facturé : rien à détailler.
                _avecRuban(
                  context,
                  StatutEcheanceUi.enAttente,
                  Key('ruban-mois-${l.sessionMoisId}'),
                  ListTile(
                    key: Key('ligne-mois-${l.sessionMoisId}'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(AppFormats.mois(l.debut)),
                    subtitle: Text(AppTexts.statutEcheanceEnAttente),
                    onTap: null,
                  ),
                ),
          ],
        );
      },
    );
  }

  /// Ligne de liste coiffée de son ruban de statut (patron S28 : 4 px, jamais
  /// de fond coloré) ; la légende au-dessus de la liste porte le mot.
  Widget _avecRuban(
    BuildContext context,
    StatutEcheanceUi statut,
    Key cleRuban,
    Widget ligne,
  ) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Tooltip(
            message: libelleStatutEcheance(statut),
            child: Container(
              key: cleRuban,
              width: AppSizes.ruban,
              color: couleurStatutEcheance(context, statut),
            ),
          ),
          Expanded(child: ligne),
        ],
      ),
    );
  }

  /// Ligne d'un mois facturé : valeurs lues (`watchMoisFamille`), annulée
  /// barrée, tap → feuille S06.
  Widget _ligneMois(
    BuildContext context,
    WidgetRef ref,
    MoisFamille l,
    StatutEcheanceUi statut,
  ) {
    return _avecRuban(
      context,
      statut,
      Key('ruban-mois-${l.sessionMoisId}'),
      ListTile(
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
              AppTexts.moisEffectif(
                AppFormats.montant(l.duNet),
                l.effectif ?? 0,
              ),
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
        onTap: () => showMoisDetailSheet(context, ref, l, familleId: familleId),
      ),
    );
  }

  /// Ligne d'un mois **à venir** (marbre S05) : pointillée, texte « Ouvre le
  /// 1ᵉʳ {mois} », **non cliquable** — il n'existe encore rien à détailler.
  Widget _ligneAVenir(BuildContext context, MoisFamille l) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: ListTile(
        key: Key('ligne-mois-${l.sessionMoisId}'),
        dense: true,
        contentPadding: EdgeInsets.zero,
        enabled: false,
        title: Row(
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
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
      ),
    );
  }

  /// Onglet Membres (S08) : en-tête « Effectif actuel … · au 1ᵉʳ {mois} »
  /// (mêmes valeurs LUES que le bandeau S04, masqué sans changement), lignes
  /// avec initiale, « depuis {mois année} » et chips d'événement (verte à
  /// l'arrivée, ambre au départ), menu retirer / transférer / fiche personne,
  /// et section repliée « Anciens membres » (nom, période, motif — D19).
  Widget _ongletMembres(BuildContext context, WidgetRef ref, Famille famille) {
    final membres = ref.watch(membresAvecNomProvider(familleId));
    final premier = _premierDuMoisCourant(ref);
    return membres.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Center(child: Text(messageErreur(e))),
      data: (lignes) {
        // Une seule lecture rend présent et passé : l'adhésion dont la fin
        // d'effet est atteinte descend dans « Anciens membres » ; celle qui
        // part à effet futur reste en liste avec sa chip ambre.
        final anciens = lignes.where((l) => !_estPresente(l, premier)).toList();
        final liste = lignes.where((l) => !anciens.contains(l)).toList();
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.m),
          children: [
            _enTeteEffectif(context, ref),
            if (liste.isEmpty) Text(AppTexts.aucunePersonne),
            for (final l in liste)
              _ligneMembre(context, ref, famille, l, premier),
            if (anciens.isNotEmpty) _anciensMembres(anciens),
          ],
        );
      },
    );
  }

  /// En-tête S08 : effectif actuel lu + effectif projeté au 1ᵉʳ du prochain
  /// mois non ouvert (`watchChangementsFamilleAu1er`, même source que le
  /// bandeau S04) ; la ligne entière disparaît sans changement.
  Widget _enTeteEffectif(BuildContext context, WidgetRef ref) {
    final changements = ref.watch(changementsFamilleProvider(familleId)).value;
    final session = ref.watch(sessionCouranteProvider);
    final moisCible = session?.id == null
        ? null
        : ref.watch(premierMoisNonOuvertProvider(session!.id!));
    if (changements == null || changements.vide || moisCible == null) {
      return const SizedBox.shrink();
    }
    final effectif = ref.watch(effectifFamilleProvider(familleId)).value;
    if (effectif == null) return const SizedBox.shrink();
    return Padding(
      key: const Key('entete-effectif-s08'),
      padding: const EdgeInsets.only(bottom: AppSpacing.s),
      child: Text(
        AppTexts.effectifEnTeteS08(
          effectif,
          AppFormats.mois(moisCible),
          changements.effectifApres,
        ),
        style: Theme.of(context).textTheme.titleSmall,
      ),
    );
  }

  /// Ligne de membre S08 : pastille d'initiale, nom, « depuis » (date d'effet
  /// lue) et chip d'événement quand la ligne bouge au prochain mois.
  Widget _ligneMembre(
    BuildContext context,
    WidgetRef ref,
    Famille famille,
    MembreAvecNom l,
    DateTime premier,
  ) {
    final a = l.adhesion;
    final arrive = a.estEnCours && !a.compteAu(premier);
    // En liste principale avec une fin d'effet = départ à effet futur (il
    // compte encore ce mois-ci) ; le menu se tait, il est déjà parti.
    final quitte = a.periode.finEffet != null;
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        radius: 16,
        child: Text(l.nom.isEmpty ? '?' : l.nom.characters.first.toUpperCase()),
      ),
      title: Text(l.nom),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppTexts.depuisLe(AppFormats.mois(a.periode.debutEffet))),
          if (arrive)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: _chipEvenement(
                adhesionId: a.id!,
                effet: a.periode.debutEffet,
                arrivee: true,
              ),
            ),
          if (quitte)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: _chipEvenement(
                adhesionId: a.id!,
                effet: a.periode.finEffet!,
                arrivee: false,
              ),
            ),
        ],
      ),
      trailing: a.estEnCours && famille.estActive
          ? _actionsMembre(context, ref, famille, l)
          : null,
    );
  }

  /// Chip d'événement S08 : verte « arrive le 1ᵉʳ {mois} », ambre « quitte le
  /// 1ᵉʳ {mois} » (couleurs sémantiques, même logique que les pastilles).
  Widget _chipEvenement({
    required int adhesionId,
    required DateTime effet,
    required bool arrivee,
  }) {
    return Builder(
      builder: (context) {
        final s = AppSemantiques.de(context);
        final couleur = arrivee ? s.entree : s.attention;
        return Chip(
          key: Key('chip-${arrivee ? 'arrive' : 'quitte'}-$adhesionId'),
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: couleur.withValues(alpha: 0.15),
          side: BorderSide(color: couleur.withValues(alpha: 0.4)),
          avatar: Icon(
            arrivee ? Icons.login : Icons.logout,
            size: AppSizes.icone,
            color: couleur,
          ),
          label: Text(
            arrivee
                ? AppTexts.chipMembreArrive(effet)
                : AppTexts.chipMembreQuitte(effet),
          ),
        );
      },
    );
  }

  /// Section repliée « Anciens membres » : adhésions closes, nom + période +
  /// motif (le passé reste consultable, jamais effacé — D19).
  Widget _anciensMembres(List<MembreAvecNom> anciens) {
    return ExpansionTile(
      key: const Key('section-anciens-membres'),
      title: Text(AppTexts.anciensMembres),
      children: [
        for (final l in anciens)
          ListTile(
            key: Key('ancien-membre-${l.adhesion.id}'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person_outline),
            title: Text(l.nom),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppTexts.periodeDeAMois(
                    AppFormats.mois(l.adhesion.periode.debutEffet),
                    AppFormats.mois(l.adhesion.periode.finEffet!),
                  ),
                ),
                if (l.adhesion.motifFin != null)
                  Text(libelleMotifFinAdhesion(l.adhesion.motifFin!)),
              ],
            ),
          ),
      ],
    );
  }

  /// Onglet Argent : S11 (6.5 T6) — bloc Crédit en tête (masqué si 0),
  /// segmenté Tout · Versements · Décaissements, `LedgerRow` signée (même
  /// composant que la caisse S17), annulée grisée barrée, ressaisie portant
  /// la mention « remplace le versement du … ». Tap → feuille S15 (existante).
  Widget _ongletArgent(BuildContext context, WidgetRef ref) {
    return _OngletArgent(familleId: familleId);
  }

  /// Onglet Audit : histoire de la famille (lecture seule stricte — le journal
  /// ne se corrige pas), la plus récente en haut, mêmes tuiles que S25.
  Widget _ongletAudit(BuildContext context, WidgetRef ref) {
    return _OngletAudit(familleId: familleId);
  }

  // ------------------------------------------------- barre d'actions fixe

  /// [ Versement ] [ + Membre ] [ ⋯ ] — sortie : + Membre masqué, Versement
  /// conservé (recouvrement d'arriérés, A7).
  Widget _barreActions(
    BuildContext context,
    WidgetRef ref,
    Famille famille,
    AsyncValue<int> credit,
    bool sansAdhesionOuverte,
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
                    onPressed: () => _feuilleAjoutMembre(context, ref, famille),
                  ),
                ),
              ],
              const SizedBox(width: AppSpacing.s),
              _menuFamille(context, ref, famille, credit, sansAdhesionOuverte),
            ],
          ),
        ),
      ),
    );
  }

  /// S09 (feuille) : l'ajout de membre 6.4 (recherche → tap = choisir →
  /// aperçu lu → bouton qui écrit) est lancé depuis la barre d'actions.
  void _feuilleAjoutMembre(
    BuildContext context,
    WidgetRef ref,
    Famille famille,
  ) {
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
            child: _AjoutMembre(
              familleId: familleId,
              onProposerTransfert: (nom, personneId, familleActuelle) {
                // La feuille d'ajout s'efface, S10 prérempli la remplace :
                // membre = le candidat, destination = la famille courante.
                Navigator.of(context).pop();
                _feuilleTransfert(
                  context,
                  ref,
                  nom: nom,
                  personneId: personneId,
                  familleDe: familleActuelle,
                  // Le candidat ne peut pas entrer chez F avant sa naissance.
                  entreeMembre: dateOnly(familleActuelle.dateCreation),
                  candidates: [famille],
                  versInitial: famille,
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// 6.6 (R6, D4bis/D2) — feuille « Inscrire à la session » (patron 6.5) :
  /// session cible = l'active uniquement (libellé + dates), première facture
  /// annoncée par la règle 7 (même autorité que l'aperçu S03 de T3), écriture
  /// seulement au bouton. Aucune session active ne peut accueillir la famille
  /// → la feuille explique POURQUOI (clôturée : la reconduction est le chemin ;
  /// aucune : l'inscription hors session D36 reste le geste prévu), sans
  /// confirmation possible. Les gardes « déjà inscrite » (OverlapError) et
  /// session clôturée (SessionTermineeError) vivent dans le moteur (T3) ;
  /// l'erreur remontée s'affiche telle quelle via `messageErreur`.
  /// 6.7 T9 : la date d'adhésion se saisit (patron T7, défaut 1ᵉʳ du mois
  /// courant) et le rattrapage se lit sur la carte de l'aperçu du moteur.
  /// T12 — feuille « Quitter la session » : elle NOMME la session quittée et
  /// dit le sort des échéances (dettes gardées, futures jamais dues), avec la
  /// date de sortie éditable (défaut : aujourd'hui).
  Future<void> _feuilleQuitterSession(
    BuildContext context,
    WidgetRef ref,
    Famille famille,
  ) async {
    final ouverte = ref
        .read(familleDetailProvider(familleId))
        .value
        ?.adhesionsCotisation
        .where((a) => a.periode.finEffet == null)
        .toList();
    final sessionOuverte = (ouverte == null || ouverte.isEmpty)
        ? null
        : (ref.read(sessionsProvider).value ?? const <Session>[]).firstWhere(
            (sess) => sess.id == ouverte.first.sessionId,
            orElse: () => Session(
              id: ouverte.first.sessionId,
              libelle: 'session ${ouverte.first.sessionId}',
              dateDebut: DateTime(2000),
              dateFin: DateTime(2000),
              nbMois: 0,
              statut: StatutSession.active,
            ),
          );
    if (sessionOuverte == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(familleServiceProvider);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FeuilleQuitterSession(
        famille: famille,
        session: sessionOuverte,
        maintenant: ref.read(horlogeProvider)(),
        onConfirmer: (date) async {
          await service.quitterSessionFamille(
            familleId: famille.id!,
            dateSortie: date,
          );
          messenger.showSnackBar(
            const SnackBar(content: Text(AppTexts.familleQuitteSession)),
          );
          ref
            ..invalidate(famillesSessionProvider)
            ..invalidate(famillesHorsSessionProvider);
        },
      ),
    );
  }

  /// T11 — feuille « Réintégrer la famille » : mêmes personnes, session
  /// courante, date éditée (défaut : aujourd'hui), carte effet comme T9.
  Future<void> _feuilleReintegrer(
    BuildContext context,
    WidgetRef ref,
    Famille famille,
  ) async {
    final session = ref.read(sessionCouranteProvider);
    final cible = session != null && session.statut == StatutSession.active
        ? session
        : null;
    if (cible == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(familleServiceProvider);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FeuilleReintegrer(
        famille: famille,
        session: cible,
        maintenant: ref.read(horlogeProvider)(),
        onConfirmer: (date) async {
          await service.reintegrerFamille(
            familleId: famille.id!,
            sessionId: cible.id!,
            dateReintegration: date,
          );
          messenger.showSnackBar(
            const SnackBar(content: Text(AppTexts.familleReintegree)),
          );
          ref
            ..invalidate(famillesSessionProvider)
            ..invalidate(famillesHorsSessionProvider);
        },
      ),
    );
  }

  /// T12 — feuille « Quitter la session » : nomme la session, dit le sort des
  /// échéances, date de sortie éditable (défaut : aujourd'hui).

  Future<void> _feuilleInscrireSession(
    BuildContext context,
    WidgetRef ref, {
    Famille? familleLue,
  }) async {
    final famille =
        familleLue ?? ref.read(familleDetailProvider(familleId)).value?.famille;
    if (famille == null) return;
    final session = ref.read(sessionCouranteProvider);
    final cible = session != null && session.statut == StatutSession.active
        ? session
        : null;
    // D2 — sans session active, la feuille NOMME la cause (jamais muette).
    String? explication;
    if (cible == null) {
      String? clotureeLibelle;
      for (final s in ref.read(sessionsClasseesProvider)) {
        if (s.statut == StatutSession.cloturee) {
          clotureeLibelle = s.libelle;
          break;
        }
      }
      explication = clotureeLibelle == null
          ? AppTexts.inscrireAucuneSessionExplication
          : AppTexts.inscrireSessionClotureeExplication(clotureeLibelle);
    }
    await showModalBottomSheet<void>(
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
            child: _FeuilleInscrireSession(
              famille: famille,
              cible: cible,
              explication: explication,
              maintenant: ref.read(horlogeProvider)(),
              // T13 : la famille peut tenir plusieurs sessions — la feuille
              // propose les tenables et retire celles déjà tenues (flux).
              toutes: ref.read(sessionsClasseesProvider),
            ),
          ),
        ),
      ),
    );
  }

  /// Menu ⋯ : Inscrire à la session (6.6, R6 — visible sans adhésion ouverte)
  /// · Rembourser le crédit (S18 — MASQUÉ si crédit = 0) · Décaisser
  /// un secours (S18) · Modifier le nom (feuille tracée existante) · Résilier
  /// (S12, comportement actuel conservé) · Historique de la famille (S25
  /// filtré).
  Widget _menuFamille(
    BuildContext context,
    WidgetRef ref,
    Famille famille,
    AsyncValue<int> credit,
    bool sansAdhesionOuverte,
  ) {
    final aDuCredit = (credit.value ?? 0) > 0;
    return PopupMenuButton<String>(
      key: const Key('menu-plus-famille'),
      tooltip: AppTexts.historique,
      icon: const Icon(Icons.more_vert),
      onSelected: (v) => switch (v) {
        'inscrire' => _feuilleInscrireSession(
          context,
          ref,
          familleLue: famille,
        ),
        'rembourser' => context.push(
          '/decaissement/nouveau?familleId=$familleId&motif=rembourseCredit',
        ),
        'secours' => context.push('/decaissement/nouveau?familleId=$familleId'),
        'renommer' => _renommer(context, ref, famille),
        'sortie' => _marquerSortie(context, ref, famille),
        'quitter' => _feuilleQuitterSession(context, ref, famille),
        'reintegrer' => _feuilleReintegrer(context, ref, famille),
        'historique' => context.push('/plus/audit?familleId=$familleId'),
        _ => null,
      },
      itemBuilder: (context) => [
        if (famille.estActive && sansAdhesionOuverte)
          const PopupMenuItem(
            key: Key('menu-inscrire-session'),
            value: 'inscrire',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.link),
              title: Text(AppTexts.inscrireASession),
            ),
          ),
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
        // T12 (terrain 29/12) : quitter LA session nommée ≠ dissoudre — la
        // famille part hors session, dettes gardées, membres inchangés.
        if (famille.estActive && !sansAdhesionOuverte)
          const PopupMenuItem(
            key: Key('menu-quitter-session'),
            value: 'quitter',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.meeting_room_outlined),
              title: Text(AppTexts.quitterLaSession),
            ),
          ),
        // T11 : la famille sortie se réintègre (mêmes personnes, date éditée).
        if (!famille.estActive)
          const PopupMenuItem(
            key: Key('menu-reintegrer-famille'),
            value: 'reintegrer',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.group_add_outlined),
              title: Text(AppTexts.reintegrerLaFamille),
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
          _retirer(context, ref, famille, l);
        } else if (v == 'transfert') {
          _transfere(context, ref, famille, l);
        } else if (v == 'date') {
          _changerDate(context, ref, l);
        } else if (v == 'fiche') {
          // S24 : la fiche personne est la source de son identité ; l'accès
          // passe par le membre, l'écriture reste tracée là-bas.
          context.push('/plus/personnes/${l.adhesion.personneId}');
        }
      },
      itemBuilder: (context) => [
        // T10 : la date d'inclusion d'un membre en cours se ressaisit
        // (une période clôturée n'a pas de menu — le passé ne se réécrit pas).
        const PopupMenuItem(
          key: Key('menu-changer-date-membre'),
          value: 'date',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.edit_calendar_outlined),
            title: Text(AppTexts.changerDateInclusion),
          ),
        ),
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
        const PopupMenuItem(
          key: Key('menu-modifier-personne'),
          value: 'fiche',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.badge_outlined),
            title: Text(AppTexts.modifierLaPersonne),
          ),
        ),
      ],
    );
  }

  /// T10 : le membre en cours voit sa date d'inclusion ressaisie ici ;
  /// l'effet suit le 1ᵉʳ du mois saisi, la réconciliation suit (domaine).
  Future<void> _changerDate(
    BuildContext context,
    WidgetRef ref,
    MembreAvecNom l,
  ) async {
    await showModalBottomSheet<void>(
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
            child: _FeuilleDateMembre(adhesionId: l.adhesion.id!, nom: l.nom),
          ),
        ),
      ),
    );
  }

  DateTime _premierDuMoisCourant(WidgetRef ref) {
    final maintenant = ref.read(horlogeProvider)();
    return DateTime(maintenant.year, maintenant.month);
  }

  // --- Aperçus d'impact 6.4 (lectures réelles, aucune dette ressaisie) -------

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

  /// S12 — ouvrir la feuille de résiliation : les trois cartes de
  /// conséquences y sont recalculées en direct (jamais une dette ressaisie à
  /// la main) et le ConfirmSheet précède l'écriture du moteur.
  Future<void> _marquerSortie(
    BuildContext context,
    WidgetRef ref,
    Famille famille, {
    String? motif,
  }) => showResiliationSheet(context, ref, famille, motifRecueilli: motif);

  /// S09 retirer — la feuille de retrait rend l'effet du départ (le membre
  /// compte encore ce mois-ci) AU-DESSUS du bouton, et n'apparaît qu'une fois
  /// le motif choisi. Règle 39 (R12) : la date réelle choisit l'effet.
  Future<void> _retirer(
    BuildContext context,
    WidgetRef ref,
    Famille famille,
    MembreAvecNom l,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(membershipServiceProvider);
    final choix = await _feuilleRetrait(context, ref, l);
    if (choix == null || !context.mounted) return;
    if (choix is _SuiteRetrait) {
      await _marquerSortie(context, ref, famille, motif: choix.libelleMotif);
      return;
    }
    final c = choix as _RetraitChoisi;
    try {
      final r = await service.retirerMembre(
        adhesionId: l.adhesion.id!,
        motifFin: c.motif,
        dateReelle: c.date,
        note: c.note,
        auteur: auteurIdCourant(ref),
        date: ref.read(horlogeProvider)(),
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

  /// Règle 39 (D44, retour R12) : le retrait se pose en feuille basse avec
  /// DATE (défaut aujourd'hui, plancher = entrée du membre) et NOTE facultative
  /// qui rejoint la ligne d'audit. Retourne un [_RetraitChoisi],
  /// [_SuiteRetrait] quand le dernier membre bascule vers S12, null (annulé).
  Future<Object?> _feuilleRetrait(
    BuildContext context,
    WidgetRef ref,
    MembreAvecNom l,
  ) {
    final aujourdHui = dateOnly(ref.read(horlogeProvider)());
    return showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FeuilleRetrait(l: l, aujourdHui: aujourdHui),
    );
  }

  /// S10 — Transférer (refonte R12, règle 39) : **feuille S10** avec date +
  /// note, destination choisie DEPUIS la feuille (la date y est connue :
  /// seules les familles existantes à cette date sont proposées). Double
  /// aperçu F/G lu (« Famille {F} : {avant} → {après} Ar au 1ᵉʳ {mois} »),
  /// mention fixe « aucun mouvement d'argent » (D15), bouton nominatif. Dernier
  /// membre de F : bandeau + case « Résilier F » cochée, la résiliation
  /// s'enchaîne après le transfert.
  Future<void> _transfere(
    BuildContext context,
    WidgetRef ref,
    Famille famille,
    MembreAvecNom l,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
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
    await _feuilleTransfert(
      context,
      ref,
      nom: l.nom,
      personneId: l.adhesion.personneId,
      familleDe: famille,
      entreeMembre: dateOnly(l.adhesion.debut),
      candidates: cibles,
    );
  }

  /// Feuille S10 datée (règle 39) : destination, date (défaut aujourd'hui,
  /// plancher = entrée du membre, une date passée est acceptée — la
  /// réconciliation redresse les lignes) et note. L'écriture n'arrive qu'au
  /// bouton.
  Future<void> _feuilleTransfert(
    BuildContext context,
    WidgetRef ref, {
    required String nom,
    required int personneId,
    required Famille familleDe,
    required DateTime entreeMembre,
    required List<Famille> candidates,
    Famille? versInitial,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final aujourdHui = dateOnly(ref.read(horlogeProvider)());
    final plancher = entreeMembre.isAfter(aujourdHui)
        ? entreeMembre
        : aujourdHui;
    final premier = premierDuMois(ref.read(horlogeProvider)());
    // Les têtes sont LUES : la famille actuelle du candidat n'a peut-être
    // aucun auditeur — on attend ses lignes avant de peindre, jamais de zéro
    // inventé (celles de la destination se liront dans la feuille).
    final List<MembreAvecNom> lignesDe;
    try {
      lignesDe = await ref.read(membresAvecNomProvider(familleDe.id!).future);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
      return;
    }
    final derniereTete = _tetesPresentes(lignesDe, premier) <= 1;
    if (!context.mounted) return;
    final choix = await showModalBottomSheet<_TransfertChoisi>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: _FeuilleTransfert(
          nom: nom,
          familleDe: familleDe,
          candidates: candidates,
          lignesDe: lignesDe,
          derniereTete: derniereTete,
          plancher: plancher,
          aujourdHui: aujourdHui,
          versInitial: versInitial,
        ),
      ),
    );
    if (choix == null) return;
    final service = ref.read(membershipServiceProvider);
    try {
      await service.transfererMembre(
        personneId: personneId,
        familleDeId: familleDe.id!,
        familleVersId: choix.familleVers.id!,
        dateReelle: choix.date,
        note: choix.note,
        auteur: auteurIdCourant(ref),
        date: ref.read(horlogeProvider)(),
      );
      messenger.showSnackBar(
        const SnackBar(content: Text(AppTexts.membreTransfere)),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
      return;
    }
    if (!context.mounted) return;
    if (choix.resilier) {
      await _resilierApresTransfert(context, ref, familleDe, messenger);
    }
  }

  /// Enchaînement S10 demandé par la case « Résilier F » (soudure T5) : le
  /// S12 de F prérempli prend la main, jamais une résiliation aveugle. Le
  /// moteur a déjà soldé F en le vidant (§4.6) — la feuille s'ouvre alors en
  /// mode figé (conséquences rendues, rien réécrit, aucune exception) ; si F
  /// survivait (cas défensif), le S12 normal écrit après confirmation.
  Future<void> _resilierApresTransfert(
    BuildContext context,
    WidgetRef ref,
    Famille familleDe,
    ScaffoldMessengerState messenger,
  ) async {
    final fraiche = await ref
        .read(familleRepositoryProvider)
        .familleParId(familleDe.id!);
    if (fraiche == null) return;
    if (!context.mounted) return;
    await showResiliationSheet(
      context,
      ref,
      fraiche,
      dejaSortie: !fraiche.estActive,
    );
  }
}

/// Bloc d'ajout (S09, tâche 7) : recherche d'annuaire, tap = choisir ;
/// l'`ImpactPreview` du mois d'effet choisi par le moteur (règles 5/7 —
/// `MembershipService.ajouterMembre` : 1ᵉʳ du mois suivant, glissant au
/// premier mois non ouvert) se peint AU-DESSUS du bouton, qui reprend la
/// personne engagée. Rien n'est écrit avant le bouton. Une fois écrit, la
/// feuille se referme (l'ajout est dans la liste des membres, plus bas).
/// 6.7 T9 — date d'adhésion saisie (patron T7, défaut 1ᵉʳ du mois courant),
/// invalide = bouton fermé et cause nommée ; carte rattrapage lue du moteur (E5).
class _FeuilleInscrireSession extends ConsumerStatefulWidget {
  const _FeuilleInscrireSession({
    required this.famille,
    required this.cible,
    required this.explication,
    required this.maintenant,
    this.toutes = const [],
  });

  final Famille famille;
  final Session? cible;
  final String? explication;
  final DateTime maintenant;

  /// T13 (terrain 29/12) : une famille peut tenir PLUSIEURS sessions (en
  /// cours et à venir) — la feuille liste les autres sessions tenables ;
  /// tap = inscrire à cette session-là (le moteur décide active/planifiée).
  final List<Session> toutes;

  @override
  ConsumerState<_FeuilleInscrireSession> createState() =>
      _FeuilleInscrireSessionState();
}

class _FeuilleInscrireSessionState
    extends ConsumerState<_FeuilleInscrireSession> {
  final _entreeTexte = TextEditingController();

  /// Date SAIISIE (null = défaut 1ᵉʳ du mois courant) ; `_touche` distingue
  /// une saisie d'histoire du défaut qui glisse à la règle 7 (mois non ouvert).
  DateTime? _entree;
  bool _touche = false;
  String? _erreurEntree;
  bool _enCours = false;
  Object? _erreur;

  @override
  void initState() {
    super.initState();
    final cible = widget.cible;
    _entreeTexte.text = AppFormats.date(
      cible == null ? premierDuMois(widget.maintenant) : _defautEntree(cible),
    );
  }

  /// Règle 38 (D43) : le défaut d'entrée est celui du moteur —
  /// max(naissance de la famille, 1ᵉʳ jour de session), jamais « aujourd'hui »
  /// hors fenêtre (le reproche R12 : 01/12/2026 proposé sur une session juin).
  DateTime _defautEntree(Session cible) {
    final naissance = dateOnly(widget.famille.dateCreation);
    final debut = dateOnly(cible.dateDebut);
    return naissance.isAfter(debut) ? naissance : debut;
  }

  /// Plancher de saisie : le défaut règle 38, écrasé au terme si la famille
  /// est née après la fenêtre (sinon aucune date ne serait jamais valide).
  DateTime _plancherFenetre(Session cible) {
    final p = _defautEntree(cible);
    final fin = dateOnly(cible.dateFin);
    return p.isAfter(fin) ? fin : p;
  }

  /// Règle 38 : la saisie ne sort jamais de la fenêtre [plancher, terme].
  String? _horsFenetre(DateTime d, Session cible) {
    final plancher = _plancherFenetre(cible);
    final fin = dateOnly(cible.dateFin);
    if (d.isBefore(plancher) || d.isAfter(fin)) {
      return AppTexts.erreurEntreeHorsFenetre(
        AppFormats.date(plancher),
        AppFormats.date(fin),
      );
    }
    return null;
  }

  @override
  void dispose() {
    _entreeTexte.dispose();
    super.dispose();
  }

  /// Source de vérité unique de l'entrée : l'objet `DateTime`, peint dans le
  /// champ en remplacement — jamais d'append (patron T7).
  void _poserEntree(DateTime d) {
    setState(() {
      _entree = d;
      _touche = true;
      _entreeTexte.text = AppFormats.date(d);
      _erreurEntree = null;
    });
  }

  Future<void> _choisirEntree() async {
    final cible = widget.cible;
    if (cible == null) return;
    // Règle 38 : le sélecteur est BORNÉ à la fenêtre (défaut → terme) — une
    // session finie non clôturée ne propose plus « aujourd'hui » hors fenêtre.
    final plancher = _defautEntree(cible);
    final fin = dateOnly(cible.dateFin);
    final bas = plancher.isAfter(fin) ? fin : plancher;
    final init =
        _entree != null && !_entree!.isBefore(bas) && !_entree!.isAfter(fin)
        ? _entree!
        : bas;
    final choisie = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: bas,
      lastDate: fin,
      helpText: AppTexts.dateEntree,
    );
    if (choisie != null) _poserEntree(choisie);
  }

  Future<void> _confirmerAutre(Session sess) async {
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(familleServiceProvider);
    setState(() => _enCours = true);
    try {
      // Pas de date : le défaut règle 38 du moteur pose max(naissance, 1ᵉʳ
      // jour de session) — né dans la fenêtre ; le moteur pose active (session
      // en cours) ou planifiée (session à venir), effet à son 1ᵉʳ du mois.
      await service.inscrireFamilleDansSession(
        familleId: widget.famille.id!,
        sessionId: sess.id!,
      );
      messenger.showSnackBar(
        const SnackBar(content: Text(AppTexts.familleInscriteSession)),
      );
      // La liste se retare d'elle-même : le flux famille rejoue (la session
      // tenue quitte la liste). Pas de pop : la feuille reste tant qu'il y a
      // une autre session à proposer.
      ref
        ..invalidate(famillesSessionProvider)
        ..invalidate(famillesHorsSessionProvider)
        ..invalidate(familleDetailProvider(widget.famille.id!));
      if (mounted) setState(() => _enCours = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _erreur = e;
          _enCours = false;
        });
      }
    }
  }

  Future<void> _confirmer(int sessionId, DateTime entree) async {
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(familleServiceProvider);
    setState(() => _enCours = true);
    try {
      await service.inscrireFamilleDansSession(
        familleId: widget.famille.id!,
        sessionId: sessionId,
        dateEntree: entree,
      );
      if (mounted) Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(content: Text(AppTexts.familleInscriteSession)),
      );
      // Les deux listes bougent : la famille quitte la section hors session,
      // entre dans la session (streams + invalidation explicite).
      ref
        ..invalidate(famillesSessionProvider)
        ..invalidate(famillesHorsSessionProvider);
    } catch (e) {
      if (mounted) {
        setState(() {
          _erreur = e;
          _enCours = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cible = widget.cible;
    final plancher = premierDuMois(widget.maintenant);
    // Règle 38 : le défaut rendu est celui du moteur (max(naissance, début)),
    // pas « mois courant » — qui serait hors fenêtre sur une session finie.
    final entree = _entree ?? (cible != null ? _defautEntree(cible) : plancher);
    final effetMensuel = premierDuMois(entree);
    final nonOuvert = cible?.id == null
        ? null
        : ref.watch(premierMoisNonOuvertProvider(cible!.id!));
    // Le défaut suit la règle 7 (glissade au premier mois non ouvert) ; une
    // date touchée est une saisie d'histoire — facture annoncée = 1ᵉʳ saisi.
    final effet =
        !_touche && nonOuvert != null && nonOuvert.isAfter(effetMensuel)
        ? nonOuvert
        : effetMensuel;
    final depuisMois = _touche ? effetMensuel : (nonOuvert ?? effet);
    final exploitable =
        _erreurEntree == null && !effetMensuel.isAfter(plancher);
    final tetes = cible == null
        ? 0
        : ref.watch(effectifFamilleProvider(widget.famille.id!)).value ?? 0;
    // Carte rattrapage (E5) : familleId null — pas encore d'adhésion en base,
    // le moteur compte une ligne par tête et par mois ouvert de la fenêtre.
    final rattrapage = cible != null && exploitable && tetes > 0
        ? ref.watch(
            apercuRattrapageProvider((
              sessionId: cible.id!,
              familleId: null,
              effet: depuisMois,
              tetes: tetes,
            )),
          )
        : null;
    // T13 : sessions tenables — active (en cours OU à venir : une session
    // active dont le début est futur se prend en planifiée), sans adhésion
    // ouverte de cette famille (`tenues` relu du flux famille À CHAQUE build
    // de la feuille : une inscription confirmée la retire sitôt).
    // La cible du haut ne se répète pas dans la liste.
    final tenues =
        (ref
                    .watch(familleDetailProvider(widget.famille.id!))
                    .value
                    ?.adhesionsCotisation ??
                const [])
            .where((a) => a.periode.finEffet == null)
            .map((a) => a.sessionId)
            .toSet();
    final autres = widget.toutes
        .where(
          (sess) =>
              sess.statut == StatutSession.active &&
              sess.id != widget.cible?.id &&
              !tenues.contains(sess.id),
        )
        .toList();
    return Column(
      key: const Key('feuille-inscrire-session'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppTexts.inscrireASession,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.s),
        if (cible != null) ...[
          Text(AppTexts.inscrireSessionCible(cible.libelle)),
          Text(
            AppTexts.inscrireSessionDates(
              AppFormats.date(cible.dateDebut),
              AppFormats.date(cible.dateFin),
            ),
          ),
          const SizedBox(height: AppSpacing.s),
          TextFormField(
            key: const Key('champ-date-inscrire'),
            controller: _entreeTexte,
            keyboardType: TextInputType.datetime,
            decoration: InputDecoration(
              labelText: AppTexts.dateEntree,
              hintText: AppTexts.hintDateEntree,
              errorText: _erreurEntree,
              suffixIcon: IconButton(
                key: const Key('bouton-selecteur-date-inscrire'),
                icon: const Icon(Icons.calendar_today_outlined),
                onPressed: _choisirEntree,
              ),
            ),
            onChanged: (v) => setState(() {
              if (v.trim().isEmpty) {
                _entree = null;
                _touche = false;
                _erreurEntree = null;
              } else {
                final date = AppFormats.parseDate(v);
                // Champ rendu uniquement quand une session cible existe :
                // la fenêtre est la sienne (règle 38).
                _erreurEntree = date == null
                    ? AppTexts.erreurDateInvalide
                    : _horsFenetre(date, cible);
                _touche = date != null;
                if (date != null) _entree = date;
              }
            }),
          ),
          const SizedBox(height: AppSpacing.s),
          // T13 : la carte d'aperçu (6.6/D1 + 6.7 T4) vit ici — première
          // facture lue du moteur (règle 7) + ligne rattrapage relu (E5).
          ImpactPreview(
            lignes: [
              AppTexts.premiereFactureLe(effet),
              if (rattrapage != null)
                ...switch (rattrapage) {
                  AsyncData(:final value)
                      when value.nbMois > 0 && value.totalBrut > 0 =>
                    [
                      AppTexts.rattrapageApercu(
                        value.nbMois,
                        AppFormats.mois(value.premier),
                        AppFormats.mois(value.dernier),
                        AppFormats.montant(value.totalBrut),
                      ),
                    ],
                  _ => const <String>[],
                },
            ],
          ),
          if (_erreur != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s),
              child: Text(
                messageErreur(_erreur!),
                key: const Key('message-erreur-inscrire'),
                style: TextStyle(color: AppSemantiques.de(context).attention),
              ),
            ),
          const SizedBox(height: AppSpacing.s),
          // T13 : les AUTRES sessions tenables. Le tap inscrit à cette
          // session ; la liste se retare à la relecture du flux famille.
          if (autres.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.m),
            Text(
              AppTexts.autresSessions,
              key: const Key('autres-sessions-titre'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            for (final sess in autres)
              ListTile(
                key: Key('autre-session-${sess.id}'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.add_circle_outline),
                title: Text(sess.libelle),
                subtitle: Text(
                  AppTexts.inscrireSessionDates(
                    AppFormats.date(sess.dateDebut),
                    AppFormats.date(sess.dateFin),
                  ),
                ),
                trailing: sess.dateDebut.isAfter(widget.maintenant)
                    ? const Text(AppTexts.sessionAVenir)
                    : null,
                onTap: _enCours ? null : () => _confirmerAutre(sess),
              ),
          ],
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('bouton-inscrire-confirmer'),
              onPressed: _enCours || !exploitable
                  ? null
                  : () => _confirmer(cible.id!, entree),
              child: const Text(AppTexts.inscrireASession),
            ),
          ),
        ] else
          Text(
            widget.explication!,
            key: const Key('message-inscrire-sans-session'),
          ),
      ],
    );
  }
}

class _FeuilleQuitterSession extends ConsumerStatefulWidget {
  const _FeuilleQuitterSession({
    required this.famille,
    required this.session,
    required this.maintenant,
    required this.onConfirmer,
  });

  final Famille famille;
  final Session session;
  final DateTime maintenant;
  final Future<void> Function(DateTime date) onConfirmer;

  @override
  ConsumerState<_FeuilleQuitterSession> createState() =>
      _FeuilleQuitterSessionState();
}

class _FeuilleQuitterSessionState
    extends ConsumerState<_FeuilleQuitterSession> {
  final _texte = TextEditingController();
  DateTime? _date;
  String? _erreurDate;
  bool _enCours = false;
  Object? _erreur;

  /// Dernier jour proposable : aujourd'hui, jamais après la fin de session
  /// (retour terrain 30/12 — la feuille proposait une date de sortie
  /// postérieure à une session déjà finie).
  DateTime get _dernierJour {
    final fin = dateOnly(widget.session.dateFin);
    final aujourdhui = dateOnly(widget.maintenant);
    return fin.isBefore(aujourdhui) ? fin : aujourdhui;
  }

  @override
  void initState() {
    super.initState();
    _texte.text = AppFormats.date(_dernierJour);
  }

  @override
  void dispose() {
    _texte.dispose();
    super.dispose();
  }

  Future<void> _choisir() async {
    final choisie = await showDatePicker(
      context: context,
      initialDate: _date ?? _dernierJour,
      firstDate: DateTime(widget.maintenant.year - 5, 1, 1),
      lastDate: _dernierJour,
      helpText: AppTexts.dateSortie,
    );
    if (choisie != null) {
      setState(() {
        _date = choisie;
        _erreurDate = null;
        _texte.text = AppFormats.date(choisie);
      });
    }
  }

  Future<void> _confirmer() async {
    setState(() => _enCours = true);
    try {
      await widget.onConfirmer(_date ?? _dernierJour);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _erreur = e;
          _enCours = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.m,
          right: AppSpacing.m,
          top: AppSpacing.s,
          bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.s,
        ),
        child: SingleChildScrollView(
          child: Column(
            key: const Key('feuille-quitter-session'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppTexts.quitterLaSession,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.s),
              Text(AppTexts.quitterSessionCible(widget.session.libelle)),
              Text(AppTexts.quitterSessionEcheances),
              const SizedBox(height: AppSpacing.s),
              TextFormField(
                key: const Key('champ-date-quitter'),
                controller: _texte,
                keyboardType: TextInputType.datetime,
                decoration: InputDecoration(
                  labelText: AppTexts.dateSortie,
                  errorText: _erreurDate,
                  suffixIcon: IconButton(
                    key: const Key('bouton-selecteur-date-quitter'),
                    icon: const Icon(Icons.calendar_today_outlined),
                    onPressed: _choisir,
                  ),
                ),
                onChanged: (v) => setState(() {
                  if (v.trim().isEmpty) {
                    _date = null;
                    _erreurDate = null;
                  } else {
                    final date = AppFormats.parseDate(v);
                    _erreurDate = date == null
                        ? AppTexts.erreurDateInvalide
                        : null;
                    if (date != null) _date = date;
                  }
                }),
              ),
              if (_erreur != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s),
                  child: Text(
                    messageErreur(_erreur!),
                    key: const Key('message-erreur-quitter'),
                    style: TextStyle(
                      color: AppSemantiques.de(context).attention,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.s),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('bouton-quitter-confirmer'),
                  onPressed: _enCours || _erreurDate != null
                      ? null
                      : _confirmer,
                  child: const Text(AppTexts.boutonQuitterConfirmer),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// T11 — feuille « Réintégrer la famille » : la session cible est nommée, les
/// personnes ne bougent pas (le texte le dit), la date se saisit (défaut :
/// aujourd'hui, pattern T7).
class _FeuilleReintegrer extends ConsumerStatefulWidget {
  const _FeuilleReintegrer({
    required this.famille,
    required this.session,
    required this.maintenant,
    required this.onConfirmer,
  });

  final Famille famille;
  final Session session;
  final DateTime maintenant;
  final Future<void> Function(DateTime date) onConfirmer;

  @override
  ConsumerState<_FeuilleReintegrer> createState() => _FeuilleReintegrerState();
}

class _FeuilleReintegrerState extends ConsumerState<_FeuilleReintegrer> {
  final _texte = TextEditingController();
  DateTime? _date;
  String? _erreurDate;
  bool _enCours = false;
  Object? _erreur;

  @override
  void initState() {
    super.initState();
    _texte.text = AppFormats.date(widget.maintenant);
  }

  @override
  void dispose() {
    _texte.dispose();
    super.dispose();
  }

  Future<void> _choisir() async {
    final choisie = await showDatePicker(
      context: context,
      initialDate: _date ?? widget.maintenant,
      firstDate: DateTime(widget.maintenant.year - 5, 1, 1),
      lastDate: widget.maintenant,
      helpText: AppTexts.dateReintegration,
    );
    if (choisie != null) {
      setState(() {
        _date = choisie;
        _erreurDate = null;
        _texte.text = AppFormats.date(choisie);
      });
    }
  }

  Future<void> _confirmer() async {
    setState(() => _enCours = true);
    try {
      await widget.onConfirmer(_date ?? widget.maintenant);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _erreur = e;
          _enCours = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.m,
          right: AppSpacing.m,
          top: AppSpacing.s,
          bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.s,
        ),
        child: SingleChildScrollView(
          child: Column(
            key: const Key('feuille-reintegrer-famille'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppTexts.reintegrerLaFamille,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.s),
              Text(AppTexts.reintegrerSessionCible(widget.session.libelle)),
              Text(AppTexts.reintegrerMembresInchanges),
              const SizedBox(height: AppSpacing.s),
              TextFormField(
                key: const Key('champ-date-reintegrer'),
                controller: _texte,
                keyboardType: TextInputType.datetime,
                decoration: InputDecoration(
                  labelText: AppTexts.dateReintegration,
                  errorText: _erreurDate,
                  suffixIcon: IconButton(
                    key: const Key('bouton-selecteur-date-reintegrer'),
                    icon: const Icon(Icons.calendar_today_outlined),
                    onPressed: _choisir,
                  ),
                ),
                onChanged: (v) => setState(() {
                  if (v.trim().isEmpty) {
                    _date = null;
                    _erreurDate = null;
                  } else {
                    final date = AppFormats.parseDate(v);
                    _erreurDate = date == null
                        ? AppTexts.erreurDateInvalide
                        : null;
                    if (date != null) _date = date;
                  }
                }),
              ),
              if (_erreur != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s),
                  child: Text(
                    messageErreur(_erreur!),
                    key: const Key('message-erreur-reintegrer'),
                    style: TextStyle(
                      color: AppSemantiques.de(context).attention,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.s),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('bouton-reintegrer-confirmer'),
                  onPressed: _enCours || _erreurDate != null
                      ? null
                      : _confirmer,
                  child: const Text(AppTexts.boutonReintegrerConfirmer),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AjoutMembre extends ConsumerStatefulWidget {
  const _AjoutMembre({required this.familleId, this.onProposerTransfert});

  final int familleId;

  /// Personne déjà membre d'une autre famille (S09 → S10) : la feuille
  /// d'ajout s'efface et le transfert prérempli prend le relais.
  final void Function(String nom, int personneId, Famille familleActuelle)?
  onProposerTransfert;

  @override
  ConsumerState<_AjoutMembre> createState() => _AjoutMembreState();
}

class _AjoutMembreState extends ConsumerState<_AjoutMembre> {
  final _recherche = TextEditingController();
  int? _choisiId;
  String? _choisiNom;
  Famille? _choisiAilleurs;
  bool _enCours = false;

  // T10 (arbitrage utilisateur 29/12) : la date d'inclusion se SAISIT
  // (jj/MM/aaaa ou sélecteur) ; sans frappe, défaut = règle 7 du moteur.
  DateTime? _entree;
  final _entreeTexte = TextEditingController();
  String? _erreurEntree;

  @override
  void dispose() {
    _recherche.dispose();
    _entreeTexte.dispose();
    super.dispose();
  }

  Future<void> _choisirEntree() async {
    final maintenant = ref.read(horlogeProvider)();
    final choisie = await showDatePicker(
      context: context,
      initialDate: _entree ?? premierDuMois(maintenant),
      firstDate: DateTime(maintenant.year - 5, 1, 1),
      lastDate: maintenant,
      helpText: AppTexts.dateInclusionMembre,
    );
    if (choisie != null) {
      setState(() {
        _entree = choisie;
        _entreeTexte.text = AppFormats.date(choisie);
        _erreurEntree = null;
      });
    }
  }

  /// Le mois d'effet que le moteur choisira (mêmes lectures que lui, même
  /// autorité : `premierMoisNonOuvert` vient de son code, pas d'un calcul
  /// d'écran).
  DateTime? _moisEffet(WidgetRef ref) {
    final session = ref.watch(sessionCouranteProvider);
    if (session?.id == null) return null;
    final mois = ref.watch(echeancierProvider(session!.id!)).value;
    if (mois == null) return null;
    final plancher = premierDuMois(ref.watch(horlogeProvider)());
    final nonOuvert = MembershipService.premierMoisNonOuvert(mois);
    return nonOuvert != null && nonOuvert.isAfter(plancher)
        ? nonOuvert
        : plancher;
  }

  @override
  Widget build(BuildContext context) {
    final terme = _recherche.text.trim();
    // T10 : date saisie = effet lu par la carte, identique au moteur
    // (1ᵉʳ du mois saisi, sans glissade) ; sans date, règle 7 inchangée.
    final effet = _erreurEntree == null && _entree != null
        ? premierDuMois(_entree!)
        : _moisEffet(ref);
    // I3 : l'aperçu calcule au tarif du mois d'effet, pas au tarif du jour.
    final tarif = effet == null ? null : _tarifAu(ref, effet);
    final membres = ref.watch(membresAvecNomProvider(widget.familleId));
    final compte = membres.value == null
        ? null
        : _effectifCourant(membres.value!, _premierCourant());
    // Événement tardif (marbre S09) : le mois d'effet normal (1ᵉʳ du mois
    // courant, 6.7) est déjà ouvert → l'effet glisse et la régularisation se
    // fit par S07.
    final plancher = premierDuMois(ref.watch(horlogeProvider)());
    final tardif = effet != null && effet.isAfter(plancher);
    final ligneOuverte = tardif
        ? (ref.watch(moisFamilleProvider(widget.familleId)).value ??
                  const <MoisFamille>[])
              .where((l) => l.debut == plancher)
              .firstOrNull
        : null;
    // Aperçu = formulaire complet : personne choisie (pas déjà membre
    // ailleurs) + lectures disponibles.
    final apercu =
        _choisiId != null &&
        _choisiAilleurs == null &&
        tarif != null &&
        effet != null &&
        compte != null;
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
                      Builder(
                        builder: (context) {
                          // Règle 10 : le candidat porte sa famille actuelle
                          // sous son nom — l'ajout d'un membre déjà ailleurs
                          // est le mauvais geste, le transfert est le bon.
                          final familleP = ref
                              .watch(familleActuelleProvider(p.id!))
                              .value;
                          return ListTile(
                            key: Key('ajouter-personne-${p.id}'),
                            dense: true,
                            leading: const Icon(Icons.person_add_alt),
                            title: Text(p.nomComplet),
                            subtitle: familleP == null
                                ? null
                                : Text(familleP.nom),
                            onTap: () => setState(() {
                              _choisiId = p.id;
                              _choisiNom = p.nomComplet;
                              _choisiAilleurs =
                                  familleP != null &&
                                      familleP.id != widget.familleId
                                  ? familleP
                                  : null;
                              _recherche.clear();
                            }),
                          );
                        },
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
        // T10 : la date d'inclusion se saisit ici (pattern T7 : frappe qui
        // remplace + sélecteur français) ; invalide ferme le bouton, cause sous le champ.
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
          child: TextFormField(
            key: const Key('champ-date-ajout-membre'),
            controller: _entreeTexte,
            keyboardType: TextInputType.datetime,
            decoration: InputDecoration(
              labelText: AppTexts.dateInclusionMembre,
              hintText: AppTexts.hintDateEntree,
              errorText: _erreurEntree,
              suffixIcon: IconButton(
                key: const Key('bouton-selecteur-date-ajout-membre'),
                icon: const Icon(Icons.calendar_today_outlined),
                onPressed: _choisirEntree,
              ),
            ),
            onChanged: (v) => setState(() {
              if (v.trim().isEmpty) {
                _entree = null;
                _erreurEntree = null;
              } else {
                final date = AppFormats.parseDate(v);
                _erreurEntree = date == null
                    ? AppTexts.erreurDateInvalide
                    : null;
                if (date != null) _entree = date;
              }
            }),
          ),
        ),
        if (_choisiAilleurs != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppTexts.membreDejaDansFamille(_choisiAilleurs!.nom)),
                const SizedBox(height: AppSpacing.s),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const Key('bouton-proposer-transfert'),
                    icon: const Icon(Icons.swap_horiz),
                    label: const Text(AppTexts.proposerTransfert),
                    onPressed: () => widget.onProposerTransfert?.call(
                      _choisiNom!,
                      _choisiId!,
                      _choisiAilleurs!,
                    ),
                  ),
                ),
              ],
            ),
          )
        else if (apercu)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ImpactPreview(
                  lignes: [
                    if (tardif)
                      AppTexts.impactAjoutMembreTardif(
                        AppTexts.effetLe(effet),
                        AppFormats.mois(plancher),
                        _sansUnite(AppFormats.montant(compte * tarif)),
                        _sansUnite(AppFormats.montant((compte + 1) * tarif)),
                      )
                    else
                      AppTexts.impactAjoutMembre(
                        AppTexts.effetLe(effet),
                        _sansUnite(AppFormats.montant(compte * tarif)),
                        _sansUnite(AppFormats.montant((compte + 1) * tarif)),
                      ),
                  ],
                ),
                if (ligneOuverte != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const Key('lien-corriger-mois-ouvert'),
                      icon: const Icon(Icons.edit_calendar_outlined),
                      label: Text(
                        AppTexts.corrigerMoisTitre(AppFormats.mois(plancher)),
                      ),
                      onPressed: () => showCorrigerMoisSheet(
                        context,
                        ref,
                        familleId: widget.familleId,
                        ligne: ligneOuverte,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const Key('bouton-confirmer-ajouter-membre'),
            onPressed:
                _choisiId != null &&
                    !_enCours &&
                    _choisiAilleurs == null &&
                    _erreurEntree == null
                ? _ajouter
                : null,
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
      _choisiAilleurs = null;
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
        // T10 : la date SAIISIE part au moteur (défaut = règle 7).
        dateRejoindre: _entree,
        auteur: auteurIdCourant(ref),
        date: ref.read(horlogeProvider)(),
      );
      _recherche.clear();
      setState(() {
        _choisiId = null;
        _choisiNom = null;
        _choisiAilleurs = null;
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

/// T10 : feuille de ressaisie de la date d'inclusion d'un membre en cours
/// (menu S08) — pattern T7 : frappe jj/MM/aaaa + sélecteur, invalide ferme
/// le bouton, la cause se lit sous le champ.
class _FeuilleDateMembre extends ConsumerStatefulWidget {
  const _FeuilleDateMembre({required this.adhesionId, required this.nom});

  final int adhesionId;
  final String nom;

  @override
  ConsumerState<_FeuilleDateMembre> createState() => _FeuilleDateMembreState();
}

class _FeuilleDateMembreState extends ConsumerState<_FeuilleDateMembre> {
  final _texte = TextEditingController();
  DateTime? _date;
  String? _erreur;
  bool _enCours = false;

  @override
  void dispose() {
    _texte.dispose();
    super.dispose();
  }

  Future<void> _choisir() async {
    final maintenant = ref.read(horlogeProvider)();
    final choisie = await showDatePicker(
      context: context,
      initialDate: _date ?? premierDuMois(maintenant),
      firstDate: DateTime(maintenant.year - 5, 1, 1),
      lastDate: maintenant,
      helpText: AppTexts.dateInclusionMembre,
    );
    if (choisie != null) {
      setState(() {
        _date = choisie;
        _texte.text = AppFormats.date(choisie);
        _erreur = null;
      });
    }
  }

  Future<void> _enregistrer() async {
    if (_date == null || _enCours) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _enCours = true);
    try {
      await ref
          .read(membershipServiceProvider)
          .changerDateMembre(
            adhesionId: widget.adhesionId,
            dateRejoindre: _date!,
            auteur: auteurIdCourant(ref),
            date: ref.read(horlogeProvider)(),
          );
      messenger.showSnackBar(
        const SnackBar(content: Text(AppTexts.dateInclusionModifiee)),
      );
      navigator.pop();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppTexts.changerDateInclusion,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(widget.nom),
        const SizedBox(height: AppSpacing.s),
        TextFormField(
          key: const Key('champ-date-changer-membre'),
          controller: _texte,
          keyboardType: TextInputType.datetime,
          decoration: InputDecoration(
            labelText: AppTexts.dateInclusionMembre,
            hintText: AppTexts.hintDateEntree,
            errorText: _erreur,
            suffixIcon: IconButton(
              key: const Key('bouton-selecteur-date-changer-membre'),
              icon: const Icon(Icons.calendar_today_outlined),
              onPressed: _choisir,
            ),
          ),
          onChanged: (v) => setState(() {
            if (v.trim().isEmpty) {
              _date = null;
              _erreur = null;
            } else {
              final date = AppFormats.parseDate(v);
              _erreur = date == null ? AppTexts.erreurDateInvalide : null;
              if (date != null) _date = date;
            }
          }),
        ),
        const SizedBox(height: AppSpacing.s),
        SizedBox(
          key: const Key('bouton-confirmer-changer-date'),
          width: double.infinity,
          child: FilledButton(
            onPressed: _date != null && !_enCours && _erreur == null
                ? _enregistrer
                : null,
            child: const Text(AppTexts.enregistrer),
          ),
        ),
      ],
    );
  }
}

/// Sentinelle de la feuille de retrait : le dernier membre ne se retire pas,
/// il bascule vers la résiliation (rien n'est écrit avant S12). I2 (revue
/// 6.5) : elle porte le libellé FR du motif choisi — sinon le geste de
/// l'opérateur serait jeté entre S09 et S12.
class _SuiteRetrait {
  const _SuiteRetrait(this.libelleMotif);

  final String libelleMotif;
}

/// Têtes comptant pour le mois dont le 1ᵉʳ est [premier] (définition D2 du
/// moteur, sur les adhésions lues).
/// Règle 39 (R12) : effet lu du moteur pour une date réelle. Aujourd'hui
/// suit la règle 7 (premier mois non ouvert) ; une date passée est soldée
/// au 1ᵉʳ de son mois, sans glissade.
DateTime _effetEvenement(
  WidgetRef ref,
  DateTime reelle, {
  bool ecouter = true,
}) {
  final maintenant = ref.read(horlogeProvider)();
  final plancher = premierDuMois(reelle);
  if (!dateOnly(reelle).isBefore(dateOnly(maintenant))) {
    final session = ecouter
        ? ref.watch(sessionCouranteProvider)
        : ref.read(sessionCouranteProvider);
    final mois = session?.id == null
        ? null
        : (ecouter
                  ? ref.watch(echeancierProvider(session!.id!))
                  : ref.read(echeancierProvider(session!.id!)))
              .value;
    final nonOuvert = mois == null
        ? null
        : MembershipService.premierMoisNonOuvert(mois);
    return nonOuvert != null && nonOuvert.isAfter(plancher)
        ? nonOuvert
        : plancher;
  }
  return plancher;
}

/// Effet d'un retrait (règle 6, celle de `retirerMembre`) : le membre
/// compte encore ce mois-ci ; du mensuel avant/après = têtes lues × tarif
/// du mois d'effet (I3). Dernier membre → la famille sera résiliée (§4.6).
List<String> _lignesRetrait(
  WidgetRef ref,
  MembreAvecNom l,
  DateTime? dateReelle,
) {
  final maintenant = ref.watch(horlogeProvider)();
  final reelle = dateReelle ?? maintenant;
  final effet = _effetEvenement(ref, reelle);
  final tarif = _tarifAu(ref, effet) ?? 0;
  final premier = premierDuMois(maintenant);
  final membres = ref.watch(membresAvecNomProvider(l.adhesion.familleId));
  final compte = membres.value == null
      ? 0
      : _effectifCourant(membres.value!, premier);
  final apres = compte <= 1 ? 0 : compte - 1;
  return [
    AppTexts.impactRetraitMembre(
      AppFormats.mois(premier),
      AppTexts.effetLe(effet),
      _sansUnite(AppFormats.montant(compte * tarif)),
      _sansUnite(AppFormats.montant(apres * tarif)),
    ),
    if (compte <= 1) AppTexts.impactDernierMembre,
  ];
}

int _effectifCourant(List<MembreAvecNom> lignes, DateTime premier) =>
    lignes.where((l) => l.adhesion.compteAu(premier)).length;

/// Tête encore présente au 1ᵉʳ [premier] : jamais partie, ou partie dont le
/// mois de fin compte encore (6.7 : `finEffet` est inclusif — ce mois-là est
/// son dernier mois compté ; elle ne descend en « Anciens membres » qu'au
/// mois suivant).
bool _estPresente(MembreAvecNom l, DateTime premier) {
  final fin = l.adhesion.periode.finEffet;
  return fin == null || !fin.isBefore(premier);
}

/// Têtes encore présentes (liste S08, cas du dernier membre S12).
int _tetesPresentes(List<MembreAvecNom> lignes, DateTime premier) =>
    lignes.where((l) => _estPresente(l, premier)).length;

/// « 16 000 » sans le suffixe Ar (une ligne d'aperçu ne porte l'unité
/// qu'une fois).
String _sansUnite(String montant) => montant.replaceFirst('\u00A0Ar', '');

/// I3 (revue 6.5) — tarif des aperçus S09/S10 : le tarif **du mois d'effet**
/// (barème versionné couvrant la date, `tarifAuProvider`), le tarif courant
/// ne servant que de repli quand aucune version ne couvre la date. Un barème
/// programmé au 1ᵉʳ prochain est déjà la vérité du mois où le membre compte.
int? _tarifAu(WidgetRef ref, DateTime effet) =>
    ref.watch(tarifAuProvider(effet)).value ??
    ref.watch(baremeCourantProvider)?.montant.value;

/// Variante lue (après `await`) de [_tarifAu], pour les feuilles construites
/// avant affichage.
Future<int?> _tarifAuLu(WidgetRef ref, DateTime effet) async =>
    (await ref.read(tarifAuProvider(effet).future)) ??
    ref.read(baremeCourantProvider)?.montant.value;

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

/// S11 (6.5 T6) — onglet Argent : bloc Crédit en tête (masqué si crédit 0,
/// bouton « Rembourser » vers S18 `rembourse_credit`), contrôle segmenté
/// Tout · Versements · Décaissements, ledger signé via `LedgerRow` (le même
/// composant que la caisse S17 — une seule écriture restreinte à la famille).
class _OngletArgent extends ConsumerStatefulWidget {
  const _OngletArgent({required this.familleId});

  final int familleId;

  @override
  ConsumerState<_OngletArgent> createState() => _OngletArgentState();
}

class _OngletArgentState extends ConsumerState<_OngletArgent> {
  TypeEcriture _filtre = TypeEcriture.tout;

  bool _passe(TransactionEntry t) => switch (_filtre) {
    TypeEcriture.tout => true,
    TypeEcriture.versements => t.type == 'versement',
    TypeEcriture.decaissements => t.type == 'decaissement',
  };

  /// Titre S11 : payeur en entrée, motif en sortie.
  String _titre(TransactionEntry t) {
    if (t.type == 'versement') {
      return t.payeurNom ?? AppTexts.payeur;
    }
    return libelleMotifDecaissement(t.motif!);
  }

  /// Sous-titre S11 : date (+ mention « remplace le… » si lien C1).
  String _sousTitre(TransactionEntry t) {
    final date = AppFormats.date(t.date);
    final mention = t.remplaceDate == null
        ? null
        : t.type == 'versement'
        ? AppTexts.remplaceVersementDu(AppFormats.date(t.remplaceDate!))
        : AppTexts.remplaceDecaissementDu(AppFormats.date(t.remplaceDate!));
    final parts = [date, mention].where((e) => e != null);
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final credit = ref.watch(soldeFamilleProvider(widget.familleId)).value ?? 0;
    final lignes = ref.watch(transactionsFamilleProvider(widget.familleId));
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.m),
      children: [
        if (credit > 0) _blocCredit(context, credit),
        Align(
          alignment: Alignment.centerLeft,
          child: SegmentedButton<TypeEcriture>(
            key: const Key('segment-argent-s11'),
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
            selected: {_filtre},
            onSelectionChanged: (v) => setState(() => _filtre = v.first),
          ),
        ),
        const SizedBox(height: AppSpacing.s),
        ...lignes.when(
          loading: () => const <Widget>[SizedBox.shrink()],
          error: (e, _) => <Widget>[Text(messageErreur(e))],
          data: (transactions) {
            final visibles = transactions.where(_passe).toList();
            if (visibles.isEmpty) {
              return <Widget>[
                EmptyState(
                  key: const Key('etat-vide-argent'),
                  message: AppTexts.aucunMouvement,
                ),
              ];
            }
            return <Widget>[
              for (final t in visibles)
                LedgerRow(
                  entree: t,
                  cle: Key('mouvement-${t.type}-${t.id}'),
                  titre: _titre(t),
                  sousTitre: _sousTitre(t),
                  onTap: () => showEcritureDetailSheet(context, ref, t),
                ),
            ];
          },
        ),
      ],
    );
  }

  /// Bloc Crédit en tête : montant + « Rembourser » (S18, motif
  /// `rembourseCredit`). Jamais masqué quand il y a de l'argent à rendre.
  Widget _blocCredit(BuildContext context, int credit) {
    final s = AppSemantiques.de(context);
    return Container(
      key: const Key('bloc-credit-s11'),
      margin: const EdgeInsets.only(bottom: AppSpacing.s),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppTexts.credit,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                Text(
                  AppFormats.montant(credit),
                  style: Theme.of(
                    context,
                  ).textTheme.titleMedium?.copyWith(color: s.info),
                ),
              ],
            ),
          ),
          FilledButton.tonal(
            key: const Key('bouton-rembourser-s11'),
            onPressed: () => context.push(
              '/decaissement/nouveau?familleId=${widget.familleId}'
              '&motif=rembourseCredit',
            ),
            child: const Text(AppTexts.rembourser),
          ),
        ],
      ),
    );
  }
}

/// Onglet Audit de la fiche : les lignes du journal qui concernent la famille
/// (les siennes + celles de ses membres — même lecture et même présentation
/// que S25), la plus récente en haut. Lecture seule stricte : aucune action
/// ne part d'ici, le journal ne se corrige pas.
class _OngletAudit extends ConsumerWidget {
  const _OngletAudit({required this.familleId});

  final int familleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lignes = ref.watch(auditFamilleProvider(familleId));
    return lignes.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Center(child: Text(messageErreur(e))),
      data: (liste) => liste.isEmpty
          ? Center(
              child: EmptyState(
                key: const Key('etat-vide-audit'),
                message: AppTexts.auditAucuneLigneFamille,
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
              itemCount: liste.length,
              itemBuilder: (context, i) => TuileAudit(ligne: liste[i]),
            ),
    );
  }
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

/// TabBar épinglé en tête du hub (R12) : la section haute défile à sa hauteur
/// naturelle, les onglets restent atteignables sans jamais réserver de vide.
/// Feuille de retrait (règle 39) : motif, DATE (plancher = entrée du membre,
/// borne haute = aujourd'hui), NOTE libre et aperçu d'effet lu.
class _FeuilleRetrait extends ConsumerStatefulWidget {
  const _FeuilleRetrait({required this.l, required this.aujourdHui});

  final MembreAvecNom l;
  final DateTime aujourdHui;

  @override
  ConsumerState<_FeuilleRetrait> createState() => _FeuilleRetraitState();
}

class _FeuilleRetraitState extends ConsumerState<_FeuilleRetrait> {
  late final TextEditingController _dateTexte;
  final _noteTexte = TextEditingController();
  MotifFinAdhesion? _choisi;
  DateTime? _date;
  String? _erreurDate;
  late final DateTime _plancher;
  late final DateTime _borne;

  @override
  void initState() {
    super.initState();
    _plancher = dateOnly(widget.l.adhesion.debut);
    _borne = _plancher.isAfter(widget.aujourdHui)
        ? _plancher
        : widget.aujourdHui;
    _dateTexte = TextEditingController(text: AppFormats.date(_borne));
  }

  @override
  void dispose() {
    _dateTexte.dispose();
    _noteTexte.dispose();
    super.dispose();
  }

  String? _validerDate(String v) {
    if (v.trim().isEmpty) return AppTexts.erreurRequis;
    final d = AppFormats.parseDate(v);
    if (d == null) return AppTexts.erreurDateInvalide;
    if (d.isBefore(_plancher)) {
      return AppTexts.erreurDateAvantEntree(AppFormats.date(_plancher));
    }
    if (d.isAfter(_borne)) return AppTexts.erreurDateApresAujourdhui;
    return null;
  }

  bool get _derniereTete {
    final premier = premierDuMois(ref.watch(horlogeProvider)());
    final membres =
        ref.watch(membresAvecNomProvider(widget.l.adhesion.familleId)).value ??
        const <MembreAvecNom>[];
    return _tetesPresentes(membres, premier) <= 1;
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.l;
    final derniereTete = _derniereTete;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.m,
          right: AppSpacing.m,
          top: AppSpacing.s,
          bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.s,
        ),
        child: SingleChildScrollView(
          child: Column(
            key: const Key('feuille-retrait'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppTexts.retirerMembre,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.s),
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
                      selected: _choisi == motif,
                      onSelected: (_) => setState(() => _choisi = motif),
                    ),
                ],
              ),
              if (_choisi != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s),
                  child: ImpactPreview(
                    lignes: _lignesRetrait(ref, l, _date ?? _borne),
                  ),
                ),
              const SizedBox(height: AppSpacing.s),
              TextFormField(
                key: const Key('champ-date-retrait'),
                controller: _dateTexte,
                keyboardType: TextInputType.datetime,
                decoration: InputDecoration(
                  labelText: AppTexts.dateRetrait,
                  errorText: _erreurDate,
                  suffixIcon: IconButton(
                    key: const Key('bouton-selecteur-date-retrait'),
                    icon: const Icon(Icons.calendar_today_outlined),
                    onPressed: () async {
                      final choisie = await showDatePicker(
                        context: context,
                        initialDate: _date ?? _borne,
                        firstDate: _plancher,
                        lastDate: _borne,
                        helpText: AppTexts.dateRetrait,
                      );
                      if (choisie != null) {
                        setState(() {
                          _date = choisie;
                          _erreurDate = null;
                          _dateTexte.text = AppFormats.date(choisie);
                        });
                      }
                    },
                  ),
                ),
                onChanged: (v) => setState(() {
                  _date = AppFormats.parseDate(v);
                  _erreurDate = v.trim().isEmpty
                      ? AppTexts.erreurRequis
                      : _validerDate(v);
                }),
              ),
              if (_erreurDate == null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    AppTexts.effetRetraitJusquAu(
                      AppFormats.mois(_date ?? _borne),
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: AppSpacing.s),
              TextFormField(
                key: const Key('champ-note-retrait'),
                controller: _noteTexte,
                decoration: const InputDecoration(
                  labelText: AppTexts.noteLabel,
                ),
              ),
              const SizedBox(height: AppSpacing.m),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('bouton-confirmer-retrait'),
                  onPressed:
                      _choisi == null || _validerDate(_dateTexte.text) != null
                      ? null
                      : () => Navigator.pop(
                          context,
                          derniereTete
                              ? _SuiteRetrait(libelleMotifFinAdhesion(_choisi!))
                              : _RetraitChoisi(
                                  motif: _choisi!,
                                  date: _date ?? _borne,
                                  note: _noteTexte.text.trim().isEmpty
                                      ? null
                                      : _noteTexte.text.trim(),
                                ),
                        ),
                  child: Text(
                    derniereTete
                        ? AppTexts.continuerVersResiliation
                        : AppTexts.retirerMembreNom(l.nom),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabBarPersistant extends SliverPersistentHeaderDelegate {
  const _TabBarPersistant(this._tabBar);

  final TabBar _tabBar;

  @override
  double get minExtent => _tabBar.preferredSize.height;

  @override
  double get maxExtent => _tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => ColoredBox(color: Theme.of(context).colorScheme.surface, child: _tabBar);

  @override
  bool shouldRebuild(_TabBarPersistant ancien) => ancien._tabBar != _tabBar;
}

/// Choix rendu par la feuille de retrait (règle 39) : motif + date + note.
class _RetraitChoisi {
  const _RetraitChoisi({required this.motif, required this.date, this.note});

  final MotifFinAdhesion motif;
  final DateTime date;
  final String? note;
}

/// Choix rendu par la feuille S10 : destination, date, note et case « Résilier
/// F » — la feuille pop directement avec ce record (aucun canal latéral).
class _TransfertChoisi {
  const _TransfertChoisi({
    required this.familleVers,
    required this.date,
    required this.resilier,
    this.note,
  });

  final Famille familleVers;
  final DateTime date;
  final bool resilier;
  final String? note;
}

/// Feuille S10 (règle 39, R12) : la DESTINATION se choisit ICI — elle ne peut
/// être filtrée qu'une fois la date connue (une famille d'accueil doit exister
/// à la date du geste) ; date passée acceptée, plancher = entrée du membre.
/// Aperçu F/G lu au mois d'effet, mention « aucun mouvement d'argent » (D15).
/// L'écriture n'arrive qu'au bouton.
class _FeuilleTransfert extends ConsumerStatefulWidget {
  const _FeuilleTransfert({
    required this.nom,
    required this.familleDe,
    required this.candidates,
    required this.lignesDe,
    required this.derniereTete,
    required this.plancher,
    required this.aujourdHui,
    this.versInitial,
  });

  final String nom;
  final Famille familleDe;
  final List<Famille> candidates;
  final List<MembreAvecNom> lignesDe;
  final bool derniereTete;
  final DateTime plancher;
  final DateTime aujourdHui;
  final Famille? versInitial;

  @override
  ConsumerState<_FeuilleTransfert> createState() => _FeuilleTransfertState();
}

class _FeuilleTransfertState extends ConsumerState<_FeuilleTransfert> {
  late final TextEditingController _dateTexte;
  final _note = TextEditingController();
  late DateTime _date;
  late Famille? _vers;
  late bool _resilier;
  String? _erreurDate;
  List<MembreAvecNom>? _lignesVers;
  int? _tarif;

  /// Borne haute : aujourd'hui (ou la date du membre si elle est future).
  DateTime get _borne => widget.plancher.isAfter(widget.aujourdHui)
      ? widget.plancher
      : widget.aujourdHui;

  /// Mois d'effet lu du moteur : date passée = son mois (règle 39), date du
  /// jour = glissade règle 7 au premier mois non ouvert.
  DateTime get _effet => _effetEvenement(ref, _date);

  @override
  void initState() {
    super.initState();
    _date = widget.plancher;
    _dateTexte = TextEditingController(text: AppFormats.date(_date));
    _vers = widget.versInitial;
    _resilier = widget.derniereTete;
    if (_vers != null) _chargerApercu();
  }

  @override
  void dispose() {
    _dateTexte.dispose();
    _note.dispose();
    super.dispose();
  }

  String? _validerDate(String v) {
    if (v.trim().isEmpty) return AppTexts.erreurRequis;
    final d = AppFormats.parseDate(v);
    if (d == null) return AppTexts.erreurDateInvalide;
    if (d.isBefore(widget.plancher)) {
      return AppTexts.erreurDateAvantEntree(AppFormats.date(widget.plancher));
    }
    if (d.isAfter(_borne)) return AppTexts.erreurDateApresAujourdhui;
    return null;
  }

  void _poserDate(DateTime d, {bool ecrireTexte = true}) {
    setState(() {
      _date = d;
      _erreurDate = null;
      if (ecrireTexte) _dateTexte.text = AppFormats.date(d);
      _lignesVers = null;
      _tarif = null;
      // Règle 39 : une destination née après la date du geste disparaît du choix.
      if (_vers != null && dateOnly(_vers!.dateCreation).isAfter(d)) {
        _vers = null;
      }
    });
    if (_vers != null) _chargerApercu();
  }

  /// Lignes lues de la destination + tarif du mois d'effet — jamais de chiffre
  /// inventé : en cas d'erreur l'aperçu reste discret (le bouton écrit, le
  /// moteur est seul juge).
  Future<void> _chargerApercu() async {
    final vers = _vers;
    if (vers?.id == null) return;
    try {
      final lignes = await ref.read(membresAvecNomProvider(vers!.id!).future);
      final effet = _effetEvenement(ref, _date, ecouter: false);
      final tarif = await _tarifAuLu(ref, effet) ?? 0;
      if (!mounted) return;
      setState(() {
        _lignesVers = lignes;
        _tarif = tarif;
      });
    } catch (_) {
      // Aperçu indisponible : le geste reste possible, l'aperçu s'efface.
      if (!mounted) return;
      setState(() => _lignesVers = null);
    }
  }

  List<String> _lignesApercu(int tarif) {
    final avantF = _effectifCourant(widget.lignesDe, _effet);
    final apresF = avantF <= 1 ? 0 : avantF - 1;
    final avantG = _effectifCourant(_lignesVers!, _effet);
    final apresG = avantG + 1;
    return [
      AppTexts.apercuTransfertFamille(
        widget.familleDe.nom,
        _sansUnite(AppFormats.montant(avantF * tarif)),
        _sansUnite(AppFormats.montant(apresF * tarif)),
        AppFormats.mois(_effet),
      ),
      AppTexts.apercuTransfertFamille(
        _vers!.nom,
        _sansUnite(AppFormats.montant(avantG * tarif)),
        _sansUnite(AppFormats.montant(apresG * tarif)),
        AppFormats.mois(_effet),
      ),
      AppTexts.mentionTransfertSansArgent,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final candidates = widget.candidates
        .where((f) => !dateOnly(f.dateCreation).isAfter(_date))
        .toList();
    final tarif = _tarif;
    final lignesVers = _lignesVers;
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.m,
        right: AppSpacing.m,
        top: AppSpacing.s,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.s,
      ),
      child: SingleChildScrollView(
        child: Column(
          key: const Key('feuille-transfert'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppTexts.transfertTitre(widget.nom),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s),
            Text(
              AppTexts.familleVers,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            for (final f in candidates)
              ListTile(
                key: Key('destination-transfert-${f.id}'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  _vers?.id == f.id
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                ),
                title: Text(f.nom),
                onTap: () {
                  setState(() => _vers = f);
                  _chargerApercu();
                },
              ),
            if (candidates.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
                child: Text(
                  AppTexts.famillePasEncoreNee(AppFormats.date(_date)),
                  style: TextStyle(color: AppSemantiques.de(context).attention),
                ),
              ),
            const SizedBox(height: AppSpacing.s),
            TextFormField(
              key: const Key('champ-date-transfert'),
              controller: _dateTexte,
              keyboardType: TextInputType.datetime,
              decoration: InputDecoration(
                labelText: AppTexts.dateTransfert,
                errorText: _erreurDate,
                suffixIcon: IconButton(
                  key: const Key('bouton-selecteur-date-transfert'),
                  icon: const Icon(Icons.calendar_today_outlined),
                  onPressed: () async {
                    final choisie = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: widget.plancher,
                      lastDate: _borne,
                      helpText: AppTexts.dateTransfert,
                    );
                    if (choisie != null) _poserDate(choisie);
                  },
                ),
              ),
              onChanged: (v) {
                final err = v.trim().isEmpty
                    ? AppTexts.erreurRequis
                    : _validerDate(v);
                final d = AppFormats.parseDate(v);
                if (err == null && d != null) {
                  _poserDate(d, ecrireTexte: false);
                } else {
                  setState(() => _erreurDate = err);
                }
              },
            ),
            const SizedBox(height: AppSpacing.s),
            TextFormField(
              key: const Key('champ-note-transfert'),
              controller: _note,
              decoration: const InputDecoration(labelText: AppTexts.noteLabel),
            ),
            if (_vers != null && lignesVers != null && tarif != null) ...[
              const SizedBox(height: AppSpacing.s),
              ImpactPreview(lignes: _lignesApercu(tarif)),
            ],
            if (widget.derniereTete) ...[
              const SizedBox(height: AppSpacing.s),
              Card(
                key: const Key('bandeau-transfert-derniere-tete'),
                color: AppSemantiques.de(
                  context,
                ).attention.withValues(alpha: 0.12),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.s),
                  child: Text(
                    AppTexts.bandeauPlusDeMembre(widget.familleDe.nom),
                  ),
                ),
              ),
              CheckboxListTile(
                key: const Key('case-resilier-famille'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _resilier,
                onChanged: (v) => setState(() => _resilier = v ?? false),
                title: Text(AppTexts.resilierFamilleNom(widget.familleDe.nom)),
              ),
            ],
            const SizedBox(height: AppSpacing.m),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('bouton-confirmer-transfert'),
                onPressed:
                    _vers == null || _validerDate(_dateTexte.text) != null
                    ? null
                    : () => Navigator.pop(
                        context,
                        _TransfertChoisi(
                          familleVers: _vers!,
                          date: _date,
                          resilier: _resilier,
                          note: _note.text.trim().isEmpty
                              ? null
                              : _note.text.trim(),
                        ),
                      ),
                child: Text(
                  _vers == null
                      ? AppTexts.transfertTitre(widget.nom)
                      : AppTexts.transfererNomVers(widget.nom, _vers!.nom),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
