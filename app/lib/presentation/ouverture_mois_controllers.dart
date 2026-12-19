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
    await ref.read(ouvertureMoisServiceProvider).openMonth();
  } catch (_) {
    // L'automate écrit en base ; si une session est sans barème il saute le
    // mois. Rien à remonter : les listes se recalculent d'elles-mêmes.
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
