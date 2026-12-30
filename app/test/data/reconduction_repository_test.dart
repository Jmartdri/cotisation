import 'package:cotisation/data/datasources/database.dart';
import '../domain/services/fake_journal_writer.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/reconduction_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reconduction sur SQLite réel : index partiel ux_adhesion_cotisation_active
/// (D10, jamais deux actives) et triggers de non-chevauchement de sessions
/// jouent vraiment.
void main() {
  /// Journal de test (règle 31) : les assertions relisent ici.
  late FakeJournalAuditWriter journal = FakeJournalAuditWriter();

  late AppDatabase db;
  late FamilleRepositoryImpl familles;
  late FamilleService annuaire;
  late SessionService sessions;
  late ReconductionService reconduction;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final sessionRepo = SessionRepositoryImpl(db);
    familles = FamilleRepositoryImpl(db);
    sessions = SessionService(
      sessionRepo,
      baremes: BaremeRepositoryImpl(db),
      journal: journal,
    );
    annuaire = FamilleService(sessionRepo, familles, horloge: _horloge);
    reconduction = ReconductionService(
      familles,
      sessionRepo,
      horloge: _horloge,
    );
    final s = await sessions.creerSession(
      libelle: 'S1 2026',
      dateDebut: DateTime(2026, 1, 1),
      dateFin: DateTime(2026, 12, 31),
      nbMois: 12,
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    await sessions.validerSession(
      s.id!,
      montantBareme: Montant.positif(10000),
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
  });
  tearDown(() => db.close());

  test(
    'reconduite + bascule : une seule adhesion active, effet 01/01/2027',
    () async {
      final p = await annuaire.creerPersonne(nom: 'RAKOTO');
      final f = await annuaire.creerFamille(nom: 'F', membres: [p]);
      final s2 = await sessions.creerSession(
        libelle: 'S2 2027',
        dateDebut: DateTime(2027, 1, 1),
        dateFin: DateTime(2027, 12, 31),
        nbMois: 12,
        auteur: 1,
        date: DateTime(2026, 1, 1),
      );

      await reconduction.reconduireEnBloc(
        nouvelleSessionId: s2.id!,
        familleIds: [f.famille.id!],
      );

      // Avant l'ouverture : l'ancienne reste active, la nouvelle est planifiee.
      expect((await familles.adhesionActive(f.famille.id!))!.sessionId, 1);

      // La bascule attend le 1er du premier mois de la nouvelle session.
      final aLHeure = ReconductionService(
        familles,
        SessionRepositoryImpl(db),
        horloge: () => DateTime(2027, 1, 1),
      );
      await aLHeure.activerAdhesionsPlanifiees(s2.id!);

      final active = (await familles.adhesionActive(f.famille.id!))!;
      expect(active.sessionId, s2.id);
      expect(active.periode.debutEffet, DateTime(2027, 1, 1));
      final historique = await familles.adhesionsDeFamille(f.famille.id!);
      final ancienne = historique.firstWhere((a) => a.sessionId == 1);
      expect(ancienne.statutAdhesion, StatutAdhesionCotisation.venueATerme);
      // 6.7 : fin inclusive — décembre est le dernier mois compté chez
      // l'ancienne session, janvier appartient à la nouvelle.
      expect(ancienne.periode.finEffet, DateTime(2026, 12, 1));
    },
  );

  test(
    'liste de reconduction : familles actives de la session precedente',
    () async {
      await annuaire.creerFamille(nom: 'A', membres: []);
      final b = await annuaire.creerFamille(nom: 'B', membres: []);
      final listees = await reconduction.watchFamillesActives(1).first;
      expect(listees.map((x) => x.nom).toSet(), {'A', 'B'});
      // B sort -> ne sera plus proposee a la reconduction.
      await annuaire.marquerFamilleSortie(b.famille.id!);
      final apres = await reconduction.watchFamillesActives(1).first;
      expect(apres.map((x) => x.nom), ['A']);
    },
  );

  test('supprimerPlanifiee : la planifiee s efface (garde D19 excepee), '
      'l active est refusee par SQLite', () async {
    final f = await annuaire.creerFamille(nom: 'F', membres: []);
    final s2 = await sessions.creerSession(
      libelle: 'S2 2027',
      dateDebut: DateTime(2027, 1, 1),
      dateFin: DateTime(2027, 12, 31),
      nbMois: 12,
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    // Absente -> false sans rien toucher.
    expect(await familles.supprimerPlanifiee(f.famille.id!, s2.id!), isFalse);

    await reconduction.reconduireFamille(
      familleId: f.famille.id!,
      nouvelleSessionId: s2.id!,
    );
    expect(await familles.supprimerPlanifiee(f.famille.id!, s2.id!), isTrue);
    expect(await familles.adhesionsPlanifieesDeSession(s2.id!), isEmpty);

    // L active reste sous garde D19 : le DELETE physique est refuse par la
    // base elle-meme, quoi qu tente n importe quel appelant.
    final active = (await familles.adhesionActive(f.famille.id!))!;
    await expectLater(
      (db.delete(
        db.adhesionCotisations,
      )..where((t) => t.id.equals(active.id!))).go(),
      throwsA(isA<SqliteException>()),
    );
  });
}

DateTime _horloge() => DateTime(2026, 12, 1);
