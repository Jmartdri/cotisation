import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../composition/providers.dart';
import '../data/datasources/database.dart';

/// S01 (6.1) — les lectures du mois en cours : totaux du mois ouvert le plus
/// récent de la session (`null` si aucun mois ouvert, jamais de zéro mensonger).
final totauxMoisEnCoursProvider =
    StreamProvider.family<TotauxMoisEnCours?, int>(
      (ref, sessionId) =>
          ref.watch(databaseProvider).watchTotauxMoisEnCours(sessionId),
    );

/// Bloc « changements au 1ᵉʳ prochain » : la date cible vient de l'horloge
/// (figée en test), tout le reste est calculé en SQL.
final changementsProchainsProvider = StreamProvider<ChangementsProchains>(
  (ref) => ref
      .watch(databaseProvider)
      .watchChangementsAu1erProchain(
        premierDuMoisSuivant(ref.watch(horlogeProvider)()),
      ),
);

final creditsSortiesProvider = StreamProvider<List<CreditSortie>>(
  (ref) => ref.watch(databaseProvider).watchCreditsSorties(),
);

/// Somme des crédits en attente pour la ligne récapitulative : addition
/// d'affichage sur une lecture déjà plafonnée, pas de métier recalculé ici.
final creditsSortiesTotalProvider = Provider<int>((ref) {
  final credits =
      ref.watch(creditsSortiesProvider).value ?? const <CreditSortie>[];
  return credits.fold(0, (somme, c) => somme + c.credit.value);
});

final retardsTopProvider = StreamProvider<List<RetardAvecNom>>(
  (ref) => ref.watch(databaseProvider).watchRetardsAvecNom(),
);

/// Horodatage brut de la dernière exportation (ms epoch, `null` = jamais).
final derniereExportProvider = FutureProvider<int?>(
  (ref) => ref.watch(savegardeProvider).derniereExport(),
);

/// Rappel de sauvegarde (S01.6) : jamais sauvegardé ou plus de 7 jours.
final aSauvegarderProvider = FutureProvider<bool>((ref) async {
  final ms = await ref.watch(savegardeProvider).derniereExport();
  if (ms == null) return true; // jamais sauvegardé → rappel
  return ref
          .watch(horlogeProvider)()
          .difference(DateTime.fromMillisecondsSinceEpoch(ms)) >
      const Duration(days: 7);
});

/// Premier du mois suivant, à minuit — pur, exposé pour les tests.
DateTime premierDuMoisSuivant(DateTime maintenant) =>
    DateTime(maintenant.year, maintenant.month + 1);
