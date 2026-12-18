import 'package:flutter/material.dart';

/// Source unique des couleurs. Aucun écran ne doit écrire `Color(0x...)`
/// (grep du DoD 5.3) : tout passe par [AppColors] ou [AppSemantiques].
abstract final class AppColors {
  /// Seed Material 3 : changer cette valeur change toute l'app.
  static const Color seed = Color(0xFF1565C0);

  static const Color blanc = Color(0xFFFFFFFF);
  static const Color noir = Color(0xFF000000);

  /// Le `primary` dérivé par Material 3 de [seed] (test de non-régression :
  /// changer la seed change toute l'app sans toucher les écrans).
  static Color primaireDe(Color seed, Brightness b) =>
      ColorScheme.fromSeed(seedColor: seed, brightness: b).primary;
}

/// Couleurs sémantiques métier (README : vert = entrées/crédits,
/// rouge = sorties/annulations, orange = brouillon/partiel/attente,
/// bleu = info). Enregistrées par [Brightness].
@immutable
class AppSemantiques extends ThemeExtension<AppSemantiques> {
  const AppSemantiques({
    required this.entree,
    required this.sortie,
    required this.attention,
    required this.info,
  });

  /// Versements, crédits, solde positif.
  final Color entree;

  /// Décaissements, annulations, solde négatif (impossible par D29, réservé).
  final Color sortie;

  /// Brouillon, partiel, en attente.
  final Color attention;

  /// Information neutre.
  final Color info;

  static const Map<Brightness, AppSemantiques> registre = {
    Brightness.light: AppSemantiques(
      entree: Color(0xFF2E7D32),
      sortie: Color(0xFFC62828),
      attention: Color(0xFFEF6C00),
      info: Color(0xFF1565C0),
    ),
    Brightness.dark: AppSemantiques(
      entree: Color(0xFF81C784),
      sortie: Color(0xFFE57373),
      attention: Color(0xFFFFB74D),
      info: Color(0xFF64B5F6),
    ),
  };

  static AppSemantiques of(Brightness b) => registre[b]!;

  /// Depuis un contexte (après construction du thème).
  static AppSemantiques de(BuildContext context) =>
      Theme.of(context).extension<AppSemantiques>()!;

  @override
  AppSemantiques copyWith({
    Color? entree,
    Color? sortie,
    Color? attention,
    Color? info,
  }) => AppSemantiques(
    entree: entree ?? this.entree,
    sortie: sortie ?? this.sortie,
    attention: attention ?? this.attention,
    info: info ?? this.info,
  );

  @override
  AppSemantiques lerp(covariant AppSemantiques? other, double t) {
    if (other == null) return this;
    return AppSemantiques(
      entree: Color.lerp(entree, other.entree, t)!,
      sortie: Color.lerp(sortie, other.sortie, t)!,
      attention: Color.lerp(attention, other.attention, t)!,
      info: Color.lerp(info, other.info, t)!,
    );
  }
}
