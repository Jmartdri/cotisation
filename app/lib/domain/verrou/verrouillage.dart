import '../../presentation/preferences_store.dart';

/// Délai d'inactivité avant verrouillage (S26, 6.3). Persistance : les codes
/// `'immediat'|'1min'|'5min'|'jamais'` via [code] / [delaiDepuisCode].
enum DelaiVerrou { immediat, uneMinute, cinqMinutes, jamais }

String code(DelaiVerrou delai) => switch (delai) {
  DelaiVerrou.immediat => 'immediat',
  DelaiVerrou.uneMinute => '1min',
  DelaiVerrou.cinqMinutes => '5min',
  DelaiVerrou.jamais => 'jamais',
};

/// Code absent ou inconnu → défaut `immediat` (le verrou est la posture
/// par défaut d'une app de caisse).
DelaiVerrou delaiDepuisCode(String? code) => switch (code) {
  '1min' => DelaiVerrou.uneMinute,
  '5min' => DelaiVerrou.cinqMinutes,
  'jamais' => DelaiVerrou.jamais,
  _ => DelaiVerrou.immediat,
};

/// Durée d'inactivité du délai ; null pour `immediat` et `jamais` (pas de
/// minute à compter).
extension DureeDelai on DelaiVerrou {
  Duration? get duree => switch (this) {
    DelaiVerrou.uneMinute => const Duration(minutes: 1),
    DelaiVerrou.cinqMinutes => const Duration(minutes: 5),
    _ => null,
  };
}

/// Lecture du délai réglé (défaut `immediat`). Synchrone : jamais d'attente
/// plugin dans un chemin de peinture.
DelaiVerrou lireDelai() =>
    delaiDepuisCode(PreferencesStore.lireString(cleDelaiVerrou));

/// Écriture du délai réglé. Règle du lot : « jamais » reste un réglage
/// visible, jamais une donnée métier.
Future<void> ecrireDelai(DelaiVerrou delai) =>
    PreferencesStore.ecrireString(cleDelaiVerrou, code(delai));

/// Pur : l'horloge entre par paramètre, le domaine ne la lit jamais seul.
class Verrouillage {
  const Verrouillage(this.delai);

  final DelaiVerrou delai;

  /// Le verrou doit-il se refermer maintenant ?
  /// - sans PIN posé → false : la pose forcée est l'état « premierePose »
  ///   du contrôleur d'identité, pas le verrou ;
  /// - `jamais` → false ;
  /// - référence d'activité nulle → false : rien à mesurer, on ne verrouille
  ///   pas sur du vide ;
  /// - `immediat` → true : une session existe, une référence a été posée, la
  ///   porte se referme sur la moindre inactivité (règle du lot : armé dès
  ///   qu'une session a existé) ;
  /// - sinon → strictement après la durée écoulée depuis la dernière activité.
  bool armed({
    required bool avaitUnPin,
    required DateTime? derniereActivite,
    required DateTime maintenant,
  }) {
    if (!avaitUnPin || delai == DelaiVerrou.jamais) return false;
    if (derniereActivite == null) return false;
    if (delai == DelaiVerrou.immediat) return true;
    return maintenant.difference(derniereActivite) > delai.duree!;
  }
}
