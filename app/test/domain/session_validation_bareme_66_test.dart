import 'package:cotisation/domain/models/bareme.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:flutter_test/flutter_test.dart';

import 'services/bareme_service_test.dart' show FakeBaremeRepository;
import 'services/fake_journal_writer.dart';
import 'services/session_service_test.dart' show FakeSessionRepository;

/// Lot 6.6 — Tâche 1 (R9-a) : après validation, le tarif couvre toujours le
/// 1ᵉʳ mois de la session. Un barème « saisi tard » (postérieur au premier
/// mois) ne doit jamais laisser le premier mois sans tarif — sinon
/// l'automate d'ouverture refuse les mois en silence (R9 combattu).
void main() {
  late FakeJournalAuditWriter journal;
  late FakeSessionRepository repo;
  late FakeBaremeRepository baremes;
  late SessionService service;

  setUp(() {
    journal = FakeJournalAuditWriter();
    repo = FakeSessionRepository();
    baremes = FakeBaremeRepository();
    service = SessionService(repo, baremes: baremes, journal: journal);
  });

  Montant m(int v) => Montant.positif(v);

  /// Brouillon de l'opérateur : session 01/07/2025 → 30/06/2026, sans tarif
  /// à la création (le tarif sera « saisi tard »).
  Future<int> creerBrouillon2025() async => (await service.creerSession(
    libelle: 'S1 2025',
    dateDebut: DateTime(2025, 7, 1),
    dateFin: DateTime(2026, 6, 30),
    nbMois: 12,
    auteur: 1,
    date: DateTime(2025, 7, 1),
  )).id!;

  group('Validation : le tarif couvre le 1ᵉʳ mois de la session (R9-a)', () {
    test('tarif saisi tard (01/09/2025) → la validation le recale au '
        '01/07/2025, juillet n’est plus découvert', () async {
      final id = await creerBrouillon2025();
      await baremes.inserer(
        Bareme.creer(
          sessionId: id,
          montant: m(5000),
          dateDebut: DateTime(2025, 9, 1),
        ),
      );

      await service.validerSession(
        id,
        montantBareme: m(5000),
        auteur: 1,
        date: DateTime(2026, 12, 20),
      );

      expect(
        await baremes.appliquantAu(id, DateTime(2025, 7, 1)),
        isNotNull,
        reason: 'le 1ᵉʳ mois de la session doit avoir un tarif',
      );
      final actif = await baremes.actif(id);
      expect(actif!.dateDebut, DateTime(2025, 7, 1));
      expect(actif.montant, m(5000), reason: 'seule la date bouge');
      expect(
        await baremes.historique(id),
        hasLength(1),
        reason: 'brouillon sans historique : on recale, on ne versionne pas',
      );
      expect(
        journal.journal.where((j) => j.objet == 'Bareme'),
        isEmpty,
        reason:
            'ajustement de date à montant égal = silence (pas '
            'd’audit), comme le recale existant',
      );
    });

    test('tarif déjà au 01/07 → inchangé après validation (pas de recale '
        'inutile)', () async {
      final id = await creerBrouillon2025();
      await baremes.inserer(
        Bareme.creer(
          sessionId: id,
          montant: m(5000),
          dateDebut: DateTime(2025, 7, 1),
        ),
      );

      await service.validerSession(
        id,
        montantBareme: m(5000),
        auteur: 1,
        date: DateTime(2026, 12, 20),
      );

      final historique = await baremes.historique(id);
      expect(historique, hasLength(1));
      expect(historique.single.dateDebut, DateTime(2025, 7, 1));
      expect(historique.single.montant, m(5000));
      expect(journal.journal.where((j) => j.objet == 'Bareme'), isEmpty);
    });

    test('tarif saisi tard ET montant corrigé à la validation → une seule '
        'ligne, couvrante au nouveau montant', () async {
      final id = await creerBrouillon2025();
      await baremes.inserer(
        Bareme.creer(
          sessionId: id,
          montant: m(4000),
          dateDebut: DateTime(2025, 9, 1),
        ),
      );

      await service.validerSession(
        id,
        montantBareme: m(5000),
        auteur: 1,
        date: DateTime(2026, 12, 20),
      );

      final historique = await baremes.historique(id);
      expect(historique, hasLength(1));
      expect(historique.single.dateDebut, DateTime(2025, 7, 1));
      expect(historique.single.montant, m(5000));
      expect(await baremes.appliquantAu(id, DateTime(2025, 7, 1)), isNotNull);
    });
  });
}
