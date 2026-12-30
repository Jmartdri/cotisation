import 'dart:io';

import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/domain/models/obligation_mensuelle.dart' as dom;
import 'package:cotisation/domain/models/session_mois.dart' as dom;
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/statuts.dart';
// `isNull` de drift (SQL) masqué au profit du matcher de flutter_test.
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

/// 6.7 T1 — migration v5 → v6 (factures par personne) sur données réelles :
/// chaque facture est redécoupée en lignes (une par tête du mois, au tarif de
/// la facture, dernière ligne absorbante), l'histoire reste dans le camp où
/// elle a été facturée, et l'invariant sacré tient : par famille, Σ dû net et
/// Σ payé identiques avant = après, au centime.
void main() {
  late File fichier;

  /// Base v5 posée **par la voie normale** puis figée à cru en v5 (artefacts
  /// v6 retirés, vue `obligation_detail` d'avant, `PRAGMA user_version = 5`)
  /// — pattern `migration_v5_test.dart` : un fichier d'appareil réel, pas un
  /// DDL recopié qui divergerait du schéma vrai.
  Future<void> creerV5() async {
    final db = AppDatabase.forTesting(NativeDatabase(fichier));
    late int moisJuillet;
    late int moisAout;
    try {
      final sessionId = await db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              libelle: 'Session 2025-2026',
              dateDebut: DateTime(2025, 7, 1),
              dateFin: DateTime(2026, 6, 30),
              nbMois: 12,
              statut: StatutSession.active,
            ),
          );
      final baremeId = await db
          .into(db.baremes)
          .insert(
            BaremesCompanion.insert(
              sessionId: sessionId,
              montant: 10000,
              dateDebut: DateTime(2025, 7, 1),
            ),
          );
      moisJuillet = await db
          .into(db.sessionMois)
          .insert(
            SessionMoisCompanion.insert(
              sessionId: sessionId,
              sequence: 1,
              mois: MoisCalendaire.JUILLET,
              debut: DateTime(2025, 7, 1),
              fin: DateTime(2025, 7, 31),
              statut: StatutSessionMois.ouvert,
              ouvertLe: Value(DateTime(2025, 7, 2)),
            ),
          );
      moisAout = await db
          .into(db.sessionMois)
          .insert(
            SessionMoisCompanion.insert(
              sessionId: sessionId,
              sequence: 2,
              mois: MoisCalendaire.AOUT,
              debut: DateTime(2025, 8, 1),
              fin: DateTime(2025, 8, 31),
              statut: StatutSessionMois.ouvert,
              ouvertLe: Value(DateTime(2025, 8, 2)),
            ),
          );
      await db
          .into(db.sessionMois)
          .insert(
            SessionMoisCompanion.insert(
              sessionId: sessionId,
              sequence: 3,
              mois: MoisCalendaire.SEPTEMBRE,
              debut: DateTime(2025, 9, 1),
              fin: DateTime(2025, 9, 30),
              statut: StatutSessionMois.aVenir,
            ),
          );

      Future<int> personne(String nom) =>
          db.into(db.personnes).insert(PersonnesCompanion.insert(nom: nom));
      final p1 = await personne('Tete-Fidele');
      final p2 = await personne('Tete-Sortie-Aout');
      final p3 = await personne('Tete-Jamais-Compte');
      final p4 = await personne('Absorbee-1');
      final p5 = await personne('Absorbee-2');
      final p6 = await personne('Absorbee-3');
      final p7 = await personne('Tete-Annulee');
      final p8 = await personne('Tete-Reinscrite');
      final p9 = await personne('Tete-Ajustee');

      Future<int> famille(String nom) => db
          .into(db.familles)
          .insert(
            FamillesCompanion.insert(
              nom: nom,
              dateCreation: DateTime(2025, 7, 1),
              statut: StatutFamille.active,
            ),
          );
      final fA = await famille('Rakoto');
      final fB = await famille('Ranaivo');
      final fD = await famille('Anonyme');
      final fE = await famille('Absorbante');
      final fF = await famille('Annulee');
      final fG = await famille('Reinscrite');
      final fH = await famille('Ajustee');

      Future<void> membre(
        int p,
        int f,
        DateTime debutEffet, {
        DateTime? finEffet,
        MotifFinAdhesion? motifFin,
      }) => db
          .into(db.adhesionFamilles)
          .insert(
            AdhesionFamillesCompanion.insert(
              personneId: p,
              familleId: f,
              debut: debutEffet,
              debutEffet: debutEffet,
              fin: Value(finEffet),
              finEffet: Value(finEffet),
              motifFin: Value(motifFin),
            ),
          );
      // Rakoto : P1 sans fin ; P2 sortie **en août** sous la convention
      // ancienne — fin_effet = 1ᵉʳ du mois SUIVANT la sortie (01/09), lecture
      // exclusive. La translation devra la mettre à 01/08, lecture inclusive.
      await membre(p1, fA, DateTime(2025, 7, 1));
      await membre(
        p2,
        fA,
        DateTime(2025, 7, 1),
        finEffet: DateTime(2025, 9, 1),
        motifFin: MotifFinAdhesion.retrait,
      );
      // Ranaivo : règle 9 ancienne — entrée et sortie le même mois = « n'a
      // jamais compté » (fin_effet == debut_effet, période vide).
      await membre(
        p3,
        fB,
        DateTime(2025, 7, 1),
        finEffet: DateTime(2025, 7, 1),
        motifFin: MotifFinAdhesion.retrait,
      );
      // Absorbante : trois têtes, facture non divisible.
      await membre(p4, fE, DateTime(2025, 7, 1));
      await membre(p5, fE, DateTime(2025, 7, 1));
      await membre(p6, fE, DateTime(2025, 7, 1));
      await membre(p7, fF, DateTime(2025, 7, 1));
      await membre(p8, fG, DateTime(2025, 7, 1));
      await membre(p9, fH, DateTime(2025, 7, 1));
      // Anonyme : famille semée de main en main, aucune adhésion datée.

      Future<int> cotisation(
        int f, {
        StatutAdhesionCotisation statut = StatutAdhesionCotisation.active,
        DateTime? finEffet,
        DateTime? debutEffet,
      }) => db
          .into(db.adhesionCotisations)
          .insert(
            AdhesionCotisationsCompanion.insert(
              familleId: f,
              sessionId: sessionId,
              dateDebut: debutEffet ?? DateTime(2025, 7, 1),
              debutEffet: debutEffet ?? DateTime(2025, 7, 1),
              finEffet: Value(finEffet),
              statut: statut,
            ),
          );
      final acA = await cotisation(fA);
      final acD = await cotisation(fD);
      final acE = await cotisation(fE);
      final acF = await cotisation(fF);
      final acH = await cotisation(fH);
      // Reinscrite : résiliée à l'ancienne (fin_effet 01/09 = couvre août)
      // puis réinscrite avec effet août — CHEVAUCHEMENT sale réel : les deux
      // cotisations couvrent août et août porte DEUX factures non annulées.
      final acG1 = await cotisation(
        fG,
        statut: StatutAdhesionCotisation.venueATerme,
        finEffet: DateTime(2025, 9, 1),
      );
      final acG2 = await cotisation(fG, debutEffet: DateTime(2025, 8, 1));

      Future<int> obligation(
        int ac,
        int mois,
        int effectif,
        int du,
        int paye,
        StatutObligation statut,
      ) => db
          .into(db.obligationMensuelles)
          .insert(
            ObligationMensuellesCompanion.insert(
              adhesionCotisationId: ac,
              sessionMoisId: mois,
              baremeId: baremeId,
              effectif: effectif,
              montantDue: du,
              montantPaye: Value(paye),
              statut: statut,
            ),
          );
      await obligation(
        acA,
        moisJuillet,
        2,
        20000,
        20000,
        StatutObligation.solde,
      );
      await obligation(acA, moisAout, 2, 20000, 5000, StatutObligation.partiel);
      await obligation(
        acD,
        moisJuillet,
        1,
        10000,
        0,
        StatutObligation.enAttente,
      );
      await obligation(
        acE,
        moisJuillet,
        3,
        10000,
        0,
        StatutObligation.enAttente,
      );
      await obligation(acF, moisJuillet, 1, 10000, 0, StatutObligation.annulee);
      final acAjustee = await obligation(
        acH,
        moisJuillet,
        1,
        10000,
        0,
        StatutObligation.enAttente,
      );
      await obligation(acG1, moisAout, 1, 10000, 0, StatutObligation.enAttente);
      await obligation(acG2, moisAout, 1, 10000, 0, StatutObligation.enAttente);
      // Bascule (−3 000) : le dû net est 7 000, la ligne doit rester à 10 000.
      await db
          .into(db.ajustementsObligations)
          .insert(
            AjustementsObligationsCompanion.insert(
              obligationId: acAjustee,
              montant: 3000,
              motif: 'Bascule de trop-perçu',
              date: DateTime(2025, 7, 20),
              auteur: 1,
              statut: StatutEcriture.valide,
            ),
          );
    } finally {
      await db.close().timeout(const Duration(seconds: 5));
    }

    // Figeage à cru en v5.
    final base = sql.sqlite3.open(fichier.path);
    try {
      final aLaLigne =
          base
                  .select(
                    "SELECT COUNT(*) AS n FROM sqlite_master "
                    "WHERE name = 'obligation_lignes'",
                  )
                  .single['n']
              as int;
      if (aLaLigne > 0) {
        base.execute('DROP TABLE obligation_lignes');
        base.execute('DROP INDEX IF EXISTS ux_obligation_ligne_active');
      }
      base.execute('DROP VIEW obligation_detail');
      base.execute('''
        CREATE VIEW obligation_detail AS
        SELECT o.*,
               sm.debut AS mois_debut,
               ac.famille_id AS famille_id,
               COALESCE(a.total, 0) AS total_ajustements
        FROM obligation_mensuelles o
        JOIN session_mois sm ON sm.id = o.session_mois_id
        JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
        LEFT JOIN (
          SELECT obligation_id, SUM(montant) AS total
          FROM ajustements_obligations WHERE statut = 'valide'
          GROUP BY obligation_id
        ) a ON a.obligation_id = o.id
      ''');
      base.execute('PRAGMA user_version = 5');
    } finally {
      base.dispose();
    }
  }

  /// Σ dû net et Σ payé par famille (obligations non annulées), façon v5 :
  /// `montant_due − ajustements`. Ouverture/fermeture crues autour de la
  /// lecture (Windows verrouille le fichier sinon).
  Map<int, (int, int)> totauxAvant() {
    final base = sql.sqlite3.open(fichier.path);
    try {
      return {
        for (final r in base.select('''
          SELECT ac.famille_id AS fam,
                 SUM(o.montant_due - COALESCE((
                   SELECT SUM(montant) FROM ajustements_obligations a
                   WHERE a.obligation_id = o.id AND a.statut = 'valide'
                 ), 0)) AS du,
                 SUM(o.montant_paye) AS paye
          FROM obligation_mensuelles o
          JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
          WHERE o.statut <> 'annulee'
          GROUP BY ac.famille_id
        '''))
          r['fam'] as int: (r['du'] as int, r['paye'] as int),
      };
    } finally {
      base.dispose();
    }
  }

  /// Mêmes totaux façon v6 : `total_lignes − total_ajustements` lus de la vue.
  Future<Map<int, (int, int)>> totauxApres(AppDatabase db) async {
    final rows = await db.customSelect('''
      SELECT od.famille_id AS fam,
             SUM(od.total_lignes - od.total_ajustements) AS du,
             SUM(od.montant_paye) AS paye
      FROM obligation_detail od
      WHERE od.statut <> 'annulee'
      GROUP BY od.famille_id
    ''').get();
    return {
      for (final r in rows)
        r.read<int>('fam'): (r.read<int>('du'), r.read<int>('paye')),
    };
  }

  Future<int> famId(AppDatabase db, String nom) => db
      .select(db.familles)
      .get()
      .then((fs) => fs.firstWhere((f) => f.nom == nom).id);

  setUp(() async {
    fichier = File(
      '${Directory.systemTemp.path}\\mig_v6_'
      '${DateTime.now().microsecondsSinceEpoch}.db',
    );
    await creerV5();
  });

  tearDown(() {
    try {
      if (fichier.existsSync()) fichier.deleteSync();
    } on FileSystemException {
      // Windows peut garder l'anse un instant : le temp s'en débarrassera.
    }
  });

  test('v5 → v6 : split en lignes, invariant centime par famille (Σ dû net et '
      'Σ payé avant = après), dernière ligne absorbante, ligne anonyme '
      'journalisée, lignes annulées avec leur facture', () async {
    final avant = totauxAvant();
    final db = AppDatabase.forTesting(NativeDatabase(fichier));
    addTearDown(() => db.close().timeout(const Duration(seconds: 5)));

    final apres = await totauxApres(db);
    expect(apres, equals(avant), reason: 'invariant au centime par famille');
    // Filets explicites derrière le test d'égalité des cartes.
    expect(avant[await famId(db, 'Rakoto')], (40000, 25000));
    expect(apres[await famId(db, 'Rakoto')], (40000, 25000));
    expect(apres[await famId(db, 'Ajustee')], (7000, 0));
    expect(apres[await famId(db, 'Absorbante')], (10000, 0));
    expect(apres[await famId(db, 'Anonyme')], (10000, 0));
    expect(apres[await famId(db, 'Reinscrite')], (20000, 0));
    expect(
      apres.containsKey(await famId(db, 'Ranaivo')),
      isFalse,
      reason: 'aucune facture jamais émise pour une période jamais comptée',
    );

    final lignes = await db.select(db.obligationLignes).get();
    // Absorbante : 3 lignes dont une seule porte le reliquat (3 334).
    final absorbante = await db.customSelect(
      '''SELECT ol.montant AS montant FROM obligation_lignes ol
               JOIN obligation_mensuelles o ON o.id = ol.obligation_id
               JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
               JOIN familles f ON f.id = ac.famille_id
               WHERE f.nom = 'Absorbante' ''',
    ).get();
    expect(
      absorbante.map((r) => r.read<int>('montant')),
      unorderedEquals([3333, 3333, 3334]),
    );
    // Anonyme : tête introuvable ⇒ une ligne membre NULL = dû entier.
    final anonymes = lignes.where((l) => l.membreId == null).toList();
    expect(anonymes, hasLength(1));
    expect(anonymes.single.montant, 10000);
    // Facture annulée : sa ligne naît annulée, jamais active.
    final annulees = (await db.select(db.obligationMensuelles).get())
        .where((o) => o.statut == StatutObligation.annulee)
        .map((o) => o.id)
        .toSet();
    final lignesAnnulees = lignes
        .where((l) => annulees.contains(l.obligationId))
        .toList();
    expect(lignesAnnulees, hasLength(1));
    expect(lignesAnnulees.single.statut, StatutLigneObligation.annulee);
    // Lignes actives nommées au tarif plein : Rakoto ×4 (juillet + août),
    // Ajustée ×1, Reinscrite ×2 — Annulée exclue (annulee), Absorbante hors
    // tarif (3 333/3 334), Anonyme hors décompte (membre NULL).
    final activesNommees = lignes
        .where(
          (l) =>
              l.statut == StatutLigneObligation.active &&
              l.montant == 10000 &&
              l.membreId != null,
        )
        .toList();
    expect(activesNommees, hasLength(7));
    // Reinscrite : août garde SES DEUX factures et leurs deux lignes P8 —
    // l'histoire est préservée telle quelle, aucun dédoublonnage silencieux.
    final p8 = (await db.select(db.personnes).get())
        .firstWhere((p) => p.nom == 'Tete-Reinscrite')
        .id;
    final lignesP8 = lignes
        .where(
          (l) => l.membreId == p8 && l.statut == StatutLigneObligation.active,
        )
        .toList();
    expect(lignesP8, hasLength(2));
  });

  test('v5 → v6 : translation fin_effet — sortie août inclus (01/09 → 01/08) '
      'sur adhésions famille ET cotisation, période règle 9 marquée '
      'jamaisCompte sans aucune ligne, tetesDuMois inclusif', () async {
    final db = AppDatabase.forTesting(NativeDatabase(fichier));
    addTearDown(() => db.close().timeout(const Duration(seconds: 5)));

    final p2 = (await db.select(db.personnes).get())
        .firstWhere((p) => p.nom == 'Tete-Sortie-Aout')
        .id;
    final p3 = (await db.select(db.personnes).get())
        .firstWhere((p) => p.nom == 'Tete-Jamais-Compte')
        .id;
    final adhesions = await db.select(db.adhesionFamilles).get();
    final a2 = adhesions.firstWhere((a) => a.personneId == p2);
    final a3 = adhesions.firstWhere((a) => a.personneId == p3);
    expect(
      a2.finEffet,
      DateTime(2025, 8, 1),
      reason: 'le mois de la sortie compte : fin = 1ᵉʳ du mois de sortie',
    );
    expect(a3.motifFin, MotifFinAdhesion.jamaisCompte);
    expect(
      a3.finEffet,
      a3.debutEffet,
      reason: 'dates de l\'histoire, non traduites',
    );
    // La cotisation résiliée est traduite pareil (mêmes effectifs passés).
    final cotisations = await db.select(db.adhesionCotisations).get();
    final g1 = cotisations.firstWhere(
      (c) => c.statut == StatutAdhesionCotisation.venueATerme,
    );
    expect(g1.finEffet, DateTime(2025, 8, 1));

    final fA = await famId(db, 'Rakoto');
    final fB = await famId(db, 'Ranaivo');
    final fG = await famId(db, 'Reinscrite');
    expect(await db.tetesDuMois(fA, DateTime(2025, 7, 1)), hasLength(2));
    expect(
      await db.tetesDuMois(fA, DateTime(2025, 8, 1)),
      hasLength(2),
      reason: 'P2 compte encore en août (inclusif post-translation)',
    );
    expect(
      await db.tetesDuMois(fA, DateTime(2025, 9, 1)),
      hasLength(1),
      reason: 'P2 ne déborde pas en septembre',
    );
    expect(
      await db.tetesDuMois(fB, DateTime(2025, 7, 1)),
      isEmpty,
      reason: 'jamaisCompte ne génère aucune tête',
    );
    expect(await db.tetesDuMois(fG, DateTime(2025, 8, 1)), hasLength(1));

    // Aucune ligne ne provient d'une période jamaisCompte.
    final lignesP3 = await db
        .customSelect(
          'SELECT * FROM obligation_lignes WHERE membre_id = ?',
          variables: [Variable<int>(p3)],
        )
        .get();
    expect(lignesP3, isEmpty);
  });

  test('v6 : réouverture sur base migrée — idempotence (user_version 6, mêmes '
      'lignes, rien de bis)', () async {
    final db1 = AppDatabase.forTesting(NativeDatabase(fichier));
    final premieres = await db1.select(db1.obligationLignes).get();
    expect(premieres, isNotEmpty);
    await db1.close().timeout(const Duration(seconds: 5));

    final db2 = AppDatabase.forTesting(NativeDatabase(fichier));
    addTearDown(() => db2.close().timeout(const Duration(seconds: 5)));
    final version = await db2.customSelect('PRAGMA user_version').getSingle();
    expect(version.read<int>('user_version'), 6);
    final secondes = await db2.select(db2.obligationLignes).get();
    expect(
      secondes.map((l) => (l.id, l.obligationId, l.membreId, l.montant)),
      equals(
        premieres.map((l) => (l.id, l.obligationId, l.membreId, l.montant)),
      ),
    );
  });

  test(
    'v6 : lignes sous garde — montant immuable (D28), DELETE interdit (D19), '
    'statut seul vivant, index unique partiel actif par (facture, membre), '
    'anonymes multiples permises',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase(fichier));
      addTearDown(() => db.close().timeout(const Duration(seconds: 5)));
      final ligne = (await db.select(db.obligationLignes).get()).firstWhere(
        (l) => l.membreId != null && l.statut == StatutLigneObligation.active,
      );

      await expectLater(
        db.customStatement(
          'UPDATE obligation_lignes SET montant = montant + 1 WHERE id = ?',
          [ligne.id],
        ),
        throwsA(isA<sql.SqliteException>()),
      );
      await expectLater(
        db.customStatement('DELETE FROM obligation_lignes WHERE id = ?', [
          ligne.id,
        ]),
        throwsA(isA<sql.SqliteException>()),
      );
      // Deuxième ligne ACTIVE pour la même (facture, membre) : refusée.
      await expectLater(
        db.customStatement(
          'INSERT INTO obligation_lignes (obligation_id, membre_id, montant, '
          "statut, cree) VALUES (?, ?, 1, 'active', 0)",
          [ligne.obligationId, ligne.membreId],
        ),
        throwsA(isA<sql.SqliteException>()),
        reason: 'index unique partiel actif (facture, membre)',
      );
      // Le statut (annulation, réactivation) reste la seule évolution permise.
      await db.customStatement(
        "UPDATE obligation_lignes SET statut = 'annulee' WHERE id = ?",
        [ligne.id],
      );
      // Anonymes (membre NULL) : hors index, plusieurs admises par facture.
      await db.customStatement(
        'INSERT INTO obligation_lignes (obligation_id, membre_id, montant, '
        "statut, cree) VALUES (?, NULL, 1, 'active', 0)",
        [ligne.obligationId],
      );
      await db.customStatement(
        'INSERT INTO obligation_lignes (obligation_id, membre_id, montant, '
        "statut, cree) VALUES (?, NULL, 1, 'active', 0)",
        [ligne.obligationId],
      );
    },
  );

  test(
    'v6 : sommeLignesActives ne compte que les actives ; obligation_detail '
    'rend total_lignes, du_net (lignes − ajustements) et famille_id',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase(fichier));
      addTearDown(() => db.close().timeout(const Duration(seconds: 5)));
      final obligations = await db.select(db.obligationMensuelles).get();

      final soldee = obligations.firstWhere(
        (o) => o.statut == StatutObligation.solde,
      );
      expect(await db.sommeLignesActives(soldee.id), 20000);
      final annulee = obligations.firstWhere(
        (o) => o.statut == StatutObligation.annulee,
      );
      expect(
        await db.sommeLignesActives(annulee.id),
        0,
        reason: 'ses lignes sont nées annulées',
      );
      final fH = await famId(db, 'Ajustee');
      final vue = await db
          .customSelect(
            'SELECT total_lignes, du_net, total_ajustements, famille_id '
            'FROM obligation_detail WHERE famille_id = ?',
            variables: [Variable<int>(fH)],
          )
          .getSingle();
      expect(vue.read<int>('total_lignes'), 10000);
      expect(vue.read<int>('total_ajustements'), 3000);
      expect(vue.read<int>('du_net'), 7000);
      expect(vue.read<int>('famille_id'), await famId(db, 'Ajustee'));
    },
  );

  test(
    'v6 : ouverture du mois crée la facture ET une ligne par tête du mois '
    '(jamais pour une tête absente), la ligne suit le tarif de la facture',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase(fichier));
      addTearDown(() => db.close().timeout(const Duration(seconds: 5)));
      final moisSeptRow = (await db.select(db.sessionMois).get()).firstWhere(
        (m) => m.sequence == 3,
      );
      final fA = await famId(db, 'Rakoto');
      final acA = (await db.select(db.adhesionCotisations).get()).firstWhere(
        (a) => a.familleId == fA && a.statut == StatutAdhesionCotisation.active,
      );
      final p1 = (await db.select(db.personnes).get())
          .firstWhere((p) => p.nom == 'Tete-Fidele')
          .id;

      await FamilleRepositoryImpl(db).ouvrirMois(
        mois: dom.SessionMois(
          id: moisSeptRow.id,
          sessionId: moisSeptRow.sessionId,
          sequence: moisSeptRow.sequence,
          mois: moisSeptRow.mois,
          debut: moisSeptRow.debut,
          fin: moisSeptRow.fin,
          statut: moisSeptRow.statut,
        ),
        obligations: [
          dom.ObligationMensuelle.facturer(
            adhesionCotisationId: acA.id,
            sessionMoisId: moisSeptRow.id,
            baremeId: (await db.select(db.baremes).getSingle()).id,
            effectif: 1,
            montantBareme: Montant.derive(10000),
          ),
        ],
        ouvertLe: DateTime(2025, 9, 1),
      );

      final creee = (await db.select(db.obligationMensuelles).get()).firstWhere(
        (o) => o.sessionMoisId == moisSeptRow.id,
      );
      final lignes = (await db.select(db.obligationLignes).get())
          .where((l) => l.obligationId == creee.id)
          .toList();
      // Septembre : seule P1 est tête (P2 sortie fin août inclus).
      expect(lignes, hasLength(1));
      expect(lignes.single.membreId, p1);
      expect(lignes.single.montant, 10000);
      expect(lignes.single.statut, StatutLigneObligation.active);
    },
  );
}
