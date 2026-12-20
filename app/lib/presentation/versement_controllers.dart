import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../composition/providers.dart';
import '../domain/services/financial/fifo_engine.dart';
import '../domain/values/montant.dart';

/// Ligne de ventilation : un mois absorbe [montant].
class VentilationLigne {
  const VentilationLigne({required this.moisDebut, required this.montant});

  final DateTime moisDebut;
  final int montant;
}

/// Résultat de [simulerVentilation] : où va chaque ariary + le reste en
/// crédit (README_UI §1.6, aperçu n° 2).
class VentilationSimulee {
  const VentilationSimulee({required this.lignes, required this.credit});

  final List<VentilationLigne> lignes;
  final int credit;

  bool get vide => lignes.isEmpty;
}

/// **Fonction pure de lecture** : même FIFO que l'écriture réelle
/// (`planFifo`), aucune transaction — l'aperçu de S13 ne peut donc pas
/// diverger de l'encaissement (exigence README_UI §1.6).
class CleSimulation {
  const CleSimulation(this.familleId, this.montant);

  final int familleId;
  final int montant;

  @override
  bool operator ==(Object other) =>
      other is CleSimulation &&
      other.familleId == familleId &&
      other.montant == montant;

  @override
  int get hashCode => Object.hash(familleId, montant);
}

final ciblesFamilleProvider = FutureProvider.family<List<CibleFifo>, int>(
  (ref, familleId) =>
      ref.watch(encaissementRepositoryProvider).ciblesDeFamille(familleId),
);

final simulationVersementProvider =
    FutureProvider.family<VentilationSimulee, CleSimulation>((ref, cle) async {
      if (cle.montant <= 0) {
        return const VentilationSimulee(lignes: [], credit: 0);
      }
      final cibles = await ref.watch(
        ciblesFamilleProvider(cle.familleId).future,
      );
      final plan = planFifo(
        cibles: cibles,
        disponible: Montant.derive(cle.montant),
      );
      final moisParObligation = {
        for (final c in cibles) c.obligationId: c.moisDebut,
      };
      return VentilationSimulee(
        lignes: [
          for (final l in plan.lettres)
            VentilationLigne(
              moisDebut: moisParObligation[l.obligationId]!,
              montant: l.montant.value,
            ),
        ],
        credit: plan.reliquat.value,
      );
    });

/// Suggestions de S13 : « Solder N » = manque du mois en retard le plus
/// ancien ; « 1 mois N » = dû net du mois ouvert le plus récent.
class Suggestions {
  const Suggestions({required this.solder, required this.unMois});

  final int? solder;
  final int? unMois;
}

final suggestionsVersementProvider = FutureProvider.family<Suggestions, int>((
  ref,
  familleId,
) async {
  final cibles = await ref.watch(ciblesFamilleProvider(familleId).future);
  final ouvertes = cibles.where((c) => c.moisOuvert).toList()
    ..sort((a, b) => a.moisDebut.compareTo(b.moisDebut));
  final enRetard = ouvertes.where((c) => c.resteDu.isPositive).toList();
  return Suggestions(
    solder: enRetard.isEmpty ? null : enRetard.first.resteDu.value,
    unMois: ouvertes.isEmpty ? null : ouvertes.last.duNet.value,
  );
});

/// Familles (id, nom) pour le sélecteur de S13.
final famillesNommeesProvider = StreamProvider(
  (ref) => ref.watch(databaseProvider).watchFamillesNommees(),
);

/// Raccourci « Récentes » : familles des derniers encaissements.
final famillesRecentesProvider = StreamProvider(
  (ref) => ref.watch(databaseProvider).watchFamillesRecentes(),
);

/// Manques par famille (retards) pour les tuiles de S13.
final retardsFamillesProvider = StreamProvider(
  (ref) => ref.watch(databaseProvider).watchRetardsFamilles(),
);

/// Payeur par défaut : dernier payeur de la famille (S13).
final dernierPayeurProvider = FutureProvider.family<int?, int>(
  (ref, familleId) =>
      ref.watch(databaseProvider).dernierPayeurDeFamille(familleId),
);

/// Alerte doublon (non bloquante) : même famille, montant et jour.
class CleDoublon {
  const CleDoublon(this.familleId, this.montant, this.date);

  final int familleId;
  final int montant;
  final DateTime date;

  @override
  bool operator ==(Object other) =>
      other is CleDoublon &&
      other.familleId == familleId &&
      other.montant == montant &&
      other.date.year == date.year &&
      other.date.month == date.month &&
      other.date.day == date.day;

  @override
  int get hashCode =>
      Object.hash(familleId, montant, date.year, date.month, date.day);
}

final doublonVersementProvider = FutureProvider.family<bool, CleDoublon>(
  (ref, cle) => ref
      .watch(databaseProvider)
      .versementDoublonProbable(
        familleId: cle.familleId,
        montant: cle.montant,
        date: cle.date,
      ),
);
