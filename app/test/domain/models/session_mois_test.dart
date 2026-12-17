import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/session_mois.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SessionMois — échéancier (règle 17)', () {
    test('création : fin = dernier jour du mois, statut a_venir', () {
      final m = SessionMois.creer(
        sessionId: 1,
        sequence: 2,
        debut: DateTime(2026, 2, 1),
      );
      expect(m.mois, MoisCalendaire.FEVR);
      expect(m.fin, DateTime(2026, 2, 28));
      expect(m.statut, StatutSessionMois.aVenir);
      expect(m.estOuvert, isFalse);
    });

    test('mois de 31 jours et février bissextile', () {
      expect(
        SessionMois.creer(
          sessionId: 1,
          sequence: 1,
          debut: DateTime(2026, 1, 1),
        ).fin,
        DateTime(2026, 1, 31),
      );
      expect(
        SessionMois.creer(
          sessionId: 1,
          sequence: 2,
          debut: DateTime(2024, 2, 1),
        ).fin,
        DateTime(2024, 2, 29),
      );
    });

    test('sequence < 1 → refus', () {
      expect(
        () => SessionMois.creer(
          sessionId: 1,
          sequence: 0,
          debut: DateTime(2026, 1, 1),
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('debut non au 1er du mois → refus', () {
      expect(
        () => SessionMois.creer(
          sessionId: 1,
          sequence: 1,
          debut: DateTime(2026, 1, 15),
        ),
        throwsA(isA<ValidationError>()),
      );
    });

    test('ouvrir : a_venir → ouvert avec horodatage (D31)', () {
      final m = SessionMois.creer(
        sessionId: 1,
        sequence: 1,
        debut: DateTime(2026, 1, 1),
      );
      final ouvert = m.ouvrir(le: DateTime(2026, 1, 2, 8));
      expect(ouvert.statut, StatutSessionMois.ouvert);
      expect(ouvert.ouvertLe, DateTime(2026, 1, 2, 8));
      expect(ouvert.estOuvert, isTrue);
      // l'original immuable n'est pas touché
      expect(m.statut, StatutSessionMois.aVenir);
    });

    test('ouvrir idempotent : déjà ouvert → même instance', () {
      final ouvert = SessionMois.creer(
        sessionId: 1,
        sequence: 1,
        debut: DateTime(2026, 1, 1),
      ).ouvrir(le: DateTime(2026, 1, 2));
      expect(ouvert.ouvrir(le: DateTime(2027, 9, 9)), same(ouvert));
    });

    test('copyWith conserve les champs non fournis', () {
      final m = SessionMois.creer(
        sessionId: 7,
        sequence: 3,
        debut: DateTime(2026, 3, 1),
      );
      final c = m.copyWith(id: 42);
      expect(c.id, 42);
      expect(c.sessionId, 7);
      expect(c.sequence, 3);
      expect(c.mois, MoisCalendaire.MARS);
      expect(c.debut, m.debut);
      expect(c.fin, m.fin);
      expect(c.statut, m.statut);
      expect(c.ouvertLe, isNull);
    });
  });
}
