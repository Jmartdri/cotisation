import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../composition/providers.dart';
import '../core/format/app_formats.dart';
import '../core/textes/app_texts.dart';
import '../core/theme/app_dims.dart';
import '../core/widgets/impact_preview.dart';
import '../core/widgets/money_keypad.dart';
import '../domain/models/bareme.dart';
import '../domain/models/session_mois.dart';
import '../domain/values/montant.dart';
import 'auth_controller.dart' show auteurIdCourant;
import 'sessions_controllers.dart';
import 'ui_mapper.dart';

/// S22 — Feuille « Changer le tarif » (A19) : montant au pavé, mois cible
/// parmi les seuls mois **à venir**, aperçu d'impact recalculé live, puis
/// `changerMontant` du moteur (passage de témoin, D9). Les mois ouverts ne
/// sont ni proposés ni modifiés — c'est la règle, portée par la liste elle-
/// même ([moisCibleTarifProvider]), pas par un filtre décoratif.
Future<void> ouvrirFeuilleTarif(
  BuildContext context,
  WidgetRef ref,
  int sessionId,
) {
  // Le tarif courant est déjà chargé par la carte S20 : pré-remplissage
  // synchrone, la feuille n'attend pas un nouveau aller-retour pour peindre.
  final historique =
      ref.read(historiqueBaremeProvider(sessionId)).value ?? const <Bareme>[];
  final courant = _plusRecent(historique);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _FeuilleTarif(
      sessionId: sessionId,
      tarifInitial: courant?.montant.value,
    ),
  );
}

/// Le plus récent des barèmes utilisés (dateDebut max) : le tarif courant.
Bareme? _plusRecent(List<Bareme> historique) => historique.isEmpty
    ? null
    : historique.reduce((a, b) => a.dateDebut.isAfter(b.dateDebut) ? a : b);

class _FeuilleTarif extends ConsumerStatefulWidget {
  const _FeuilleTarif({required this.sessionId, required this.tarifInitial});

  final int sessionId;
  final int? tarifInitial;

  @override
  ConsumerState<_FeuilleTarif> createState() => _FeuilleTarifState();
}

class _FeuilleTarifState extends ConsumerState<_FeuilleTarif> {
  late String _chiffres = widget.tarifInitial?.toString() ?? '';
  int? _cibleId;
  bool _enCours = false;
  String? _erreur;

  int get _montant => _chiffres.isEmpty ? 0 : (int.tryParse(_chiffres) ?? 0);

  // Mêmes bornes que la saisie de versement (S13) : entier d'ariary, pas de
  // décimale, valeur plafonnée pour rester dans un int.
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

  /// Mois choisi : dernier tap, sinon premier du mois à venir (présélection
  /// imposée par la spec — le plus tôt possible hors mois ouverts).
  SessionMois? _cible(List<SessionMois> moisCible) => moisCible.isEmpty
      ? null
      : moisCible.where((m) => m.id == _cibleId).firstOrNull ?? moisCible.first;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moisCible = ref.watch(moisCibleTarifProvider(widget.sessionId));
    final cible = _cible(moisCible);
    final ancien = _plusRecent(
      ref.watch(historiqueBaremeProvider(widget.sessionId)).value ??
          const <Bareme>[],
    );
    final effectif = ref.watch(effectifInscritProvider(widget.sessionId)).value;

    // Aperçu d'impact : pur calcul d'affichage (ancien, nouveau, effectif
    // lu) — aucune obligation n'est touchée avant l'application réelle.
    final ancienValeur = ancien?.montant.value;
    final ecart = ancienValeur == null ? null : _montant - ancienValeur;
    final peutAppliquer =
        !_enCours && cible != null && _montant > 0 && ecart != 0;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.l),
        child: Column(
          key: const Key('feuille-tarif'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppTexts.changerTarif, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.m),
            Text(AppTexts.nouveauTarif, style: theme.textTheme.bodySmall),
            Text(
              AppFormats.montant(_montant),
              key: const Key('champ-montant-tarif'),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            MoneyKeypad(onDigit: _digit, onBackspace: _retirer),
            const SizedBox(height: AppSpacing.s),
            Text(AppTexts.moisCibleTitre, style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            if (moisCible.isEmpty)
              // La règle rendue : rien à changer si tout est déjà ouvert.
              Text(AppTexts.moisCibleAucun, style: theme.textTheme.bodySmall)
            else
              Wrap(
                key: const Key('liste-mois-cible'),
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final m in moisCible)
                    ChoiceChip(
                      key: Key('mois-cible-${m.id}'),
                      label: Text(AppFormats.mois(m.debut)),
                      selected: m.id == cible?.id,
                      onSelected: (_) => setState(() => _cibleId = m.id),
                    ),
                ],
              ),
            const SizedBox(height: AppSpacing.m),
            if (ancienValeur != null && cible != null && _montant > 0)
              ImpactPreview(
                lignes: [
                  AppTexts.impactTarif(
                    _sansUnite(ancienValeur),
                    _sansUnite(_montant),
                    AppFormats.mois(cible.debut),
                    _signe(ecart!),
                    effectif ?? 0,
                    _signe(ecart * (effectif ?? 0)),
                  ),
                ],
                note: AppTexts.moisOuvertsNonModifies,
              ),
            if (_erreur != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s),
                child: Text(
                  _erreur!,
                  key: const Key('erreur-appliquer-tarif'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.m),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('bouton-appliquer'),
                onPressed: peutAppliquer ? _appliquer : null,
                child: Text(
                  AppTexts.tarifAppliquer(
                    cible == null ? '' : AppFormats.mois(cible.debut),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// « 16 000 » sans le suffixe Ar (la ligne d'impact ne porte l'unité
  /// qu'une fois par montant).
  static String _sansUnite(int valeur) =>
      AppFormats.montant(valeur).replaceFirst('\u00A0Ar', '');

  /// Montant signé pour l'aperçu : « +4 000 Ar » / « -1 500 Ar ».
  static String _signe(int valeur) => valeur > 0
      ? '+${AppFormats.montant(valeur)}'
      : AppFormats.montant(valeur);

  Future<void> _appliquer() async {
    final cible = _cible(ref.read(moisCibleTarifProvider(widget.sessionId)));
    if (cible?.id == null || _montant <= 0 || _enCours) return;
    // Messenger capté avant l'await : le Scaffold de la feuille disparaît à
    // la fermeture, le snack doit survivre au pop.
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _enCours = true);
    try {
      await ref
          .read(baremeServiceProvider)
          .changerMontant(
            widget.sessionId,
            montant: Montant.positif(_montant),
            // Le mois cible vient de l'échéancier : déjà un 1er de mois.
            dateDebut: cible!.debut,
            auteur: auteurIdCourant(ref),
            date: ref.read(horlogeProvider)(),
          );
      // Fraîcheur des cartes S20 : tarif courant, historique dépliable et dû
      // mensuel recalculés dès le retour sur la liste.
      ref.invalidate(historiqueBaremeProvider(widget.sessionId));
      ref.invalidate(baremeCourantProvider);
      ref.invalidate(duMensuelProvider(widget.sessionId));
      messenger.showSnackBar(
        SnackBar(
          content: Text(AppTexts.tarifApplique(AppFormats.mois(cible.debut))),
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      // Refus du moteur (mois devenu ouvert entre-temps, hors session…) :
      // message dans la feuille, rien n'est refermé.
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _erreur = messageErreur(e);
      });
    }
  }
}
