import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../composition/providers.dart';
import '../data/datasources/database.dart' show ObligationFamille;
import '../domain/models/session_mois.dart';
import '../domain/services/ouverture_mois_service.dart';
import '../domain/values/statuts.dart';
import 'active_session_provider.dart';

/// Déclenchement de l'automate (3.1) — ouverture **automatique**, jamais un
/// bouton. Deux accroches, conformément au doc (§4.3 « traitement du 1er ») :
///  - au démarrage de l'app (`demarrageOuvertureProvider`) ;
///  - à chaque changement de session courante (`verificationOuvertureProvider`).
/// `openMonth()` est idempotent et fait le rattrapage : appeler plusieurs fois
/// ne facture jamais deux fois. Les erreurs sont avalées ici (le démarrage ne
/// doit jamais empêcher l'app de s'afficher) ; les écrans relisent l'état en
/// base de toute façon.
Future<void> _rattrapage(Ref ref) async {
  try {
    final resultat = await ref.read(ouvertureMoisServiceProvider).openMonth();
    // T6 (R9-c) : les mois que la passe n'a pas pu ouvrir ne sont plus avalés
    // — la mémoire de la passe alimente `moisSansTarifProvider`.
    ref
        .read(_dernierPasseeSansTarifProvider.notifier)
        .enregistrer(resultat.moisSansTarif);
  } catch (_) {
    // L'automate écrit en base ; si une session est sans barème il rapporte
    // le blocage (moisSansTarif) au lieu de le taire. La relecture SQL de
    // `moisSansTarifProvider` couvre même une passe échouée (D4).
  }
}

/// Tourne **une fois** au démarrage : ouvre les mois dont le 1ᵉʳ est passé.
final demarrageOuvertureProvider = FutureProvider<void>(
  (ref) => _rattrapage(ref),
);

/// Relance le rattrapage **à chaque changement de session courante** : changer
/// de session (ou la restaurer au démarrage) déclenche une vérification. C'est
/// l'accroche « au moment de l'interaction » voulue, sans bouton ni thread.
final verificationOuvertureProvider = Provider<void>((ref) {
  ref.listen(
    sessionCouranteProvider.select((s) => s?.id),
    (_, _) => _rattrapage(ref),
  );
});

/// Mois **en attente d'ouverture** de toutes les sessions actives (file
/// d'attente de l'automate, vue réactive) : un mois `aVenir` dont le 1ᵉʳ est
/// passé et qu'aucun barème n'a encore couvert. La carte d'état du tableau de
/// bord (3.2). Triés du plus ancien au plus récent.
///
/// L'automate est déclenché **au démarrage** et **à chaque changement de
/// session** (`demarrageOuvertureProvider` / `verificationOuvertureProvider`) :
/// cette vue n'est qu'un reflet réactif de l'état en base. Un mois reste ici
/// uniquement quand **aucun barème ne le couvre** (sinon il serait déjà ouvert).
final moisEnRetardProvider = StreamProvider<List<SessionMois>>(
  (ref) => ref.watch(sessionRepositoryProvider).watchMoisEnRetard(),
);

/// Vrai si un barème couvre le 1ᵉʳ de ce mois en attente : la carte ne
/// prétend « aucun barème ne couvre » que quand c'est réellement le cas.
final baremeCouvreMoisProvider = FutureProvider.family<bool, SessionMois>(
  (ref, mois) async =>
      await ref
          .watch(baremeRepositoryProvider)
          .appliquantAu(mois.sessionId, mois.debut) !=
      null,
);

/// Mémoire en RAM du dernier passage de l'automate (T6) : les 1ers de mois que
/// la passe n'a pas pu ouvrir faute de **aucun** tarif (`ResultatOuverture
/// .moisSansTarif`, Task 2). Défaut : liste vide — jamais un faux blocage.
class _DernierPasseeSansTarifNotifier extends Notifier<List<DateTime>> {
  @override
  List<DateTime> build() => const [];

  void enregistrer(List<DateTime> moisSansTarif) {
    state = List.unmodifiable(moisSansTarif);
  }
}

final _dernierPasseeSansTarifProvider =
    NotifierProvider<_DernierPasseeSansTarifNotifier, List<DateTime>>(
      _DernierPasseeSansTarifNotifier.new,
    );

/// Mois échus d'une session active qu'**aucun** tarif ne couvre (T6, R9-c) :
/// la mémoire du dernier `openMonth()` **complétée par relecture SQL** (D4 —
/// les chiffres viennent de la base, pas d'un seul souvenir en RAM) : mois
/// `aVenir` dont le 1ᵉʳ est atteint (`watchMoisEnRetard`, lecture existante)
/// que ni une version couvrante ni le tarif actif ne sauraient ouvrir — le
/// garde D3 de l'automate reproduit à l'identique, sans nouvelle table.
/// Chronologique ; la carte d'attente et le message « aucun mois ouvert »
/// l'affichent en toutes lettres.
final moisSansTarifProvider = FutureProvider<List<DateTime>>((ref) async {
  final memoire = ref.watch(_dernierPasseeSansTarifProvider);
  final enAttente =
      ref.watch(moisEnRetardProvider).value ?? const <SessionMois>[];
  final baremes = ref.watch(baremeRepositoryProvider);
  final blocs = <DateTime>{...memoire};
  for (final mois in enAttente) {
    final bareme =
        await baremes.appliquantAu(mois.sessionId, mois.debut) ??
        await baremes.actif(mois.sessionId);
    if (bareme == null) blocs.add(mois.debut);
  }
  return blocs.toList()..sort();
});

/// Dus du mois par famille (obligations non annulées + nom famille), réactif :
/// l'écran se met à jour dès que l'automate écrit, sans refresh.
final obligationsDuMoisProvider =
    StreamProvider.family<List<ObligationFamille>, int>(
      (ref, sessionMoisId) =>
          ref.watch(databaseProvider).watchObligationsDuMois(sessionMoisId),
    );

/// Commande « Ouvrir le mois » : lance l'automate 3.1 (idempotent, rattrape
/// tous les mois dus dans l'ordre). Retourne le résultat pour le résumé.
Future<ResultatOuverture> ouvrirMoisCommand(WidgetRef ref) =>
    ref.read(ouvertureMoisServiceProvider).openMonth();

/// Obligations d'une famille, mois récents d'abord (drill-down 3.2).
final obligationsFamilleProvider =
    StreamProvider.family<List<ObligationFamille>, int>(
      (ref, familleId) => ref
          .watch(databaseProvider)
          .watchObligationsByFamilleAvecNom(familleId),
    );

/// Total dû net d'une liste d'obligations (totaux écran == totaux base : la
/// somme est faite sur les mêmes lignes que la liste affichée).
int totalDuNet(List<ObligationFamille> obligations) => obligations.fold(
  0,
  (somme, o) => somme + o.detail.obligation.montantDuNet.value,
);

/// Statut UI de l'obligation (libellés AppTexts, Pastille via StatusChip).
enum StatutObligationUi { enAttente, partiel, solde, annulee }

StatutObligationUi statutObligationUi(StatutObligation statut) =>
    switch (statut) {
      StatutObligation.enAttente => StatutObligationUi.enAttente,
      StatutObligation.partiel => StatutObligationUi.partiel,
      StatutObligation.solde => StatutObligationUi.solde,
      StatutObligation.annulee => StatutObligationUi.annulee,
    };
