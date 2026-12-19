import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../composition/providers.dart';
import '../data/datasources/database.dart' show TransactionEntry;
import '../domain/models/adhesion_famille.dart';
import '../domain/models/famille.dart';
import '../domain/models/personne.dart';
import '../domain/services/famille_service.dart';
import 'active_session_provider.dart';

/// F2 — Familles & Membres : providers réactifs (streams Drift). Une écriture
/// quelque part met à jour tous les écrans abonnés (DoD 2.4).

/// Familles inscrites dans la session courante (une adhésion = une famille).
final famillesSessionProvider = StreamProvider<List<Famille>>((ref) {
  final session = ref.watch(sessionCouranteProvider);
  if (session?.id == null) return Stream.value(const []);
  return ref.watch(familleServiceProvider).watchFamilles(session!.id!);
});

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
