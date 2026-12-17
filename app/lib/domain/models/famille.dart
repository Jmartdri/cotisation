import '../errors.dart';
import '../values/statuts.dart';

/// Famille = groupe solidaire qui cotise. Jamais supprimée (D19, règle 30).
class Famille {
  const Famille({
    required this.id,
    required this.nom,
    required this.dateCreation,
    required this.statut,
  });

  factory Famille.creer({required String nom, required DateTime dateCreation}) {
    if (nom.trim().isEmpty) {
      throw ValidationError('Le nom de la famille est obligatoire.');
    }
    return Famille(
      id: null,
      nom: nom.trim(),
      dateCreation: dateCreation,
      statut: StatutFamille.active,
    );
  }

  final int? id;
  final String nom;
  final DateTime dateCreation;
  final StatutFamille statut;

  bool get estActive => statut == StatutFamille.active;

  /// Départ du dernier membre, à sa date d'effet (§4.6) — jamais une suppression.
  Famille marquerSortie() {
    if (!estActive) {
      throw IllegalTransitionError('Famille déjà sortie (statut: $statut).');
    }
    return Famille(
      id: id,
      nom: nom,
      dateCreation: dateCreation,
      statut: StatutFamille.sortie,
    );
  }

  Famille copyWith({int? id, String? nom, StatutFamille? statut}) => Famille(
    id: id ?? this.id,
    nom: nom ?? this.nom,
    dateCreation: dateCreation,
    statut: statut ?? this.statut,
  );
}
