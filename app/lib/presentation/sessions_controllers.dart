import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../composition/providers.dart';
import '../domain/models/bareme.dart';
import '../domain/models/session.dart';
import '../domain/models/session_mois.dart';
import '../domain/values/montant.dart';
import '../domain/values/statuts.dart';
import 'active_session_provider.dart';
import 'auth_controller.dart' show auteurIdCourant;

/// Liste réactive des mois d'une session (échéancier, stream Drift).
final echeancierProvider = StreamProvider.family<List<SessionMois>, int>(
  (ref, sessionId) =>
      ref.watch(sessionRepositoryProvider).watchMoisDe(sessionId),
);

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
