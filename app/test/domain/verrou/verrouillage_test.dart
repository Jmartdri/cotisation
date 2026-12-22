import 'package:cotisation/domain/verrou/verrouillage.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Domaine pur du verrou (6.3) : délais, code persisté, règle d'armement.
void main() {
  group('delaiDepuisCode / code', () {
    test('aller-retour pour chaque délai', () {
      for (final delai in DelaiVerrou.values) {
        expect(delaiDepuisCode(code(delai)), delai);
      }
    });

    test('codes persistés exacts', () {
      expect(code(DelaiVerrou.immediat), 'immediat');
      expect(code(DelaiVerrou.uneMinute), '1min');
      expect(code(DelaiVerrou.cinqMinutes), '5min');
      expect(code(DelaiVerrou.jamais), 'jamais');
    });

    test('null ou code inconnu → défaut immediat', () {
      expect(delaiDepuisCode(null), DelaiVerrou.immediat);
      expect(delaiDepuisCode('2min'), DelaiVerrou.immediat);
    });
  });

  group('duree', () {
    test('immediat et jamais n’ont pas de durée', () {
      expect(DelaiVerrou.immediat.duree, isNull);
      expect(DelaiVerrou.jamais.duree, isNull);
      expect(DelaiVerrou.uneMinute.duree, const Duration(minutes: 1));
      expect(DelaiVerrou.cinqMinutes.duree, const Duration(minutes: 5));
    });
  });

  group('lireDelai / ecrireDelai', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await PreferencesStore.initialiser();
    });

    test('défaut immediat tant que rien n’est écrit', () async {
      expect(lireDelai(), DelaiVerrou.immediat);
    });

    test('aller-retour persisté', () async {
      await ecrireDelai(DelaiVerrou.cinqMinutes);
      expect(PreferencesStore.lireString(cleDelaiVerrou), '5min');
      expect(lireDelai(), DelaiVerrou.cinqMinutes);

      await ecrireDelai(DelaiVerrou.jamais);
      expect(lireDelai(), DelaiVerrou.jamais);
    });
  });

  group('Verrouillage.armed', () {
    final depart = DateTime(2026, 12, 21, 10);

    test('jamais → jamais armé, même après 1 h', () {
      final verrou = Verrouillage(DelaiVerrou.jamais);
      expect(
        verrou.armed(
          avaitUnPin: true,
          derniereActivite: depart,
          maintenant: depart.add(const Duration(hours: 1)),
        ),
        isFalse,
      );
    });

    test('immediat + PIN pose → armé dès qu’une session a existé', () {
      final verrou = Verrouillage(DelaiVerrou.immediat);
      expect(
        verrou.armed(
          avaitUnPin: true,
          derniereActivite: depart,
          maintenant: depart,
        ),
        isTrue,
      );
    });

    test(
      'immediat sans session antérieure → pas armé (la pose prend le relais)',
      () {
        final verrou = Verrouillage(DelaiVerrou.immediat);
        expect(
          verrou.armed(
            avaitUnPin: true,
            derniereActivite: null,
            maintenant: depart,
          ),
          isFalse,
        );
      },
    );

    test(
      'sans PIN → jamais armé (première pose = état du contrôleur d’identité)',
      () {
        for (final delai in DelaiVerrou.values) {
          expect(
            Verrouillage(delai).armed(
              avaitUnPin: false,
              derniereActivite: depart,
              maintenant: depart.add(const Duration(days: 1)),
            ),
            isFalse,
          );
        }
      },
    );

    test('5 min : 4 min 59 → pas armé, 5 min 01 → armé', () {
      final verrou = Verrouillage(DelaiVerrou.cinqMinutes);
      expect(
        verrou.armed(
          avaitUnPin: true,
          derniereActivite: depart,
          maintenant: depart.add(const Duration(minutes: 4, seconds: 59)),
        ),
        isFalse,
      );
      expect(
        verrou.armed(
          avaitUnPin: true,
          derniereActivite: depart,
          maintenant: depart.add(const Duration(minutes: 5, seconds: 1)),
        ),
        isTrue,
      );
    });

    test('1 min : à la durée exacte, pas encore armé (strictement après)', () {
      final verrou = Verrouillage(DelaiVerrou.uneMinute);
      expect(
        verrou.armed(
          avaitUnPin: true,
          derniereActivite: depart,
          maintenant: depart.add(const Duration(minutes: 1)),
        ),
        isFalse,
      );
    });

    test('immediat : armé dès qu\'une activité existe, même posée à l\'instant '
        'même (règle du lot : une session a existé)', () {
      final verrou = Verrouillage(DelaiVerrou.immediat);
      expect(
        verrou.armed(
          avaitUnPin: true,
          derniereActivite: depart,
          maintenant: depart,
        ),
        isTrue,
      );
    });
  });
}
