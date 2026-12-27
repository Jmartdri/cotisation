import 'package:cotisation/data/datasources/database.dart';
import '../domain/services/fake_journal_writer.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/journal_audit_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/models/ligne_audit.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/statuts.dart';
// `isNull`/`isNotNull` de drift (SQL) masqués au profit des matchers flutter_test.
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Flux complet service annuaire → dépôt → SQLite : gardes D10 / D19 réelles.
void main() {
  /// Journal de test (règle 31) : les assertions relisent ici.
  late FakeJournalAuditWriter journal;

  late AppDatabase db;
  late FamilleService service;
  late SessionService sessions;
  DateTime horloge() => DateTime(2026, 1, 15);

  setUp(() async {
    journal = FakeJournalAuditWriter();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final sessionRepo = SessionRepositoryImpl(db);
    sessions = SessionService(
      sessionRepo,
      baremes: BaremeRepositoryImpl(db),
      journal: journal,
    );
    service = FamilleService(
      sessionRepo,
      FamilleRepositoryImpl(db),
      horloge: horloge,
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

  Future<int> personne({required String nom, String? prenom}) =>
      service.creerPersonne(nom: nom, prenom: prenom);

  test('personne indépendante + recherche SQL insensible à la casse', () async {
    final id = await personne(nom: 'RAKOTO', prenom: 'Jeanne');
    await personne(nom: 'Rasoa');

    final parNom = await service.searchPersonnes('rakoto');
    expect(parNom.map((p) => p.id), [id]);
    expect(parNom.single.nomComplet, 'Jeanne RAKOTO');

    final parPrenom = await service.searchPersonnes('jean');
    expect(parPrenom, hasLength(1));
    expect(await service.searchPersonnes('zzz'), isEmpty);
  });

  test('création famille : famille + adhésion + membres en base', () async {
    final p1 = await personne(nom: 'A');
    final p2 = await personne(nom: 'B');

    final f = await service.creerFamille(
      nom: 'Famille Z',
      membres: [p1, p2],
      dateEntree: DateTime(2026, 1, 10),
    );

    final detail = await service.watchFamille(f.famille.id!).first;
    expect(detail.famille.statut, StatutFamille.active);
    expect(detail.adhesionsCotisation, hasLength(1));
    expect(detail.membres, hasLength(2));
    // 6.6 (D1quater) : adhésion ET membres au 1er du mois suivant l'entrée
    // (l'assertion attendait l'effet au mois courant — la mauvaise règle).
    expect(
      detail.adhesionsCotisation.single.periode.debutEffet,
      DateTime(2026, 2, 1),
    );
    expect(
      detail.membres.every((m) => m.periode.debutEffet == DateTime(2026, 2, 1)),
      isTrue,
    );
  });

  test(
    'ux_adhesion_cotisation_active : deux actifs même famille → refus base',
    () async {
      final f = await service.creerFamille(nom: 'F', membres: const []);
      await expectLater(
        db
            .into(db.adhesionCotisations)
            .insert(
              AdhesionCotisationsCompanion.insert(
                familleId: f.famille.id!,
                sessionId: 1,
                dateDebut: DateTime(2026, 2, 1),
                debutEffet: DateTime(2026, 2, 1),
                statut: StatutAdhesionCotisation.active,
              ),
            ),
        throwsA(
          predicate<Object>((e) => '$e'.toLowerCase().contains('unique')),
        ),
      );
    },
  );

  test(
    'règle 10 : membre déjà en cours → refus, rien écrit (transaction)',
    () async {
      final p = await personne(nom: 'Jean');
      await service.creerFamille(nom: 'A', membres: [p]);

      await expectLater(
        service.creerFamille(nom: 'B', membres: [p]),
        throwsA(isA<OverlapError>()),
      );
      // La famille B n'a pas été créée (rollback) : une seule famille en base.
      final nb = await db.select(db.familles).get();
      expect(nb, hasLength(1));
    },
  );

  test('renommage tracé en base (règle 31)', () async {
    final f = await service.creerFamille(nom: 'Rakoto', membres: const []);
    await service.changerNomFamille(
      familleId: f.famille.id!,
      nouveauNom: 'Rasoa',
      auteur: 1,
      date: DateTime(2026, 3, 4),
    );

    final lignes = await db.select(db.journalAudits).get();
    expect(lignes, hasLength(1));
    expect(lignes.single.objet, 'Famille');
    expect(lignes.single.champ, 'nom');
    expect(lignes.single.valeurAvant, 'Rakoto');
    expect(lignes.single.valeurApres, 'Rasoa');
    expect(
      (await service.watchFamille(f.famille.id!).first).famille.nom,
      'Rasoa',
    );
  });

  test('renommage personne tracé en base (règle 31)', () async {
    final id = await personne(nom: 'Rakoto', prenom: 'Jean');
    await service.changerNomPersonne(
      personneId: id,
      nouveauNom: 'Rasoa',
      nouveauPrenom: 'Marie',
      auteur: 1,
      date: DateTime(2026, 3, 4),
    );

    final traces = await (db.select(
      db.journalAudits,
    )..where((t) => t.objet.equals('Personne'))).get();
    expect(traces, hasLength(2));
    expect(traces.every((j) => j.objetId == id && j.auteur == 1), isTrue);
    expect(
      (await service.searchPersonnes('rasoa')).single.nomComplet,
      'Marie Rasoa',
    );
  });

  test('famille sortie : toujours en base (soft delete, D19)', () async {
    final f = await service.creerFamille(nom: 'F', membres: const []);
    await service.marquerFamilleSortie(f.famille.id!);

    final lignes = await db.select(db.familles).get();
    expect(lignes, hasLength(1));
    expect(lignes.single.statut, StatutFamille.sortie);
  });

  test('watchFamilles : stream réactif par session', () async {
    final emissions = <List<String>>[];
    final sub = service
        .watchFamilles(1)
        .listen((l) => emissions.add(l.map((f) => f.nom).toList()));

    final f = await service.creerFamille(nom: 'Apparaitre', membres: const []);
    await Future<void>.delayed(Duration.zero);

    expect(emissions.last, contains('Apparaitre'));
    expect(f.famille.nom, 'Apparaitre');
    await sub.cancel();
  });

  test('DELETE physique famille interdit (D19)', () async {
    await service.creerFamille(nom: 'A supprimer', membres: const []);
    await expectLater(
      db.customUpdate('DELETE FROM familles'),
      throwsA(predicate<Object>((e) => '$e'.contains('suppression physique'))),
    );
  });

  test('maj adhésions : aller-retour dépôt ↔ SQLite (2.2 à venir)', () async {
    final p = await personne(nom: 'Jean');
    final f = await service.creerFamille(
      nom: 'F',
      membres: [p],
      dateEntree: DateTime(2026, 1, 10),
    );
    final repo = FamilleRepositoryImpl(db);

    final active = await repo.adhesionActive(f.famille.id!);
    expect(active, isNotNull);
    expect(active!.estActive, isTrue);

    // Clôture de l'adhésion cotisation puis relecture.
    await repo.majAdhesionCotisation(
      active.terminer(
        StatutAdhesionCotisation.sortieFamille,
        dateReelle: DateTime(2026, 6, 30),
      ),
    );
    final relue = await repo.adhesionActive(f.famille.id!);
    expect(relue, isNull, reason: 'plus aucune adhésion active');

    // Clôture de l'adhésion famille (membre part) puis relecture.
    final membre = (await repo.membresDeFamille(f.famille.id!)).single;
    await repo.majAdhesionFamille(
      membre.cloturer(
        finReelle: DateTime(2026, 6, 30),
        motif: MotifFinAdhesion.retrait,
      ),
    );
    expect(await repo.adhesionFamilleEnCours(p), isNull);
    final relus = await repo.membresDeFamille(f.famille.id!);
    expect(relus.single.estEnCours, isFalse);
  });

  // 6.4 (S24) — coordonnées + historique des adhésions de la personne.
  group('Coordonnées (S24, règle 31)', () {
    late FamilleRepositoryImpl repo;
    late JournalAuditRepositoryImpl journal;

    setUp(() {
      repo = FamilleRepositoryImpl(db);
      journal = JournalAuditRepositoryImpl(db);
    });

    test('majCoordonnees : écrit, relit, et sait effacer (NULL)', () async {
      final id = await personne(nom: 'Rakoto');
      await repo.majCoordonnees(id, '0320000000');
      expect((await repo.personneParId(id))!.coordonnees, '0320000000');

      await repo.majCoordonnees(id, null);
      expect((await repo.personneParId(id))!.coordonnees, isNull);
    });

    test(
      'modifierCoordonnees journalise avant/après, lu par le port 6.3',
      () async {
        final id = await personne(nom: 'Rakoto');
        await repo.majCoordonnees(id, 'Rakoto');
        await service.modifierCoordonnees(
          id,
          '0320000000',
          auteur: 1,
          date: DateTime(2026, 3, 4),
        );

        final lignes = await journal
            .watch(const JournalFiltre(objet: ObjetAudit.personne))
            .first;
        expect(lignes, hasLength(1));
        final ligne = lignes.single;
        expect(ligne.objetId, id);
        expect(ligne.champ, 'coordonnees');
        expect(ligne.valeurAvant, 'Rakoto');
        expect(ligne.valeurApres, '0320000000');
        expect(ligne.resume(), 'coordonnees : Rakoto → 0320000000');
        expect(ligne.auteurNom, 'Opérateur');
        expect((await repo.personneParId(id))!.coordonnees, '0320000000');
      },
    );

    test(
      'valeur inchangée → aucune écriture, aucune ligne de journal',
      () async {
        final id = await personne(nom: 'Rakoto');
        await service.modifierCoordonnees(
          id,
          ' 0320000000 ',
          auteur: 1,
          date: DateTime(2026, 3, 4),
        );
        await service.modifierCoordonnees(
          id,
          '0320000000',
          auteur: 1,
          date: DateTime(2026, 3, 5),
        );

        final lignes = await journal
            .watch(const JournalFiltre(objet: ObjetAudit.personne))
            .first;
        expect(lignes, hasLength(1), reason: 'le no-op ne trace rien');
      },
    );

    test('renommer une personne ne perd pas ses coordonnées (v5)', () async {
      final id = await personne(nom: 'Rakoto', prenom: 'Jean');
      await service.modifierCoordonnees(
        id,
        '0320000000',
        auteur: 1,
        date: DateTime(2026, 3, 4),
      );
      await service.changerNomPersonne(
        personneId: id,
        nouveauNom: 'Rasoa',
        auteur: 1,
        date: DateTime(2026, 3, 5),
      );

      final relue = (await repo.personneParId(id))!;
      expect(relue.nom, 'Rasoa');
      expect(relue.coordonnees, '0320000000');
    });

    test('adhesionsSuccessivesDePersonne : tri par debutEffet, closes incluses '
        'avec motif (fiche S24)', () async {
      final p = await personne(nom: 'Jean');
      final a = await service.creerFamille(nom: 'A', membres: const []);
      final b = await service.creerFamille(nom: 'B', membres: const []);
      // Semis à rebours : l'adhésion fermée (la plus ancienne) est insérée
      // en dernier — l'ordre rendu vient du tri, pas de l'insertion.
      await db
          .into(db.adhesionFamilles)
          .insert(
            AdhesionFamillesCompanion.insert(
              personneId: p,
              familleId: b.famille.id!,
              debut: DateTime(2026, 6, 5),
              debutEffet: DateTime(2026, 7, 1),
            ),
          );
      await db
          .into(db.adhesionFamilles)
          .insert(
            AdhesionFamillesCompanion.insert(
              personneId: p,
              familleId: a.famille.id!,
              debut: DateTime(2026, 1, 10),
              debutEffet: DateTime(2026, 2, 1),
              fin: Value(DateTime(2026, 5, 31)),
              finEffet: Value(DateTime(2026, 6, 1)),
              motifFin: const Value(MotifFinAdhesion.retrait),
            ),
          );

      final historique = await repo.adhesionsSuccessivesDePersonne(p);
      expect(historique.map((h) => h.familleId), [a.famille.id, b.famille.id]);
      expect(historique.map((h) => h.periode.debutEffet), [
        DateTime(2026, 2, 1),
        DateTime(2026, 7, 1),
      ]);
      expect(historique.first.estEnCours, isFalse);
      expect(historique.first.motifFin, MotifFinAdhesion.retrait);
      expect(historique.last.estEnCours, isTrue);
    });

    test('familleActuelleDePersonne : l’effet qui couvre maintenant, sinon '
        'null (fiche S24)', () async {
      final p = await personne(nom: 'Jean');
      final closee = await service.creerFamille(
        nom: 'Close',
        membres: const [],
      );
      final actuelle = await service.creerFamille(
        nom: 'Actuelle',
        membres: const [],
      );
      await db
          .into(db.adhesionFamilles)
          .insert(
            AdhesionFamillesCompanion.insert(
              personneId: p,
              familleId: closee.famille.id!,
              debut: DateTime(2025, 1, 5),
              debutEffet: DateTime(2025, 2, 1),
              fin: Value(DateTime(2025, 12, 20)),
              finEffet: Value(DateTime(2026, 1, 1)),
              motifFin: const Value(MotifFinAdhesion.transfert),
            ),
          );
      await db
          .into(db.adhesionFamilles)
          .insert(
            AdhesionFamillesCompanion.insert(
              personneId: p,
              familleId: actuelle.famille.id!,
              debut: DateTime(2026, 2, 2),
              debutEffet: DateTime(2026, 3, 1),
            ),
          );

      // Fin 2026 : seule l'adhésion sans fin couvre ce jour-là.
      final famille = await repo.familleActuelleDePersonne(
        p,
        DateTime(2026, 12, 1),
      );
      expect(famille?.id, actuelle.famille.id);

      // Avant la première adhésion : personne « sans famille ».
      expect(
        await repo.familleActuelleDePersonne(p, DateTime(2024, 6, 1)),
        isNull,
      );
      // Entre les deux : la closeuse a fini le 01/01, la suivante commence
      // le 01/03 → trou sans famille.
      expect(
        await repo.familleActuelleDePersonne(p, DateTime(2026, 2, 1)),
        isNull,
      );
    });
  });
}
