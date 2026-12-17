/// Fourniture de l'horloge système pour les couches hautes.
///
/// Volontairement hors `lib/domain` : le domaine reçoit une [Horloge] et ne
/// lit jamais l'heure par lui-même (test d'architecture).
library;

import '../domain/values/horloge.dart';

export '../domain/values/horloge.dart' show Horloge;

/// Horloge réelle du système : seul endroit du projet qui appelle l'heure.
Horloge horlogeSysteme() => DateTime.now;

/// Horloge constante pour les tests.
Horloge horlogeFixe(DateTime fixe) =>
    () => fixe;
