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
  DateTime? _debut;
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
    super.dispose();
  }

  DateTime get _fin {
    // dateFin = **dernier jour** du dernier mois couvert (ecartMois du
    // domaine compte les mois inclusifs).
    final n = int.tryParse(_nbMois.text.trim()) ?? 0;
    return DateTime(_debut!.year, _debut!.month + n, 0);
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
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(AppTexts.dateDebut),
              subtitle: Text(
                _debut == null
                    ? AppTexts.choisirDate
                    : AppFormats.date(_debut!),
              ),
              trailing: const Icon(Icons.calendar_today),
              onTap: () async {
                final choisie = await showDatePicker(
                  context: context,
                  initialDate: _debut ?? ref.read(horlogeProvider)(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (choisie != null) setState(() => _debut = choisie);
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

  Future<void> _enregistrer() async {
    if (!_formKey.currentState!.validate() || _debut == null) return;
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
      ref.read(activeSessionProvider.notifier).selectionner(session.id!);
      context.go('/sessions');
    } catch (e) {
      if (!mounted) return;
      setState(() => _enCours = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  }
}
