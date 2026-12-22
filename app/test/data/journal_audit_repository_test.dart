import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/repositories/journal_audit_repository_impl.dart';
import 'package:cotisation/domain/models/journal_audit.dart';
import 'package:cotisation/domain/models/ligne_audit.dart';
import 'package:cotisation/domain/values/roles.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Le journal est un pur lecteur : on intercepte chaque statement d'écriture
/// de la connexion (pattern de partage_test.dart).
class _CompteurEcritures extends QueryInterceptor {
  int ecritures = 0;

  @override
  Future<int> runInsert(QueryExecutor e, String s, List<Object?> a) {
    ecritures++;
    return super.runInsert(e, s, a);
  }

  @override
  Future<int> runUpdate(QueryExecutor e, String s, List<Object?> a) {
    ecritures++;
    return super.runUpdate(e, s, a);
  }

  @override
  Future<int> runDelete(QueryExecutor e, String s, List<Object?> a) {
    ecritures++;
    return super.runDelete(e, s, a);
  }
}

/// Lecture du journal d'audit (6.3) : premier lecteur de journal_audits.
void main() {
  // Un test ouvre une deuxième AppDatabase (base comptée) sur sa propre
  // connexion mémoire : l'avertissement drift multi-databases est attendu.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late JournalAuditRepositoryImpl repo;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = JournalAuditRepositoryImpl(db);
  });
  tearDown(() => db.close());

  Future<int> utilisateur(String nom) => db
      .into(db.utilisateurs)
      .insert(
        UtilisateursCompanion.insert(
          nom: nom,
          role: RoleUtilisateur.operateur,
          dateCreation: DateTime(2026, 1, 1),
        ),
      );

  Future<void> tracer({
    required String objet,
    required int objetId,
    OperationAudit operation = OperationAudit.modification,
    required int auteur,
    required DateTime date,
    String? champ,
    String? valeurAvant,
    String? valeurApres,
  }) => db.journaliser(
    JournalAudit.tracer(
      objet: objet,
      objetId: objetId,
      operation: operation,
      champ: champ,
      valeurAvant: valeurAvant,
      valeurApres: valeurApres,
      auteur: auteur,
      date: date,
    ),
  );

  Future<int> personne(String nom) =>
      db.into(db.personnes).insert(PersonnesCompanion.insert(nom: nom));

  Future<int> famille(String nom) => db
      .into(db.familles)
      .insert(
        FamillesCompanion.insert(
          nom: nom,
          dateCreation: DateTime(2026, 1, 1),
          statut: StatutFamille.active,
        ),
      );

  Future<void> adherence({
    required int personneId,
    required int familleId,
    DateTime? fin,
  }) => db
      .into(db.adhesionFamilles)
      .insert(
        AdhesionFamillesCompanion.insert(
          personneId: personneId,
          familleId: familleId,
          debut: DateTime(2026, 1, 1),
          debutEffet: DateTime(2026, 1, 1),
          fin: Value(fin),
        ),
      );

  test('watch sans filtre : date décroissante, auteur nom joint', () async {
    final alice = await utilisateur('Alice');
    final bruno = await utilisateur('Bruno');
    await tracer(
      objet: 'Famille',
      objetId: 1,
      auteur: alice,
      date: DateTime(2026, 3, 1),
    );
    await tracer(
      objet: 'Personne',
      objetId: 2,
      auteur: bruno,
      date: DateTime(2026, 3, 5),
    );

    final lignes = await repo.watch(const JournalFiltre()).first;
    expect(lignes.map((l) => l.auteurNom), ['Bruno', 'Alice']);
    expect(lignes.map((l) => l.date), [
      DateTime(2026, 3, 5),
      DateTime(2026, 3, 1),
    ]);
  });

  test('auteur supprimé de la base : étiquette utilisateur supprimé, '
      'jamais l\'id brut', () async {
    final parti = await utilisateur('Rakoto');
    await db.delete(db.utilisateurs).go();
    await tracer(
      objet: 'Famille',
      objetId: 1,
      auteur: parti,
      date: DateTime(2026, 3, 1),
    );

    final lignes = await repo.watch(const JournalFiltre()).first;
    expect(lignes.single.auteurNom, AppTexts.utilisateurSupprime);
    expect(lignes.single.auteurNom, isNot(contains('$parti')));
  });

  test('filtre objet personne : uniquement les lignes Personne', () async {
    final u = await utilisateur('Alice');
    await tracer(
      objet: 'Famille',
      objetId: 1,
      auteur: u,
      date: DateTime(2026, 3, 1),
    );
    await tracer(
      objet: 'Personne',
      objetId: 2,
      auteur: u,
      date: DateTime(2026, 3, 2),
    );
    await tracer(
      objet: 'Session',
      objetId: 3,
      auteur: u,
      date: DateTime(2026, 3, 3),
    );

    final lignes = await repo
        .watch(const JournalFiltre(objet: ObjetAudit.personne))
        .first;
    expect(lignes, hasLength(1));
    expect(lignes.single.objet, 'Personne');
  });

  test('filtre objet autre : les objets inconnus sont des « autre »', () async {
    final u = await utilisateur('Alice');
    await tracer(
      objet: 'Famille',
      objetId: 1,
      auteur: u,
      date: DateTime(2026, 3, 1),
    );
    // 6.4 : « Ajustement » (régularisation) n'a pas de valeur dédiée dans
    // l'enum — il doit retomber sur « autre », comme tout nom inconnu.
    await tracer(
      objet: 'Ajustement',
      objetId: 2,
      auteur: u,
      date: DateTime(2026, 3, 2),
    );

    final lignes = await repo
        .watch(const JournalFiltre(objet: ObjetAudit.autre))
        .first;
    expect(lignes, hasLength(1));
    expect(lignes.single.objet, 'Ajustement');
  });

  test('filtre période : bornes incluses, hors bornes exclu', () async {
    final u = await utilisateur('Alice');
    final debut = DateTime(2026, 3, 1);
    final fin = DateTime(2026, 3, 31);
    await tracer(objet: 'Famille', objetId: 1, auteur: u, date: debut);
    await tracer(objet: 'Famille', objetId: 2, auteur: u, date: fin);
    await tracer(
      objet: 'Famille',
      objetId: 3,
      auteur: u,
      date: debut.subtract(const Duration(seconds: 1)),
    );
    await tracer(
      objet: 'Famille',
      objetId: 4,
      auteur: u,
      date: fin.add(const Duration(seconds: 1)),
    );

    final lignes = await repo.watch(JournalFiltre(periode: (debut, fin))).first;
    expect(lignes.map((l) => l.objetId), [2, 1]);
  });

  test('filtre famille : membres passés inclus, non-membre exclu, '
      'ligne Famille visible', () async {
    final u = await utilisateur('Alice');
    final f = await famille('Rakoto');
    final sorti = await personne('Sorti');
    final reste = await personne('Reste');
    final etranger = await personne('Etranger');
    await adherence(personneId: sorti, familleId: f, fin: DateTime(2026, 2, 1));
    await adherence(personneId: reste, familleId: f);
    await adherence(personneId: etranger, familleId: await famille('Autre'));

    await tracer(
      objet: 'Famille',
      objetId: f,
      auteur: u,
      date: DateTime(2026, 3, 4),
    );
    await tracer(
      objet: 'Personne',
      objetId: sorti,
      auteur: u,
      date: DateTime(2026, 3, 3),
    );
    await tracer(
      objet: 'Personne',
      objetId: reste,
      auteur: u,
      date: DateTime(2026, 3, 2),
    );
    await tracer(
      objet: 'Personne',
      objetId: etranger,
      auteur: u,
      date: DateTime(2026, 3, 1),
    );

    final lignes = await repo.watch(JournalFiltre(familleId: f)).first;
    expect(lignes.map((l) => l.objetId), [f, sorti, reste]);
  });

  test('filtres composés : objet + période + famille en ET', () async {
    final u = await utilisateur('Alice');
    final f = await famille('Rakoto');
    final membre = await personne('Membre');
    await adherence(personneId: membre, familleId: f);
    final debut = DateTime(2026, 3, 1);
    final fin = DateTime(2026, 3, 31);

    await tracer(
      objet: 'Personne',
      objetId: membre,
      auteur: u,
      date: DateTime(2026, 3, 15),
    );
    await tracer(
      objet: 'Famille',
      objetId: f,
      auteur: u,
      date: DateTime(2026, 3, 15),
    );
    await tracer(
      objet: 'Personne',
      objetId: membre,
      auteur: u,
      date: DateTime(2026, 4, 15),
    );

    final lignes = await repo
        .watch(
          JournalFiltre(
            objet: ObjetAudit.personne,
            periode: (debut, fin),
            familleId: f,
          ),
        )
        .first;
    expect(lignes, hasLength(1));
    expect(lignes.single.objetId, membre);
  });

  test(
    'resume : champ avec avant/après → "champ : avant → après" ; '
    'création sans champ → libellé seul ; jamais de valeur inventée',
    () async {
      final u = await utilisateur('Alice');
      await tracer(
        objet: 'Personne',
        objetId: 1,
        operation: OperationAudit.modification,
        auteur: u,
        date: DateTime(2026, 3, 1),
        champ: 'nom',
        valeurAvant: 'Rakoto',
        valeurApres: 'Rakotoarivelo',
      );
      await tracer(
        objet: 'Famille',
        objetId: 2,
        operation: OperationAudit.creation,
        auteur: u,
        date: DateTime(2026, 3, 2),
      );
      await tracer(
        objet: 'Famille',
        objetId: 3,
        operation: OperationAudit.modification,
        auteur: u,
        date: DateTime(2026, 3, 3),
        champ: 'nom',
        valeurAvant: 'Rakoto',
      );

      final lignes = await repo.watch(const JournalFiltre()).first;
      expect(lignes.map((l) => l.resume()), [
        'Modification',
        'Création',
        'nom : Rakoto → Rakotoarivelo',
      ]);
    },
  );

  test('watch : aucun INSERT, UPDATE ni DELETE en base', () async {
    // Base dédiée non partagée avec setUp : le compteur ne voit que la
    // lecture du watch.
    final compteur = _CompteurEcritures();
    final base = NativeDatabase.memory();
    final dbComptee = AppDatabase.forTesting(base.interceptWith(compteur));
    addTearDown(dbComptee.close);

    // Les écritures de préparation ne comptent pas : on remet le compteur à
    final alice = await dbComptee
        .into(dbComptee.utilisateurs)
        .insert(
          UtilisateursCompanion.insert(
            nom: 'Alice',
            role: RoleUtilisateur.operateur,
            dateCreation: DateTime(2026, 1, 1),
          ),
        );
    await dbComptee.journaliser(
      JournalAudit.tracer(
        objet: 'Famille',
        objetId: 1,
        operation: OperationAudit.creation,
        auteur: alice,
        date: DateTime(2026, 3, 1),
      ),
    );
    compteur.ecritures = 0;

    final repoCompte = JournalAuditRepositoryImpl(dbComptee);
    await repoCompte.watch(const JournalFiltre()).first;
    expect(compteur.ecritures, 0);
  });
}
