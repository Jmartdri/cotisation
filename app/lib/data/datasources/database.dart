import 'dart:developer' as developer;

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../domain/models/journal_audit.dart';
import '../../domain/models/obligation_mensuelle.dart';
import '../../domain/values/date_effects.dart';
import '../../domain/values/mois_calendaire.dart';
import '../../domain/values/montant.dart';
import '../../domain/values/motifs.dart';
import '../../domain/values/roles.dart';
import '../../domain/values/statuts.dart';
import 'converters.dart';

part 'database.g.dart';

/// Dates stockÃ©es en minuit local ; les dates d'effet sont toujours des 1ers
/// de mois (invariants garantis par le domaine avant Ã©criture).

mixin _AutoInc on Table {
  IntColumn get id => integer().autoIncrement()();
}

@DataClassName('SessionRow')
class Sessions extends Table with _AutoInc {
  TextColumn get libelle => text()();
  DateTimeColumn get dateDebut => dateTime()();
  DateTimeColumn get dateFin => dateTime()();
  IntColumn get nbMois => integer()();
  TextColumn get statut => text().map(const StatutSessionConverter())();
}

@DataClassName('BaremeRow')
class Baremes extends Table with _AutoInc {
  IntColumn get sessionId =>
      integer().references(Sessions, #id, onDelete: KeyAction.restrict)();
  IntColumn get montant => integer()();
  DateTimeColumn get dateDebut => dateTime()();
  DateTimeColumn get dateFin => dateTime().nullable()();
  BoolColumn get actif => boolean().withDefault(const Constant(true))();
}

@DataClassName('SessionMoisRow')
class SessionMois extends Table with _AutoInc {
  IntColumn get sessionId =>
      integer().references(Sessions, #id, onDelete: KeyAction.restrict)();
  IntColumn get sequence => integer()();
  TextColumn get mois => text().map(const MoisCalendaireConverter())();
  DateTimeColumn get debut => dateTime()();
  DateTimeColumn get fin => dateTime()();
  TextColumn get statut => text().map(const StatutSessionMoisConverter())();
  DateTimeColumn get ouvertLe => dateTime().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {sessionId, sequence},
  ];
}

@DataClassName('PersonneRow')
class Personnes extends Table with _AutoInc {
  TextColumn get nom => text()();
  TextColumn get prenom => text().nullable()();

  /// 6.4 (S24) : coordonnées libres (téléphone, adresse…) ; `NULL` = non
  /// renseignées — les lignes d'avant la v5 le sont toutes.
  TextColumn get coordonnees => text().nullable()();
}

@DataClassName('FamilleRow')
class Familles extends Table with _AutoInc {
  TextColumn get nom => text()();
  DateTimeColumn get dateCreation => dateTime()();
  TextColumn get statut => text().map(const StatutFamilleConverter())();
}

@DataClassName('AdhesionFamilleRow')
class AdhesionFamilles extends Table with _AutoInc {
  IntColumn get personneId =>
      integer().references(Personnes, #id, onDelete: KeyAction.restrict)();
  IntColumn get familleId =>
      integer().references(Familles, #id, onDelete: KeyAction.restrict)();
  DateTimeColumn get debut => dateTime()();
  DateTimeColumn get debutEffet => dateTime()();
  DateTimeColumn get fin => dateTime().nullable()();
  DateTimeColumn get finEffet => dateTime().nullable()();
  TextColumn get motifFin =>
      text().map(const MotifFinAdhesionConverter()).nullable()();
}

@DataClassName('AdhesionCotisationRow')
class AdhesionCotisations extends Table with _AutoInc {
  IntColumn get familleId =>
      integer().references(Familles, #id, onDelete: KeyAction.restrict)();
  IntColumn get sessionId =>
      integer().references(Sessions, #id, onDelete: KeyAction.restrict)();
  DateTimeColumn get dateDebut => dateTime()();
  DateTimeColumn get debutEffet => dateTime()();
  DateTimeColumn get dateFin => dateTime().nullable()();
  DateTimeColumn get finEffet => dateTime().nullable()();
  TextColumn get statut =>
      text().map(const StatutAdhesionCotisationConverter())();
}

@DataClassName('ObligationMensuelleRow')
class ObligationMensuelles extends Table with _AutoInc {
  IntColumn get adhesionCotisationId => integer().references(
    AdhesionCotisations,
    #id,
    onDelete: KeyAction.restrict,
  )();
  IntColumn get sessionMoisId =>
      integer().references(SessionMois, #id, onDelete: KeyAction.restrict)();
  IntColumn get baremeId =>
      integer().references(Baremes, #id, onDelete: KeyAction.restrict)();
  IntColumn get effectif => integer()();
  IntColumn get montantDue => integer()();
  IntColumn get montantPaye => integer().withDefault(const Constant(0))();
  TextColumn get statut => text().map(const StatutObligationConverter())();
}

/// 6.7 T1 : ligne de facture par personne (« une facture = une famille pour
/// un mois, une ligne = une personne membre ce mois-là »). `membre_id` NULL
/// = tête non identifiée (historique anonyme), jamais une personne réelle.
/// Seul `statut` évolue (annulation avec la facture, réactivation d'un mois
/// repris) ; montant et rattachements sont immuables (D28), DELETE interdit
/// (D19). L'unicité (facture, membre) ne vaut que parmi les lignes `active`.
@DataClassName('ObligationLigneRow')
class ObligationLignes extends Table with _AutoInc {
  IntColumn get obligationId => integer().references(
    ObligationMensuelles,
    #id,
    onDelete: KeyAction.restrict,
  )();
  IntColumn get membreId => integer().nullable().references(
    Personnes,
    #id,
    onDelete: KeyAction.restrict,
  )();
  IntColumn get montant => integer()();
  TextColumn get statut => text().map(const StatutLigneObligationConverter())();

  /// Mois que la ligne représente (l'ouverture l'ignore, la migration
  /// l'affecte au 1ᵉʳ du mois facturé — date de naissance de la ligne).
  DateTimeColumn get cree => dateTime()();
}

@DataClassName('AjustementObligationRow')
class AjustementsObligations extends Table with _AutoInc {
  IntColumn get obligationId => integer().references(
    ObligationMensuelles,
    #id,
    onDelete: KeyAction.restrict,
  )();
  IntColumn get montant => integer()();
  TextColumn get motif => text()();
  DateTimeColumn get date => dateTime()();
  IntColumn get auteur => integer()();
  IntColumn get decaissementId => integer().nullable().references(
    Decaissements,
    #id,
    onDelete: KeyAction.restrict,
  )();
  TextColumn get statut => text().map(const StatutEcritureConverter())();
}

@DataClassName('UtilisateurRow')
class Utilisateurs extends Table with _AutoInc {
  TextColumn get nom => text()();
  TextColumn get role => text().map(const RoleUtilisateurConverter())();

  /// Enveloppe PBKDF2 (sel inclus) — jamais le PIN. `NULL` = PIN non posé
  /// (compte gestionnaire seedé en migration, avant l'écran S27 de 6.3).
  TextColumn get pinStock => text().nullable()();
  DateTimeColumn get dateCreation => dateTime()();
}

@DataClassName('VersementRow')
class Versements extends Table with _AutoInc {
  IntColumn get familleId =>
      integer().references(Familles, #id, onDelete: KeyAction.restrict)();
  IntColumn get payeurPersonneId =>
      integer().references(Personnes, #id, onDelete: KeyAction.restrict)();
  IntColumn get montant => integer()();
  DateTimeColumn get date => dateTime()();
  TextColumn get transactionRef => text().nullable()();

  /// 5.2 : l'auteur est un utilisateur réel — plus jamais d'entier libre.
  IntColumn get encaissePar =>
      integer().references(Utilisateurs, #id, onDelete: KeyAction.restrict)();
  TextColumn get statut => text().map(const StatutEcritureConverter())();

  /// C1 provisoire (a) : nouvelle Ã©criture â†’ ancienne qu'elle remplace.
  IntColumn get remplaceId =>
      integer().nullable().references(Versements, #id)();
}

@DataClassName('DecaissementRow')
class Decaissements extends Table with _AutoInc {
  IntColumn get sessionId =>
      integer().references(Sessions, #id, onDelete: KeyAction.restrict)();
  IntColumn get familleId =>
      integer().references(Familles, #id, onDelete: KeyAction.restrict)();
  IntColumn get montant => integer()();
  TextColumn get motif => text().map(const MotifDecaissementConverter())();
  DateTimeColumn get date => dateTime()();

  /// 5.2 : idem `encaisse_par` — auteur réel de la sortie.
  IntColumn get traitePar =>
      integer().references(Utilisateurs, #id, onDelete: KeyAction.restrict)();
  TextColumn get statut => text().map(const StatutEcritureConverter())();

  /// Note libre d'information (S18) — ne porte jamais de montant.
  TextColumn get note => text().nullable()();

  /// C1 provisoire (a), idem Versement.
  IntColumn get remplaceId =>
      integer().nullable().references(Decaissements, #id)();
}

@DataClassName('DecaissementBeneficiaireRow')
class DecaissementBeneficiaires extends Table {
  IntColumn get decaissementId =>
      integer().references(Decaissements, #id, onDelete: KeyAction.restrict)();
  IntColumn get personneId =>
      integer().references(Personnes, #id, onDelete: KeyAction.restrict)();

  @override
  Set<Column> get primaryKey => {decaissementId, personneId};
}

@DataClassName('ImputationRow')
class Imputations extends Table with _AutoInc {
  IntColumn get versementId =>
      integer().references(Versements, #id, onDelete: KeyAction.restrict)();
  IntColumn get obligationId => integer().references(
    ObligationMensuelles,
    #id,
    onDelete: KeyAction.restrict,
  )();
  IntColumn get montant => integer()();
  IntColumn get seqFifo => integer()();
  DateTimeColumn get date => dateTime()();
  TextColumn get statut => text().map(const StatutImputationConverter())();
}

@DataClassName('JournalAuditRow')
class JournalAudits extends Table with _AutoInc {
  TextColumn get objet => text()();
  IntColumn get objetId => integer()();
  TextColumn get operation => text()();
  TextColumn get champ => text().nullable()();
  TextColumn get valeurAvant => text().nullable()();
  TextColumn get valeurApres => text().nullable()();
  IntColumn get auteur => integer()();
  DateTimeColumn get date => dateTime()();
  TextColumn get motif => text().nullable()();
}

@DriftDatabase(
  tables: [
    Sessions,
    Baremes,
    SessionMois,
    Personnes,
    Familles,
    AdhesionFamilles,
    AdhesionCotisations,
    ObligationMensuelles,
    ObligationLignes,
    AjustementsObligations,
    Utilisateurs,
    Versements,
    Decaissements,
    DecaissementBeneficiaires,
    Imputations,
    JournalAudits,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(driftDatabase(name: 'cotisation'));

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 6;

  /// Garde D19 sur les adhésions, conditionnelle depuis la decoche S23 : une
  /// adhésion `planifiee` (choix en brouillon) est effaçable, le reste non.
  /// Définition UNIQUE, partagée onCreate/onUpgrade : la divergence des deux
  /// définitions est précisément le bug corrigé en v5.
  static const _sqlTriggerAdhesionPasDeDelete = '''
    CREATE TRIGGER trg_adhesion_cotisations_pas_de_delete
    BEFORE DELETE ON adhesion_cotisations
    FOR EACH ROW
    WHEN OLD.statut <> 'planifiee'
    BEGIN
      SELECT RAISE(ABORT, 'suppression physique interdite (D19)');
    END
  ''';

  /// Vue détail d'obligation (README §2, D34) : dû net calculé, jamais stocké.
  /// 6.7 : la source du dû devient Σ lignes actives (`total_lignes`).
  /// Une facture migrée ou ouverte a toujours des lignes ; le repli sur le
  /// dû figé ne vise que les données sans ligne (filets de test, écritures
  /// antérieures) — jamais une facture annulée, dont la sous-requête rend 0
  /// et non NULL (`CASE`, sinon le repli la remettrait à son dû entier).
  /// Définition UNIQUE, partagée onCreate/onUpgrade (leçon v5).
  static const _sqlVueObligationDetail = '''
    CREATE VIEW obligation_detail AS
    SELECT o.*,
           sm.debut AS mois_debut,
           ac.famille_id AS famille_id,
           COALESCE(a.total, 0) AS total_ajustements,
           COALESCE(l.total, o.montant_due) AS total_lignes,
           COALESCE(l.total, o.montant_due) - COALESCE(a.total, 0) AS du_net
    FROM obligation_mensuelles o
    JOIN session_mois sm ON sm.id = o.session_mois_id
    JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
    LEFT JOIN (
      SELECT obligation_id, SUM(montant) AS total
      FROM ajustements_obligations WHERE statut = 'valide'
      GROUP BY obligation_id
    ) a ON a.obligation_id = o.id
    LEFT JOIN (
      SELECT obligation_id,
             SUM(CASE WHEN statut = 'active' THEN montant ELSE 0 END) AS total
      FROM obligation_lignes
      GROUP BY obligation_id
    ) l ON l.obligation_id = o.id
  ''';

  /// Une seule ligne ACTIVE par (facture, personne) — les annulées restent
  /// consultables, les anonymes (membre NULL) sont hors index (plan T1).
  static const _sqlIndexObligationLigneActive = '''
    CREATE UNIQUE INDEX ux_obligation_ligne_active
    ON obligation_lignes (obligation_id, membre_id)
    WHERE statut = 'active' AND membre_id IS NOT NULL
  ''';

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _seedGestionnaireService();
      await _createSoldeFamilleView();
      await _createIndexes();
      await _createTriggers();
    },
    // SQLite n'applique les FK que si la connexion le demande (défaut : off,
    // y compris sur NativeDatabase.memory()). Sans ceci, les references() du
    // schéma sont décoratives (5.2, DoD FK).
    beforeOpen: (details) => customStatement('PRAGMA foreign_keys = ON'),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        // v2 : le brouillon devient supprimable → gardes de suppression
        // conditionnelles pour sessions et barèmes (D19 reste sinon).
        await customStatement(
          'DROP TRIGGER IF EXISTS trg_sessions_pas_de_delete',
        );
        await customStatement(
          'DROP TRIGGER IF EXISTS trg_baremes_pas_de_delete',
        );
        await _createDraftDeleteGuards();
      }
      if (from < 3) {
        // v3 : note libre sur les sorties de caisse (S18, tâche 4.2).
        await customStatement('ALTER TABLE decaissements ADD COLUMN note TEXT');
      }
      if (from < 4) {
        // v4 (5.2) : identité opérateur. Table `utilisateurs` + compte
        // gestionnaire sans PIN, puis refonte de versements/decaissements —
        // SQLite ne sait pas ajouter une FK, il faut recréer la table.
        await customStatement('PRAGMA defer_foreign_keys = ON');
        await m.createTable(utilisateurs);
        await _seedGestionnaireService();
        await _refondreTableAuteur(
          table: 'versements',
          colonnes:
              'id, famille_id, payeur_personne_id, montant, date, '
              'transaction_ref, encaisse_par, statut, remplace_id',
          ddl: '''
            CREATE TABLE versements_neuf (
              id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
              famille_id INTEGER NOT NULL REFERENCES familles (id)
                ON DELETE RESTRICT,
              payeur_personne_id INTEGER NOT NULL REFERENCES personnes (id)
                ON DELETE RESTRICT,
              montant INTEGER NOT NULL,
              date INTEGER NOT NULL,
              transaction_ref TEXT,
              encaisse_par INTEGER NOT NULL REFERENCES utilisateurs (id)
                ON DELETE RESTRICT,
              statut TEXT NOT NULL,
              remplace_id INTEGER REFERENCES versements (id)
            )
          ''',
        );
        await _refondreTableAuteur(
          table: 'decaissements',
          colonnes:
              'id, session_id, famille_id, montant, motif, date, traite_par, '
              'statut, note, remplace_id',
          ddl: '''
            CREATE TABLE decaissements_neuf (
              id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
              session_id INTEGER NOT NULL REFERENCES sessions (id)
                ON DELETE RESTRICT,
              famille_id INTEGER NOT NULL REFERENCES familles (id)
                ON DELETE RESTRICT,
              montant INTEGER NOT NULL,
              motif TEXT NOT NULL,
              date INTEGER NOT NULL,
              traite_par INTEGER NOT NULL REFERENCES utilisateurs (id)
                ON DELETE RESTRICT,
              statut TEXT NOT NULL,
              note TEXT,
              remplace_id INTEGER REFERENCES decaissements (id)
            )
          ''',
        );
        // Les gardes D28/D19 de ces deux tables sont mortes avec elles.
        await _recreeGardesEcrituresCaisse();
      }
      if (from < 5) {
        // v5 (6.4, S24) : coordonnées des personnes. SQLite sait ajouter une
        // colonne nullable sans recopier la table — les lignes existantes la
        // reçoivent à NULL, aucune vue/index/trigger ne nomme `personnes`.
        await customStatement(
          'ALTER TABLE personnes ADD COLUMN coordonnees TEXT',
        );
        // Un appareil v4 porte l'ANCIEN trigger d'adhesion inconditionnel :
        // sans cette recréation, la decoche S23 (delete « planifiee »)
        // échouerait sur l'appareil malgré le code v5. Même définition qu'en
        // onCreate — d'où la constante partagée.
        await customStatement(
          'DROP TRIGGER IF EXISTS trg_adhesion_cotisations_pas_de_delete',
        );
        await customStatement(_sqlTriggerAdhesionPasDeDelete);
      }
      if (from < 6) {
        // v6 (6.7 T1) : factures par personne. Ordre imposé (plan) : créer la
        // table et ses gardes, LIRE les têtes sous la convention ancienne,
        // splitter, PUIS traduire les fin_effet — jamais l'inverse. Drift
        // enrobe onUpgrade d'une transaction : tout ou rien.
        // Existence guards : les filets partiels des tests v3/v4 (DDL écrit à
        // la main, tables anciennes absentes) montent jusqu'ici — une étape
        // sans sa table d'appui se saute, la production est toujours complète.
        if (!await _tableExiste('obligation_lignes')) {
          await m.createTable(obligationLignes);
          await customStatement(_sqlIndexObligationLigneActive);
          await _creerGardesLignes();
        }
        if (await _tableExiste('obligation_mensuelles')) {
          await _migreeFacturesEnLignes();
          await customStatement('DROP VIEW IF EXISTS obligation_detail');
          await customStatement(_sqlVueObligationDetail);
        }
        await _traduireFinEffetInclusif();
      }
    },
  );

  /// Gardes des lignes de facture (D28/D19) — mêmes formes que le régime
  /// général, définitions utilisées par onCreate ET la migration v6.
  Future<void> _creerGardesLignes() async {
    for (final column in ['montant', 'membre_id', 'obligation_id']) {
      await customStatement('''
        CREATE TRIGGER trg_obligation_lignes_${column}_immuable
        BEFORE UPDATE OF $column ON obligation_lignes
        FOR EACH ROW
        WHEN NEW.$column IS NOT OLD.$column
        BEGIN
          SELECT RAISE(ABORT, 'ligne immuable (D28/D31) : obligation_lignes.$column');
        END
      ''');
    }
    await customStatement('''
      CREATE TRIGGER trg_obligation_lignes_pas_de_delete
      BEFORE DELETE ON obligation_lignes
      BEGIN
        SELECT RAISE(ABORT, 'suppression physique interdite (D19)');
      END
    ''');
  }

  /// Migration v6, étape 3 du plan : redécouper chaque facture en lignes.
  /// Les têtes sont lues **avant toute translation**, sous la convention
  /// ancienne (fin_effet exclusive) ; n têtes ⇒ n lignes égales au tarif de
  /// la facture, la dernière absorbante ; 0 tête ⇒ une ligne anonyme
  /// (journalisée) ; facture annulée ⇒ lignes annulées. Σ lignes = dû exact :
  /// l'invariant centime par famille est garanti par construction.
  Future<void> _migreeFacturesEnLignes() async {
    final tetes = await customSelect(
      '''SELECT famille_id, personne_id, debut_effet, fin_effet
         FROM adhesion_familles ORDER BY id''',
    ).get();
    final factures = await customSelect(
      '''SELECT o.id, ac.famille_id, sm.debut AS mois, o.montant_due, o.statut
         FROM obligation_mensuelles o
         JOIN session_mois sm ON sm.id = o.session_mois_id
         JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
         ORDER BY o.id''',
    ).get();
    var anonymes = 0;
    for (final facture in factures) {
      final familleId = facture.read<int>('famille_id');
      final mois = facture.read<DateTime>('mois');
      final du = facture.read<int>('montant_due');
      final annulee = facture.read<String>('statut') == 'annulee';
      final statutLigne = annulee
          ? StatutLigneObligation.annulee.name
          : StatutLigneObligation.active.name;
      // Convention ANCIENNE : début inclus, fin exclusive. Une période vide
      // règle 9 (fin == début) ne couvre rien ici — aucune ligne, et
      // l'étape de traduction la marquera « jamais compté » juste après.
      final teteDuMois = [
        for (final t in tetes)
          if (t.read<int>('famille_id') == familleId &&
              !t.read<DateTime>('debut_effet').isAfter(mois) &&
              (t.read<DateTime?>('fin_effet') == null ||
                  t.read<DateTime>('fin_effet').isAfter(mois)))
            t.read<int>('personne_id'),
      ];
      if (teteDuMois.isEmpty) {
        anonymes++;
        await customStatement(
          'INSERT INTO obligation_lignes (obligation_id, membre_id, montant, '
          'statut, cree) VALUES (?, NULL, ?, ?, ?)',
          [
            facture.read<int>('id'),
            du,
            statutLigne,
            // Drift stocke ses dates en secondes : une écriture brute doit
            // suivre le même format pour être relue comme un DateTime.
            mois.millisecondsSinceEpoch ~/ 1000,
          ],
        );
        continue;
      }
      final part = du ~/ teteDuMois.length;
      for (var i = 0; i < teteDuMois.length; i++) {
        final montant = i == teteDuMois.length - 1
            ? du - part * (teteDuMois.length - 1)
            : part;
        await customStatement(
          'INSERT INTO obligation_lignes (obligation_id, membre_id, montant, '
          'statut, cree) VALUES (?, ?, ?, ?, ?)',
          [
            facture.read<int>('id'),
            teteDuMois[i],
            montant,
            statutLigne,
            // Drift stocke ses dates en secondes : une écriture brute doit
            // suivre le même format pour être relue comme un DateTime.
            mois.millisecondsSinceEpoch ~/ 1000,
          ],
        );
      }
    }
    if (anonymes > 0) {
      developer.log(
        'migration v6 : $anonymes facture(s) sans tête identifiable → '
        'ligne anonyme',
        name: 'cotisation.migration.v6',
      );
    }
  }

  /// Migration v6, étape 2 : translation des `fin_effet` vers la convention
  /// inclusive (fin = 1ᵉʳ du mois de sortie). Adhésions famille non vides :
  /// décalage d'un mois en arrière ; périodes vides règle 9 : marqueur
  /// « jamais compté », dates laissées telles quelles. Cotisations : même
  /// translation ; une cotisation vide ne doit couvrir aucun mois sous la
  /// convention inclusive, sa fin est donc placée au mois précédent le début
  /// (aucune marque possible faute de colonne motif). Par table : les filets
  /// v3 des tests de migration n'ont pas les deux tables.
  Future<void> _traduireFinEffetInclusif() async {
    if (await _tableExiste('adhesion_familles')) {
      await _traduireFinEffetTable('adhesion_familles', avecMarque: true);
    }
    if (await _tableExiste('adhesion_cotisations')) {
      await _traduireFinEffetTable('adhesion_cotisations');
    }
  }

  Future<bool> _tableExiste(String nom) async {
    final rows = await customSelect(
      "SELECT COUNT(*) AS n FROM sqlite_master "
      "WHERE type IN ('table', 'view') AND name = ?",
      variables: [Variable<String>(nom)],
    ).get();
    return rows.single.read<int>('n') > 0;
  }

  Future<void> _traduireFinEffetTable(
    String table, {
    bool avecMarque = false,
  }) async {
    final lignes = await customSelect(
      'SELECT id, debut_effet, fin_effet FROM $table '
      'WHERE fin_effet IS NOT NULL',
    ).get();
    for (final a in lignes) {
      final debut = a.read<DateTime>('debut_effet');
      final fin = a.read<DateTime>('fin_effet');
      final vide = fin.isAtSameMomentAs(debut);
      // Cotisation vide : sentinelle « ne couvre aucun mois » = fin au mois
      // précédent le début (aucune colonne motif pour la marque).
      final source = vide && !avecMarque
          ? debut.subtract(const Duration(days: 1))
          : fin;
      if (vide && avecMarque) {
        await customStatement('UPDATE $table SET motif_fin = ? WHERE id = ?', [
          MotifFinAdhesion.jamaisCompte.name,
          a.read<int>('id'),
        ]);
        continue;
      }
      await customStatement('UPDATE $table SET fin_effet = ? WHERE id = ?', [
        premierDuMois(
              source.subtract(const Duration(days: 1)),
            ).millisecondsSinceEpoch ~/
            1000,
        a.read<int>('id'),
      ]);
    }
  }

  /// Compte gestionnaire du service (5.2, arbitré 20/12) : sans PIN tant que
  /// l'écran S27 (6.3) ne permet pas d'en poser un ; il porte les écritures
  /// historiques et futures jusqu'à l'arrivée des vrais comptes.
  Future<void> _seedGestionnaireService() async {
    final dejaLa = await (select(utilisateurs)..limit(1)).getSingleOrNull();
    if (dejaLa != null) return;
    await into(utilisateurs).insert(
      UtilisateursCompanion.insert(
        nom: 'Opérateur',
        role: RoleUtilisateur.gestionnaire,
        dateCreation: DateTime.now(),
      ),
    );
  }

  /// Copie la table telle quelle dans une version portant la FK auteur, puis
  /// l'échange contre l'originale (les vues la nommant la retrouvent).
  Future<void> _refondreTableAuteur({
    required String table,
    required String colonnes,
    required String ddl,
  }) async {
    final neuve = '${table}_neuf';
    await customStatement(ddl);
    await customStatement(
      'INSERT INTO $neuve ($colonnes) SELECT $colonnes FROM $table',
    );
    await customStatement('DROP TABLE $table');
    await customStatement('ALTER TABLE $neuve RENAME TO $table');
    // Le compte de la colonne auteur doit rester aligné sur sqlite_sequence
    // (les id copiés gardent leur valeur, la suite reprend après le max).
    await customStatement(
      'UPDATE sqlite_sequence SET seq = COALESCE((SELECT MAX(id) FROM $table), 0) '
      "WHERE name = '$table'",
    );
  }

  /// Réimpose l'immutabilité des montants et l'interdit de suppression (D28,
  /// D19) sur les tables recréées par la migration v4.
  Future<void> _recreeGardesEcrituresCaisse() async {
    for (final table in ['versements', 'decaissements']) {
      await customStatement('''
        CREATE TRIGGER trg_${table}_montant_immuable
        BEFORE UPDATE OF montant ON $table
        FOR EACH ROW
        WHEN NEW.montant IS NOT OLD.montant
        BEGIN
          SELECT RAISE(ABORT, 'montant immuable (D28)');
        END
      ''');
      await customStatement('''
        CREATE TRIGGER trg_${table}_pas_de_delete
        BEFORE DELETE ON $table
        BEGIN
          SELECT RAISE(ABORT, 'suppression physique interdite (D19)');
        END
      ''');
    }
  }

  /// DELETE autorisés tant que la session est brouillon ; interdits ensuite.
  Future<void> _createDraftDeleteGuards() async {
    await customStatement('''
      CREATE TRIGGER trg_sessions_pas_de_delete
      BEFORE DELETE ON sessions
      FOR EACH ROW
      WHEN OLD.statut <> 'brouillon'
      BEGIN
        SELECT RAISE(ABORT, 'suppression physique interdite (D19)');
      END
    ''');
    await customStatement('''
      CREATE TRIGGER trg_baremes_pas_de_delete
      BEFORE DELETE ON baremes
      FOR EACH ROW
      WHEN NOT EXISTS (
        SELECT 1 FROM sessions s
        WHERE s.id = OLD.session_id AND s.statut = 'brouillon'
      )
      BEGIN
        SELECT RAISE(ABORT, 'suppression physique interdite (D19)');
      END
    ''');
  }

  /// Vue (pas une table) â€” README Â§2. Le crÃ©dit reste >= 0 (D29) parce que
  /// les commandes refusent toute Ã©criture qui le rendrait nÃ©gatif.
  Future<void> _createSoldeFamilleView() => customStatement('''
    CREATE VIEW solde_famille AS
    SELECT f.id AS famille_id,
           COALESCE(v.total, 0) - COALESCE(i.total, 0) - COALESCE(d.total, 0) AS credit
    FROM familles f
    LEFT JOIN (
      SELECT famille_id, SUM(montant) AS total
      FROM versements WHERE statut = 'valide' GROUP BY famille_id
    ) v ON v.famille_id = f.id
    LEFT JOIN (
      SELECT ve.famille_id AS famille_id, SUM(im.montant) AS total
      FROM imputations im
      JOIN versements ve ON ve.id = im.versement_id
      WHERE im.statut = 'valide' AND ve.statut = 'valide'
      GROUP BY ve.famille_id
    ) i ON i.famille_id = f.id
    LEFT JOIN (
      SELECT famille_id, SUM(montant) AS total
      FROM decaissements
      WHERE statut = 'valide' AND motif IN ('rembourseCredit', 'rembourseCotisation')
      GROUP BY famille_id
    ) d ON d.famille_id = f.id
  ''');

  /// UnicitÃ©s partielles que Drift ne sait pas exprimer seul.
  Future<void> _createIndexes() async {
    // Une seule adhÃ©sion ACTIVE par famille (rÃ¨gle 3, D10).
    await customStatement(
      "CREATE UNIQUE INDEX ux_adhesion_cotisation_active "
      "ON adhesion_cotisations (famille_id) WHERE statut = 'active'",
    );
    // Un seul barÃ¨me actif par session (D9).
    await customStatement(
      "CREATE UNIQUE INDEX ux_bareme_actif "
      "ON baremes (session_id) WHERE actif = 1",
    );
    // UNIQUE(adhesion_cotisation_id, session_mois_id) parmi les non annulÃ©es.
    await customStatement(
      "CREATE UNIQUE INDEX ux_obligation_non_annulee "
      "ON obligation_mensuelles (adhesion_cotisation_id, session_mois_id) "
      "WHERE statut <> 'annulee'",
    );
    // Une seule appartenance effective Ã  la fois par personne.
    await customStatement(
      "CREATE UNIQUE INDEX ux_adhesion_famille_en_cours "
      "ON adhesion_familles (personne_id) WHERE fin_effet IS NULL",
    );
    // 6.7 : une seule ligne ACTIVE par (facture, personne).
    await customStatement(_sqlIndexObligationLigneActive);
  }

  Future<void> _createTriggers() async {
    // Contre-passation : les montants des Ã©critures ne sont JAMAIS modifiÃ©s (D28).
    const immuables = [
      ('versements', 'montant'),
      ('decaissements', 'montant'),
      ('imputations', 'montant'),
      ('ajustements_obligations', 'montant'),
      // DÃ» d'ouverture figÃ© (D31) : ne bouge que par ajustement.
      ('obligation_mensuelles', 'montant_due'),
      ('obligation_mensuelles', 'effectif'),
      ('obligation_mensuelles', 'bareme_id'),
    ];
    for (final (table, column) in immuables) {
      await customStatement('''
        CREATE TRIGGER trg_${table}_${column}_immuable
        BEFORE UPDATE OF $column ON $table
        FOR EACH ROW
        WHEN NEW.$column IS NOT OLD.$column
        BEGIN
          SELECT RAISE(ABORT, 'Ã©criture immuable (D28/D31) : $table.$column');
        END
      ''');
    }
    // Soft delete gÃ©nÃ©ralisÃ© (D19, rÃ¨gle 30) : aucun DELETE physique.
    const tables = [
      'sessions',
      'baremes',
      'session_mois',
      'personnes',
      'familles',
      'adhesion_familles',
      'adhesion_cotisations',
      'obligation_mensuelles',
      'ajustements_obligations',
      'versements',
      'decaissements',
      'decaissement_beneficiaires',
      'imputations',
      'journal_audits',
    ];
    for (final table in tables) {
      if (table == 'session_mois' ||
          table == 'sessions' ||
          table == 'baremes') {
        continue; // exceptions conditionnelles, créées ci-dessous
      }
      if (table == 'adhesion_cotisations') {
        continue; // exception conditionnelle, créée ci-dessous
      }
      await customStatement('''
        CREATE TRIGGER trg_${table}_pas_de_delete
        BEFORE DELETE ON $table
        BEGIN
          SELECT RAISE(ABORT, 'suppression physique interdite (D19)');
        END
      ''');
    }
    // Décoche S23 : une adhésion `planifiee` est un CHOIX en brouillon, pas
    // une histoire vécue — elle seule peut être effacée (annuler une coche ne
    // doit laisser aucune orpheline). Active ou passée : D19 reste absolu.
    await customStatement(_sqlTriggerAdhesionPasDeDelete);
    // session_mois : régime spécial — les mois d'un **brouillon** sont
    // régénérables (tâche 1.1, correction avant validation). Dès que la
    // session quitte le brouillon, plus aucun DELETE (D19).
    await customStatement('''
      CREATE TRIGGER trg_session_mois_pas_de_delete
      BEFORE DELETE ON session_mois
      FOR EACH ROW
      WHEN NOT EXISTS (
        SELECT 1 FROM sessions s
        WHERE s.id = OLD.session_id AND s.statut = 'brouillon'
      )
      BEGIN
        SELECT RAISE(ABORT, 'suppression physique interdite (D19)');
      END
    ''');
    // Suppression du brouillon (demande utilisateur 19/12) : voir l'aide
    // dédiée, également utilisée par la migration v2.
    await _createDraftDeleteGuards();
    // Chevauchement de sessions interdit (rÃ¨gle 3, D10) â€” garde base ;
    // les brouillons sont exclus (la commande tranche avant validation).
    await customStatement('''
      CREATE TRIGGER trg_sessions_no_overlap_insert
      BEFORE INSERT ON sessions
      WHEN NEW.statut <> 'brouillon'
      BEGIN
        SELECT RAISE(ABORT, 'chevauchement de sessions interdit (rÃ¨gle 3)')
        WHERE EXISTS (
          SELECT 1 FROM sessions s
          WHERE s.statut <> 'brouillon'
            AND NEW.date_debut <= s.date_fin
            AND s.date_debut <= NEW.date_fin
        );
      END
    ''');
    await customStatement('''
      CREATE TRIGGER trg_sessions_no_overlap_update
      BEFORE UPDATE ON sessions
      WHEN NEW.statut <> 'brouillon'
      BEGIN
        SELECT RAISE(ABORT, 'chevauchement de sessions interdit (rÃ¨gle 3)')
        WHERE EXISTS (
          SELECT 1 FROM sessions s
          WHERE s.statut <> 'brouillon'
            AND s.id <> OLD.id
            AND NEW.date_debut <= s.date_fin
            AND s.date_debut <= NEW.date_fin
        );
      END
    ''');
    // Détail d'obligation : dû net + rattachement famille + mois, pour les
    // streams réactifs (le dû net n'est jamais stocké, D34). 6.7 : défini par
    // constante partagée avec la migration v6.
    await customStatement(_sqlVueObligationDetail);
    await _creerGardesLignes();
    // Timeline des mouvements de caisse d'une famille (entrÃ©es + sorties).
    await customStatement('''
      CREATE VIEW transactions_famille AS
      SELECT 'versement' AS type, id, famille_id, montant, date, statut,
             NULL AS motif, remplace_id
      FROM versements
      UNION ALL
      SELECT 'decaissement' AS type, id, famille_id, montant, date, statut,
             motif, remplace_id
      FROM decaissements
    ''');
  }

  // -------------------------------------------------------------------------
  // Streams rÃ©actifs (queries) â€” les widgets s'y abonnent via Riverpod.
  // -------------------------------------------------------------------------

  /// CrÃ©dit d'une famille (vue `solde_famille`), Ã©mis Ã  chaque Ã©criture concernÃ©e.
  Stream<int> watchSoldeFamille(int familleId) => customSelect(
    'SELECT credit FROM solde_famille WHERE famille_id = ?',
    variables: [Variable<int>(familleId)],
    readsFrom: {familles, versements, imputations, decaissements},
  ).watchSingle().map((row) => row.read<int>('credit'));

  /// CrÃ©dit de toutes les familles, pÃ¨le-mÃªle.
  Stream<Map<int, int>> watchSoldesFamilles() =>
      customSelect(
        'SELECT famille_id, credit FROM solde_famille',
        readsFrom: {familles, versements, imputations, decaissements},
      ).watch().map(
        (rows) => {
          for (final row in rows)
            row.read<int>('famille_id'): row.read<int>('credit'),
        },
      );

  /// S02 (6.5) : membres **actuels** (`fin_effet` non atteinte) de toutes les
  /// familles, nom affiché joint (« prénom nom »). Alimente la recherche
  /// instantanée sur les membres et le comptage des tuiles ; le groupage par
  /// famille est présentation (volume borné par la population).
  Stream<List<({int familleId, String nom})>> watchMembresParFamille() =>
      customSelect(
        '''
        SELECT af.famille_id AS famille_id, $_nomPersonneSelect AS nom
        FROM adhesion_familles af
        JOIN personnes pr ON pr.id = af.personne_id
        WHERE af.fin_effet IS NULL
        ORDER BY af.famille_id, nom
        ''',
        readsFrom: {adhesionFamilles, personnes},
      ).watch().map(
        (rows) => [
          for (final r in rows)
            (familleId: r.read<int>('famille_id'), nom: r.read<String>('nom')),
        ],
      );

  /// Effectif au 1er d'un mois (D2) : adhésions dont l'effet couvre le 1er.
  Stream<int> watchEffectifAu(int familleId, DateTime premierDuMois) =>
      customSelect(
        'SELECT COUNT(*) AS n FROM adhesion_familles '
        'WHERE famille_id = ? AND debut_effet <= ? '
        'AND (fin_effet IS NULL OR fin_effet >= ?) '
        "AND COALESCE(motif_fin, '') <> 'jamaisCompte'",
        variables: [
          Variable<int>(familleId),
          Variable<DateTime>(premierDuMois),
          Variable<DateTime>(premierDuMois),
        ],
        readsFrom: {adhesionFamilles},
      ).watchSingle().map((row) => row.read<int>('n'));

  /// 6.7 T1 : Σ lignes actives d'une facture = source du dû (vue rendue par
  /// `total_lignes`, cet helper sert aux services qui recalculent hors vue).
  Future<int> sommeLignesActives(int obligationId) => customSelect(
    'SELECT COALESCE(SUM(montant), 0) AS s FROM obligation_lignes '
    "WHERE obligation_id = ? AND statut = 'active'",
    variables: [Variable<int>(obligationId)],
    readsFrom: {obligationLignes},
  ).get().then((rows) => rows.single.read<int>('s'));

  /// 6.7 T1 : personnes membres de la famille au 1ᵉʳ de [premier] — lecture
  /// **inclusive** post-convention 6.7 (le mois de la sortie compte) ; les
  /// périodes « jamais compté » ne sortent jamais. Ordre personne_id.
  Future<List<int>> tetesDuMois(int familleId, DateTime premier) =>
      customSelect(
        'SELECT personne_id FROM adhesion_familles '
        'WHERE famille_id = ? AND debut_effet <= ? '
        'AND (fin_effet IS NULL OR fin_effet >= ?) '
        "AND COALESCE(motif_fin, '') <> 'jamaisCompte' "
        'ORDER BY personne_id',
        variables: [
          Variable<int>(familleId),
          Variable<DateTime>(premier),
          Variable<DateTime>(premier),
        ],
        readsFrom: {adhesionFamilles},
      ).get().then(
        (rows) => [for (final r in rows) r.read<int>('personne_id')],
      );

  /// Effectif inscrit d'une session S20 : **définition du moteur** (règle 12,
  /// D2 — `OuvertureMoisService.effectifAu`) restreinte à la session : têtes
  /// `adhesion_familles` couvrant le 1ᵉʳ du mois ouvert le plus récent, dans
  /// les familles dont l'adhésion de cotisation `active` de cette session
  /// couvre ce même 1ᵉʳ. Aucun mois ouvert → 0 (les comparaisons à NULL ne
  /// renvoient aucune ligne).
  Stream<int> watchEffectifInscrit(int sessionId) => customSelect(
    '''
    SELECT COUNT(*) AS n
    FROM adhesion_familles af
    JOIN adhesion_cotisations ac ON ac.famille_id = af.famille_id
    WHERE ac.session_id = ? AND ac.statut = 'active'
      AND ac.debut_effet <= (SELECT MAX(debut) FROM session_mois
                             WHERE session_id = ? AND statut = 'ouvert')
      AND (ac.fin_effet IS NULL OR ac.fin_effet >= (SELECT MAX(debut) FROM session_mois
                             WHERE session_id = ? AND statut = 'ouvert'))
      AND af.debut_effet <= (SELECT MAX(debut) FROM session_mois
                             WHERE session_id = ? AND statut = 'ouvert')
      AND (af.fin_effet IS NULL OR af.fin_effet >= (SELECT MAX(debut) FROM session_mois
                             WHERE session_id = ? AND statut = 'ouvert'))
      AND COALESCE(af.motif_fin, '') <> 'jamaisCompte'
    ''',
    variables: [for (var i = 0; i < 5; i++) Variable<int>(sessionId)],
    readsFrom: {adhesionFamilles, adhesionCotisations, sessionMois},
  ).watchSingle().map((row) => row.read<int>('n'));

  /// Familles **inscrites** d'une session (adhésions de cotisation `active`) :
  /// garde du verdict S01 « toutes les familles sont à jour » (suivi 6.1) —
  /// zéro retard ne prouve rien sans population à juger. Complète
  /// [watchEffectifInscrit] qui compte des têtes, pas des familles.
  Stream<int> watchFamillesInscrites(int sessionId) => customSelect(
    "SELECT COUNT(*) AS n FROM adhesion_cotisations "
    "WHERE session_id = ? AND statut = 'active'",
    variables: [Variable<int>(sessionId)],
    readsFrom: {adhesionCotisations},
  ).watchSingle().map((row) => row.read<int>('n'));

  /// Dû mensuel S20 : effectif ci-dessus × barème en vigueur **au** mois ouvert
  /// le plus récent (période, pas seulement `actif` : un tarif changé en cours
  /// de session ne réécrit pas le passé, D9). Une seule requête, même forme
  /// SQL que `du_apres` de [watchChangementsAu1erProchain] ; sans barème → 0.
  Stream<int> watchDuMensuel(int sessionId) => customSelect(
    '''
    SELECT
      (SELECT COUNT(*)
         FROM adhesion_familles af
         JOIN adhesion_cotisations ac ON ac.famille_id = af.famille_id
         WHERE ac.session_id = ? AND ac.statut = 'active'
           AND ac.debut_effet <= (SELECT MAX(debut) FROM session_mois
                                  WHERE session_id = ? AND statut = 'ouvert')
           AND (ac.fin_effet IS NULL OR ac.fin_effet >= (SELECT MAX(debut) FROM session_mois
                                  WHERE session_id = ? AND statut = 'ouvert'))
           AND af.debut_effet <= (SELECT MAX(debut) FROM session_mois
                                  WHERE session_id = ? AND statut = 'ouvert')
           AND (af.fin_effet IS NULL OR af.fin_effet >= (SELECT MAX(debut) FROM session_mois
                                  WHERE session_id = ? AND statut = 'ouvert'))
           AND COALESCE(af.motif_fin, '') <> 'jamaisCompte')
      * COALESCE((SELECT montant FROM baremes
                  WHERE session_id = ?
                    AND date_debut <= (SELECT MAX(debut) FROM session_mois
                                       WHERE session_id = ? AND statut = 'ouvert')
                    AND (date_fin IS NULL OR date_fin >= (SELECT MAX(debut) FROM session_mois
                                       WHERE session_id = ? AND statut = 'ouvert'))
                  ORDER BY date_debut DESC LIMIT 1), 0) AS du
    ''',
    variables: [for (var i = 0; i < 8; i++) Variable<int>(sessionId)],
    readsFrom: {adhesionFamilles, adhesionCotisations, sessionMois, baremes},
  ).watchSingle().map((row) => row.read<int>('du'));

  /// Carte brouillon S20 : familles reconduites (adhésions `planifiee` du
  /// brouillon) sur familles actives de la session précédente — même
  /// population que `watchFamillesActives` du service de reconduction
  /// (adhésion active ET famille non sortie).
  Stream<({int reconduites, int total})> watchReconduitesBrouillon(
    int sessionIdBrouillon,
    int sessionPrecedenteId,
  ) =>
      customSelect(
        '''
    SELECT
      (SELECT COUNT(*) FROM adhesion_cotisations
        WHERE session_id = ? AND statut = 'planifiee') AS reconduites,
      (SELECT COUNT(*) FROM adhesion_cotisations ac
        JOIN familles f ON f.id = ac.famille_id
        WHERE ac.session_id = ? AND ac.statut = 'active'
          AND f.statut = 'active') AS total
    ''',
        variables: [
          Variable<int>(sessionIdBrouillon),
          Variable<int>(sessionPrecedenteId),
        ],
        readsFrom: {adhesionCotisations, familles},
      ).watchSingle().map(
        (row) => (
          reconduites: row.read<int>('reconduites'),
          total: row.read<int>('total'),
        ),
      );

  /// Coches S23 = **état en base** : ids des familles ayant une adhésion
  /// `planifiee` dans ce brouillon. La coche est persistée sitôt posée,
  /// l'écran ne garde aucun état local de sélection.
  Stream<List<int>> watchReconduitesBrouillonIds(int sessionIdBrouillon) =>
      customSelect(
        '''
        SELECT famille_id FROM adhesion_cotisations
        WHERE session_id = ? AND statut = 'planifiee'
        ORDER BY famille_id
        ''',
        variables: [Variable<int>(sessionIdBrouillon)],
        readsFrom: {adhesionCotisations},
      ).watch().map(
        (rows) => [for (final row in rows) row.read<int>('famille_id')],
      );

  /// Obligations d'une famille, ordre FIFO global (mois croissant, inter-sessions).
  Stream<List<ObligationDetail>> watchObligationsByFamille(int familleId) =>
      customSelect(
        'SELECT * FROM obligation_detail WHERE famille_id = ? ORDER BY mois_debut ASC',
        variables: [Variable<int>(familleId)],
        readsFrom: {
          obligationMensuelles,
          adhesionCotisations,
          sessionMois,
          ajustementsObligations,
        },
      ).watch().map(
        (rows) => rows.map(ObligationDetail.fromRow).toList(growable: false),
      );

  /// S04 (6.5) — frise des mois d'UNE famille : un par mois de la session
  /// couvert par une adhésion de la famille dans cette session (règle 37 —
  /// jamais de mois hors période d'adhésion), plus **tous** les mois portant
  /// une obligation (les dettes restent visibles après une sortie, T31) ;
  /// joint `session_mois` pour les mois sans obligation = non facturés.
  /// dû net / payé lus de la vue `obligation_detail` (le dû net n'est jamais
  /// stocké, D34). Si un mois porte une obligation annulée ET une valide, la
  /// valide est retenue (annulées ensuite, plus ancienne id écrasée).
  /// Prolongée en T3 (S05/S06) : effectif **figé** de l'obligation, dû
  /// d'origine et tarif **figé** — la FK `bareme_id` (colonne rendue immuable
  /// par trigger, D31) désigne le barème appliqué à l'ouverture, jamais le
  /// barème du jour.
  Stream<List<MoisFamille>> watchMoisFamille(int familleId, int sessionId) =>
      customSelect(
        '''
        SELECT sm.id AS session_mois_id, sm.debut AS debut,
               sm.sequence AS sequence, sm.statut AS statut_mois,
               od.id AS obligation_id,
               od.statut AS statut_obligation,
               COALESCE(od.du_net, 0) AS du_net,
               COALESCE(od.montant_paye, 0) AS paye,
               od.effectif AS effectif,
               od.montant_due AS du_origine,
               (SELECT b.montant FROM baremes b
                 WHERE b.id = od.bareme_id) AS tarif
        FROM session_mois sm
        LEFT JOIN obligation_detail od
          ON od.session_mois_id = sm.id AND od.famille_id = ?
         AND od.id = (
           SELECT o2.id FROM obligation_detail o2
           WHERE o2.session_mois_id = sm.id AND o2.famille_id = ?
           ORDER BY (o2.statut = 'annulee') ASC, o2.id DESC LIMIT 1
         )
        WHERE sm.session_id = ?
          AND (od.id IS NOT NULL OR EXISTS (
            SELECT 1 FROM adhesion_cotisations ac
            WHERE ac.famille_id = ? AND ac.session_id = ?
              AND sm.debut >= ac.debut_effet
              AND (ac.fin_effet IS NULL OR sm.debut <= ac.fin_effet)
          ))
        ORDER BY sm.sequence ASC
        ''',
        variables: [
          Variable<int>(familleId),
          Variable<int>(familleId),
          Variable<int>(sessionId),
          Variable<int>(familleId),
          Variable<int>(sessionId),
        ],
        readsFrom: {
          sessionMois,
          obligationMensuelles,
          adhesionCotisations,
          ajustementsObligations,
          obligationLignes,
          baremes,
        },
      ).watch().map(
        (rows) => rows.map(MoisFamille.fromRow).toList(growable: false),
      );

  /// S06 (6.5) — « Payé par » d'un mois : les versements valides imputés à
  /// cette obligation (date, payeur, part imputée), chronologiques. Une
  /// imputation annulée (contre-passation) ou un versement annulé ne paient
  /// plus rien — exclus.
  Stream<List<PayeurDuMois>> watchPayeursDuMois(int obligationId) =>
      customSelect(
        '''SELECT im.montant AS part, ve.id AS versement_id,
                  ve.famille_id AS famille_id, ve.date AS date,
                  $_nomPersonneSelect AS payeur
         FROM imputations im
         JOIN versements ve ON ve.id = im.versement_id
         JOIN personnes pr ON pr.id = ve.payeur_personne_id
         WHERE im.obligation_id = ? AND im.statut = 'valide'
           AND ve.statut = 'valide'
         ORDER BY ve.date ASC, ve.id ASC''',
        variables: [Variable<int>(obligationId)],
        readsFrom: {imputations, versements, personnes},
      ).watch().map(
        (rows) => rows.map(PayeurDuMois.fromRow).toList(growable: false),
      );

  /// S06 (6.5) — ajustements d'une obligation (toujours à la baisse, D34) :
  /// montant, motif, date, auteur nommé, et remboursement éventuellement lié
  /// (lien vers la feuille S15 du décaissement). Annulés exclus.
  Stream<List<AjustementMois>> watchAjustementsDuMois(int obligationId) =>
      customSelect(
        '''SELECT a.id AS ajustement_id, a.montant, a.motif, a.date,
                  COALESCE(u.nom, '—') AS auteur, a.decaissement_id,
                  dc.montant AS decaissement_montant,
                  dc.date AS decaissement_date,
                  dc.statut AS decaissement_statut,
                  dc.famille_id AS decaissement_famille
           FROM ajustements_obligations a
           LEFT JOIN utilisateurs u ON u.id = a.auteur
           LEFT JOIN decaissements dc ON dc.id = a.decaissement_id
           WHERE a.obligation_id = ? AND a.statut = 'valide'
           ORDER BY a.date ASC, a.id ASC''',
        variables: [Variable<int>(obligationId)],
        readsFrom: {ajustementsObligations, utilisateurs, decaissements},
      ).watch().map(
        (rows) => rows.map(AjustementMois.fromRow).toList(growable: false),
      );

  /// S04 (6.5) — changements à venir d'UNE famille au `premierProchain`
  /// (1ᵉʳ du prochain mois non ouvert) : adhésions prenant effet / finissant
  /// à cette date, et mensuel projeté = effectif à cette date × barème en
  /// vigueur à cette date (barème futur déjà enregistré retenu, D9). Même
  /// forme SQL que `watchChangementsAu1erProchain`, restreinte à la famille.
  Stream<ChangementsFamille> watchChangementsFamilleAu1er(
    int familleId,
    int sessionId,
    DateTime premierProchain,
  ) => customSelect(
    '''
    SELECT
      (SELECT COUNT(*) FROM adhesion_familles
         WHERE famille_id = ? AND debut_effet = ?) AS entrees,
      (SELECT COUNT(*) FROM adhesion_familles
         WHERE famille_id = ? AND fin_effet = ?) AS sorties,
      (SELECT COUNT(*) FROM adhesion_familles
         WHERE famille_id = ? AND debut_effet <= ?
           AND (fin_effet IS NULL OR fin_effet >= ?)
           AND COALESCE(motif_fin, '') <> 'jamaisCompte') AS effectif_apres,
      (SELECT COUNT(*) FROM adhesion_familles
         WHERE famille_id = ? AND debut_effet <= ?
           AND (fin_effet IS NULL OR fin_effet >= ?)
           AND COALESCE(motif_fin, '') <> 'jamaisCompte')
      * COALESCE((SELECT montant FROM baremes
                  WHERE session_id = ?
                    AND date_debut <= ?
                    AND (date_fin IS NULL OR date_fin >= ?)
                  ORDER BY date_debut DESC LIMIT 1), 0) AS du_apres
    ''',
    variables: [
      Variable<int>(familleId),
      Variable<DateTime>(premierProchain),
      Variable<int>(familleId),
      Variable<DateTime>(premierProchain),
      Variable<int>(familleId),
      Variable<DateTime>(premierProchain),
      Variable<DateTime>(premierProchain),
      Variable<int>(familleId),
      Variable<DateTime>(premierProchain),
      Variable<DateTime>(premierProchain),
      Variable<int>(sessionId),
      Variable<DateTime>(premierProchain),
      Variable<DateTime>(premierProchain),
    ],
    readsFrom: {adhesionFamilles, baremes},
  ).watchSingle().map(ChangementsFamille.fromRow);

  /// I3 (revue 6.5) — tarif **appliqué à [date]** dans [sessionId] : le barème
  /// en vigueur à cette date, choisi parmi les versions (D9 : `date_debut`
  /// ≤ date ≤ `date_fin`, dernière version en `date_debut` — même autorité
  /// SQL que `watchChangementsFamilleAu1er`, barème futur déjà enregistré
  /// retenu). `null` = aucun barème ne couvre la date (l'écran n'invente
  /// jamais un 0). Alimente les aperçus S09/S10 au tarif du **mois d'effet**,
  /// pas au tarif du jour.
  Future<int?> tarifAppliqueAu(int sessionId, DateTime date) => customSelect(
    '''SELECT montant FROM baremes
       WHERE session_id = ? AND date_debut <= ?
         AND (date_fin IS NULL OR date_fin >= ?)
       ORDER BY date_debut DESC LIMIT 1''',
    variables: [
      Variable<int>(sessionId),
      Variable<DateTime>(date),
      Variable<DateTime>(date),
    ],
    readsFrom: {baremes},
  ).get().then((rows) => rows.isEmpty ? null : rows.first.read<int>('montant'));

  /// Date de sortie lue d'une famille = effet du départ de sa dernière tête
  /// (§4.6 : la famille sort quand le dernier membre part) ; null si aucune
  /// adhésion datée (famille semée sortie de main en main).
  Stream<DateTime?> watchDateSortieFamille(int familleId) => customSelect(
    'SELECT MAX(fin_effet) AS fin FROM adhesion_familles WHERE famille_id = ?',
    variables: [Variable<int>(familleId)],
    readsFrom: {adhesionFamilles},
  ).watchSingle().map((row) => row.read<DateTime?>('fin'));

  /// Timeline des entrÃ©es/sorties d'une famille, date dÃ©croissante.
  /// Due du mois par famille (obligations non annulées) avec le nom de la
  /// famille — l'écran de détail du mois (3.2).
  Stream<List<ObligationFamille>> watchObligationsDuMois(int sessionMoisId) =>
      customSelect(
        '''
        SELECT o.*, sm.debut AS mois_debut, ac.famille_id AS famille_id,
               f.nom AS famille_nom,
               COALESCE(a.total, 0) AS total_ajustements,
               COALESCE(l.total, o.montant_due) AS total_lignes
        FROM obligation_mensuelles o
        JOIN session_mois sm ON sm.id = o.session_mois_id
        JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
        JOIN familles f ON f.id = ac.famille_id
        LEFT JOIN (
          SELECT obligation_id, SUM(montant) AS total
          FROM ajustements_obligations WHERE statut = 'valide'
          GROUP BY obligation_id
        ) a ON a.obligation_id = o.id
        LEFT JOIN (
          SELECT obligation_id,
                 SUM(CASE WHEN statut = 'active' THEN montant ELSE 0 END) AS total
          FROM obligation_lignes
          GROUP BY obligation_id
        ) l ON l.obligation_id = o.id
        WHERE o.session_mois_id = ? AND o.statut <> 'annulee'
        ORDER BY f.nom ASC
        ''',
        variables: [Variable<int>(sessionMoisId)],
        readsFrom: {
          obligationMensuelles,
          familles,
          ajustementsObligations,
          obligationLignes,
        },
      ).watch().map((rows) => rows.map(ObligationFamille.fromRow).toList());

  /// Due du mois par famille, mois récents d'abord (drill-down famille, 3.2).
  Stream<List<ObligationFamille>> watchObligationsByFamilleAvecNom(
    int familleId,
  ) => customSelect(
    '''
        SELECT o.*, sm.debut AS mois_debut, ac.famille_id AS famille_id,
               f.nom AS famille_nom,
               COALESCE(a.total, 0) AS total_ajustements,
               COALESCE(l.total, o.montant_due) AS total_lignes
        FROM obligation_mensuelles o
        JOIN session_mois sm ON sm.id = o.session_mois_id
        JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
        JOIN familles f ON f.id = ac.famille_id
        LEFT JOIN (
          SELECT obligation_id, SUM(montant) AS total
          FROM ajustements_obligations WHERE statut = 'valide'
          GROUP BY obligation_id
        ) a ON a.obligation_id = o.id
        LEFT JOIN (
          SELECT obligation_id,
                 SUM(CASE WHEN statut = 'active' THEN montant ELSE 0 END) AS total
          FROM obligation_lignes
          GROUP BY obligation_id
        ) l ON l.obligation_id = o.id
        WHERE ac.famille_id = ? AND o.statut <> 'annulee'
        ORDER BY sm.debut DESC
        ''',
    variables: [Variable<int>(familleId)],
    readsFrom: {
      obligationMensuelles,
      familles,
      ajustementsObligations,
      obligationLignes,
    },
  ).watch().map((rows) => rows.map(ObligationFamille.fromRow).toList());

  /// Ledger d'une famille (S11) :payeur joint en entrée, lien `remplace` et
  /// date de l'écriture remplacée (mention « remplace le versement du … »).
  /// La vue `transactions_famille` (schéma v5, figée) ne porte ni le payeur
  /// ni la date d'origine — la requête la double ici sans toucher au schéma.
  Stream<List<TransactionEntry>> watchTransactionsByFamille(int familleId) =>
      customSelect(
        '''
        SELECT base.*
        FROM (
          SELECT 'versement' AS type, v.id AS id, v.famille_id AS famille_id,
                 v.montant, v.date, v.statut, NULL AS motif, v.remplace_id,
                 $_nomPersonneSelect AS payeur, r.date AS remplace_date
          FROM versements v
          LEFT JOIN personnes pr ON pr.id = v.payeur_personne_id
          LEFT JOIN versements r ON r.id = v.remplace_id
          UNION ALL
          SELECT 'decaissement', d.id, d.famille_id,
                 d.montant, d.date, d.statut, d.motif, d.remplace_id,
                 NULL, rd.date
          FROM decaissements d
          LEFT JOIN decaissements rd ON rd.id = d.remplace_id
        ) base
        WHERE base.famille_id = ?
        ORDER BY base.date DESC, base.id DESC
        ''',
        variables: [Variable<int>(familleId)],
        readsFrom: {versements, decaissements, personnes},
      ).watch().map(
        (rows) => rows.map(TransactionEntry.fromRow).toList(growable: false),
      );

  /// S17 — journal global de caisse (toutes familles) avec le nom de la
  /// famille ; la page filtre la période et les motifs, jamais le SQL.
  Stream<List<TransactionEntry>> watchTransactionsGlobales() =>
      customSelect(
        '''
        SELECT base.*, f.nom AS famille_nom
        FROM (
          SELECT 'versement' AS type, v.id AS id, v.famille_id AS famille_id,
                 v.montant, v.date, v.statut, NULL AS motif, v.remplace_id,
                 $_nomPersonneSelect AS payeur, r.date AS remplace_date
          FROM versements v
          LEFT JOIN personnes pr ON pr.id = v.payeur_personne_id
          LEFT JOIN versements r ON r.id = v.remplace_id
          UNION ALL
          SELECT 'decaissement', d.id, d.famille_id,
                 d.montant, d.date, d.statut, d.motif, d.remplace_id,
                 NULL, rd.date
          FROM decaissements d
          LEFT JOIN decaissements rd ON rd.id = d.remplace_id
        ) base
        JOIN familles f ON f.id = base.famille_id
        ORDER BY base.date DESC, base.id DESC
        ''',
        readsFrom: {versements, decaissements, personnes, familles},
      ).watch().map(
        (rows) => rows.map(TransactionEntry.fromRow).toList(growable: false),
      );

  /// S15 — détail d'un versement : entête, payeur, ventilation (mois →
  /// montant) et lien `remplace`. Lecture pure, jamais d'UPDATE ici.
  Future<VersementDetail?> detailVersement(int id) async {
    final t = await (select(
      versements,
    )..where((v) => v.id.equals(id))).getSingleOrNull();
    if (t == null) return null;
    final familleRow = await (select(
      familles,
    )..where((f) => f.id.equals(t.familleId))).getSingle();
    final payeurRow = await customSelect(
      _nomPersonneSql,
      variables: [Variable<int>(t.payeurPersonneId)],
    ).getSingleOrNull();
    final lettres = await customSelect(
      '''SELECT od.mois_debut AS mois, im.montant AS montant
         FROM imputations im
         JOIN obligation_detail od ON od.id = im.obligation_id
         WHERE im.versement_id = ? AND im.statut = 'valide'
         ORDER BY od.mois_debut ASC''',
      variables: [Variable<int>(id)],
    ).get();
    final successeur = await customSelect(
      "SELECT id FROM versements WHERE remplace_id = ? AND statut = 'valide' LIMIT 1",
      variables: [Variable<int>(id)],
    ).getSingleOrNull();
    return VersementDetail(
      id: t.id,
      familleId: t.familleId,
      familleNom: familleRow.nom,
      montant: t.montant,
      date: t.date,
      statut: t.statut,
      transactionRef: t.transactionRef,
      payeurNom: payeurRow?.read<String?>('nom'),
      remplaceId: t.remplaceId,
      remplaceParId: successeur?.read<int>('id'),
      ventilation: [
        for (final l in lettres)
          (mois: l.read<DateTime>('mois'), montant: l.read<int>('montant')),
      ],
    );
  }

  /// S15 — détail d'un décaissement : bénéficiaires nommés, session, mois de
  /// l'ajustement lié si `rembourseCotisation` (règle 31).
  Future<DecaissementDetail?> detailDecaissement(int id) async {
    final t = await (select(
      decaissements,
    )..where((d) => d.id.equals(id))).getSingleOrNull();
    if (t == null) return null;
    final familleRow = await (select(
      familles,
    )..where((f) => f.id.equals(t.familleId))).getSingle();
    final sessionRow = await (select(
      sessions,
    )..where((s) => s.id.equals(t.sessionId))).getSingleOrNull();
    final ben = await customSelect(
      '''SELECT $_nomPersonneSelect AS nom
         FROM decaissement_beneficiaires b
         JOIN personnes pr ON pr.id = b.personne_id
         WHERE b.decaissement_id = ? ORDER BY pr.nom ASC''',
      variables: [Variable<int>(id)],
    ).get();
    final ajuste = await customSelect(
      '''SELECT od.mois_debut AS mois
         FROM ajustements_obligations a
         JOIN obligation_detail od ON od.id = a.obligation_id
         WHERE a.decaissement_id = ? AND a.statut = 'valide' LIMIT 1''',
      variables: [Variable<int>(id)],
    ).getSingleOrNull();
    return DecaissementDetail(
      id: t.id,
      familleId: t.familleId,
      familleNom: familleRow.nom,
      montant: t.montant,
      motif: t.motif,
      date: t.date,
      statut: t.statut,
      note: t.note,
      sessionLibelle: sessionRow?.libelle,
      beneficiaires: [for (final b in ben) b.read<String>('nom')],
      ajustementMois: ajuste?.read<DateTime?>('mois'),
    );
  }

  /// S18 — mois payés remboursables (le choix de « Rembourser une
  /// cotisation ») : obligations avec `montant_paye` > 0, jamais `annulee`.
  Future<List<MoisPaye>> moisPayesPourRemboursement(int familleId) =>
      customSelect(
        '''SELECT od.id AS obligation_id, od.mois_debut AS mois,
                  od.du_net AS du_net,
                  od.montant_paye AS paye
         FROM obligation_detail od
         WHERE od.famille_id = ? AND od.montant_paye > 0
           AND od.statut <> 'annulee'
         ORDER BY od.mois_debut ASC''',
        variables: [Variable<int>(familleId)],
        readsFrom: {
          obligationMensuelles,
          ajustementsObligations,
          obligationLignes,
        },
      ).get().then(
        (rows) => [
          for (final r in rows)
            MoisPaye(
              obligationId: r.read<int>('obligation_id'),
              mois: r.read<DateTime>('mois'),
              duNet: r.read<int>('du_net'),
              paye: r.read<int>('paye'),
            ),
        ],
      );

  /// Ligne « Session 2026 » en lecture seule (S18, O1 provisoire) : la
  /// session qui couvre la date saisie, `date_fin` incluse (jour civil).
  Future<String?> sessionCouvrantLaDate(DateTime date) async {
    final jour = DateTime(date.year, date.month, date.day);
    final row = await customSelect(
      '''SELECT libelle FROM sessions
         WHERE statut <> 'brouillon' AND date_debut <= ?
           AND ? < date_fin + ?
         ORDER BY date_debut DESC LIMIT 1''',
      variables: [
        Variable<DateTime>(jour),
        Variable<DateTime>(jour),
        Variable<int>(const Duration(days: 1).inSeconds),
      ],
    ).getSingleOrNull();
    return row?.read<String?>('libelle');
  }

  /// S15 — état des mois ouverts non annulés (dû net + payé actuel) : base
  /// de l'aperçu « que ferait l'annulation » après rejeu propre du FIFO.
  Future<List<({DateTime mois, int duNet, int paye})>> etatMoisOuverts(
    int familleId,
  ) =>
      customSelect(
        '''SELECT od.mois_debut AS mois,
              od.du_net AS du_net,
              od.montant_paye AS paye
       FROM obligation_detail od
       JOIN session_mois sm ON sm.id = od.session_mois_id
       WHERE od.famille_id = ? AND od.statut <> 'annulee'
         AND sm.statut = 'ouvert'
       ORDER BY od.mois_debut ASC''',
        variables: [Variable<int>(familleId)],
        readsFrom: {
          obligationMensuelles,
          ajustementsObligations,
          sessionMois,
          obligationLignes,
        },
      ).get().then(
        (rows) => [
          for (final r in rows)
            (
              mois: r.read<DateTime>('mois'),
              duNet: r.read<int>('du_net'),
              paye: r.read<int>('paye'),
            ),
        ],
      );

  static const _nomPersonneSelect =
      "TRIM(COALESCE(pr.prenom || ' ', '') || COALESCE(pr.nom, ''))";
  static const _nomPersonneSql =
      'SELECT $_nomPersonneSelect AS nom FROM personnes pr WHERE pr.id = ?';

  /// Familles actives (id, nom), ordre alphabétique : sélecteur de famille
  /// de S13 (le reste de l'app passe par les dépôts).
  Stream<List<({int id, String nom})>> watchFamillesNommees() =>
      customSelect(
        "SELECT id, nom FROM familles WHERE statut = 'active' ORDER BY nom ASC",
        readsFrom: {familles},
      ).watch().map(
        (rows) => [
          for (final r in rows)
            (id: r.read<int>('id'), nom: r.read<String>('nom')),
        ],
      );

  /// Familles en retard (S01/S13) : somme des manques des obligations non
  /// annulées des mois **ouverts**, plus ancien manque d'abord (S1 « manque
  /// décroissant » s'appuie sur [manque], l'ordre ici sert de secours).
  Stream<List<RetardFamille>> watchRetardsFamilles() => customSelect(
    '''
    SELECT od.famille_id AS famille_id,
           SUM(od.du_net - od.montant_paye) AS manque,
           MIN(od.mois_debut) AS premier_mois
    FROM obligation_detail od
    JOIN session_mois sm ON sm.id = od.session_mois_id
    WHERE od.statut <> 'annulee' AND sm.statut = 'ouvert'
    GROUP BY od.famille_id
    HAVING manque > 0
    ORDER BY manque DESC
    ''',
    readsFrom: {
      obligationMensuelles,
      sessionMois,
      ajustementsObligations,
      obligationLignes,
    },
  ).watch().map((rows) => rows.map(RetardFamille.fromRow).toList());

  /// Carte « mois en cours » (S01.2) : totaux du mois **ouvert le plus récent**
  /// de la session ; `null` si aucun mois ouvert (jamais de zéro mensonger).
  /// Le mois d'abord, la somme ensuite : sans mois ouvert on n'agrège rien.
  Stream<TotauxMoisEnCours?> watchTotauxMoisEnCours(int sessionId) =>
      customSelect(
            '''
        SELECT id, debut FROM session_mois
        WHERE session_id = ? AND statut = 'ouvert'
        ORDER BY debut DESC LIMIT 1
        ''',
            variables: [Variable<int>(sessionId)],
            readsFrom: {sessionMois},
          )
          .watchSingleOrNull()
          .asyncMap((mois) {
            if (mois == null) {
              return Stream<TotauxMoisEnCours?>.value(null);
            }
            return customSelect(
              '''
          SELECT sm.id AS session_mois_id, sm.debut AS debut,
                 COALESCE(SUM(od.du_net), 0) AS du,
                 COALESCE(SUM(od.montant_paye), 0) AS encaisse,
                 COALESCE(SUM(od.du_net), 0)
                   - COALESCE(SUM(od.montant_paye), 0) AS reste
          FROM session_mois sm
          LEFT JOIN obligation_detail od
            ON od.session_mois_id = sm.id AND od.statut <> 'annulee'
          WHERE sm.id = ?
          ''',
              variables: [Variable<int>(mois.read<int>('id'))],
              // Tables réelles alimentant la vue obligation_detail + session_mois.
              readsFrom: {
                obligationMensuelles,
                ajustementsObligations,
                obligationLignes,
                adhesionCotisations,
                sessionMois,
              },
            ).watchSingle().map(TotauxMoisEnCours.fromRow);
          })
          .asyncExpand((s) => s);

  /// Carte S01.3 : mouvements prenant effet au `premierProchain` (1ᵉʳ du mois
  /// suivant) et dû mensuel projeté = effectif à cette date × barème actif en
  /// vigueur (tout calculé en SQL ; sans barème, dû projeté = 0).
  Stream<ChangementsProchains> watchChangementsAu1erProchain(
    DateTime premierProchain,
  ) => customSelect(
    '''
    SELECT
      (SELECT COUNT(*) FROM adhesion_familles WHERE debut_effet = ?) AS entrees,
      (SELECT COUNT(*) FROM adhesion_familles WHERE fin_effet = ?) AS sorties,
      (SELECT COUNT(*) FROM adhesion_familles
         WHERE debut_effet <= ? AND (fin_effet IS NULL OR fin_effet >= ?)
           AND COALESCE(motif_fin, '') <> 'jamaisCompte')
      * COALESCE((SELECT montant FROM baremes
                  WHERE actif = 1 AND date_debut <= ?
                  ORDER BY date_debut DESC LIMIT 1), 0) AS du_apres
    ''',
    variables: [
      Variable<DateTime>(premierProchain),
      Variable<DateTime>(premierProchain),
      Variable<DateTime>(premierProchain),
      Variable<DateTime>(premierProchain),
      Variable<DateTime>(premierProchain),
    ],
    readsFrom: {adhesionFamilles, baremes},
  ).watchSingle().map(ChangementsProchains.fromRow);

  /// Carte S01.5 : familles `statut = 'sortie'` avec crédit > 0, crédit
  /// décroissant (vue `solde_famille`).
  Stream<List<CreditSortie>> watchCreditsSorties() =>
      customSelect(
        '''
    SELECT f.id AS famille_id, f.nom AS nom, sf.credit AS credit
    FROM solde_famille sf
    JOIN familles f ON f.id = sf.famille_id
    WHERE f.statut = 'sortie' AND sf.credit > 0
    ORDER BY sf.credit DESC
    ''',
        readsFrom: {familles, versements, imputations, decaissements},
      ).watch().map(
        (rows) => rows.map(CreditSortie.fromRow).toList(growable: false),
      );

  /// Carte S01.4 : mêmes lignes que [watchRetardsFamilles] avec le nom joint,
  /// manque décroissant. La lecture rend TOUS les retards (volume borné par
  /// le nombre de familles) ; le plafond d'affichage est présentation.
  Stream<List<RetardAvecNom>> watchRetardsAvecNom() =>
      customSelect(
        '''
        SELECT od.famille_id AS famille_id, f.nom AS nom,
               SUM(od.du_net - od.montant_paye) AS manque
        FROM obligation_detail od
        JOIN session_mois sm ON sm.id = od.session_mois_id
        JOIN familles f ON f.id = od.famille_id
        WHERE od.statut <> 'annulee' AND sm.statut = 'ouvert'
        GROUP BY od.famille_id, f.nom
        HAVING manque > 0
        ORDER BY manque DESC
        ''',
        readsFrom: {
          obligationMensuelles,
          ajustementsObligations,
          obligationLignes,
          adhesionCotisations,
          sessionMois,
          familles,
        },
      ).watch().map(
        (rows) => rows.map(RetardAvecNom.fromRow).toList(growable: false),
      );

  /// Carte « En retard » restreinte à une session (retour 30/12) : mêmes
  /// lignes que [watchRetardsAvecNom], filtrées sur les mois de cette session.
  Stream<List<RetardAvecNom>> watchRetardsAvecNomDe(int sessionId) =>
      customSelect(
        '''
        SELECT od.famille_id AS famille_id, f.nom AS nom,
               SUM(od.du_net - od.montant_paye) AS manque
        FROM obligation_detail od
        JOIN session_mois sm ON sm.id = od.session_mois_id
        JOIN familles f ON f.id = od.famille_id
        WHERE od.statut <> 'annulee' AND sm.statut = 'ouvert'
          AND sm.session_id = ?
        GROUP BY od.famille_id, f.nom
        HAVING manque > 0
        ORDER BY manque DESC
        ''',
        variables: [Variable<int>(sessionId)],
        readsFrom: {
          obligationMensuelles,
          ajustementsObligations,
          obligationLignes,
          adhesionCotisations,
          sessionMois,
          familles,
        },
      ).watch().map(
        (rows) => rows.map(RetardAvecNom.fromRow).toList(growable: false),
      );

  /// Familles des derniers encaissements (raccourci « Récentes » de S13).
  Stream<List<int>> watchFamillesRecentes({int limite = 5}) => customSelect(
    '''
    SELECT famille_id FROM versements WHERE statut = 'valide'
    GROUP BY famille_id ORDER BY MAX(date) DESC, MAX(id) DESC LIMIT ?
    ''',
    variables: [Variable<int>(limite)],
    readsFrom: {versements},
  ).watch().map((rows) => rows.map((r) => r.read<int>('famille_id')).toList());

  /// Payeur du dernier versement valide de la famille (S13 : payeur par
  /// défaut), `null` si la famille n'a jamais encaissé.
  Future<int?> dernierPayeurDeFamille(int familleId) async {
    final rows = await customSelect(
      '''
      SELECT payeur_personne_id FROM versements
      WHERE famille_id = ? AND statut = 'valide'
      ORDER BY date DESC, id DESC LIMIT 1
      ''',
      variables: [Variable<int>(familleId)],
      readsFrom: {versements},
    ).get();
    return rows.isEmpty ? null : rows.first.read<int>('payeur_personne_id');
  }

  /// Alerte **non bloquante** de doublon probable (S13, O5 provisoire) :
  /// même famille, même montant, même jour civil, écriture valide.
  Future<bool> versementDoublonProbable({
    required int familleId,
    required int montant,
    required DateTime date,
  }) async {
    final debut = DateTime(date.year, date.month, date.day);
    final rows = await customSelect(
      '''
      SELECT COUNT(*) AS n FROM versements
      WHERE famille_id = ? AND montant = ? AND statut = 'valide'
        AND date >= ? AND date < ?
      ''',
      variables: [
        Variable<int>(familleId),
        Variable<int>(montant),
        Variable<DateTime>(debut),
        Variable<DateTime>(debut.add(const Duration(days: 1))),
      ],
      readsFrom: {versements},
    ).get();
    return rows.first.read<int>('n') > 0;
  }

  /// Trace une modification directe (rÃ¨gle 31) â€” helper unique du JournalAudit.
  Future<void> journaliser(JournalAudit audit) => into(journalAudits).insert(
    JournalAuditsCompanion.insert(
      objet: audit.objet,
      objetId: audit.objetId,
      operation: audit.operation.name,
      champ: Value(audit.champ),
      valeurAvant: Value(audit.valeurAvant),
      valeurApres: Value(audit.valeurApres),
      auteur: audit.auteur,
      date: audit.date,
      motif: Value(audit.motif),
    ),
  );
}

/// Ligne de la vue `obligation_detail` (obligation + dÃ» net calculÃ©).
/// Due du mois avec le nom de sa famille (écran détail du mois, 3.2).
class ObligationFamille {
  const ObligationFamille({
    required this.detail,
    required this.familleId,
    required this.familleNom,
  });

  final ObligationDetail detail;
  final int familleId;
  final String familleNom;

  factory ObligationFamille.fromRow(QueryRow row) => ObligationFamille(
    detail: ObligationDetail.fromRow(row),
    familleId: row.read<int>('famille_id'),
    familleNom: row.read<String>('famille_nom'),
  );
}

class ObligationDetail {
  const ObligationDetail({required this.obligation, required this.moisDebut});

  final ObligationMensuelle obligation;
  final DateTime moisDebut;

  factory ObligationDetail.fromRow(QueryRow row) => ObligationDetail(
    moisDebut: row.read<DateTime>('mois_debut'),
    obligation: ObligationMensuelle(
      id: row.read<int>('id'),
      adhesionCotisationId: row.read<int>('adhesion_cotisation_id'),
      sessionMoisId: row.read<int>('session_mois_id'),
      baremeId: row.read<int>('bareme_id'),
      effectif: row.read<int>('effectif'),
      montantDue: Montant.derive(row.read<int>('montant_due')),
      montantPaye: Montant.derive(row.read<int>('montant_paye')),
      totalAjustements: Montant.derive(row.read<int>('total_ajustements')),
      statut: const StatutObligationConverter().fromSql(
        row.read<String>('statut'),
      ),
      totalLignes: Montant.derive(row.read<int>('total_lignes')),
    ),
  );
}

/// Ligne de la frise S04 : un mois de la session vu par une famille
/// (`watchMoisFamille`). Dû net et payé viennent de `obligation_detail` ;
/// `obligationId` null = mois non encore facturé à cette famille. Effectif,
/// dû d'origine et tarif sont **figés sur l'obligation** (T3 — S05/S06) :
/// le tarif lu est celui de la FK `bareme_id` du mois, pas le barème actif.
class MoisFamille {
  const MoisFamille({
    required this.sessionMoisId,
    required this.debut,
    required this.sequence,
    required this.statutMois,
    required this.duNet,
    required this.paye,
    this.obligationId,
    this.statutObligation,
    this.effectif,
    this.duOrigine,
    this.tarifApplique,
  });

  final int sessionMoisId;
  final DateTime debut;
  final int sequence;
  final StatutSessionMois statutMois;
  final int duNet;
  final int paye;
  final int? obligationId;
  final StatutObligation? statutObligation;
  final int? effectif;
  final int? duOrigine;
  final int? tarifApplique;

  bool get annulee => statutObligation == StatutObligation.annulee;
  bool get facturee => obligationId != null;
  int get manque {
    final m = duNet - paye;
    return m > 0 ? m : 0;
  }

  factory MoisFamille.fromRow(QueryRow row) => MoisFamille(
    sessionMoisId: row.read<int>('session_mois_id'),
    debut: row.read<DateTime>('debut'),
    sequence: row.read<int>('sequence'),
    statutMois: const StatutSessionMoisConverter().fromSql(
      row.read<String>('statut_mois'),
    ),
    duNet: row.read<int>('du_net'),
    paye: row.read<int>('paye'),
    obligationId: row.read<int?>('obligation_id'),
    statutObligation: row.read<String?>('statut_obligation') == null
        ? null
        : const StatutObligationConverter().fromSql(
            row.read<String>('statut_obligation'),
          ),
    effectif: row.read<int?>('effectif'),
    duOrigine: row.read<int?>('du_origine'),
    tarifApplique: row.read<int?>('tarif'),
  );
}

/// Ligne « Payé par » de S06 (`watchPayeursDuMois`) : un versement qui a
/// payé ce mois, à hauteur de sa part imputée.
class PayeurDuMois {
  const PayeurDuMois({
    required this.versementId,
    required this.familleId,
    required this.date,
    required this.payeurNom,
    required this.part,
  });

  final int versementId;
  final int familleId;
  final DateTime date;
  final String payeurNom;
  final int part;

  factory PayeurDuMois.fromRow(QueryRow row) => PayeurDuMois(
    versementId: row.read<int>('versement_id'),
    familleId: row.read<int>('famille_id'),
    date: row.read<DateTime>('date'),
    payeurNom: row.read<String>('payeur'),
    part: row.read<int>('part'),
  );
}

/// Ligne « Ajustements » de S06 (`watchAjustementsDuMois`) : baisse lue sur
/// l'obligation, auteur nommé, et remboursement lié s'il existe (S15).
class AjustementMois {
  const AjustementMois({
    required this.id,
    required this.montant,
    required this.motif,
    required this.date,
    required this.auteurNom,
    this.decaissementId,
    this.decaissementMontant,
    this.decaissementDate,
    this.decaissementStatut,
    this.decaissementFamilleId,
  });

  final int id;
  final int montant;
  final String motif;
  final DateTime date;
  final String auteurNom;
  final int? decaissementId;
  final int? decaissementMontant;
  final DateTime? decaissementDate;
  final StatutEcriture? decaissementStatut;
  final int? decaissementFamilleId;

  factory AjustementMois.fromRow(QueryRow row) => AjustementMois(
    id: row.read<int>('ajustement_id'),
    montant: row.read<int>('montant'),
    motif: row.read<String>('motif'),
    date: row.read<DateTime>('date'),
    auteurNom: row.read<String>('auteur'),
    decaissementId: row.read<int?>('decaissement_id'),
    decaissementMontant: row.read<int?>('decaissement_montant'),
    decaissementDate: row.read<DateTime?>('decaissement_date'),
    decaissementStatut: row.read<String?>('decaissement_statut') == null
        ? null
        : const StatutEcritureConverter().fromSql(
            row.read<String>('decaissement_statut'),
          ),
    decaissementFamilleId: row.read<int?>('decaissement_famille'),
  );
}

/// Ligne des changements à venir d'une famille au 1ᵉʳ du prochain mois non
/// ouvert (`watchChangementsFamilleAu1er`) — valeurs lues, le mensuel projeté
/// est calculé en SQL (effectif × barème en vigueur à cette date).
class ChangementsFamille {
  const ChangementsFamille({
    required this.entrees,
    required this.sorties,
    required this.effectifApres,
    required this.duApres,
  });

  final int entrees;
  final int sorties;

  /// Effectif projeté à `premierProchain` (têtes dont l'effet couvre ce
  /// 1ᵉʳ) — lu, jamais recompté à l'écran (en-tête S08).
  final int effectifApres;
  final int duApres;

  /// Vrai quand aucun mouvement : le bandeau S04 est alors masqué.
  bool get vide => entrees == 0 && sorties == 0;

  factory ChangementsFamille.fromRow(QueryRow row) => ChangementsFamille(
    entrees: row.read<int>('entrees'),
    sorties: row.read<int>('sorties'),
    effectifApres: row.read<int>('effectif_apres'),
    duApres: row.read<int>('du_apres'),
  );
}

/// Ligne du ledger (S11/S17) — lecture `watchTransactionsByFamille` /
/// `watchTransactionsGlobales` (mêmes colonnes que la vue `transactions_famille`,
/// enrichies du payeur et du lien de remplace).
class TransactionEntry {
  const TransactionEntry({
    required this.type,
    required this.id,
    required this.familleId,
    required this.montant,
    required this.date,
    required this.statut,
    this.motif,
    this.familleNom,
    this.payeurNom,
    this.remplaceId,
    this.remplaceDate,
  });

  /// 'versement' | 'decaissement'.
  final String type;
  final int id;
  final int familleId;
  final Montant montant;
  final DateTime date;
  final StatutEcriture statut;
  final MotifDecaissement? motif;

  /// Présent seulement sur le journal global (S17).
  final String? familleNom;

  /// Libellé d'une entrée (S11) : le payeur de l'écriture.
  final String? payeurNom;

  /// Lien C1 : écriture annulée que celle-ci remplace (ressaisie).
  final int? remplaceId;

  /// Date de l'écriture remplacée (mention « remplace le versement du … »).
  final DateTime? remplaceDate;

  factory TransactionEntry.fromRow(QueryRow row) => TransactionEntry(
    type: row.read<String>('type'),
    id: row.read<int>('id'),
    familleId: row.read<int>('famille_id'),
    montant: Montant.derive(row.read<int>('montant')),
    date: row.read<DateTime>('date'),
    statut: const StatutEcritureConverter().fromSql(row.read<String>('statut')),
    motif: row.read<String?>('motif') == null
        ? null
        : const MotifDecaissementConverter().fromSql(row.read('motif')),
    familleNom: row.data.containsKey('famille_nom')
        ? row.read<String>('famille_nom')
        : null,
    payeurNom: row.data.containsKey('payeur')
        ? row.read<String?>('payeur')
        : null,
    remplaceId: row.data.containsKey('remplace_id')
        ? row.read<int?>('remplace_id')
        : null,
    remplaceDate: row.data.containsKey('remplace_date')
        ? row.read<DateTime?>('remplace_date')
        : null,
  );
}

/// Manque cumulé d'une famille sur les mois ouverts (retard, S01/S13).
class RetardFamille {
  const RetardFamille({
    required this.familleId,
    required this.manque,
    required this.premierMois,
  });

  final int familleId;
  final Montant manque;
  final DateTime premierMois;

  factory RetardFamille.fromRow(QueryRow row) => RetardFamille(
    familleId: row.read<int>('famille_id'),
    manque: Montant.derive(row.read<int>('manque')),
    premierMois: row.read<DateTime>('premier_mois'),
  );
}

/// Totaux du mois ouvert le plus récent (carte « mois en cours », S01.2).
class TotauxMoisEnCours {
  const TotauxMoisEnCours({
    required this.sessionMoisId,
    required this.debutMois,
    required this.du,
    required this.encaisse,
    required this.reste,
  });

  final int sessionMoisId;
  final DateTime debutMois;
  final Montant du;
  final Montant encaisse;
  final Montant reste;

  factory TotauxMoisEnCours.fromRow(QueryRow row) => TotauxMoisEnCours(
    sessionMoisId: row.read<int>('session_mois_id'),
    debutMois: row.read<DateTime>('debut'),
    du: Montant.derive(row.read<int>('du')),
    encaisse: Montant.derive(row.read<int>('encaisse')),
    reste: Montant.derive(row.read<int>('reste')),
  );
}

/// Mouvements prenant effet au 1ᵉʳ du mois suivant + dû mensuel projeté
/// (carte S01.3).
class ChangementsProchains {
  const ChangementsProchains({
    required this.entrees,
    required this.sorties,
    required this.duApres,
  });

  final int entrees;
  final int sorties;
  final Montant duApres;

  /// Vrai quand aucun mouvement : le bloc de l'accueil est alors masqué.
  bool get vide => entrees == 0 && sorties == 0;

  factory ChangementsProchains.fromRow(QueryRow row) => ChangementsProchains(
    entrees: row.read<int>('entrees'),
    sorties: row.read<int>('sorties'),
    duApres: Montant.derive(row.read<int>('du_apres')),
  );
}

/// Crédit en attente d'une famille sortie (carte S01.5).
class CreditSortie {
  const CreditSortie({
    required this.familleId,
    required this.nom,
    required this.credit,
  });

  final int familleId;
  final String nom;
  final Montant credit;

  factory CreditSortie.fromRow(QueryRow row) => CreditSortie(
    familleId: row.read<int>('famille_id'),
    nom: row.read<String>('nom'),
    credit: Montant.derive(row.read<int>('credit')),
  );
}

/// Manque d'une famille en retard, nom joint (carte S01.4).
class RetardAvecNom {
  const RetardAvecNom({
    required this.familleId,
    required this.nom,
    required this.manque,
  });

  final int familleId;
  final String nom;
  final Montant manque;

  factory RetardAvecNom.fromRow(QueryRow row) => RetardAvecNom(
    familleId: row.read<int>('famille_id'),
    nom: row.read<String>('nom'),
    manque: Montant.derive(row.read<int>('manque')),
  );
}

/// Ligne de détail d'un versement (feuille S15).
class VersementDetail {
  const VersementDetail({
    required this.id,
    required this.familleId,
    required this.familleNom,
    required this.montant,
    required this.date,
    required this.statut,
    required this.transactionRef,
    required this.payeurNom,
    required this.remplaceId,
    required this.remplaceParId,
    required this.ventilation,
  });

  final int id;
  final int familleId;
  final String familleNom;
  final int montant;
  final DateTime date;
  final StatutEcriture statut;
  final String? transactionRef;
  final String? payeurNom;
  final int? remplaceId;
  final int? remplaceParId;
  final List<({DateTime mois, int montant})> ventilation;

  bool get estValide => statut == StatutEcriture.valide;
}

/// Ligne de détail d'un décaissement (feuille S15).
class DecaissementDetail {
  const DecaissementDetail({
    required this.id,
    required this.familleId,
    required this.familleNom,
    required this.montant,
    required this.motif,
    required this.date,
    required this.statut,
    required this.note,
    required this.sessionLibelle,
    required this.beneficiaires,
    required this.ajustementMois,
  });

  final int id;
  final int familleId;
  final String familleNom;
  final int montant;
  final MotifDecaissement motif;
  final DateTime date;
  final StatutEcriture statut;
  final String? note;
  final String? sessionLibelle;
  final List<String> beneficiaires;

  /// Mois de l'ajustement lié (prévu seulement pour rembourseCotisation).
  final DateTime? ajustementMois;

  bool get estValide => statut == StatutEcriture.valide;
}

/// Mois payé remboursable (sélecteur « Rembourser une cotisation », S18).
class MoisPaye {
  const MoisPaye({
    required this.obligationId,
    required this.mois,
    required this.duNet,
    required this.paye,
  });

  final int obligationId;
  final DateTime mois;
  final int duNet;
  final int paye;
}
