import 'package:cotisation/presentation/biometrie.dart';

/// Fake pilotable pour les tests (jamais le plugin) : disponibilité et succès
/// sont de simples booléens. Côté test (6.3 polish) — lib ne contient que
/// `Biomtrie`, `BiomtrieReelle` et les providers.
class BiomtrieFake implements Biomtrie {
  BiomtrieFake({this.dispo = true, this.succes = true});

  bool dispo;
  bool succes;

  @override
  Future<bool> disponible() async => dispo;

  @override
  Future<bool> verifier(String raison) async => succes;
}
