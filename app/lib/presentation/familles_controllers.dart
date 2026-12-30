import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../composition/providers.dart';
import '../data/datasources/database.dart'
    show
        AjustementMois,
        ChangementsFamille,
        MoisFamille,
        PayeurDuMois,
        TransactionEntry;
import '../domain/models/adhesion_famille.dart';
import '../domain/models/famille.dart';
import '../domain/models/ligne_audit.dart';
import '../domain/models/personne.dart';
import '../domain/models/session.dart';
import '../domain/services/famille_service.dart';
import '../domain/services/facturation_famille_service.dart'
    show
        ApercuReconciliation,
        apercuRattrapageNouvelleFamille,
        apercuReconciliation;
import '../domain/services/membership_service.dart' show MembershipService;
import '../domain/values/date_effects.dart' show premierDuMois;
import '../domain/values/statuts.dart';
import 'active_session_provider.dart';
import 'sessions_controllers.dart' show echeancierProvider;

/// F2 — Familles & Membres : providers réactifs (streams Drift). Une écriture
/// quelque part met à jour tous les écrans abonnés (DoD 2.4).

/// Familles inscrites dans la session courante (une adhésion = une famille).
final famillesSessionProvider = StreamProvider<List<Famille>>((ref) {
  final session = ref.watch(sessionCouranteProvider);
  if (session?.id == null) return Stream.value(const []);
  return ref.watch(familleServiceProvider).watchFamilles(session!.id!);
});

/// 6.6 (R2) — familles **hors session** (actives sans adhésion cotisation
/// ouverte). Volontairement sans clé de session : état global, elles ne
/// disparaissent plus jamais de l'écran.
final famillesHorsSessionProvider = StreamProvider<List<Famille>>(
  (ref) => ref.watch(familleServiceProvider).watchFamillesHorsSession(),
);

/// Crédit de chaque famille (vue `solde_famille`) — pour la liste colorée.
final soldesFamillesProvider = StreamProvider<Map<int, int>>(
  (ref) => ref.watch(databaseProvider).watchSoldesFamilles(),
);

/// Crédit d'une seule famille (entête de fiche).
final soldeFamilleProvider = StreamProvider.family<int, int>(
  (ref, familleId) => ref.watch(databaseProvider).watchSoldeFamille(familleId),
);

/// Fiche d'une famille : entête + adhésions + membres, réactive (D19).
final familleDetailProvider = StreamProvider.family<FamilleDetail, int>(
  (ref, familleId) => ref.watch(familleServiceProvider).watchFamille(familleId),
);

/// Membre + nom complet de sa personne (joint faite ici, pas en SQL : le port
/// domaine renvoie des `AdhesionFamille`, l'écran a besoin d'afficher un nom).
class MembreAvecNom {
  const MembreAvecNom({required this.adhesion, required this.nom});

  final AdhesionFamille adhesion;
  final String nom;
}

final membresAvecNomProvider = StreamProvider.family<List<MembreAvecNom>, int>(
  (ref, familleId) => ref
      .watch(familleRepositoryProvider)
      .watchMembresDeFamilleAvecNom(familleId)
      .map(
        (lignes) => [
          for (final (a, p) in lignes)
            MembreAvecNom(adhesion: a, nom: p.nomComplet),
        ],
      ),
);

/// Recherche d'annuaire (nom ou prénom, partiel) — pour l'ajout de membres,
/// la création de famille et l'écran Annuaire.
final recherchePersonnesProvider =
    FutureProvider.family<List<Personne>, String>(
      (ref, terme) =>
          ref.watch(familleRepositoryProvider).rechercherPersonnes(terme),
    );

/// Transactions (écritures) d'une famille — consultation éternelle (D19).
final transactionsFamilleProvider =
    StreamProvider.family<List<TransactionEntry>, int>(
      (ref, familleId) =>
          ref.watch(databaseProvider).watchTransactionsByFamille(familleId),
    );

/// S02 (6.5) : membres **actuels** groupés par famille, noms affichés joints.
/// Alimente la recherche instantanée sur les membres et le comptage des
/// tuiles — agrégation d'une lecture plate, aucune arithmétique métier.
final membresParFamilleProvider = StreamProvider<Map<int, List<String>>>(
  (ref) => ref.watch(databaseProvider).watchMembresParFamille().map((lignes) {
    final parFamille = <int, List<String>>{};
    for (final l in lignes) {
      (parFamille[l.familleId] ??= []).add(l.nom);
    }
    return parFamille;
  }),
);

/// Session en brouillon la plus récente (reconduction en cours), s'il en
/// existe une — source du badge « reconduite pour {libellé} » de S02.
final brouillonRecentProvider = Provider<Session?>((ref) {
  for (final s in ref.watch(sessionsClasseesProvider)) {
    if (s.statut == StatutSession.brouillon && s.id != null) return s;
  }
  return null;
});

/// ids des familles `planifiee` du brouillon (état en base, même lecture que
/// les coches S23) — les tuiles marquées affichent le badge de reconduite.
final reconduitesBrouillonIdsProvider = StreamProvider<Set<int>>((ref) {
  final brouillon = ref.watch(brouillonRecentProvider);
  if (brouillon?.id == null) return Stream.value(const <int>{});
  return ref
      .watch(databaseProvider)
      .watchReconduitesBrouillonIds(brouillon!.id!)
      .map((ids) => ids.toSet());
});

/// S04 (6.5) — frise des mois de la FAMILLE : un par mois de la session
/// courante, dû net/payé/statuts lus (jamais de dû recalculé à l'écran).
final moisFamilleProvider = StreamProvider.family<List<MoisFamille>, int>((
  ref,
  familleId,
) {
  final session = ref.watch(sessionCouranteProvider);
  if (session?.id == null) return Stream.value(const <MoisFamille>[]);
  return ref.watch(databaseProvider).watchMoisFamille(familleId, session!.id!);
});

/// S06 (6.5) — versements qui ont payé un mois (date, payeur, part imputée),
/// clé = id de l'obligation ; tap sur une ligne → feuille S15 (existante).
final payeursDuMoisProvider = StreamProvider.family<List<PayeurDuMois>, int>(
  (ref, obligationId) =>
      ref.watch(databaseProvider).watchPayeursDuMois(obligationId),
);

/// S06 (6.5) — ajustements d'un mois (montant, motif, date, auteur, remboursement
/// lié), clé = id de l'obligation.
final ajustementsMoisProvider =
    StreamProvider.family<List<AjustementMois>, int>(
      (ref, obligationId) =>
          ref.watch(databaseProvider).watchAjustementsDuMois(obligationId),
    );

/// Effectif actuel de la famille (règle 12 — têtes comptant au 1ᵉʳ du mois
/// courant, lecture D2) ; alimente le sous-titre « {n} × {tarif} ».
final effectifFamilleProvider = StreamProvider.family<int, int>((
  ref,
  familleId,
) {
  final maintenant = ref.watch(horlogeProvider)();
  return ref
      .watch(databaseProvider)
      .watchEffectifAu(familleId, premierDuMois(maintenant));
});

/// 1ᵉʳ du prochain mois non ouvert de la session (autorité du moteur,
/// `premierMoisNonOuvert`) ; null si l'échéancier n'est pas chargé ou tous
/// les mois sont ouverts. Partagé par le bandeau S04, l'en-tête S08 et la
/// détection d'événement tardif S09/S10.
final premierMoisNonOuvertProvider = Provider.family<DateTime?, int>(
  (ref, sessionId) => MembershipService.premierMoisNonOuvert(
    ref.watch(echeancierProvider(sessionId)).value ?? const [],
  ),
);

/// 6.7 T4 (E5) — ce que la réconciliation **va** écrire pour une entrée
/// datée : le mode lecture du moteur (aucune écriture). La carte
/// d'aperçu affiche la somme relue, jamais une estimation peinte.
final apercuRattrapageProvider =
    FutureProvider.family<
      ApercuReconciliation,
      ({int sessionId, int? familleId, DateTime effet, int tetes})
    >((ref, key) async {
      final maintenant = ref.watch(horlogeProvider)();
      if (key.familleId == null) {
        // Famille en cours de création (aucune adhésion en base) : le
        // moteur compte une ligne par tête et par mois ouvert.
        return apercuRattrapageNouvelleFamille(
          ref.watch(databaseProvider),
          sessionId: key.sessionId,
          depuisMois: premierDuMois(key.effet),
          aujourdhui: maintenant,
          tetes: key.tetes,
        );
      }
      return apercuReconciliation(
        ref.watch(databaseProvider),
        sessionId: key.sessionId,
        familleId: key.familleId,
        depuisMois: premierDuMois(key.effet),
        aujourdhui: maintenant,
      );
    });

/// S04 (6.5) — changements à venir de la famille au 1ᵉʳ du prochain mois non
/// ouvert (même autorité que le moteur : `MembershipService.premierMoisNonOuvert`) ;
/// null si tous les mois sont ouverts ou si l'échéancier n'est pas chargé.
final changementsFamilleProvider =
    StreamProvider.family<ChangementsFamille?, int>((ref, familleId) {
      final session = ref.watch(sessionCouranteProvider);
      if (session?.id == null) return Stream.value(null);
      final premier = ref.watch(premierMoisNonOuvertProvider(session!.id!));
      if (premier == null) return Stream.value(null);
      return ref
          .watch(databaseProvider)
          .watchChangementsFamilleAu1er(familleId, session.id!, premier);
    });

/// I3 (revue 6.5) — tarif **appliqué à [date]** dans la session courante :
/// le barème versionné qui couvre la date, pas le tarif du jour. Les aperçus
/// S09/S10 calculent avec lui — un barème programmé au 1ᵉʳ prochain est déjà
/// la vérité du mois où le membre compte. `null` = aucun barème ne couvre la
/// date ou pas de session (l'écran n'invente jamais un 0).
final tarifAuProvider = FutureProvider.family<int?, DateTime>((ref, date) {
  final sessionId = ref.watch(sessionCouranteProvider)?.id;
  if (sessionId == null) return Future.value();
  return ref.watch(databaseProvider).tarifAppliqueAu(sessionId, date);
});

/// Date de sortie lue (départ de la dernière tête, §4.6) ; null si la famille
/// est active ou si aucune adhésion datée n'existe.
final dateSortieFamilleProvider = StreamProvider.family<DateTime?, int>(
  (ref, familleId) =>
      ref.watch(databaseProvider).watchDateSortieFamille(familleId),
);

/// Onglet Audit de la fiche : histoire de la famille (lignes `Famille` de la
/// famille + `Personne` de ses membres, même filtre que S25), la plus récente
/// en haut. Le flux Drift porte `readsFrom` sur `journal_audits` : une action
/// tracée rafraîchit l'onglet tout seul.
final auditFamilleProvider = StreamProvider.family<List<LigneAudit>, int>(
  (ref, familleId) => ref
      .watch(journalAuditRepositoryProvider)
      .watch(JournalFiltre(familleId: familleId)),
);
