import 'package:drift/drift.dart' show OrderingTerm;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;

import '../core/format/app_formats.dart';
import '../core/textes/app_texts.dart';
import '../core/widgets/section_card.dart';
import '../composition/providers.dart';
import '../domain/values/roles.dart';
import 'accueil_controllers.dart';
import 'auth_controller.dart';
import 'biometrie.dart';
import '../domain/verrou/verrouillage.dart';
import 'reglages_controllers.dart';
import 'routes.dart';
import 'theme_controllers.dart';
import 'ui_mapper.dart';
import 'verrou_controllers.dart';
import 'verrou_page.dart';

/// S26 — Réglages et sauvegarde (README_UI §S26, fiche 6.2) : ligne
/// connecté en lecture seule (les comptes sont l'affaire du gestionnaire,
/// S24/6.4), export/restauration de la base, thème, bloc technique. Jamais
/// de ligne langue (N8 hors périmètre).
class ReglagesPage extends ConsumerStatefulWidget {
  const ReglagesPage({super.key, this.hookFeuilleRestauration = false});

  /// Sous fake-async, le sélecteur de fichiers ne répond jamais : ce hook,
  /// activé par le widget test, pose un bouton qui ouvre la feuille de
  /// confirmation comme si un fichier avait été choisi. Jamais activé en
  /// production.
  final bool hookFeuilleRestauration;

  @override
  ConsumerState<ReglagesPage> createState() => _ReglagesPageState();
}

class _ReglagesPageState extends ConsumerState<ReglagesPage> {
  int? _derniereExport;
  String _version = '—';

  /// Résolutions hors chemin de peinture : `local_auth` ne répond jamais sous
  /// fake-async et le channel version non plus — jamais d'`await` dans
  /// `build()` (précédent verrou_page.dart).
  bool? _biometrieDisponible;

  /// Délai affiché par le segment (T7-M1) : la valeur vit dans les
  /// préférences, pas dans un provider observable — sans état local, la
  /// sélection du segment ne bougeait pas au tap (lecture par `ref.read`,
  /// aucune raison de repeindre).
  late DelaiVerrou _delai;

  @override
  void initState() {
    super.initState();
    _delai = ref.read(controleurVerrouProvider.notifier).delai();
    _charger();
    _chargerVersion();
    _resoudreBiometrie();
  }

  Future<void> _resoudreBiometrie() async {
    final dispo = await ref.read(biometrieProvider).disponible();
    if (!mounted) return;
    setState(() => _biometrieDisponible = dispo);
  }

  Future<void> _charger() async {
    final horodatage = await ref.read(savegardeProvider).derniereExport();
    if (!mounted) return;
    setState(() => _derniereExport = horodatage);
  }

  /// Jamais attendue par l'affichage : sous widget test, le channel du
  /// plugin ne répond pas — la version reste « — » sans bloquer la page.
  Future<void> _chargerVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() => _version = '${info.version}+${info.buildNumber}');
    } on Object {
      // Version inconnue : le bloc technique affiche « — ».
    }
  }

  Future<void> _exporter() async {
    try {
      final repertoire = await ref.read(repertoireFichiersProvider);
      final maintenant = ref.read(horlogeProvider)();
      final fichier = await ref
          .read(savegardeProvider)
          .exporter(repertoire: repertoire, date: maintenant);
      await ref.read(controleurSauvegardeProvider.notifier).marquer(maintenant);
      if (!mounted) return;
      setState(() => _derniereExport = maintenant.millisecondsSinceEpoch);
      // Le rappel S01 lit ces FutureProvider, qui ne se rafraîchissent
      // jamais seuls : sans invalidation, l'accueil ment « Sauvegarde à
      // faire » jusqu'au redémarrage.
      ref.invalidate(derniereExportProvider);
      ref.invalidate(aSauvegarderProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${AppTexts.exportFait} ${fichier.uri.pathSegments.last}',
          ),
        ),
      );
    } on Object catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  }

  Future<void> _choisirPuisRestaurer() async {
    final resultat = await FilePicker.pickFiles(
      dialogTitle: AppTexts.restaurerSauvegarde,
      type: FileType.custom,
      allowedExtensions: const ['db'],
      allowMultiple: false,
    );
    final chemin = resultat?.files.single.path;
    if (chemin == null || !mounted) return;
    await _feuilleRestauration(chemin);
  }

  Future<void> _feuilleRestauration(String cheminSource) async {
    final confirme = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      // Non contournable d'un tap : seule une réponse explicite (bouton)
      // ferme la feuille.
      isDismissible: false,
      enableDrag: false,
      // Le routeur de test ne répond pas au pop d'une bottom sheet sans
      // rootNavigator : la feuille vit dans le Navigator racine.
      useRootNavigator: true,
      builder: (_) => _FeuilleRestauration(cheminSource: cheminSource),
    );
    if (confirme != true || !mounted) return;

    // Le port `restaurer` (prouvé en data) ferme la base, copie le fichier
    // par-dessus la base courante ; l'app repart sur l'accueil.
    try {
      final repertoire = await ref.read(repertoireFichiersProvider);
      await ref
          .read(savegardeProvider)
          .restaurer(cheminSource, p.join(repertoire.path, 'cotisation.db'));
    } on Object catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(messageErreur(e))));
      return;
    }
    if (!mounted) return;
    ref.read(navigateurProvider).aller('/accueil');
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(controleurThemeProvider);
    final connecte = ref.watch(authControllerProvider);

    final ligneConnecte = connecte.maybeWhen(
      data: (utilisateur) => utilisateur == null
          ? const Text(AppTexts.aucunConnecte)
          : ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_outline),
              title: Text(utilisateur.nom),
              subtitle: Text(_roleLibelle(utilisateur.role)),
            ),
      orElse: () => const LinearProgressIndicator(),
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionCard(titre: AppTexts.operateurTitre, enfant: ligneConnecte),
        const SizedBox(height: 12),
        SectionCard(
          titre: AppTexts.sauvegardeTitre,
          enfant: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_dateSauvegarde()),
              const SizedBox(height: 8),
              FilledButton.icon(
                icon: const Icon(Icons.upload_file),
                label: const Text(AppTexts.exporterMaintenant),
                onPressed: _exporter,
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.download),
                label: const Text(AppTexts.restaurerSauvegarde),
                onPressed: _choisirPuisRestaurer,
              ),
              if (widget.hookFeuilleRestauration)
                TextButton(
                  key: const Key('test-hook-feuille-restauration'),
                  onPressed: () =>
                      _feuilleRestauration(r'test\restauration-hook.db'),
                  child: const Text('feuille restauration (test)'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          titre: AppTexts.affichageTitre,
          enfant: SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: themeSysteme,
                label: Text(AppTexts.themeSysteme),
              ),
              ButtonSegment(
                value: themeClair,
                label: Text(AppTexts.themeClair),
              ),
              ButtonSegment(
                value: themeSombre,
                label: Text(AppTexts.themeSombre),
              ),
            ],
            selected: {theme},
            onSelectionChanged: (modes) =>
                ref.read(controleurThemeProvider.notifier).choisir(modes.first),
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          titre: AppTexts.securiteTitre,
          enfant: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                key: const Key('s26-ligne-pin'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.lock_outline),
                title: const Text(AppTexts.verrouChangerPin),
                // Jamais la biométrie promise sans capteur résolu disponible.
                subtitle: const Text(AppTexts.securiteSousTitrePin),
                // Pas de route go_router pour le mode réglages : la porte
                // inline du garde n'a pas d'URL — push Materials simple.
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const VerrouPage(mode: VerrouMode.reglages),
                  ),
                ),
              ),
              // Sans capteur, afficher la bascule serait un mensonge : la
              // disponibilité est résolue hors peinture, jamais devinée.
              if (_biometrieDisponible == true)
                SwitchListTile(
                  key: const Key('s26-bascule-biometrie'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text(AppTexts.verrouBiometrie),
                  subtitle: const Text(AppTexts.verrouBiometrieAide),
                  value: ref.watch(prefererBiometrieProvider),
                  onChanged: (valeur) => ref
                      .read(prefererBiometrieProvider.notifier)
                      .activer(valeur),
                ),
              Text(
                AppTexts.verrouDelai,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              // Sélection en état local (T7-M1) : `changerDelai` écrit la
              // préférence mais ne tient pas de provider observable — sans
              // echo du tap dans `setState`, le segment restait grisé sur
              // l'ancienne valeur.
              SegmentedButton<DelaiVerrou>(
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
                onSelectionChanged: (choix) {
                  final delai = choix.first;
                  setState(() => _delai = delai);
                  ref
                      .read(controleurVerrouProvider.notifier)
                      .changerDelai(delai);
                },
              ),
              const SizedBox(height: 8),
              Text(
                AppTexts.securiteNoteHonnete,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          titre: AppTexts.blocTechnique,
          enfant: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(AppTexts.versionApplication),
                subtitle: Text(_version),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(AppTexts.dernierRattrapage),
                subtitle: FutureBuilder<DateTime?>(
                  future: _dernierOuvert(),
                  builder: (_, _) => Text(switch (_rattrapageCharge) {
                    false => AppTexts.aucunRattrapage,
                    true =>
                      _dernierRattrapage == null
                          ? AppTexts.aucunRattrapage
                          : AppTexts.rattrapageDu(
                              AppFormats.date(_dernierRattrapage!),
                            ),
                  }),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _roleLibelle(RoleUtilisateur role) => switch (role) {
    RoleUtilisateur.gestionnaire => AppTexts.roleGestionnaire,
    RoleUtilisateur.operateur => AppTexts.roleOperateur,
  };

  /// « Sauvegarde il y a N j » seulement si une exportation est connue ;
  /// jamais un faux « il y a N jours » sur une app jamais exportée.
  String _dateSauvegarde() {
    final ms = _derniereExport;
    if (ms == null) return AppTexts.aucuneSauvegardeConnue;
    final jours = ref
        .read(horlogeProvider)()
        .difference(DateTime.fromMillisecondsSinceEpoch(ms))
        .inDays;
    return AppTexts.sauvegardeIlYA(jours);
  }

  Future<DateTime?>? _rattrapage;
  bool _rattrapageCharge = false;
  DateTime? _dernierRattrapage;

  /// Dernier rattrapage d'ouverture (A9) : le `ouvertLe` le plus récent, si
  /// un mois a déjà été ouvert.
  Future<DateTime?> _dernierOuvert() => _rattrapage ??= _lire();

  Future<DateTime?> _lire() async {
    final db = ref.read(databaseProvider);
    final mois = db.sessionMois;
    final dernier =
        await (db.select(mois)
              ..where((t) => t.ouvertLe.isNotNull())
              ..orderBy([(t) => OrderingTerm.desc(t.ouvertLe)])
              ..limit(1))
            .getSingleOrNull();
    if (mounted) {
      setState(() {
        _dernierRattrapage = dernier?.ouvertLe;
        _rattrapageCharge = true;
      });
    }
    return dernier?.ouvertLe;
  }
}

/// ConfirmSheet fort de restauration : non contournable d'un tap (barrière
/// et drag fermés), le remplacement n'est armé que par la saisie exacte de
/// `REMPLACER`.
class _FeuilleRestauration extends StatefulWidget {
  const _FeuilleRestauration({required this.cheminSource});

  final String cheminSource;

  @override
  State<_FeuilleRestauration> createState() => _FeuilleRestaurationState();
}

class _FeuilleRestaurationState extends State<_FeuilleRestauration> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AppTexts.restaurerConfirmerTitre,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(AppTexts.restaurerConfirmerAvertissement),
            const SizedBox(height: 16),
            TextField(
              key: const Key('champ-confirmer-restauration'),
              controller: _controller,
              decoration: const InputDecoration(
                labelText: AppTexts.restaurerConfirmerSaisie,
              ),
            ),
            const SizedBox(height: 16),
            ListenableBuilder(
              listenable: _controller,
              builder: (_, _) => FilledButton(
                key: const Key('bouton-confirmer-restauration'),
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
                onPressed: _controller.text == 'REMPLACER'
                    ? () => Navigator.of(context).pop(true)
                    : null,
                child: const Text(AppTexts.restaurerConfirmerBouton),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text(AppTexts.annuler),
            ),
          ],
        ),
      ),
    );
  }
}
