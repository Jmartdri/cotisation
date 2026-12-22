import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../composition/providers.dart';
import '../core/format/app_formats.dart';
import '../core/textes/app_texts.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_dims.dart';
import '../core/widgets/confirm_sheet.dart';
import '../data/datasources/database.dart' show MoisFamille;
import '../domain/models/famille.dart';
import '../domain/values/date_effects.dart' show premierDuMois;
import '../domain/values/statuts.dart' show StatutSessionMois;
import 'familles_controllers.dart'
    show familleDetailProvider, moisFamilleProvider, soldeFamilleProvider;
import 'ui_mapper.dart' show messageErreur;
import 'versement_controllers.dart' show retardsFamillesProvider;

/// S12 — Résilier la famille (feuille haute, A6) : mesurer les conséquences
/// AVANT d'engager. Les trois cartes sont recalculées en direct depuis les
/// lectures (`watchMoisFamille`, `watchRetardsFamilles`, `solde_famille`) et
/// suivent la date choisie ; le bouton tonal d'alerte passe par le
/// `ConfirmSheet`, puis c'est le moteur qui écrit (`marquerFamilleSortie`,
/// tracé §4.6).
///
/// [dejaSortie] — soudure T5 : après un transfert qui vide la famille, le
/// moteur a déjà soldé F (§4.6). La feuille s'ouvre alors en mode figé :
/// mêmes conséquences, aucun champ, et « Enregistrer la résiliation » est un
/// no-op factuel (rien n'est réécrit, jamais d'exception à l'écran).
///
/// [motifRecueilli] — I2 (revue 6.5) : le libellé choisi à la feuille de
/// retrait S09 quand la dernière tête bascule ici. Aucun chip S12 choisi →
/// c'est lui que la ligne d'audit porte ; le geste de l'écran n'est plus
/// jamais jeté silencieusement.
Future<void> showResiliationSheet(
  BuildContext context,
  WidgetRef ref,
  Famille famille, {
  bool dejaSortie = false,
  String? motifRecueilli,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _FeuilleResiliation(
    famille: famille,
    dejaSortie: dejaSortie,
    motifRecueilli: motifRecueilli,
  ),
);

/// Mois que la résiliation à [date] rend dû en entier : le mois FACTURÉ
/// contenant la date (le dernier ouvert ouvré ≤ date) ; si la date est
/// postérieure au dernier mois facturé (mois à venir, date « trop neuve »),
/// c'est le dernier mois dû qui reste la borne ; si elle est antérieure au
/// premier, le premier facture. Même autorité que le moteur : la famille
/// cotise jusqu'au mois de l'événement inclus, jamais au-delà des mois ouverts.
MoisFamille? moisDeResiliation(List<MoisFamille> lignes, DateTime date) {
  final facturees = lignes.where((l) => l.facturee).toList(growable: false);
  if (facturees.isEmpty) return null;
  final debut = premierDuMois(date);
  final anterieurs = facturees
      .where((l) => !l.debut.isAfter(debut))
      .toList(growable: false);
  return anterieurs.isEmpty ? facturees.first : anterieurs.last;
}

class _FeuilleResiliation extends ConsumerStatefulWidget {
  const _FeuilleResiliation({
    required this.famille,
    required this.dejaSortie,
    this.motifRecueilli,
  });

  final Famille famille;
  final bool dejaSortie;

  /// Libellé récupéré de la feuille de retrait S09 (I2), utilisé seulement si
  /// aucun chip de motif n'est choisi ici.
  final String? motifRecueilli;

  @override
  ConsumerState<_FeuilleResiliation> createState() =>
      _FeuilleResiliationState();
}

class _FeuilleResiliationState extends ConsumerState<_FeuilleResiliation> {
  /// Date réelle de la résiliation (aujourd'hui par défaut) — seule la carte
  /// « dernier mois dû » la suit ; arriérés et crédit sont acquis aux lectures.
  late DateTime _date = ref.read(horlogeProvider)();
  String? _motif;

  static const List<(String, String)> _motifs = [
    ('depart', AppTexts.motifResiliationDepart),
    ('menage', AppTexts.motifResiliationMenage),
    ('deces', AppTexts.motifResiliationDeces),
    ('financier', AppTexts.motifResiliationFinancier),
    ('autre', AppTexts.motifAutre),
  ];

  Future<void> _choisirDate() async {
    final maintenant = ref.read(horlogeProvider)();
    final choisie = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(maintenant) ? maintenant : _date,
      firstDate: DateTime(maintenant.year - 5, 1, 1),
      lastDate: maintenant,
    );
    if (choisie != null) setState(() => _date = choisie);
  }

  /// Libellé FR du chip choisi (jamais la clé interne) — l'écran qui demande
  /// un motif doit l'écouter : il est porté par la ligne d'audit du moteur.
  /// « Autre » rend son libellé, la feuille n'ayant pas de champ texte libre.
  String? get _libelleMotif {
    for (final (cle, libelle) in _motifs) {
      if (cle == _motif) return libelle;
    }
    return null;
  }

  /// Le geste confirmé : le moteur écrit (statut sortie, tracé §4.6) ; la
  /// feuille se referme, la fiche s'actualise (bandeaux T2, crédits S01).
  Future<void> _resilier() async {
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(familleServiceProvider);
    final ok = await showConfirmSheet(
      context,
      titre: AppTexts.resilierLaFamille,
      recap: _CartesConsequences(familleId: widget.famille.id!, date: _date),
      boutonConfirmer: AppTexts.marquerSortie,
      sheetKey: const Key('confirm-sheet-resiliation'),
    );
    if (ok != true) return;
    try {
      await service.marquerFamilleSortie(
        widget.famille.id!,
        motif: _libelleMotif ?? widget.motifRecueilli,
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
      return;
    }
    // Le moteur a écrit le statut : la fiche doit le rendre (bandeau sortie,
    // bandeau crédit) — mêmes invalidations que partout ailleurs après
    // écriture, la lecture `watchFamille` étant à sens unique.
    ref.invalidate(familleDetailProvider(widget.famille.id!));
    ref.invalidate(soldeFamilleProvider(widget.famille.id!));
    if (mounted) Navigator.of(context).pop();
    messenger.showSnackBar(
      const SnackBar(content: Text(AppTexts.familleSortieMarquee)),
    );
  }

  /// Soudure T5 : la sortie est acquise (le transfert a vidé F) — le bouton
  /// rend l'état de fait, il n'appelle le moteur sous aucun prétexte.
  void _enregistrerSansReecrire() {
    final messenger = ScaffoldMessenger.of(context);
    ref.invalidate(familleDetailProvider(widget.famille.id!));
    Navigator.of(context).pop();
    messenger.showSnackBar(
      const SnackBar(content: Text(AppTexts.familleSortieMarquee)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppSemantiques.de(context);
    return SafeArea(
      key: const Key('feuille-resiliation'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppTexts.resilierLaFamille,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.s),
              if (widget.dejaSortie)
                Card(
                  key: const Key('bandeau-resiliation-deja-soldee'),
                  color: s.info.withValues(alpha: 0.10),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.s),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline, color: s.info),
                        const SizedBox(width: AppSpacing.s),
                        const Expanded(
                          child: Text(AppTexts.resiliationDejaSoldee),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                Row(
                  children: [
                    OutlinedButton.icon(
                      key: const Key('champ-date-resiliation'),
                      icon: const Icon(Icons.event_outlined),
                      label: Text(AppFormats.date(_date)),
                      onPressed: _choisirDate,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                const Text(
                  AppTexts.resiliationDateExplication,
                  key: Key('explication-date-resiliation'),
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: AppSpacing.s),
                Wrap(
                  spacing: AppSpacing.xs,
                  children: [
                    for (final (cle, libelle) in _motifs)
                      FilterChip(
                        key: Key('motif-resiliation-$cle'),
                        label: Text(libelle),
                        selected: _motif == cle,
                        onSelected: (_) => setState(() => _motif = cle),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.m),
              _CartesConsequences(familleId: widget.famille.id!, date: _date),
              const SizedBox(height: AppSpacing.m),
              SizedBox(
                width: double.infinity,
                child: widget.dejaSortie
                    ? FilledButton(
                        key: const Key('bouton-enregistrer-resiliation'),
                        onPressed: _enregistrerSansReecrire,
                        child: const Text(AppTexts.enregistrerResiliation),
                      )
                    : FilledButton.tonalIcon(
                        key: const Key('bouton-resilier-famille'),
                        style: FilledButton.styleFrom(
                          backgroundColor: s.attention.withValues(alpha: 0.18),
                          foregroundColor: s.attention,
                        ),
                        icon: const Icon(Icons.logout),
                        label: const Text(AppTexts.resilierLaFamille),
                        onPressed: _resilier,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Les trois cartes de conséquences (clé `cartes-consequences`), calculées en
/// direct : valeurs LUES, aucune dette ressaisie. Elles vivent dans un
/// `Consumer` pour que le ConfirmSheet les repeigne lui aussi en direct.
class _CartesConsequences extends ConsumerWidget {
  const _CartesConsequences({required this.familleId, required this.date});

  final int familleId;
  final DateTime date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lignes = ref.watch(moisFamilleProvider(familleId));
    final retards = ref.watch(retardsFamillesProvider);
    final credit = ref.watch(soldeFamilleProvider(familleId));
    // Loading → rien (jamais de spinner dans les widgets testés).
    if (!lignes.hasValue || !retards.hasValue || !credit.hasValue) {
      return const SizedBox.shrink();
    }
    final s = AppSemantiques.de(context);
    final mois = moisDeResiliation(lignes.requireValue, date);
    final moisEnRetard = lignes.requireValue
        .where(
          (l) =>
              l.facturee &&
              !l.annulee &&
              l.statutMois == StatutSessionMois.ouvert &&
              l.manque > 0,
        )
        .length;
    final arriere = retards.requireValue
        .where((r) => r.familleId == familleId)
        .fold<int>(0, (t, r) => t + r.manque.value);
    final solde = credit.requireValue;
    return Column(
      key: const Key('cartes-consequences'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _carte(
          context: context,
          cle: const Key('carte-dernier-mois-du'),
          icone: Icons.event_available_outlined,
          titre: AppTexts.titreDernierMoisDu,
          valeur: mois == null
              ? AppTexts.sortieAucunMoisFacture
              : AppTexts.sortieDernierMoisDu(AppFormats.mois(mois.debut)),
        ),
        _carte(
          context: context,
          cle: const Key('carte-arrieres-resiliation'),
          icone: Icons.warning_amber_rounded,
          titre: AppTexts.titreArrieres,
          valeur: arriere > 0
              ? AppTexts.sortieArrieresMois(
                  moisEnRetard,
                  AppFormats.montant(arriere),
                )
              : AppTexts.sortieAucunArriere,
          couleur: arriere > 0 ? s.attention : null,
        ),
        _carte(
          context: context,
          cle: const Key('carte-credit-resiliation'),
          icone: Icons.savings_outlined,
          titre: AppTexts.credit,
          valeur: solde > 0
              ? AppTexts.sortieCredit(AppFormats.montant(solde))
              : AppTexts.sortieAucunCredit,
          couleur: solde > 0 ? s.info : null,
          sobre: solde <= 0,
        ),
      ],
    );
  }

  Widget _carte({
    required BuildContext context,
    required Key cle,
    required IconData icone,
    required String titre,
    required String valeur,
    Color? couleur,
    bool sobre = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Card(
        key: cle,
        child: ListTile(
          dense: true,
          leading: Icon(icone, color: couleur),
          title: Text(
            titre,
            style: sobre
                ? const TextStyle(color: Colors.grey, fontSize: 12)
                : Theme.of(
                    context,
                  ).textTheme.labelMedium?.copyWith(color: couleur),
          ),
          subtitle: Text(
            valeur,
            style: sobre ? const TextStyle(color: Colors.grey) : null,
          ),
        ),
      ),
    );
  }
}
