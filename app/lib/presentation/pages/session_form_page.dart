import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../composition/providers.dart';
import '../../core/format/app_formats.dart';
import '../../core/textes/app_texts.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/app_button.dart';
import '../../domain/models/session.dart';
import '../active_session_provider.dart';
import '../sessions_controllers.dart';
import '../ui_mapper.dart';

/// Formulaire session : création ou correction d'un brouillon (même écran,
/// le mode dépend de la présence de [sessionId]).
class SessionFormPage extends ConsumerStatefulWidget {
  const SessionFormPage({this.sessionId, super.key});

  final int? sessionId;

  bool get enCreation => sessionId == null;

  @override
  ConsumerState<SessionFormPage> createState() => _SessionFormPageState();
}

class _SessionFormPageState extends ConsumerState<SessionFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _libelle = TextEditingController();
  final _nbMois = TextEditingController(text: '12');
  final _bareme = TextEditingController();
  // 6.7 T7 : la date de début se saisit AUSSI en dur (jj/MM/aaaa, saisie qui
  // remplace) ou au sélecteur ; l'état vrai reste l'objet `DateTime`.
  final _debutTexte = TextEditingController();
  DateTime? _debut;
  String? _erreurDate;
  bool _enCours = false;

  Session? _sessionChargee;
  bool _chargementEchoue = false;

  @override
  void initState() {
    super.initState();
    if (!widget.enCreation) {
      _charge();
    }
  }

  Future<void> _charge() async {
    // Correction d'un brouillon : on repart de la session existante, barème
    // actif compris (le formulaire en est désormais le point de saisie).
    try {
      final sessions = await ref.read(sessionRepositoryProvider).tout();
      final s = sessions.where((x) => x.id == widget.sessionId).firstOrNull;
      if (!mounted) return;
      if (s == null || !s.estBrouillon) {
        setState(() => _chargementEchoue = true);
        return;
      }
      final baremeActif = await ref.read(baremeRepositoryProvider).actif(s.id!);
      if (!mounted) return;
      setState(() {
        _sessionChargee = s;
        _libelle.text = s.libelle;
        _nbMois.text = '${s.nbMois}';
        _debut = s.dateDebut;
        // 6.7 T7 : le champ texte porte la date reprise (jj/MM/aaaa).
        _debutTexte.text = AppFormats.date(s.dateDebut);
        if (baremeActif != null) {
          _bareme.text = '${baremeActif.montant.value}';
        }
      });
    } catch (_) {
      if (mounted) setState(() => _chargementEchoue = true);
    }
  }

  @override
  void dispose() {
    _libelle.dispose();
    _nbMois.dispose();
    _bareme.dispose();
    _debutTexte.dispose();
    super.dispose();
  }

  DateTime get _fin {
    // dateFin = **dernier jour** du dernier mois couvert (ecartMois du
    // domaine compte les mois inclusifs).
    final n = int.tryParse(_nbMois.text.trim()) ?? 0;
    return DateTime(_debut!.year, _debut!.month + n, 0);
  }

  /// Source de vérité unique de la date (saisie ou sélecteur) : l'objet
  /// `DateTime` peint dans le champ, en remplacement — jamais d'append.
  void _poserDate(DateTime d) {
    setState(() {
      _debut = d;
      _debutTexte.text = AppFormats.date(d);
      _erreurDate = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_chargementEchoue) {
      return Scaffold(
        appBar: AppBar(title: const Text(AppTexts.modifier)),
        body: const Center(child: Text(AppTexts.sessionIntrouvable)),
      );
    }
    if (!widget.enCreation && _sessionChargee == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final n = int.tryParse(_nbMois.text.trim());
    final finValide = _debut != null && n != null && n >= 1;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.enCreation ? AppTexts.nouvelleSession : AppTexts.modifier,
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.m),
          children: [
            TextFormField(
              key: const Key('champ-libelle'),
              controller: _libelle,
              decoration: const InputDecoration(
                labelText: AppTexts.libelleSession,
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? AppTexts.erreurRequis
                  : null,
            ),
            const SizedBox(height: AppSpacing.m),
            // 6.7 T7 : la date se saisit en dur — frappe qui REMPLACE (jamais append),
            // parse stricte, cause affichée si invalide ; le sélecteur borné reste la porte.
            TextFormField(
              key: const Key('champ-date-debut'),
              controller: _debutTexte,
              keyboardType: TextInputType.datetime,
              decoration: InputDecoration(
                labelText: AppTexts.dateDebut,
                hintText: AppTexts.hintDateEntree,
                errorText: _erreurDate,
                suffixIcon: IconButton(
                  key: const Key('bouton-selecteur-date'),
                  icon: const Icon(Icons.calendar_today),
                  onPressed: () async {
                    final choisie = await showDatePicker(
                      context: context,
                      initialDate: _debut ?? ref.read(horlogeProvider)(),
                      firstDate: DateTime(2020),
                      // 6.7 T7 : lastDate borné — 2100 affichait huit siècles de flèches ;
                      // deux ans d'avance suffisent (la décision 19/12 autorise le passé).
                      lastDate: DateTime(
                        ref.read(horlogeProvider)().year + 2,
                        12,
                        31,
                      ),
                    );
                    if (choisie != null) _poserDate(choisie);
                  },
                ),
              ),
              validator: (_) => _erreurDate,
              onChanged: (v) {
                setState(() {
                  if (v.trim().isEmpty) {
                    _debut = null;
                    _erreurDate = null;
                  } else {
                    final date = AppFormats.parseDate(v);
                    if (date == null) {
                      _erreurDate = AppTexts.erreurDateInvalide;
                    } else {
                      _debut = date;
                      _erreurDate = null;
                    }
                  }
                });
              },
            ),
            TextFormField(
              key: const Key('champ-nb-mois'),
              controller: _nbMois,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: AppTexts.nombreDeMois,
                helperText: AppTexts.aideNombreDeMois,
              ),
              validator: (v) {
                final n = int.tryParse(v?.trim() ?? '');
                if (n == null || n < 1 || n > 60) return AppTexts.erreurNbMois;
                return null;
              },
            ),
            TextFormField(
              key: const Key('champ-bareme'),
              controller: _bareme,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: AppTexts.montantDeCotisation,
                helperText: AppTexts.aideBaremeSession,
              ),
              validator: (v) {
                final montant = int.tryParse(v?.trim() ?? '');
                if (montant == null || montant < 1) {
                  return AppTexts.erreurMontantInvalide;
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.s),
            Text(
              finValide
                  ? AppTexts.finDeSession(_fin)
                  : AppTexts.aideRenseignezDates,
            ),
            const SizedBox(height: AppSpacing.l),
            AppButton(
              key: const Key('bouton-enregistrer-session'),
              label: widget.enCreation
                  ? AppTexts.nouvelleSession
                  : AppTexts.enregistrer,
              variante: VarianteButton.primaire,
              onPressed: _enCours ? null : _enregistrer,
            ),
          ],
        ),
      ),
    );
  }

  /// Le bouton d'action est fermé tant que la date est invalide (ou vide) —
  /// `validator` nomme la cause ; la date du brouillon chargé est déjà valide.
  bool get _peutCreer => _erreurDate == null && _debut != null;

  Future<void> _enregistrer() async {
    if (!_formKey.currentState!.validate() || !_peutCreer) return;
    setState(() => _enCours = true);
    try {
      final session = widget.enCreation
          ? await creerSessionCommand(
              ref,
              libelle: _libelle.text.trim(),
              dateDebut: _debut!,
              dateFin: _fin,
              nbMois: int.parse(_nbMois.text.trim()),
              montantBareme: int.parse(_bareme.text.trim()),
            )
          : await modifierBrouillonCommand(
              ref,
              _sessionChargee!,
              libelle: _libelle.text.trim(),
              dateDebut: _debut,
              dateFin: _fin,
              nbMois: int.tryParse(_nbMois.text.trim()),
              montantBareme: int.tryParse(_bareme.text.trim()),
            );
      if (!mounted) return;
      // Le messenger survit au pop : le retour d'action se lit après
      // le retour à l'écran, jamais en silence.
      final messenger = ScaffoldMessenger.of(context);
      ref.read(activeSessionProvider.notifier).selectionner(session.id!);
      context.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text(AppTexts.sessionEnregistree)),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _enCours = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  }
}
