import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../composition/providers.dart';
import '../domain/models/adhesion_famille.dart';
import '../domain/models/famille.dart';
import '../domain/models/personne.dart';

/// S24 — Fiche personne : providers de lecture. Les écritures passent par le
/// service ; l'écran invalide ces providers pour repeindre la valeur nouvelle
/// (pas de `setState` local qui masquerait une relecture qui échoue).

/// La personne de la fiche (`null` = disparue entre-temps).
final personneParIdProvider = FutureProvider.family<Personne?, int>(
  (ref, personneId) =>
      ref.watch(familleRepositoryProvider).personneParId(personneId),
);

/// Famille actuelle : l'adhésion dont l'effet couvre l'horloge ;
/// `null` = sans famille.
final familleActuelleProvider = FutureProvider.family<Famille?, int>((
  ref,
  personneId,
) {
  final maintenant = ref.watch(horlogeProvider)();
  return ref
      .watch(familleRepositoryProvider)
      .familleActuelleDePersonne(personneId, maintenant);
});

/// Adhésion appariée au nom de la famille concernée (le port domaine
/// renvoie des ids, l'écran affiche des noms — la jointure se fait ici).
class AdhesionAvecFamille {
  const AdhesionAvecFamille({required this.adhesion, required this.familleNom});

  final AdhesionFamille adhesion;
  final String familleNom;
}

/// Succession vécue des familles (règle 30 : rien ne s'efface), triée par
/// effet — la liste de la fiche S24.
final adhesionsSuccessivesProvider =
    FutureProvider.family<List<AdhesionAvecFamille>, int>((
      ref,
      personneId,
    ) async {
      final repo = ref.watch(familleRepositoryProvider);
      final adhesions = await repo.adhesionsSuccessivesDePersonne(personneId);
      return [
        for (final a in adhesions)
          AdhesionAvecFamille(
            adhesion: a,
            familleNom:
                (await repo.familleParId(a.familleId))?.nom ??
                '#${a.familleId}',
          ),
      ];
    });
