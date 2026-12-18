import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../composition/providers.dart';
import '../data/datasources/database.dart' show ObligationFamille;
import '../domain/models/session_mois.dart';
import '../domain/services/ouverture_mois_service.dart';
import '../domain/values/statuts.dart';

/// Mois **en retard** de toutes les sessions actives (file d'attente de
/// l'automate, vue réactive) — la carte « Ouvrir le mois » du tableau de
/// bord (3.2). Triés du plus ancien au plus récent.
final moisEnRetardProvider = StreamProvider<List<SessionMois>>(
  (ref) => ref.watch(sessionRepositoryProvider).watchMoisEnRetard(),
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
