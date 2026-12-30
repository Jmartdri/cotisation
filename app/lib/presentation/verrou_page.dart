import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../composition/providers.dart';
import '../core/textes/app_texts.dart';
import '../core/widgets/section_card.dart';
import '../domain/verrou/verrouillage.dart';
import '../domain/values/pin.dart';
import 'auth_controller.dart';
import 'biometrie.dart';
import 'ui_mapper.dart';
import 'verrou_controllers.dart';

/// S27 — Verrouillage (README_UI §S27, 6.3).
/// - [VerrouMode.porte] : plein écran, sans retour — PIN 4 à 6 chiffres ou
///   biométrie (activée ET capteur disponible). Aucun PIN nulle part (1ᵉʳ
///   lancement) : pose obligatoire, PIN + confirmation, jamais de
///   contournement.
/// - [VerrouMode.reglages] : poussé depuis S26 — changer le PIN (ancien
///   exigé), activer la biométrie (ligne absente sans capteur), délai.
enum VerrouMode { porte, reglages }

class VerrouPage extends ConsumerStatefulWidget {
  const VerrouPage({super.key, required this.mode});

  final VerrouMode mode;

  @override
  ConsumerState<VerrouPage> createState() => _VerrouPageState();
}

class _VerrouPageState extends ConsumerState<VerrouPage> {
  final _pin = TextEditingController();
  final _confirmation = TextEditingController();

  /// Bug S27 : le tap réclame explicitement le focus de CE champ (FocusNode
  /// propre par champ), plus de confirmation qui tape dans le 1ᵉʳ champ.
  final _pinFocus = FocusNode();
  final _confirmationFocus = FocusNode();
  String? _erreur;
  bool _enCours = false;

  /// Disponibilité résolue HORS chemin de peinture : `local_auth` ne répond
  /// jamais sous fake-async, un `await` dans `build()` pendrait le test.
  /// null = pas encore résolue (la ligne biométrie reste absente).
  bool? _biometrieDisponible;

  DelaiVerrou _delai = lireDelai();

  @override
  void initState() {
    super.initState();
    _resoudreBiometrie();
  }

  Future<void> _resoudreBiometrie() async {
    final dispo = await ref.read(biometrieProvider).disponible();
    if (mounted) setState(() => _biometrieDisponible = dispo);
  }

  @override
  void dispose() {
    _pin.dispose();
    _confirmation.dispose();
    _pinFocus.dispose();
    _confirmationFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.mode == VerrouMode.reglages) return _reglages();
    return PopScope(
      // Plein écran sans retour : seule la levée du verrou sort de la page.
      canPop: false,
      child: Scaffold(body: SafeArea(child: _porte())),
    );
  }

  // --- Porte -----------------------------------------------------------------

  Widget _porte() {
    final etat = ref.watch(authControllerProvider);
    final utilisateur = etat.value;
    // Pose obligatoire : une identité sans PIN (compte seedé du bootstrap).
    final enPose = utilisateur != null && !utilisateur.aUnPin;
    if (!etat.hasValue && !etat.hasError) {
      return const Center(child: CircularProgressIndicator());
    }

    final bioPreferee = ref.watch(prefererBiometrieProvider);
    final message = enPose
        ? _erreur
        : (etat.error == null ? null : messageErreur(etat.error!));

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.lock_outline, size: 48),
            const SizedBox(height: 12),
            Text(
              AppTexts.verrouTitre,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 24),
            if (enPose) ..._champPose() else ..._champSaisie(message),
            if (!enPose && bioPreferee && _biometrieDisponible == true) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('verrou-bouton-biometrie'),
                icon: const Icon(Icons.fingerprint),
                label: const Text(AppTexts.verrouBiometrieAide),
                onPressed: _enCours ? null : _deverrouillerParBiometrie,
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _champPose() {
    return [
      Text(AppTexts.verrouAidePose),
      const SizedBox(height: 16),
      _champ(
        key: const Key('verrou-champ-pin'),
        controller: _pin,
        label: AppTexts.verrouPosePin,
        focusNode: _pinFocus,
      ),
      const SizedBox(height: 8),
      _champ(
        key: const Key('verrou-champ-confirmer'),
        controller: _confirmation,
        label: AppTexts.verrouConfirmerPin,
        focusNode: _confirmationFocus,
      ),
      if (_erreur != null) _texteErreur(_erreur!),
      const SizedBox(height: 16),
      FilledButton(
        key: const Key('verrou-bouton-pose'),
        onPressed: _enCours ? null : _poserPin,
        child: const Text(AppTexts.verrouConfirmerPose),
      ),
    ];
  }

  List<Widget> _champSaisie(String? message) {
    return [
      _champ(
        key: const Key('verrou-champ-pin'),
        controller: _pin,
        label: AppTexts.verrouSaisiePin,
        focusNode: _pinFocus,
      ),
      if (message != null) _texteErreur(message),
      const SizedBox(height: 16),
      FilledButton(
        key: const Key('verrou-bouton-deverrouiller'),
        onPressed: _enCours ? null : _deverrouillerParPin,
        child: const Text(AppTexts.verrouDeverrouiller),
      ),
    ];
  }

  Future<void> _poserPin() async {
    final brut = _pin.text;
    if (brut != _confirmation.text) {
      setState(() => _erreur = AppTexts.verrouConfirmationDifferente);
      return;
    }
    final Pin pin;
    try {
      pin = Pin.saisi(brut);
    } on Object catch (e) {
      setState(() => _erreur = messageErreur(e));
      return;
    }
    final utilisateur = ref.read(authControllerProvider).value;
    if (utilisateur?.id == null) {
      setState(() => _erreur = AppTexts.aucunConnecte);
      return;
    }
    setState(() {
      _erreur = null;
      _enCours = true;
    });
    try {
      // Le notifier équipe le compte et ouvre la session ; la page ne touche
      // ni l'état d'identité ni la session.
      await ref
          .read(authControllerProvider.notifier)
          .poserPin(utilisateur!.id!, pin);
    } on Object catch (e) {
      if (mounted) setState(() => _erreur = messageErreur(e));
      return;
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
    _lever();
  }

  Future<void> _deverrouillerParPin() async {
    setState(() {
      _erreur = null;
      _enCours = true;
    });
    await ref.read(authControllerProvider.notifier).connexion(_pin.text);
    if (!mounted) return;
    setState(() => _enCours = false);
    if (ref.read(authControllerProvider).hasValue) {
      _pin.clear();
      _lever();
    }
  }

  Future<void> _deverrouillerParBiometrie() async {
    setState(() {
      _erreur = null;
      _enCours = true;
    });
    final ok = await ref
        .read(biometrieProvider)
        .verifier(AppTexts.verrouBiometrieRaison);
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _erreur = AppTexts.verrouErreurBiometrie;
        _enCours = false;
      });
      return;
    }
    // La session n'a jamais été effacée (verrou ≠ logout) : pas de PIN à
    // redire, le notifier recharge l'identité depuis cette session.
    await ref.read(authControllerProvider.notifier).deverrouiller();
    if (!mounted) return;
    setState(() => _enCours = false);
    if (ref.read(authControllerProvider).hasValue) {
      _pin.clear();
      _lever();
    }
  }

  /// Handoff au garde de coque (task 6) : la route `/verrouillage` écoutera
  /// ce booléen ; le rattrapage d'ouverture (A23) s'exécute avant de peindre
  /// S01 — cette page ne navigue jamais elle-même.
  void _lever() {
    ref.read(controleurVerrouProvider.notifier).lever();
  }

  // --- Réglages ----------------------------------------------------------------

  Widget _reglages() {
    final biometrieActive = ref.watch(prefererBiometrieProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(AppTexts.verrouTitre)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionCard(
            titre: AppTexts.securiteTitre,
            enfant: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  key: const Key('verrou-bouton-changer-pin'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.pin_outlined),
                  title: const Text(AppTexts.verrouChangerPin),
                  onTap: _feuilleChangementPin,
                ),
                // Sans capteur, afficher la ligne serait un mensonge : la
                // disponibilité est résolue hors peinture, jamais devinée.
                if (_biometrieDisponible == true)
                  SwitchListTile(
                    key: const Key('verrou-bascule-biometrie'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text(AppTexts.verrouBiometrie),
                    subtitle: const Text(AppTexts.verrouBiometrieAide),
                    value: biometrieActive,
                    onChanged: (valeur) => ref
                        .read(prefererBiometrieProvider.notifier)
                        .activer(valeur),
                  ),
              ],
            ),
          ),
          SectionCard(
            titre: AppTexts.verrouDelai,
            enfant: SegmentedButton<DelaiVerrou>(
              segments: const [
                ButtonSegment(
                  value: DelaiVerrou.immediat,
                  label: Text(AppTexts.verrouDelaiImmediat),
                ),
                ButtonSegment(
                  value: DelaiVerrou.uneMinute,
                  label: Text(AppTexts.verrouDelaiUneMinute),
                ),
                ButtonSegment(
                  value: DelaiVerrou.cinqMinutes,
                  label: Text(AppTexts.verrouDelaiCinqMinutes),
                ),
                ButtonSegment(
                  value: DelaiVerrou.jamais,
                  label: Text(AppTexts.verrouDelaiJamais),
                ),
              ],
              selected: {_delai},
              onSelectionChanged: (choix) async {
                setState(() => _delai = choix.first);
                await ref
                    .read(controleurVerrouProvider.notifier)
                    .changerDelai(choix.first);
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _feuilleChangementPin() async {
    final change = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      // Non contournable d'un tap : seule une réponse explicite ferme.
      isDismissible: false,
      enableDrag: false,
      useRootNavigator: true,
      builder: (_) => const _FeuilleChangementPin(),
    );
    if (change == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text(AppTexts.verrouPinChange)));
    }
  }
}

/// Feuille « Changer le PIN » : l'ancien PIN est exigé et prouvé par un vrai
/// login avant toute écriture ; le nouveau PIN déjà pris par un autre compte
/// est refusé (`PinDejaPrisError`, jamais d'écrasement silencieux).
class _FeuilleChangementPin extends ConsumerStatefulWidget {
  const _FeuilleChangementPin();

  @override
  ConsumerState<_FeuilleChangementPin> createState() =>
      _FeuilleChangementPinState();
}

class _FeuilleChangementPinState extends ConsumerState<_FeuilleChangementPin> {
  final _ancien = TextEditingController();
  final _nouveau = TextEditingController();
  final _confirmer = TextEditingController();
  String? _erreur;
  bool _enCours = false;

  @override
  void dispose() {
    _ancien.dispose();
    _nouveau.dispose();
    _confirmer.dispose();
    super.dispose();
  }

  Future<void> _changer() async {
    final Pin ancien;
    final Pin nouveau;
    try {
      ancien = Pin.saisi(_ancien.text);
      nouveau = Pin.saisi(_nouveau.text);
    } on Object catch (e) {
      setState(() => _erreur = messageErreur(e));
      return;
    }
    if (_nouveau.text != _confirmer.text) {
      setState(() => _erreur = AppTexts.verrouConfirmationDifferente);
      return;
    }
    if (nouveau.chiffres == ancien.chiffres) {
      // Collision 5.2 : « changer » pour rien serait un écrasement silencieux.
      setState(() => _erreur = AppTexts.verrouPinIdentique);
      return;
    }
    final id = ref.read(authControllerProvider).value?.id;
    if (id == null) {
      setState(() => _erreur = AppTexts.aucunConnecte);
      return;
    }
    setState(() {
      _erreur = null;
      _enCours = true;
    });
    try {
      // L'ancien est prouvé par un login réel : personne ne le reconnaît →
      // rien n'est écrit.
      await ref.read(authRepositoryProvider).login(ancien);
      await ref.read(depotUtilisateursProvider).definirPin(id, nouveau);
    } on Object catch (e) {
      if (mounted) setState(() => _erreur = messageErreur(e));
      return;
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppTexts.verrouChangerPin,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              _champ(
                key: const Key('verrou-champ-ancien'),
                controller: _ancien,
                label: AppTexts.verrouAncienPin,
              ),
              const SizedBox(height: 8),
              _champ(
                key: const Key('verrou-champ-nouveau'),
                controller: _nouveau,
                label: AppTexts.verrouNouveauPin,
              ),
              const SizedBox(height: 8),
              _champ(
                key: const Key('verrou-champ-confirmer-nouveau'),
                controller: _confirmer,
                label: AppTexts.verrouConfirmerPin,
              ),
              if (_erreur != null)
                Text(
                  _erreur!,
                  key: const Key('verrou-erreur-changement'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('verrou-bouton-changement'),
                onPressed: _enCours ? null : _changer,
                child: const Text(AppTexts.enregistrer),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text(AppTexts.annuler),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _champ({
  required Key key,
  required TextEditingController controller,
  required String label,
  FocusNode? focusNode,
}) {
  return TextField(
    key: key,
    controller: controller,
    focusNode: focusNode,
    // Bug S27 : le tap pose la focale de CE champ, la saisie le suit.
    onTap: focusNode == null ? null : () => focusNode.requestFocus(),
    obscureText: true,
    maxLength: 6,
    keyboardType: TextInputType.numberWithOptions(decimal: false),
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    // Le compteur « n/6 » de `maxLength` n'a rien à faire sur un champ PIN.
    decoration: InputDecoration(labelText: label, counterText: ''),
  );
}

Widget _texteErreur(String message) {
  return Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Text(
      message,
      key: const Key('verrou-erreur'),
      style: const TextStyle(color: Colors.red),
    ),
  );
}
