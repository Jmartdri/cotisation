import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../composition/providers.dart';
import '../core/format/app_formats.dart';
import '../core/textes/app_texts.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_dims.dart';
import '../core/widgets/money_keypad.dart';
import '../core/widgets/section_card.dart';
import '../data/datasources/database.dart' show MoisFamille;
import '../domain/values/montant.dart';
import 'auth_controller.dart' show auteurIdCourant;
import 'familles_controllers.dart';
import 'ui_mapper.dart';
import 'versement_controllers.dart' show retardsFamillesProvider;

/// S07 (6.5, tâche 4) — feuille « Corriger ou rembourser un mois » (A16/A13) :
/// un seul formulaire pour la régularisation et le remboursement d'une
/// cotisation. **Baisse seule** (O6) : le pavé au-delà du dû net désactive le
/// bouton. Aperçu live : ligne « Excédent libéré vers le crédit » interrupteur
/// éteint, `SimulationCard` 4 lignes (crédit LU + arithmétique d'affichage)
/// une fois allumé ; garde non négociable « Crédit insuffisant après
/// libération ». L'écriture passe par `corrigerMois` : ajustement +
/// décaissement dans la MÊME transaction, sans rejeu FIFO (O7).
Future<void> showCorrigerMoisSheet(
  BuildContext context,
  WidgetRef ref, {
  required int familleId,
  required MoisFamille ligne,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => CorrigerMoisFeuille(familleId: familleId, ligne: ligne),
  );
}

class CorrigerMoisFeuille extends ConsumerStatefulWidget {
  const CorrigerMoisFeuille({
    required this.familleId,
    required this.ligne,
    super.key,
  });

  final int familleId;
  final MoisFamille ligne;

  @override
  ConsumerState<CorrigerMoisFeuille> createState() =>
      _CorrigerMoisFeuilleState();
}

class _CorrigerMoisFeuilleState extends ConsumerState<CorrigerMoisFeuille> {
  late final TextEditingController _motifLibre = TextEditingController();

  /// Libellé du chip choisi (celui qui sera tracé sur l'ajustement).
  String? _motifLabel;
  bool get _autreMotif => _motifLabel == AppTexts.motifAutre;
  String _chiffres = '';
  bool _rembourser = false; // éteint par défaut (marbre).
  bool _enCours = false;
  String? _erreur;

  int get _montant => _chiffres.isEmpty ? 0 : (int.tryParse(_chiffres) ?? 0);

  // Bornes identiques à S13/S22 : entier d'ariary, valeur plafonnée.
  void _digit(String d) => setState(() {
    final valeur = int.tryParse(_chiffres + d) ?? 0;
    _chiffres = valeur.clamp(0, 999999999).toString();
    _erreur = null;
  });

  void _retirer() => setState(() {
    _chiffres = _chiffres.length <= 1
        ? ''
        : _chiffres.substring(0, _chiffres.length - 1);
    _erreur = null;
  });

  /// Motif tracé : le libellé du chip, ou le texte libre si « Autre ».
  String? get _motif {
    if (_motifLabel == null) return null;
    if (!_autreMotif) return _motifLabel;
    final libre = _motifLibre.text.trim();
    return libre.isEmpty ? null : libre;
  }

  @override
  void dispose() {
    _motifLibre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = AppSemantiques.de(context);
    final duNet = widget.ligne.duNet;
    final montant = _montant;
    final nouveauDuNet = duNet - montant;
    // Arithmétique pure d'affichage sur des valeurs LUES (dû net, payé) :
    // la libération réelle est recalculée par le moteur à l'écriture.
    final excedent = montant > 0
        ? (widget.ligne.paye - nouveauDuNet).clamp(0, 1 << 40)
        : 0;
    final depasse = montant > duNet;
    final credit = ref.watch(soldeFamilleProvider(widget.familleId));
    final apresLiberation = (credit.value ?? 0) + excedent;
    final creditInsuffisant =
        _rembourser && montant > 0 && !depasse && apresLiberation < montant;
    final peutValider =
        !_enCours &&
        montant > 0 &&
        !depasse &&
        _motif != null &&
        (!_rembourser || (credit.hasValue && !creditInsuffisant));

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.m),
        child: SingleChildScrollView(
          key: const Key('feuille-corriger-mois'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppTexts.corrigerMoisTitre(AppFormats.mois(widget.ligne.debut)),
                style: theme.textTheme.titleLarge,
              ),
              Text(
                AppTexts.duNetPaye(
                  AppFormats.montant(duNet),
                  AppFormats.montant(widget.ligne.paye),
                ),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.s),
              Text(AppTexts.montantARetirer, style: theme.textTheme.bodySmall),
              Text(
                AppFormats.montant(montant),
                key: const Key('champ-montant-corriger'),
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              MoneyKeypad(onDigit: _digit, onBackspace: _retirer),
              const SizedBox(height: AppSpacing.s),
              Text(AppTexts.motifTitre, style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                key: const Key('chips-motif-correction'),
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  _chip('motif-effectif', AppTexts.motifErreurEffectif),
                  _chip('motif-tarif', AppTexts.motifErreurTarif),
                  _chip('motif-commercial', AppTexts.motifGesteCommercial),
                  _chip('motif-autre', AppTexts.motifAutre),
                ],
              ),
              if (_autreMotif)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s),
                  child: TextField(
                    key: const Key('champ-motif-libre'),
                    controller: _motifLibre,
                    decoration: const InputDecoration(
                      label: Text(AppTexts.motifLibreLabel),
                    ),
                    onChanged: (_) => setState(() => _erreur = null),
                  ),
                ),
              SwitchListTile(
                key: const Key('interrupteur-rembourser'),
                contentPadding: EdgeInsets.zero,
                title: const Text(AppTexts.rembourserLArgent),
                value: _rembourser,
                onChanged: (v) => setState(() {
                  _rembourser = v;
                  _erreur = null;
                }),
              ),
              _avertissementArriere(context),
              if (depasse)
                Text(
                  AppTexts.montantDepasseDuNet(AppFormats.montant(duNet)),
                  key: const Key('erreur-montant-trop-eleve'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                )
              else if (montant > 0)
                Column(
                  key: const Key('apercu-correction'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_rembourser)
                      _simulation(
                        theme,
                        creditActuel: credit.value ?? 0,
                        apresLiberation: apresLiberation,
                        montant: montant,
                      )
                    else
                      Text(
                        AppTexts.apercuLiberation(
                          AppFormats.montant(duNet),
                          AppFormats.montant(nouveauDuNet),
                          AppFormats.montant(excedent),
                        ),
                      ),
                    if (nouveauDuNet <= 0)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: Text(
                          AppTexts.moisSerAnnule,
                          key: const Key('apercu-annulation'),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
              if (creditInsuffisant)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s),
                  child: Text(
                    AppTexts.creditInsuffisantApresLiberation(
                      AppFormats.montant(apresLiberation),
                    ),
                    key: const Key('garde-credit'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: s.sortie,
                    ),
                  ),
                ),
              if (_erreur != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s),
                  child: Text(
                    _erreur!,
                    key: const Key('erreur-correction'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.m),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('bouton-valider-correction'),
                  onPressed: peutValider ? _valider : null,
                  child: Text(
                    AppTexts.corrigerBouton(
                      AppFormats.montant(montant),
                      rembourser: _rembourser,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String key, String libelle) => ChoiceChip(
    key: Key(key),
    label: Text(libelle),
    selected: _motifLabel == libelle,
    onSelected: (_) => setState(() {
      _motifLabel = libelle;
      _erreur = null;
    }),
  );

  /// SimulationCard du marbre : trois lignes de crédit + sortie de caisse.
  /// Crédit actuel LU (stream famille) ; le reste est de l'arithmétique
  /// d'affichage cohérente avec `_simuler` du moteur.
  Widget _simulation(
    ThemeData theme, {
    required int creditActuel,
    required int apresLiberation,
    required int montant,
  }) => SectionCard(
    key: const Key('simulation-corriger'),
    titre: AppTexts.simulationTitre,
    enfant: Column(
      children: [
        _ligneSim(
          'sim-credit-actuel',
          AppTexts.ligneCreditActuel,
          creditActuel,
        ),
        _ligneSim(
          'sim-apres-liberation',
          AppTexts.ligneApresLiberation,
          apresLiberation,
        ),
        _ligneSim(
          'sim-apres-remboursement',
          AppTexts.ligneApresRemboursement,
          apresLiberation - montant,
        ),
        _ligneSim('sim-sortie-caisse', AppTexts.ligneSortieCaisse, montant),
      ],
    ),
  );

  Widget _ligneSim(String key, String titre, int montant) => Padding(
    key: Key(key),
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [Text(titre), Text(AppFormats.montant(montant))],
    ),
  );

  /// C2 provisoire (comportement actuel admis) : la famille peut rembourser
  /// en gardant ses arriérés — avertissement, jamais de blocage.
  Widget _avertissementArriere(BuildContext context) {
    final retards = ref.watch(retardsFamillesProvider).value ?? const [];
    final arriere = retards
        .where((r) => r.familleId == widget.familleId)
        .fold<int>(0, (t, r) => t + r.manque.value);
    if (arriere <= 0) return const SizedBox.shrink();
    return Padding(
      key: const Key('avertissement-arriere'),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            color: AppSemantiques.de(context).attention,
          ),
          const SizedBox(width: AppSpacing.s),
          Expanded(
            child: Text(
              AppTexts.bandeauArriere(AppFormats.montant(arriere)),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _valider() async {
    final motif = _motif;
    if (motif == null || _montant <= 0 || _enCours) return;
    // Messenger capté avant l'await : le snack doit survivre au pop.
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _enCours = true);
    try {
      await ref
          .read(adjustmentServiceProvider)
          .corrigerMois(
            obligationId: widget.ligne.obligationId!,
            montantRetire: Montant.positif(_montant),
            motif: motif,
            rembourser: _rembourser,
            auteur: auteurIdCourant(ref),
            date: ref.read(horlogeProvider)(),
          );
      // Fresheur : S06 (mois + ajustements + payeurs), onglet Mois, crédits
      // famille (fiche et liste), écritures de la famille, retards S01/S04.
      ref.invalidate(moisFamilleProvider(widget.familleId));
      ref.invalidate(ajustementsMoisProvider(widget.ligne.obligationId!));
      ref.invalidate(payeursDuMoisProvider(widget.ligne.obligationId!));
      ref.invalidate(soldeFamilleProvider(widget.familleId));
      ref.invalidate(soldesFamillesProvider);
      ref.invalidate(transactionsFamilleProvider(widget.familleId));
      ref.invalidate(retardsFamillesProvider);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _rembourser ? AppTexts.moisCorrigeRembourse : AppTexts.moisCorrige,
          ),
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      // Refus du moteur (course avec une autre saisie, mois devenu annulé…) :
      // message dans la feuille, rien n'est refermé.
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _erreur = messageErreur(e);
      });
    }
  }
}
