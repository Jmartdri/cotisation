import '../errors.dart';

/// Personne physique, entité propre indépendante de sa famille du moment (README §2).
class Personne {
  const Personne({
    required this.id,
    required this.nom,
    this.prenom,
    this.coordonnees,
  });

  factory Personne.creer({required String nom, String? prenom}) {
    if (nom.trim().isEmpty) {
      throw ValidationError('Le nom de la personne est obligatoire.');
    }
    return Personne(id: null, nom: nom.trim(), prenom: prenom?.trim());
  }

  final int? id;
  final String nom;
  final String? prenom;

  /// Coordonnées libres (S24, 6.4) : téléphone, adresse… `null` = non
  /// renseignées — écriture tracée par `FamilleService.modifierCoordonnees`.
  final String? coordonnees;

  String get nomComplet =>
      prenom == null || prenom!.isEmpty ? nom : '${prenom!} $nom';

  Personne copyWith({int? id, String? coordonnees}) => Personne(
    id: id ?? this.id,
    nom: nom,
    prenom: prenom,
    coordonnees: coordonnees ?? this.coordonnees,
  );
}
