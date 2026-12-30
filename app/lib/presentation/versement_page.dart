import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../composition/providers.dart';
import '../data/datasources/partage.dart';
import 'auth_controller.dart';
import '../core/format/app_formats.dart';
import '../core/textes/app_texts.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_dims.dart';
import '../core/widgets/money_keypad.dart';
import '../core/widgets/section_card.dart';
import '../domain/errors.dart';
import '../domain/models/versement.dart';
import '../domain/values/montant.dart';
import 'reglages_controllers.dart'
    show partagerFichierProvider, repertoireFichiersProvider;
import 'ecriture_detail_sheet.dart'
    show commandeEnAttenteProvider, showRefusSoldeNegatifSheet;
import 'familles_controllers.dart' show membresAvecNomProvider;
import 'ui_mapper.dart';
import 'versement_controllers.dart';

/// Données figées transmises du formulaire (S13) au reçu (S14) : le reçu est
/// la photographie de l'enregistrement, pas une nouvelle simulation.
class RecuArgs {
  const RecuArgs({
    required this.familleId,
    required this.familleNom,
    required this.payeurNom,
    required this.montant,
    required this.date,
    required this.reference,
    required this.numero,
    required this.ventilation,
    required this.credit,
  });

  final int familleId;
  final String familleNom;
  final String payeurNom;
  final int montant;
  final DateTime date;
  final String? reference;
  final int numero;
  final List<VentilationLigne> ventilation;
  final int credit;
}

/// S13 — Nouveau versement (flux F1) : famille → montant au pavé numérique →
/// ventilation vérifiée → enregistrer. La famille est pré-sélectionnée
/// quand l'écran s'ouvre depuis une fiche ([familleId]).
/// Mode correction (A3, `?corrige=<id>`) : champs préremplis d'une écriture
/// existante, l'enregistrement annule puis ressaisit dans la même transaction.
class VersementPage extends ConsumerStatefulWidget {
  const VersementPage({
    this.familleId,
    this.corrigeId,
    this.reversement,
    this.commande,
    super.key,
  });

  final int? familleId;

  /// Écriture à corriger (S15 → « Annuler et ressaisir »).
  final int? corrigeId;

  /// Montant d'un reversement prérempli après refus S16.
  final int? reversement;

  /// Jeton de la commande interrompue à rejouer si cet enregistrement est
  /// bien le reversement demandé (S16).
  final int? commande;

  @override
  ConsumerState<VersementPage> createState() => _VersementPageState();
}

class _VersementPageState extends ConsumerState<VersementPage> {
  late int? _familleId = widget.familleId;
  String _chiffres = '';
  int? _payeurChoisi;
  late DateTime _date;
  final _reference = TextEditingController();
  final _recherche = TextEditingController();
  bool _enCours = false;
  Versement? _corrige;

  int get _montant => _chiffres.isEmpty ? 0 : (int.tryParse(_chiffres) ?? 0);

  /// L'horloge de l'app (jamais `DateTime.now`) : seule façon d'avoir le
  /// même « aujourd'hui » que le garde D38 du service.
  DateTime get _aujourdhui => ref.watch(horlogeProvider)();

  @override
  void initState() {
    super.initState();
    _date = ref.read(horlogeProvider)();
    if (widget.reversement != null) {
      _chiffres = '${widget.reversement}';
      _reference.text = AppTexts.reversementReference;
    }
    if (widget.corrigeId != null) _chargerCorrection(widget.corrigeId!);
  }

  Future<void> _chargerCorrection(int id) async {
    final v = await ref.read(encaissementRepositoryProvider).versementParId(id);
    if (!mounted || v == null) return;
    setState(() {
      _corrige = v;
      _familleId ??= v.familleId;
      _chiffres = '${v.montant.value}';
      _payeurChoisi = v.payeurPersonneId;
      _date = v.date;
      _reference.text = v.transactionRef ?? '';
    });
  }

  @override
  void dispose() {
    _reference.dispose();
    _recherche.dispose();
    super.dispose();
  }

  void _digit(String d) => setState(() {
    // Borné : int.tryParse ignore les zéros de tête (« 000 » = 0).
    final valeur = int.tryParse(_chiffres + d) ?? 0;
    _chiffres = valeur.clamp(0, 999999999).toString();
  });

  void _retirer() => setState(
    () => _chiffres = _chiffres.length <= 1
        ? ''
        : _chiffres.substring(0, _chiffres.length - 1),
  );

  Future<void> _choisirDate() async {
    // 6.7 T7 : `firstDate` = aujourd'hui - 5 ans (mode résiliation) ; en correction
    // d'écriture, la fenêtre s'ouvre au plus tôt à la date de l'originale.
    final maintenant = ref.read(horlogeProvider)();
    final plancher = DateTime(
      maintenant.year - 5,
      maintenant.month,
      maintenant.day,
    );
    final premier = _corrige != null && _corrige!.date.isBefore(plancher)
        ? _corrige!.date
        : plancher;
    final choisie = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(maintenant)
          ? maintenant
          : (_date.isBefore(premier) ? premier : _date),
      firstDate: premier,
      lastDate: maintenant,
    );
    if (choisie != null) setState(() => _date = choisie);
  }

  Future<void> _enregistrer(WidgetRef ref) async {
    final familleId = _familleId;
    final payeur = _payeurEffectif(ref);
    if (familleId == null || payeur == null || _montant <= 0) return;
    setState(() => _enCours = true);
    final corrige = _corrige;
    if (corrige != null) {
      await _enregistrerCorrection(payeur, corrige);
      return;
    }
    try {
      final resultat = await ref
          .read(versementServiceProvider)
          .encaisser(
            familleId: familleId,
            payeurPersonneId: payeur,
            montant: Montant.positif(_montant),
            date: _date,
            encaissePar: auteurIdCourant(ref),
            transactionRef: _reference.text.trim().isEmpty
                ? null
                : _reference.text.trim(),
          );
      if (!mounted) return;
      // Le reversement demandé (S16) rejoue la commande interrompue, et
      // uniquement lui : le jeton de la route doit correspondre.
      final jeton = widget.commande;
      if (jeton != null) {
        final attente = ref
            .read(commandeEnAttenteProvider.notifier)
            .consommer(jeton);
        if (attente != null) unawaited(attente());
      }
      final sim = ref
          .read(simulationVersementProvider(CleSimulation(familleId, _montant)))
          .value;
      context.pushReplacement(
        '/versement/recu',
        extra: RecuArgs(
          familleId: familleId,
          familleNom: _nomFamille(ref, familleId),
          payeurNom: _nomPersonne(ref, payeur),
          montant: resultat.versement.montant.value,
          date: resultat.versement.date,
          reference: resultat.versement.transactionRef,
          numero: resultat.versement.id ?? 0,
          ventilation: sim?.lignes ?? const [],
          credit: sim?.credit ?? resultat.reliquat.value,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _enCours = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  }

  /// Mode correction (A3) : annule puis ressaisit dans la même transaction.
  /// Un refus D29 ouvre S16 ; le reversement fait, la correction reprend.
  Future<void> _enregistrerCorrection(int payeur, Versement ancien) async {
    Future<void> executer() => ref
        .read(contrePassationServiceProvider)
        .annulerEtRessaisirVersement(
          versementId: ancien.id!,
          montant: Montant.positif(_montant),
          payeurPersonneId: payeur,
          date: _date,
          encaissePar: auteurIdCourant(ref),
          auteur: auteurIdCourant(ref),
          transactionRef: _reference.text.trim().isEmpty
              ? null
              : _reference.text.trim(),
        )
        .then((_) {});
    final messenger = ScaffoldMessenger.of(context);
    try {
      await executer();
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text(AppTexts.correctionEnregistree)),
      );
      context.pop();
    } on InsufficientCreditError catch (e) {
      if (!mounted) return;
      setState(() => _enCours = false);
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
        familleId: ancien.familleId,
        reprise: executer,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _enCours = false);
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  }

  int? _payeurEffectif(WidgetRef ref) {
    final familleId = _familleId;
    if (familleId == null) return null;
    if (_payeurChoisi != null) return _payeurChoisi;
    final dernier = ref.read(dernierPayeurProvider(familleId)).value;
    if (dernier != null) return dernier;
    final membres = ref.read(membresAvecNomProvider(familleId)).value ?? [];
    return membres.isEmpty ? null : membres.first.adhesion.personneId;
  }

  String _nomFamille(WidgetRef ref, int id) {
    final liste = ref.read(famillesNommeesProvider).value ?? const [];
    return liste.where((f) => f.id == id).firstOrNull?.nom ?? '';
  }

  String _nomPersonne(WidgetRef ref, int id) {
    final membres = ref.read(membresAvecNomProvider(_familleId!)).value ?? [];
    return membres.where((m) => m.adhesion.personneId == id).firstOrNull?.nom ??
        '';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppTexts.nouveauVersement),
        automaticallyImplyLeading: true,
      ),
      body: SafeArea(
        child: _familleId == null
            ? _etapeFamille()
            : Column(
                children: [
                  Expanded(child: _formulaire()),
                  // Aperçu de ventilation collé au pavé : l'encaissant voit
                  // où va chaque ariary pendant qu'il tape le montant.
                  if (_montant > 0)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 160),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.m,
                        ),
                        child: _Ventilation(
                          familleId: _familleId!,
                          montant: _montant,
                        ),
                      ),
                    ),
                  if (_alerteDoublon())
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.m,
                        vertical: AppSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded),
                          const SizedBox(width: AppSpacing.s),
                          Expanded(
                            child: Text(
                              AppTexts.alerteDoublon,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  MoneyKeypad(onDigit: _digit, onBackspace: _retirer),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.m,
                      0,
                      AppSpacing.m,
                      AppSpacing.s,
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: const Key('bouton-enregistrer'),
                        onPressed: _peutEnregistrer() && !_enCours
                            ? () => _enregistrer(ref)
                            : null,
                        child: Text(
                          AppTexts.enregistrerMontant(
                            AppFormats.montant(_montant),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  bool _peutEnregistrer() =>
      _familleId != null && _montant > 0 && _payeurEffectif(ref) != null;

  /// Bandeau non bloquant : même famille + montant + jour qu'un versement
  /// déjà valide (S13, O5 provisoire).
  bool _alerteDoublon() {
    final familleId = _familleId;
    if (familleId == null || _montant <= 0) return false;
    return ref
            .watch(
              doublonVersementProvider(CleDoublon(familleId, _montant, _date)),
            )
            .value ??
        false;
  }

  // ------------------------------------------------------------------ étape famille

  Widget _etapeFamille() {
    final familles = ref.watch(famillesNommeesProvider);
    final recentes = ref.watch(famillesRecentesProvider).value ?? const [];
    final retards = {
      for (final r in ref.watch(retardsFamillesProvider).value ?? const [])
        r.familleId: r,
    };
    final terme = _recherche.text.trim().toLowerCase();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.m),
          child: TextField(
            key: const Key('champ-recherche-famille'),
            controller: _recherche,
            autofocus: true,
            decoration: const InputDecoration(
              label: Text(AppTexts.recherche),
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        Row(
          children: [
            const SizedBox(width: AppSpacing.m),
            FilterChip(
              label: const Text(AppTexts.recentes),
              selected: _filtreRecentes,
              onSelected: (v) => setState(() => _filtreRecentes = v),
            ),
            const SizedBox(width: AppSpacing.s),
            FilterChip(
              label: const Text(AppTexts.enRetard),
              selected: _filtreRetard,
              onSelected: (v) => setState(() => _filtreRetard = v),
            ),
          ],
        ),
        Expanded(
          child: familles.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text(messageErreur(e)),
            data: (liste) {
              final vues = liste
                  .where((f) => f.nom.toLowerCase().contains(terme))
                  .where((f) => !_filtreRecentes || recentes.contains(f.id))
                  .where((f) => !_filtreRetard || retards.containsKey(f.id))
                  .toList();
              return ListView(
                padding: const EdgeInsets.all(AppSpacing.s),
                children: [
                  for (final f in vues)
                    Card(
                      margin: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Text(f.nom.isEmpty ? '?' : f.nom[0]),
                        ),
                        title: Text(f.nom),
                        trailing: retards[f.id] == null
                            ? const Text(AppTexts.aJour)
                            : Text(
                                '${AppTexts.manqueLabel} '
                                '${AppFormats.montant(retards[f.id]!.manque.value)}',
                                style: TextStyle(
                                  color: AppSemantiques.de(context).sortie,
                                ),
                              ),
                        onTap: () => setState(() => _familleId = f.id),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  bool _filtreRecentes = false;
  bool _filtreRetard = false;

  // --------------------------------------------------------------------- formulaire

  Widget _formulaire() {
    final familleId = _familleId!;
    final membres = ref.watch(membresAvecNomProvider(familleId)).value ?? [];
    final payeur = _payeurEffectif(ref);
    final aujourdHui = _aujourdhui;
    final dateEstAujourdhui =
        _date.year == aujourdHui.year &&
        _date.month == aujourdHui.month &&
        _date.day == aujourdHui.day;
    final suggestions = ref
        .watch(suggestionsVersementProvider(familleId))
        .value;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.m),
      children: [
        Row(
          children: [
            Expanded(
              child: ActionChip(
                key: const Key('puce-famille'),
                avatar: const Icon(Icons.home_work_outlined),
                label: Text(_nomFamille(ref, familleId)),
                onPressed: () => setState(() {
                  _familleId = null;
                  _payeurChoisi = null;
                }),
              ),
            ),
            const SizedBox(width: AppSpacing.s),
            Expanded(
              child: membres.isEmpty
                  ? const SizedBox.shrink()
                  : DropdownButtonFormField<int>(
                      key: const Key('champ-payeur'),
                      initialValue: payeur,
                      decoration: const InputDecoration(
                        label: Text(AppTexts.payeur),
                      ),
                      items: [
                        for (final m in membres)
                          DropdownMenuItem(
                            value: m.adhesion.personneId,
                            child: Text(m.nom, overflow: TextOverflow.ellipsis),
                          ),
                      ],
                      onChanged: (v) => setState(() => _payeurChoisi = v),
                    ),
            ),
          ],
        ),
        if (membres.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.m),
            child: Text(AppTexts.sansMembrePayeur),
          ),
        if (_corrige != null) _bandeauCorrection(),
        const SizedBox(height: AppSpacing.l),
        Center(
          key: const Key('champ-montant'),
          child: Text(
            AppFormats.montant(_montant),
            style: const TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        if (suggestions != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpacing.s,
              children: [
                if (suggestions.solder != null &&
                    suggestions.solder != _montant)
                  ActionChip(
                    label: Text(
                      AppTexts.solder(AppFormats.montant(suggestions.solder!)),
                    ),
                    onPressed: () =>
                        setState(() => _chiffres = '${suggestions.solder}'),
                  ),
                if (suggestions.unMois != null &&
                    suggestions.unMois != _montant)
                  ActionChip(
                    label: Text(
                      AppTexts.unMois(AppFormats.montant(suggestions.unMois!)),
                    ),
                    onPressed: () =>
                        setState(() => _chiffres = '${suggestions.unMois}'),
                  ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.s),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.event_outlined),
          title: Text(
            dateEstAujourdhui ? AppTexts.aujourdhui : AppFormats.date(_date),
          ),
          onTap: _choisirDate,
        ),
        TextField(
          controller: _reference,
          textCapitalization: TextCapitalization.none,
          decoration: const InputDecoration(
            label: Text(AppTexts.reference),
            prefixIcon: Icon(Icons.tag),
          ),
        ),
      ],
    );
  }

  /// Bandeau A3 : ce qui est corrigé + « avant / après » en direct.
  Widget _bandeauCorrection() {
    final v = _corrige!;
    return Container(
      key: const Key('bandeau-correction'),
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.s),
      padding: const EdgeInsets.all(AppSpacing.s),
      decoration: BoxDecoration(
        color: AppSemantiques.de(context).attention.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppRadius.s),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppTexts.bandeauCorrection(
              AppFormats.date(v.date),
              AppFormats.montant(v.montant.value),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${AppFormats.montant(v.montant.value)} → '
            '${AppFormats.montant(_montant)}',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Aperçu n° 2 (README_UI §1.6) : où va chaque ariary, calculé par le même
/// FIFO que l'écriture réelle — pur état, jamais modifiable ici.
class _Ventilation extends ConsumerWidget {
  const _Ventilation({required this.familleId, required this.montant});

  final int familleId;
  final int montant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (montant <= 0) return const SizedBox.shrink();
    final sim = ref.watch(
      simulationVersementProvider(CleSimulation(familleId, montant)),
    );
    return sim.when(
      loading: () => const LinearProgressIndicator(minHeight: 2),
      error: (e, _) => Text(messageErreur(e)),
      data: (donnees) => SectionCard(
        titre: AppTexts.ventilationTitre,
        enfant: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (donnees.vide) const Text(AppTexts.toutEnCredit),
            for (final l in donnees.lignes)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(AppFormats.mois(l.moisDebut)),
                    Text('+${AppFormats.montant(l.montant)}'),
                  ],
                ),
              ),
            if (donnees.credit > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(AppTexts.creditLigne),
                    Text('+${AppFormats.montant(donnees.credit)}'),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// S14 — Reçu : photographie de l'enregistrement (ventilation figée),
/// boutons « Nouveau versement » (même famille) et « Retour à la famille ».
class RecuPage extends ConsumerWidget {
  const RecuPage({required this.args, super.key});

  final RecuArgs args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppTexts.recu)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.l),
        children: [
          const Icon(Icons.check_circle_outline, size: 56),
          const SizedBox(height: AppSpacing.m),
          Center(
            child: Text(
              AppFormats.montant(args.montant),
              style: const TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          Center(child: Text(args.familleNom)),
          Center(
            child: Text(
              '${AppTexts.payeur} : ${args.payeurNom} · '
              '${AppFormats.date(args.date)}',
            ),
          ),
          if (args.reference != null)
            Center(child: Text('${AppTexts.reference} : ${args.reference}')),
          Center(child: Text(AppTexts.recuNumero(args.numero))),
          const SizedBox(height: AppSpacing.l),
          if (args.ventilation.isNotEmpty)
            SectionCard(
              titre: AppTexts.ventilationTitre,
              enfant: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final l in args.ventilation)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(AppFormats.mois(l.moisDebut)),
                          Text('+${AppFormats.montant(l.montant)}'),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          if (args.credit > 0)
            SectionCard(
              titre: AppTexts.creditLigne,
              enfant: Text('+${AppFormats.montant(args.credit)}'),
            ),
          const SizedBox(height: AppSpacing.l),
          FilledButton(
            onPressed: () => context.pushReplacement(
              Uri(
                path: '/versement/nouveau',
                queryParameters: {'familleId': '${args.familleId}'},
              ).toString(),
            ),
            child: const Text(AppTexts.nouveauVersementMemeFamille),
          ),
          const SizedBox(height: AppSpacing.s),
          OutlinedButton.icon(
            key: const Key('recu-partager'),
            icon: const Icon(Icons.share_outlined),
            label: const Text(AppTexts.partageTitre),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final partager = ref.read(partagerFichierProvider);
              try {
                final repertoire = await ref.read(repertoireFichiersProvider);
                final fichier = await Partage.formulerRecuDans(
                  repertoire,
                  numero: args.numero,
                  familleNom: args.familleNom,
                  payeurNom: args.payeurNom,
                  montant: args.montant,
                  date: args.date,
                  reference: args.reference,
                  ventilation: [
                    for (final l in args.ventilation)
                      (AppFormats.mois(l.moisDebut), l.montant),
                  ],
                  credit: args.credit,
                );
                await partager(
                  fichier,
                  '${AppTexts.recu} ${AppTexts.recuNumero(args.numero)}',
                );
              } catch (e) {
                messenger.showSnackBar(
                  SnackBar(content: Text(messageErreur(e))),
                );
              }
            },
          ),
          const SizedBox(height: AppSpacing.s),
          OutlinedButton(
            onPressed: () =>
                context.pushReplacement('/familles/${args.familleId}'),
            child: const Text(AppTexts.retourALaFamille),
          ),
        ],
      ),
    );
  }
}
