import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../composition/providers.dart';
import '../../core/format/app_formats.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/amount_text.dart';
import '../../core/widgets/impact_preview.dart';
import '../../core/widgets/section_card.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/datasources/database.dart'
    show RetardFamille, TransactionEntry;
import '../../domain/models/adhesion_famille.dart';
import '../../domain/models/famille.dart';
import '../../domain/services/membership_service.dart' show MembershipService;
import '../../domain/values/date_effects.dart' show moisSuivant, premierDuMois;
import '../../domain/values/motifs.dart';
import '../../domain/values/statuts.dart';
import '../active_session_provider.dart' show sessionCouranteProvider;
import '../ecriture_detail_sheet.dart';
import '../familles_controllers.dart';
import '../sessions_controllers.dart'
    show baremeCourantProvider, echeancierProvider;
import '../ui_mapper.dart';
import '../versement_controllers.dart' show retardsFamillesProvider;

/// Fiche famille (2.4) : entête (nom, statut, crédit), membres avec effet au
/// mois suivant visualisé, mouvements (ajouter / retirer / transférer),
/// marquer sortie, accès dues et transactions. Consultation éternelle (D19).
class FamilleDetailPage extends ConsumerWidget {
  const FamilleDetailPage({required this.familleId, super.key});

  final int familleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(familleDetailProvider(familleId));
    final membres = ref.watch(membresAvecNomProvider(familleId));
    final credit = ref.watch(soldeFamilleProvider(familleId));
    return detail.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text(messageErreur(e))),
      data: (d) => ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          _entete(context, ref, d.famille, credit),
          SectionCard(
            titre: AppTexts.membresFamille,
            enfant: membres.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text(messageErreur(e)),
              data: (lignes) => _membres(context, ref, d.famille, lignes),
            ),
          ),
          SectionCard(
            titre: AppTexts.ajouterMembre,
            enfant: _AjoutMembre(familleId: familleId),
          ),
          SectionCard(
            titre: AppTexts.duesDeLaFamille,
            enfant: ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(AppTexts.duesDeLaFamille),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/familles/$familleId/obligations'),
            ),
          ),
          SectionCard(
            titre: AppTexts.mouvementsCaisse,
            enfant: _mouvements(context, ref),
          ),
        ],
      ),
    );
  }

  /// Journal des écritures (S15) : tap = feuille de détail ; plus les deux
  /// commandes de caisse qui partent de la famille (F1 encaisser, F4 sortir).
  Widget _mouvements(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        Wrap(
          spacing: AppSpacing.s,
          children: [
            TextButton.icon(
              key: const Key('nouveau-versement-depuis-famille'),
              icon: const Icon(Icons.call_received),
              label: const Text(AppTexts.nouveauVersement),
              onPressed: () =>
                  context.push('/versement/nouveau?familleId=$familleId'),
            ),
            TextButton.icon(
              key: const Key('nouveau-decaissement'),
              icon: const Icon(Icons.call_made),
              label: const Text(AppTexts.nouveauDecaissement),
              onPressed: () =>
                  context.push('/decaissement/nouveau?familleId=$familleId'),
            ),
          ],
        ),
        ref
            .watch(transactionsFamilleProvider(familleId))
            .when(
              loading: () => const LinearProgressIndicator(minHeight: 2),
              error: (e, _) => Text(messageErreur(e)),
              data: (lignes) => lignes.isEmpty
                  ? Text(AppTexts.aucunMouvement)
                  : Column(
                      children: [
                        for (final t in lignes)
                          ListTile(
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
                            onTap: () =>
                                showEcritureDetailSheet(context, ref, t),
                          ),
                      ],
                    ),
            ),
      ],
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

  Widget _entete(
    BuildContext context,
    WidgetRef ref,
    Famille famille,
    AsyncValue<int> credit,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    famille.nom,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                FamilleStatusChip(statutFamilleUi(famille.statut)),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(AppFormats.date(famille.dateCreation)),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Text(AppTexts.credit),
                const SizedBox(width: AppSpacing.s),
                credit.when(
                  loading: () => const Text(AppTexts.montantVide),
                  error: (e, _) => Text(messageErreur(e)),
                  data: (c) => AmountText(c, solde: true),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s),
            Wrap(
              spacing: AppSpacing.s,
              children: [
                TextButton.icon(
                  key: const Key('renommer-famille'),
                  icon: const Icon(Icons.drive_file_rename_outline),
                  label: const Text(AppTexts.renommer),
                  onPressed: () => _renommer(context, ref, famille),
                ),
                if (famille.estActive)
                  TextButton.icon(
                    key: const Key('marquer-sortie'),
                    icon: const Icon(Icons.logout),
                    label: const Text(AppTexts.marquerSortie),
                    onPressed: () => _marquerSortie(context, ref, famille),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _membres(
    BuildContext context,
    WidgetRef ref,
    Famille famille,
    List<MembreAvecNom> lignes,
  ) {
    if (lignes.isEmpty) return Text(AppTexts.aucunePersonne);
    final premier = _premierDuMoisCourant(ref);
    return Column(
      children: [
        for (final l in lignes)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(l.nom),
            subtitle: Text(_statutMembre(l.adhesion, premier)),
            trailing: l.adhesion.estEnCours && famille.estActive
                ? _actionsMembre(context, ref, famille, l)
                : null,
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
/// personne engagée. Rien n'est écrit avant le bouton.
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
          child: const Text(AppTexts.confirmerValidationSession),
        ),
      ],
    ),
  );
}
