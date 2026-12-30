import 'package:drift/drift.dart' show Variable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../composition/providers.dart';
import '../domain/models/bareme.dart';
import '../domain/models/session.dart';
import '../domain/models/session_mois.dart';
import '../domain/values/montant.dart';
import '../domain/values/statuts.dart';
import 'active_session_provider.dart';
import 'auth_controller.dart' show auteurIdCourant;
import 'ui_mapper.dart' show StatutEcheanceUi;

/// Liste réactive des mois d'une session (échéancier, stream Drift).
final echeancierProvider = StreamProvider.family<List<SessionMois>, int>(
  (ref, sessionId) =>
      ref.watch(sessionRepositoryProvider).watchMoisDe(sessionId),
);

/// S28 — agrégats d'une échéance (ligne du tableau de contrôle), lus en base.
class StatsEcheanceMois {
  const StatsEcheanceMois({
    this.prevu = 0,
    this.percu = 0,
    this.tetes = 0,
    this.facturees = 0,
    this.soldees = 0,
    this.partielles = 0,
    this.enAttente = 0,
    this.enRecouvrement = 0,
    this.manqueActif = 0,
  });

  /// Dû net sommé (ajustements déduits), recouvrement compris (D38).
  final int prevu;
  final int percu;

  /// Somme des effectifs figés à l'ouverture.
  final int tetes;
  final int facturees;
  final int soldees;
  final int partielles;
  final int enAttente;
  final int enRecouvrement;

  /// Manque des familles encore adhérentes : un mois dont le manque est
  /// intégralement une dette de sortie est « en recouvrement », pas « partiel ».
  final int manqueActif;

  int get reliquat => prevu - percu;
}

/// S28 — un agrégat par mois de la session, clé = id du mois (stream réactif ;
/// les mois à venir ressortent à zéro, la vue `obligation_detail` donne le dû
/// net, l'adhésion close (`fin_effet` non NULL) distingue le recouvrement).
final statsEcheancierProvider =
    StreamProvider.family<Map<int, StatsEcheanceMois>, int>((ref, sessionId) {
      final db = ref.watch(databaseProvider);
      return db
          .customSelect(
            '''
            SELECT sm.id AS mois_id,
                   COALESCE(SUM(CASE WHEN o.statut <> 'annulee'
                        THEN od.du_net END), 0) AS prevu,
                   COALESCE(SUM(CASE WHEN o.statut <> 'annulee'
                        THEN o.montant_paye END), 0) AS percu,
                   COALESCE(SUM(CASE WHEN o.statut <> 'annulee'
                        THEN o.effectif END), 0) AS tetes,
                   COUNT(o.id) - COUNT(
                     CASE WHEN o.statut = 'annulee' THEN 1 END) AS facturees,
                   COUNT(CASE WHEN o.statut <> 'annulee'
                        AND od.du_net - o.montant_paye <= 0 THEN 1 END) AS soldees,
                   COUNT(CASE WHEN o.statut <> 'annulee'
                        AND od.du_net - o.montant_paye > 0
                        AND o.montant_paye > 0
                        AND ac.fin_effet IS NULL THEN 1 END) AS partielles,
                   COUNT(CASE WHEN o.statut <> 'annulee'
                        AND od.du_net - o.montant_paye > 0
                        AND o.montant_paye <= 0
                        AND ac.fin_effet IS NULL THEN 1 END) AS en_attente,
                   COUNT(CASE WHEN o.statut <> 'annulee'
                        AND od.du_net - o.montant_paye > 0
                        AND ac.fin_effet IS NOT NULL THEN 1 END) AS en_recouvrement,
                   COALESCE(SUM(CASE WHEN o.statut <> 'annulee'
                        AND ac.fin_effet IS NULL
                        THEN MAX(od.du_net - o.montant_paye, 0) END), 0) AS manque_actif
            FROM session_mois sm
            LEFT JOIN obligation_mensuelles o ON o.session_mois_id = sm.id
            LEFT JOIN obligation_detail od ON od.id = o.id
            LEFT JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
            WHERE sm.session_id = ?
            GROUP BY sm.id
            ''',
            variables: [Variable.withInt(sessionId)],
            // Vue SQL brute : la réactivité est déclarée à la main (convention
            // des streams customSelect de la base).
            readsFrom: {
              db.sessionMois,
              db.obligationMensuelles,
              db.adhesionCotisations,
              db.ajustementsObligations,
              db.obligationLignes,
            },
          )
          .watch()
          .map(
            (rows) => {
              for (final r in rows)
                r.read<int>('mois_id'): StatsEcheanceMois(
                  prevu: r.read('prevu'),
                  percu: r.read('percu'),
                  tetes: r.read('tetes'),
                  facturees: r.read('facturees'),
                  soldees: r.read('soldees'),
                  partielles: r.read('partielles'),
                  enAttente: r.read('en_attente'),
                  enRecouvrement: r.read('en_recouvrement'),
                  manqueActif: r.read('manque_actif'),
                ),
            },
          );
    });

/// S28 — ligne du tableau de contrôle : mois + agrégats, statut D37 dérivé des
/// chiffres lus (jamais persisté).
class LigneTableauEcheancier {
  const LigneTableauEcheancier({required this.mois, required this.stats});

  final SessionMois mois;
  final StatsEcheanceMois stats;

  StatutEcheanceUi get statut {
    if (!mois.estOuvert) return StatutEcheanceUi.aVenir;
    if (stats.manqueActif > 0) {
      return stats.percu == 0
          ? StatutEcheanceUi.enAttente
          : StatutEcheanceUi.partiel;
    }
    return stats.reliquat > 0
        ? StatutEcheanceUi.enRecouvrement
        : StatutEcheanceUi.solde;
  }
}

/// S28 — tableau complet de la session, du mois le plus récent à l'ancien.
final tableauEcheancierProvider =
    Provider.family<List<LigneTableauEcheancier>, int>((ref, sessionId) {
      final mois =
          ref.watch(echeancierProvider(sessionId)).value ??
          const <SessionMois>[];
      final stats =
          ref.watch(statsEcheancierProvider(sessionId)).value ??
          const <int, StatsEcheanceMois>{};
      return [
        for (final m in mois)
          LigneTableauEcheancier(
            mois: m,
            stats: stats[m.id] ?? const StatsEcheanceMois(),
          ),
      ]..sort((a, b) => b.mois.debut.compareTo(a.mois.debut));
    });

/// S28 — ligne de la feuille : une famille facturée du mois, bâtie sur les
/// obligations du mois (règle 37 : rien hors de sa couverture).
class FamilleEcheance {
  const FamilleEcheance({
    required this.familleId,
    required this.nom,
    required this.duNet,
    required this.paye,
    required this.annulee,
    required this.adhesionClose,
  });

  final int familleId;
  final String nom;
  final int duNet;
  final int paye;
  final bool annulee;

  /// Adhésion close de cette session (`fin_effet` non NULL) → D38.
  final bool adhesionClose;

  int get manque {
    final m = duNet - paye;
    return m > 0 ? m : 0;
  }

  StatutEcheanceUi get statut {
    if (annulee) return StatutEcheanceUi.annulee;
    if (manque <= 0) return StatutEcheanceUi.solde;
    if (adhesionClose) return StatutEcheanceUi.enRecouvrement;
    return paye > 0 ? StatutEcheanceUi.partiel : StatutEcheanceUi.enAttente;
  }
}

/// S28 — familles facturées d'une échéance ouverte (stream réactif, tri nominal
/// ; le regroupement par statut est fait à l'écran).
final famillesEcheanceProvider =
    StreamProvider.family<List<FamilleEcheance>, int>((ref, sessionMoisId) {
      final db = ref.watch(databaseProvider);
      return db
          .customSelect(
            '''
            SELECT ac.famille_id AS famille_id, f.nom AS nom,
                   od.du_net AS du_net, o.montant_paye AS paye,
                   o.statut = 'annulee' AS annulee,
                   ac.fin_effet IS NOT NULL AS adhesion_close
            FROM obligation_mensuelles o
            JOIN obligation_detail od ON od.id = o.id
            JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
            JOIN familles f ON f.id = ac.famille_id
            WHERE o.session_mois_id = ?
            ORDER BY f.nom
            ''',
            variables: [Variable.withInt(sessionMoisId)],
            readsFrom: {
              db.obligationMensuelles,
              db.adhesionCotisations,
              db.familles,
              db.ajustementsObligations,
              db.obligationLignes,
            },
          )
          .watch()
          .map(
            (rows) => [
              for (final r in rows)
                FamilleEcheance(
                  familleId: r.read('famille_id'),
                  nom: r.read('nom'),
                  duNet: r.read('du_net'),
                  paye: r.read('paye'),
                  annulee: r.read<bool>('annulee'),
                  adhesionClose: r.read<bool>('adhesion_close'),
                ),
            ],
          );
    });

/// Carte S20 « Session active » : effectif inscrit (définition du moteur —
/// têtes couvertes au mois ouvert le plus récent, adhésion active de la
/// session ; voir `AppDatabase.watchEffectifInscrit`).
final effectifInscritProvider = StreamProvider.family<int, int>(
  (ref, sessionId) =>
      ref.watch(databaseProvider).watchEffectifInscrit(sessionId),
);

/// Carte S20 : dû mensuel = effectif × barème en vigueur au mois ouvert le
/// plus récent (une seule requête SQL, COALESCE 0 sans barème).
final duMensuelProvider = StreamProvider.family<int, int>(
  (ref, sessionId) => ref.watch(databaseProvider).watchDuMensuel(sessionId),
);

/// Carte S20 « Brouillon » : familles reconduites (planifiées du brouillon)
/// sur familles actives de la session précédente.
final reconduitesBrouillonProvider =
    StreamProvider.family<
      ({int reconduites, int total}),
      ({int brouillonId, int precedenteId})
    >(
      (ref, c) => ref
          .watch(databaseProvider)
          .watchReconduitesBrouillon(c.brouillonId, c.precedenteId),
    );

/// Feuille S22 : mois cibles d'un changement de tarif, **strictement** les
/// mois `aVenir` de l'échéancier — un mois ouvert n'est jamais proposé (règle
/// 6.4 : le tarif nouveau ne remonte pas dans les mois déjà ouverts).
final moisCibleTarifProvider = Provider.family<List<SessionMois>, int>((
  ref,
  sessionId,
) {
  final mois = ref.watch(echeancierProvider(sessionId)).value ?? const [];
  return mois.where((m) => m.statut == StatutSessionMois.aVenir).toList()
    ..sort((a, b) => a.sequence.compareTo(b.sequence));
});

/// Historique **utilisé** des barèmes d'une session, réactif : uniquement les
/// enregistrements actifs ou ayant facturé au moins un mois (le menu Barème
/// n'affiche pas les versions abandonnées sans effet).
final historiqueBaremeProvider = StreamProvider.family<List<Bareme>, int>(
  (ref, sessionId) =>
      ref.watch(baremeRepositoryProvider).watchHistoriqueUtilise(sessionId),
);

/// Dernier barème connu de la session courante (le plus récent en dateDebut).
final baremeCourantProvider = Provider<Bareme?>((ref) {
  final session = ref.watch(sessionCouranteProvider);
  if (session?.id == null) return null;
  final historique =
      ref.watch(historiqueBaremeProvider(session!.id!)).value ?? const [];
  if (historique.isEmpty) return null;
  return historique.reduce((a, b) => a.dateDebut.isAfter(b.dateDebut) ? a : b);
});

/// Commande de création d'une session. Retourne la session créée ; lève les
/// erreurs typées du domaine (ChevauchementError…) que l'écran affiche en
/// SnackBar.
Future<Session> creerSessionCommand(
  WidgetRef ref, {
  required String libelle,
  required DateTime dateDebut,
  required DateTime dateFin,
  required int nbMois,
  int? montantBareme,
}) => ref
    .read(sessionServiceProvider)
    .creerSession(
      libelle: libelle,
      dateDebut: dateDebut,
      dateFin: dateFin,
      nbMois: nbMois,
      montantBareme: montantBareme == null
          ? null
          : Montant.positif(montantBareme),
      auteur: auteurIdCourant(ref),
      date: ref.read(horlogeProvider)(),
    );

/// Commande de correction d'un brouillon (mêmes règles que la création).
Future<Session> modifierBrouillonCommand(
  WidgetRef ref,
  Session session, {
  String? libelle,
  DateTime? dateDebut,
  DateTime? dateFin,
  int? nbMois,
  int? montantBareme,
}) => ref
    .read(sessionServiceProvider)
    .modifierBrouillon(
      session.id!,
      libelle: libelle,
      dateDebut: dateDebut,
      dateFin: dateFin,
      nbMois: nbMois,
      montantBareme: montantBareme == null
          ? null
          : Montant.positif(montantBareme),
      auteur: auteurIdCourant(ref),
      date: ref.read(horlogeProvider)(),
    );

/// Clôture explicite d'une session (le déclencheur d'office par l'automate
/// viendra en 3.1).
Future<Session?> cloturerSessionCommand(WidgetRef ref, int id) => ref
    .read(sessionServiceProvider)
    .cloturerSession(
      id,
      auteur: auteurIdCourant(ref),
      date: ref.read(horlogeProvider)(),
    );

/// Commande barème : brouillon (session brouillon) ou correctif (session
/// active — création d'un nouveau barème au 1ᵉʳ du mois choisi). Retourne le
/// barème résultant.
Future<Bareme> definirBaremeCommand(
  WidgetRef ref, {
  required int sessionId,
  required int montant,
  required DateTime dateDebut,
  required bool sessionBrouillon,
}) {
  final service = ref.read(baremeServiceProvider);
  final valeur = Montant.positif(montant);
  // La voie dépend du statut de la session : brouillon → correction sur place ;
  // active → passage de témoin (historique, D9). Choisir la mauvaise voie
  // lèverait une IllegalTransitionError que l'écran ne saurait expliquer.
  return sessionBrouillon
      ? service.definirBaremeBrouillon(
          sessionId,
          montant: valeur,
          dateDebut: dateDebut,
          auteur: auteurIdCourant(ref),
          date: ref.read(horlogeProvider)(),
        )
      : service.changerMontant(
          sessionId,
          montant: valeur,
          dateDebut: dateDebut,
          auteur: auteurIdCourant(ref),
          date: ref.read(horlogeProvider)(),
        );
}

Future<Bareme> changerBaremeCommand(
  WidgetRef ref, {
  required int sessionId,
  required int montant,
  required DateTime dateDebut,
}) => ref
    .read(baremeServiceProvider)
    .changerMontant(
      sessionId,
      montant: Montant.positif(montant),
      dateDebut: dateDebut,
      auteur: auteurIdCourant(ref),
      date: ref.read(horlogeProvider)(),
    );
