import 'package:cotisation/data/datasources/database.dart';
import '../domain/services/fake_journal_writer.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/models/adhesion_cotisation.dart';
import 'package:cotisation/domain/models/adhesion_famille.dart';
import 'package:cotisation/domain/models/famille.dart';
import 'package:cotisation/domain/models/journal_audit.dart';
import 'package:cotisation/domain/models/personne.dart';
import 'package:cotisation/domain/repositories/famille_repository.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/membership_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Mouvements de membres sur SQLite réel : l'index unique
/// ux_adhesion_famille_en_cours (règle 10) et la Sortie de la famille (§4.6)
/// jouent vraiment.
void main() {
  /// Journal de test (règle 31) : les assertions relisent ici.
  late FakeJournalAuditWriter journal = FakeJournalAuditWriter();

  late AppDatabase db;
  late FamilleRepositoryImpl familles;
  late FamilleService annuaire;
  late MembershipService mouvements;

  DateTime horloge() => DateTime(2026, 3, 10);

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final sessionRepo = SessionRepositoryImpl(db);
    familles = FamilleRepositoryImpl(db);
    final sessions = SessionService(
      sessionRepo,
      baremes: BaremeRepositoryImpl(db),
      journal: journal,
    );
    annuaire = FamilleService(sessionRepo, familles, horloge: horloge);
    mouvements = MembershipService(familles, sessionRepo, horloge: horloge);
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

  test('transfert F→G : cloture F, ouvre G au même effet (§5.2)', () async {
    final jean = await annuaire.creerPersonne(nom: 'JEAN');
    final f = await annuaire.creerFamille(nom: 'F', membres: []);
    final g = await annuaire.creerFamille(nom: 'G', membres: []);

    final entree = await mouvements.ajouterMembre(
      familleId: f.famille.id!,
      personneId: jean,
      dateRejoindre: DateTime(2026, 2, 10),
      auteur: 1,
      date: horloge(),
    );
    expect(entree.periode.debutEffet, DateTime(2026, 2, 1));

    final r = await mouvements.transfererMembre(
      personneId: jean,
      familleDeId: f.famille.id!,
      familleVersId: g.famille.id!,
      dateReelle: DateTime(2026, 3, 15),
      auteur: 1,
      date: horloge(),
    );
    // Règle 8 neuve (6.7) : mars — le mois du transfert — est payé par G ;
    // F, dont l'effet courait depuis février, compte février pour dernier mois.
    expect(r.finChezF.periode.finEffet, DateTime(2026, 2, 1));
    expect(r.finChezF.motifFin, MotifFinAdhesion.transfert);
    expect(r.debutChezG.periode.debutEffet, DateTime(2026, 3, 1));

    // Une seule adhésion en cours, chez G désormais.
    final enCours = await familles.adhesionFamilleEnCours(jean);
    expect(enCours?.id, r.debutChezG.id);
    // Effectif (6.7) : février chez F, mars et après chez G — ni trou, ni doublon.
    expect(await mouvements.effectifAu(f.famille.id!, DateTime(2026, 2, 1)), 1);
    expect(await mouvements.effectifAu(f.famille.id!, DateTime(2026, 3, 1)), 0);
    expect(await mouvements.effectifAu(g.famille.id!, DateTime(2026, 3, 1)), 1);
    expect(await mouvements.effectifAu(g.famille.id!, DateTime(2026, 4, 1)), 1);
  });

  test(
    'dernier membre parti : famille sortie + adhesion sortie_famille (§4.6)',
    () async {
      final p = await annuaire.creerPersonne(nom: 'RAKOTO');
      final f = await annuaire.creerFamille(nom: 'F', membres: [p]);

      final membres = await familles.membresDeFamille(f.famille.id!);
      final r = await mouvements.retirerMembre(
        adhesionId: membres.single.id!,
        motifFin: MotifFinAdhesion.retrait,
        dateReelle: DateTime(2026, 3, 20),
        auteur: 1,
        date: horloge(),
      );
      expect(r.familleSortie, isTrue);

      final famille = await familles.familleParId(f.famille.id!);
      expect(famille!.statut, StatutFamille.sortie);
      // Plus d'adhésion active : terminée en sortie_famille.
      expect(await familles.adhesionActive(f.famille.id!), isNull);
    },
  );

  test(
    'les trois gestes tracent leur ligne Adhesion, relue dans journal_audits '
    '(engagement M1)',
    () async {
      final jean = await annuaire.creerPersonne(nom: 'JEAN');
      final f = await annuaire.creerFamille(nom: 'F', membres: []);
      final g = await annuaire.creerFamille(nom: 'G', membres: []);

      Future<List<String>> motifsAdhesion() async =>
          (await (db.select(
                db.journalAudits,
              )..where((t) => t.objet.equals('Adhesion'))).get())
              .map((r) => r.motif!)
              .toList();

      await mouvements.ajouterMembre(
        familleId: f.famille.id!,
        personneId: jean,
        dateRejoindre: DateTime(2026, 2, 10),
        auteur: 4,
        date: horloge(),
      );
      expect(await motifsAdhesion(), ['JEAN rejoint F (effet février 2026)']);

      await mouvements.transfererMembre(
        personneId: jean,
        familleDeId: f.famille.id!,
        familleVersId: g.famille.id!,
        dateReelle: DateTime(2026, 3, 15),
        auteur: 4,
        date: horloge(),
      );
      expect(await motifsAdhesion(), [
        'JEAN rejoint F (effet février 2026)',
        'JEAN transféré de F vers G (effet mars 2026)',
      ]);

      final membres = await familles.membresDeFamille(g.famille.id!);
      await mouvements.retirerMembre(
        adhesionId: membres.single.id!,
        motifFin: MotifFinAdhesion.retrait,
        dateReelle: DateTime(2026, 3, 20),
        auteur: 4,
        date: horloge(),
      );
      final lignes = await (db.select(
        db.journalAudits,
      )..where((t) => t.objet.equals('Adhesion'))).get();
      expect(
        lignes.map((r) => r.motif!),
        contains('JEAN quitte G (motif retrait, effet mars 2026)'),
      );
      expect(lignes.map((r) => r.auteur).toSet(), {4});
      // Retrait du dernier membre de G : la ligne Famille (§4.6) s'ajoute,
      // les objets restent distincts — pas de double traçage. (La création de
      // G a laissé sa propre ligne Famille : on isole bien la ligne §4.6.)
      final lignesFamille = await (db.select(
        db.journalAudits,
      )..where((t) => t.objet.equals('Famille'))).get();
      expect(
        lignesFamille.where(
          (r) => r.objetId == g.famille.id! && (r.motif ?? '').contains('§4.6'),
        ),
        hasLength(1),
      );
    },
  );

  test(
    'crash après le point d\'audit sur SQLite réel : ni adhésion ni ligne en '
    'base (l\'audit vit dans la transaction)',
    () async {
      final jean = await annuaire.creerPersonne(nom: 'JEAN');
      final f = await annuaire.creerFamille(nom: 'F', membres: []);
      final quiLachent = MembershipService(
        _FamillesLachantApresJournal(familles),
        SessionRepositoryImpl(db),
        horloge: horloge,
      );

      await expectLater(
        quiLachent.ajouterMembre(
          familleId: f.famille.id!,
          personneId: jean,
          dateRejoindre: DateTime(2026, 2, 10),
          auteur: 1,
          date: horloge(),
        ),
        throwsA(isA<StateError>()),
      );
      expect(await familles.membresDeFamille(f.famille.id!), isEmpty);
      expect(
        await (db.select(
          db.journalAudits,
        )..where((t) => t.objet.equals('Adhesion'))).get(),
        isEmpty,
      );
    },
  );
}

/// Décorateur qui écrit VRAIMENT la ligne (dans la transaction) puis échoue :
/// le rollback SQLite doit emporter et l'adhésion, et la ligne (M1).
class _FamillesLachantApresJournal implements FamilleRepository {
  _FamillesLachantApresJournal(this._interne);

  final FamilleRepository _interne;

  @override
  Future<T> transaction<T>(Future<T> Function() action) =>
      _interne.transaction(action);

  @override
  Future<Famille?> familleParId(int id) => _interne.familleParId(id);

  @override
  Future<Personne?> personneParId(int id) => _interne.personneParId(id);

  @override
  Future<AdhesionCotisation?> adhesionActive(int familleId) =>
      _interne.adhesionActive(familleId);

  @override
  Future<AdhesionFamille?> adhesionFamilleEnCours(int personneId) =>
      _interne.adhesionFamilleEnCours(personneId);

  // La garde de réentrée 6.7 lit l'historique de la famille : délégué comme
  // les autres lectures, sinon noSuchMethod trahirait le test avant l'audit.
  @override
  Future<List<AdhesionFamille>> membresDeFamille(int familleId) =>
      _interne.membresDeFamille(familleId);

  @override
  Future<int> insererAdhesionFamille(AdhesionFamille a) =>
      _interne.insererAdhesionFamille(a);

  @override
  Future<void> journaliser(JournalAudit audit) async {
    await _interne.journaliser(audit);
    throw StateError('crash après le point d audit');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
