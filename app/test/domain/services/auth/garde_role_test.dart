import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/utilisateur.dart';
import 'package:cotisation/domain/services/auth/garde_role.dart';
import 'package:cotisation/domain/values/roles.dart';
import 'package:flutter_test/flutter_test.dart';

/// 5.2 — la garde des Commands sensibles est une loi du moteur : gestionnaire
/// seul pour valider une session et rembourser, erreur typée sinon.
void main() {
  final gestionnaire = Utilisateur(
    id: 2,
    nom: 'Germain',
    role: RoleUtilisateur.gestionnaire,
    createdAt: DateTime(2026),
    aUnPin: true,
  );
  final operateur = Utilisateur(
    id: 3,
    nom: 'Odile',
    role: RoleUtilisateur.operateur,
    createdAt: DateTime(2026),
    aUnPin: true,
  );

  test('gestionnaire passe', () {
    expect(() => GardeRole.exigerGestionnaire(gestionnaire), returnsNormally);
  });

  test('opérateur refusé par une erreur typée et nommée', () {
    expect(
      () => GardeRole.exigerGestionnaire(operateur),
      throwsA(
        isA<RoleInsuffisantError>()
            .having((e) => e.attendu, 'attendu', RoleUtilisateur.gestionnaire)
            .having((e) => e.message, 'message', contains('gestionnaire')),
      ),
    );
  });

  test('aucun auteur connecté = refus (pas de saisie anonyme)', () {
    expect(
      () => GardeRole.exigerGestionnaire(null),
      throwsA(isA<RoleInsuffisantError>()),
    );
  });
}
