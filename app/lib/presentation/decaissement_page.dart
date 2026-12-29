import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../composition/providers.dart';
import 'auth_controller.dart';
import '../core/format/app_formats.dart';
import '../core/textes/app_texts.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_dims.dart';
import '../core/widgets/money_keypad.dart';
import '../core/widgets/section_card.dart';
import '../data/datasources/database.dart' show MoisPaye;
import '../domain/services/financial/adjustment_service.dart';
import '../domain/values/motifs.dart';
import '../domain/values/montant.dart';
import '../domain/values/statuts.dart';
import 'active_session_provider.dart' show sessionsProvider;
import 'familles_controllers.dart'
    show membresAvecNomProvider, soldeFamilleProvider;
import 'ui_mapper.dart';
import 'versement_controllers.dart'
    show
        famillesNommeesProvider,
        famillesRecentesProvider,
        retardsFamillesProvider;

/// Clé de la simulation « rembourseCotisation » (S18) : mois + montant.
class CleSimulationCotisation {
  const CleSimulationCotisation(this.obligationId, this.montant);

  final int obligationId;
  final int montant;

  @override
  bool operator ==(Object other) =>
      other is CleSimulationCotisation &&
      other.obligationId == obligationId &&
      other.montant == montant;

  @override
  int get hashCode => Object.hash(obligationId, montant);
}

final moisPayesProvider = FutureProvider.family<List<MoisPaye>, int>(
  (ref, familleId) =>
      ref.watch(databaseProvider).moisPayesPourRemboursement(familleId),
);

final simulationCotisationProvider =
    FutureProvider.family<
      SimulationRemboursementCotisation,
      CleSimulationCotisation
    >((ref, cle) {
      if (cle.montant <= 0) {
        return const SimulationRemboursementCotisation(
          creditAvant: 0,
          excedentLibere: 0,
          montant: 0,
        );
      }
      return ref
          .watch(adjustmentServiceProvider)
          .simulerRemboursementCotisation(
            obligationId: cle.obligationId,
            montant: Montant.derive(cle.montant),
          );
    });

final sessionCouvrantDateProvider = FutureProvider.family<String?, DateTime>(
  (ref, date) => ref.watch(databaseProvider).sessionCouvrantLaDate(date),
);

/// S18 — Décaissement (A12/A14) : un seul formulaire pour toutes les sorties,
/// **le motif décide du reste** (règles 21–24). Remboursement de cotisation =
/// transaction ajustement + sortie (règle 26) avec simulation en trois lignes.
class DecaissementPage extends ConsumerStatefulWidget {
  const DecaissementPage({this.familleId, this.motifInitial, super.key});

  final int? familleId;
  final MotifDecaissement? motifInitial;

  @override
  ConsumerState<DecaissementPage> createState() => _DecaissementPageState();
}

class _DecaissementPageState extends ConsumerState<DecaissementPage> {
  late int? _familleId = widget.familleId;
  MotifDecaissement? _motif;
  String _chiffres = '';
  late DateTime _date;
  final _recherche = TextEditingController();
  final _note = TextEditingController();
  final Set<int> _beneficiaires = {};
  int? _obligationId;
  bool _enCours = false;

  int get _montant => _chiffres.isEmpty ? 0 : (int.tryParse(_chiffres) ?? 0);

  @override
  void initState() {
    super.initState();
    // 6.7 T5 (#4) : aujourd'hui ne tombe pas toujours dans une session. Quand
    // aucune ne couvre aujourd'hui, la feuille propose d'office la borne la
    // plus récente encore utilisable (le dernier jour de session le plus
    // récent) plutôt qu'une date que le moteur refusera.
    final maintenant = ref.read(horlogeProvider)();
    _date = _dateProposee(maintenant);
    _motif = widget.motifInitial ?? MotifDecaissement.rembourseCredit;
  }

  /// Date proposée : aujourd'hui s'il est couvert par une session, sinon le
  /// dernier jour de la session couvrante/la plus récente qui borne l'écran.
  /// Lecture synchrone hors build (initState), tolérante : rien de résolu →
  /// aujourd'hui (le comportement d'avant, jamais un plantage).
  DateTime _dateProposee(DateTime maintenant) {
    final sessions = ref.read(sessionsProvider).value;
    if (sessions == null || sessions.isEmpty) return maintenant;
    bool couvre(DateTime d) => sessions.any(
      (s) =>
          s.statut != StatutSession.brouillon &&
          !d.isBefore(s.dateDebut) &&
          d.isBefore(s.dateFin.add(const Duration(days: 1))),
    );
    if (couvre(maintenant)) return maintenant;
    final valide = sessions.where((s) => s.statut != StatutSession.brouillon);
    if (valide.isEmpty) return maintenant;
    return valide
        .reduce((a, b) => a.dateFin.isAfter(b.dateFin) ? a : b)
        .dateFin;
  }

  @override
  void dispose() {
    _recherche.dispose();
    _note.dispose();
    super.dispose();
  }

  void _digit(String d) => setState(() {
    final valeur = int.tryParse(_chiffres + d) ?? 0;
    _chiffres = valeur.clamp(0, 999999999).toString();
  });

  void _retirer() => setState(
    () => _chiffres = _chiffres.length <= 1
        ? ''
        : _chiffres.substring(0, _chiffres.length - 1),
  );

  Future<void> _choisirDate() async {
    // 6.7 T7 : `firstDate` suit la fenêtre réelle de l'écran (la date proposée,
    // borne basse de l'audit) — 2020 inventait une plage que le moteur refuserait.
    final maintenant = ref.read(horlogeProvider)();
    final premier = _date.isBefore(maintenant) ? _date : maintenant;
    final choisie = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(maintenant) ? maintenant : _date,
      firstDate: premier,
      lastDate: maintenant,
    );
    if (choisie != null) setState(() => _date = choisie);
  }

  bool get _peutDecaisser {
    if (_familleId == null || _montant <= 0 || _enCours) return false;
    if (_motif == MotifDecaissement.rembourseCotisation) {
      return _obligationId != null;
    }
    return true;
  }

  Future<void> _enregistrer() async {
    final familleId = _familleId;
    final motif = _motif;
    if (familleId == null || motif == null || !_peutDecaisser) return;
    setState(() => _enCours = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (motif == MotifDecaissement.rembourseCotisation) {
        // Règle 26 : ajustement + sortie en une seule transaction (4.3).
        await ref
            .read(adjustmentServiceProvider)
            .rembourserCotisation(
              obligationId: _obligationId!,
              montant: Montant.positif(_montant),
              traitePar: auteurIdCourant(ref),
              motif: _note.text.trim().isEmpty ? null : _note.text.trim(),
              date: _date,
            );
      } else {
        await ref
            .read(decaissementServiceProvider)
            .decaisser(
              familleId: familleId,
              montant: Montant.positif(_montant),
              motif: motif,
              date: _date,
              traitePar: auteurIdCourant(ref),
              beneficiaires: _beneficiaires.toList(),
              note: _note.text.trim().isEmpty ? null : _note.text.trim(),
            );
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            AppTexts.decaissementEnregistre(AppFormats.montant(_montant)),
          ),
        ),
      );
      if (mounted) context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _enCours = false);
      messenger.showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppTexts.nouveauDecaissement)),
      body: SafeArea(
        child: _familleId == null
            ? _etapeFamille()
            : Column(
                children: [
                  Expanded(child: _formulaire()),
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
                        key: const Key('bouton-decaisser'),
                        onPressed: _peutDecaisser ? _enregistrer : null,
                        child: Text(
                          AppTexts.boutonDecaisser(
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

  // ------------------------------------------------------------------ famille

  Widget _etapeFamille() {
    final familles = ref.watch(famillesNommeesProvider);
    final recentes = ref.watch(famillesRecentesProvider).value ?? const [];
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
        Expanded(
          child: familles.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text(messageErreur(e)),
            data: (liste) {
              final vues = liste
                  .where((f) => f.nom.toLowerCase().contains(terme))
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
                        subtitle: recentes.contains(f.id)
                            ? const Text(AppTexts.recentes)
                            : null,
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

  // --------------------------------------------------------------- formulaire

  Widget _formulaire() {
    final familleId = _familleId!;
    final motif = _motif!;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.m),
      children: [
        ActionChip(
          key: const Key('puce-famille'),
          avatar: const Icon(Icons.home_work_outlined),
          label: Text(_nomFamille(familleId)),
          onPressed: () => setState(() => _familleId = null),
        ),
        const SizedBox(height: AppSpacing.s),
        Wrap(
          spacing: AppSpacing.s,
          children: [
            for (final m in MotifDecaissement.values)
              ChoiceChip(
                key: Key('motif-${m.name}'),
                label: Text(_libelleMotif(m)),
                selected: motif == m,
                onSelected: (_) => setState(() {
                  _motif = m;
                  _obligationId = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.m),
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
        _champsSelonMotif(familleId, motif),
        _apercu(familleId, motif),
        _bandeauArriere(familleId),
        _ligneSession(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.event_outlined),
          title: Text(
            _dateEstAujourdhui() ? AppTexts.aujourdhui : AppFormats.date(_date),
          ),
          onTap: _choisirDate,
        ),
        if (!motif.debiteCredit ||
            motif == MotifDecaissement.rembourseCotisation)
          TextField(
            key: const Key('champ-note'),
            controller: _note,
            decoration: const InputDecoration(
              label: Text(AppTexts.noteLabel),
              prefixIcon: Icon(Icons.edit_note),
            ),
          ),
      ],
    );
  }

  bool _dateEstAujourdhui() {
    final a = ref.watch(horlogeProvider)();
    return _date.year == a.year && _date.month == a.month && _date.day == a.day;
  }

  String _libelleMotif(MotifDecaissement m) => libelleMotifDecaissement(m);

  String _nomFamille(int id) {
    final liste = ref.read(famillesNommeesProvider).value ?? const [];
    return liste.where((f) => f.id == id).firstOrNull?.nom ?? '';
  }

  Widget _champsSelonMotif(int familleId, MotifDecaissement motif) {
    if (motif == MotifDecaissement.rembourseCredit) {
      final credit = ref.watch(soldeFamilleProvider(familleId)).value ?? 0;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
        child: Wrap(
          spacing: AppSpacing.s,
          children: [
            if (credit > 0 && credit != _montant)
              ActionChip(
                key: const Key('bouton-tout'),
                label: Text(
                  '${AppTexts.boutonTout} '
                  '${AppFormats.montant(credit)}',
                ),
                onPressed: () => setState(() => _chiffres = '$credit'),
              ),
          ],
        ),
      );
    }
    if (motif == MotifDecaissement.rembourseCotisation) {
      return _choixMois(familleId);
    }
    return _champBeneficiaires(familleId);
  }

  /// Choix du mois (payé uniquement) pour un remboursement de cotisation.
  Widget _choixMois(int familleId) {
    final mois = ref.watch(moisPayesProvider(familleId));
    return mois.when(
      loading: () => const LinearProgressIndicator(minHeight: 2),
      error: (e, _) => Text(messageErreur(e)),
      data: (liste) {
        if (liste.isEmpty) return const Text(AppTexts.aucunMoisRemboursable);
        final options = [
          for (final m in liste)
            DropdownMenuItem(
              value: m.obligationId,
              child: Text(
                '${AppFormats.mois(m.mois)} · '
                '${AppTexts.paye} ${AppFormats.montant(m.paye)}',
              ),
            ),
        ];
        if (_obligationId != null &&
            !liste.any((m) => m.obligationId == _obligationId)) {
          _obligationId = null;
        }
        return DropdownButtonFormField<int>(
          key: const Key('champ-mois-rembourse'),
          initialValue: _obligationId,
          decoration: const InputDecoration(
            label: Text(AppTexts.choisirMoisRembourse),
          ),
          items: options,
          onChanged: (v) => setState(() => _obligationId = v),
        );
      },
    );
  }

  /// Bénéficiaires informatifs (tous / quelques-uns / aucun), note en dessous.
  Widget _champBeneficiaires(int familleId) {
    final membres = ref.watch(membresAvecNomProvider(familleId)).value ?? [];
    if (membres.isEmpty) return const SizedBox.shrink();
    final tous = membres.map((m) => m.adhesion.personneId).toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppTexts.beneficiaires),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.s,
          children: [
            FilterChip(
              key: const Key('beneficiaires-tous'),
              label: const Text(AppTexts.beneficiairesTous),
              selected:
                  _beneficiaires.isNotEmpty &&
                  _beneficiaires.length == tous.length,
              onSelected: (v) => setState(() {
                _beneficiaires
                  ..clear()
                  ..addAll(v ? tous : const <int>{});
              }),
            ),
            for (final m in membres)
              FilterChip(
                key: Key('beneficiaire-${m.adhesion.personneId}'),
                label: Text(m.nom),
                selected: _beneficiaires.contains(m.adhesion.personneId),
                onSelected: (v) => setState(() {
                  if (v) {
                    _beneficiaires.add(m.adhesion.personneId);
                  } else {
                    _beneficiaires.remove(m.adhesion.personneId);
                  }
                }),
              ),
          ],
        ),
      ],
    );
  }

  /// Aperçu par motif : crédit → crédit, simulation en trois lignes, ou
  /// « sans effet » (S18).
  Widget _apercu(int familleId, MotifDecaissement motif) {
    if (motif == MotifDecaissement.rembourseCotisation) {
      final obligationId = _obligationId;
      if (obligationId == null || _montant <= 0) return const SizedBox.shrink();
      final sim = ref.watch(
        simulationCotisationProvider(
          CleSimulationCotisation(obligationId, _montant),
        ),
      );
      return sim.when(
        loading: () => const LinearProgressIndicator(minHeight: 2),
        error: (e, _) => Text(messageErreur(e)),
        data: (donnees) => SectionCard(
          titre: AppTexts.simulationTitre,
          enfant: Column(
            children: [
              _ligne(AppTexts.ligneCreditAvant, donnees.creditAvant),
              _ligne(
                AppTexts.ligneApresLiberation,
                donnees.creditApresLiberation,
              ),
              _ligne(
                AppTexts.ligneApresRemboursement,
                donnees.creditApresRemboursement,
              ),
              if (!donnees.estPossible)
                Text(
                  '${AppTexts.plafond} : '
                  '${AppFormats.montant(donnees.creditApresLiberation)}',
                  style: TextStyle(color: AppSemantiques.de(context).sortie),
                ),
            ],
          ),
        ),
      );
    }
    if (motif.debiteCredit) {
      final credit = ref.watch(soldeFamilleProvider(familleId)).value ?? 0;
      if (_montant <= 0) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
        child: Text(
          AppTexts.apercuCredit(
            AppFormats.montant(credit),
            AppFormats.montant((credit - _montant).clamp(0, 1 << 40)),
          ),
          textAlign: TextAlign.center,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
      child: Text(
        AppTexts.sansEffetCredit,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }

  Widget _ligne(String titre, int montant) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [Text(titre), Text(AppFormats.montant(montant))],
    ),
  );

  /// Avertissement C2 (provisoire, non bloquant) : arriéré de la famille.
  Widget _bandeauArriere(int familleId) {
    final retards = ref.watch(retardsFamillesProvider).value ?? const [];
    final retard = retards.where((r) => r.familleId == familleId).firstOrNull;
    if (retard == null || !retard.manque.isPositive) {
      return const SizedBox.shrink();
    }
    return Padding(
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
              AppTexts.bandeauArriere(AppFormats.montant(retard.manque.value)),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  /// Ligne en lecture seule : la session qui couvre la date (O1 provisoire).
  Widget _ligneSession() {
    final libelle = ref.watch(sessionCouvrantDateProvider(_date)).value;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.calendar_today_outlined),
      title: Text(AppTexts.sessionLectureSeuleTitre),
      subtitle: Text(
        libelle ?? AppTexts.sessionAucune,
        key: const Key('ligne-session'),
      ),
    );
  }
}
