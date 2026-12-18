import '../core/textes/app_texts.dart';
import '../domain/errors.dart';
import '../domain/models/session_mois.dart';
import '../domain/values/statuts.dart';

/// Mappings domaine → présentation. **Seul** endroit où un écran lit un enum
/// domaine ; lui seul change si un statut ou un libellé évolue.

StatutSessionUi statutSessionUi(StatutSession statut) => switch (statut) {
  StatutSession.brouillon => StatutSessionUi.brouillon,
  StatutSession.active => StatutSessionUi.active,
  StatutSession.cloturee => StatutSessionUi.cloturee,
};

/// Libellé court d'un mois de l'échéancier : « janv. 2026 · 1/12 ».
String libelleMois(SessionMois mois, int total) {
  final nom = _moisCourt[mois.mois.numero - 1];
  return '$nom ${mois.debut.year} · ${mois.sequence}/$total';
}

const List<String> _moisCourt = [
  'janv.',
  'févr.',
  'mars',
  'avr.',
  'mai',
  'juin',
  'juil.',
  'août',
  'sept.',
  'oct.',
  'nov.',
  'déc.',
];

/// Erreurs typées du domaine → message affichable (SnackBar, jamais d'écran
/// rouge).
String messageErreur(Object erreur) => switch (erreur) {
  OverlapError() => AppTexts.erreurChevauchement,
  ValidationError() => AppTexts.erreurMontantInvalide,
  _ => AppTexts.erreurGenerique,
};
