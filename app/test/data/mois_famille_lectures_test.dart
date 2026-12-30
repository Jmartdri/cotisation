import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// S05/S06 (6.5, tâche 3) — lectures des mois de la famille : `watchMoisFamille`
/// prolongé avec l'effectif FIGÉ, le tarif FIGÉ (FK `bareme_id` de l'obligation,
/// jamais le barème du jour) et le dû d'origine ; `watchPayeursDuMois` (les
/// versements qui ont payé un mois, à hauteur de quoi) ; `watchAjustementsDuMois`
/// (montant, motif, date, auteur, remboursement lié).
void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<int> session() => db
      .into(db.sessions)
      .insert(
        SessionsCompanion.insert(
          libelle: 'S-2026',
          dateDebut: DateTime(2026, 1, 1),
          dateFin: DateTime(2026, 12, 31),
          nbMois: 12,
          statut: StatutSession.active,
        ),
      );

  Future<int> mois(
    int sessionId,
    int sequence,
    DateTime debut, {
    StatutSessionMois statut = StatutSessionMois.ouvert,
  }) => db
      .into(db.sessionMois)
      .insert(
        SessionMoisCompanion.insert(
          sessionId: sessionId,
          sequence: sequence,
          mois: MoisCalendaire.fromDateTime(debut),
          debut: debut,
          fin: DateTime(debut.year, debut.month + 1, 0),
          statut: statut,
        ),
      );

  Future<int> bareme(
    int sessionId,
    int montant,
    DateTime debut, {
    bool actif = true,
  }) => db
      .into(db.baremes)
      .insert(
        BaremesCompanion.insert(
          sessionId: sessionId,
          montant: montant,
          dateDebut: debut,
          actif: Value(actif),
        ),
      );

  Future<int> famille() => db
      .into(db.familles)
      .insert(
        FamillesCompanion.insert(
          nom: 'Rakoto',
          dateCreation: DateTime(2026, 1, 1),
          statut: StatutFamille.active,
        ),
      );

  Future<int> personne(String nom) =>
      db.into(db.personnes).insert(PersonnesCompanion.insert(nom: nom));

  Future<int> cotiser(int familleId, int sessionId) => db
      .into(db.adhesionCotisations)
      .insert(
        AdhesionCotisationsCompanion.insert(
          familleId: familleId,
          sessionId: sessionId,
          dateDebut: DateTime(2026, 1, 1),
          debutEffet: DateTime(2026, 1, 1),
          statut: StatutAdhesionCotisation.active,
        ),
      );

  Future<int> obliger({
    required int adhesionId,
    required int moisId,
    required int baremeId,
    required int effectif,
    required int du,
    int paye = 0,
    StatutObligation statut = StatutObligation.enAttente,
  }) => db
      .into(db.obligationMensuelles)
      .insert(
        ObligationMensuellesCompanion.insert(
          adhesionCotisationId: adhesionId,
          sessionMoisId: moisId,
          baremeId: baremeId,
          effectif: effectif,
          montantDue: du,
          montantPaye: Value(paye),
          statut: statut,
        ),
      );

  test('watchMoisFamille : effectif, tarif et dû d’origine FIGÉS sur '
      'l’obligation — pas le barème du jour', () async {
    final s = await session();
    final barOct = await bareme(s, 10000, DateTime(2026, 1, 1));
    final mOct = await mois(s, 10, DateTime(2026, 10, 1));
    final f = await famille();
    final ac = await cotiser(f, s);
    await obliger(
      adhesionId: ac,
      moisId: mOct,
      baremeId: barOct,
      effectif: 4,
      du: 40000,
    );
    // Passage de témoin 6.4 (D9) : l'ancien barème est borné/désactivé, un
    // nouveau naît à 12 000 — le mois d'octobre doit lire 10 000 (sa FK),
    // jamais le tarif du jour.
    await (db.update(db.baremes)..where((b) => b.id.equals(barOct))).write(
      BaremesCompanion(
        dateFin: Value(DateTime(2026, 10, 31)),
        actif: const Value(false),
      ),
    );
    await bareme(s, 12000, DateTime(2026, 11, 1));

    final ligne = (await db.watchMoisFamille(f, s).first).single;
    expect(ligne.effectif, 4);
    expect(ligne.tarifApplique, 10000);
    expect(ligne.duOrigine, 40000);
    expect(ligne.duNet, 40000);
  });

  test('watchPayeursDuMois : date, payeur, part imputée — écritures annulées '
      'exclues, ordre chronologique', () async {
    final s = await session();
    final bar = await bareme(s, 10000, DateTime(2026, 1, 1));
    final mOct = await mois(s, 10, DateTime(2026, 10, 1));
    final mNov = await mois(s, 11, DateTime(2026, 11, 1));
    final f = await famille();
    final ac = await cotiser(f, s);
    final oOct = await obliger(
      adhesionId: ac,
      moisId: mOct,
      baremeId: bar,
      effectif: 2,
      du: 40000,
    );
    await obliger(
      adhesionId: ac,
      moisId: mNov,
      baremeId: bar,
      effectif: 2,
      du: 40000,
    );
    final rana = await personne('Rana');
    final bina = await personne('Bina');
    Future<int> verser(
      int payeur,
      int montant,
      DateTime date,
      StatutEcriture statut,
    ) => db
        .into(db.versements)
        .insert(
          VersementsCompanion.insert(
            familleId: f,
            payeurPersonneId: payeur,
            montant: montant,
            date: date,
            encaissePar: 1,
            statut: statut,
          ),
        );
    Future<void> imputer(
      int versementId,
      int obligationId,
      int part,
      int seq,
      StatutImputation statut,
    ) => db
        .into(db.imputations)
        .insert(
          ImputationsCompanion.insert(
            versementId: versementId,
            obligationId: obligationId,
            montant: part,
            seqFifo: seq,
            date: DateTime(2026, 11, 12),
            statut: statut,
          ),
        );
    // Versé et imputé à octobre (dans l'ordre chronologique inverse d'insertion
    // pour prouver le tri par date).
    final v2 = await verser(
      bina,
      25000,
      DateTime(2026, 11, 12),
      StatutEcriture.valide,
    );
    await imputer(v2, oOct, 25000, 2, StatutImputation.valide);
    final v1 = await verser(
      rana,
      15000,
      DateTime(2026, 11, 5),
      StatutEcriture.valide,
    );
    await imputer(v1, oOct, 15000, 1, StatutImputation.valide);
    // Exclu : imputation annulée, puis versement annulé malgré imputation valide.
    final v3 = await verser(
      rana,
      9000,
      DateTime(2026, 11, 6),
      StatutEcriture.valide,
    );
    await imputer(v3, oOct, 9000, 3, StatutImputation.annulee);
    final v4 = await verser(
      bina,
      7000,
      DateTime(2026, 11, 7),
      StatutEcriture.annule,
    );
    await imputer(v4, oOct, 7000, 4, StatutImputation.valide);

    final lignes = await db.watchPayeursDuMois(oOct).first;
    expect(lignes.map((l) => l.payeurNom), ['Rana', 'Bina']);
    expect(lignes.map((l) => l.part), [15000, 25000]);
    expect(lignes.first.versementId, v1);
    expect(lignes.first.familleId, f);
    expect(lignes.first.date, DateTime(2026, 11, 5));
  });

  test('watchAjustementsDuMois : montant, motif, date, auteur nommé, '
      'remboursement lié ; annulés exclus', () async {
    final s = await session();
    final bar = await bareme(s, 10000, DateTime(2026, 1, 1));
    final mOct = await mois(s, 10, DateTime(2026, 10, 1));
    final f = await famille();
    final ac = await cotiser(f, s);
    final oOct = await obliger(
      adhesionId: ac,
      moisId: mOct,
      baremeId: bar,
      effectif: 2,
      du: 40000,
      paye: 40000,
      statut: StatutObligation.solde,
    );
    final dc = await db
        .into(db.decaissements)
        .insert(
          DecaissementsCompanion.insert(
            sessionId: s,
            familleId: f,
            montant: 8000,
            motif: MotifDecaissement.rembourseCotisation,
            date: DateTime(2026, 11, 15),
            traitePar: 1,
            statut: StatutEcriture.valide,
          ),
        );
    await db
        .into(db.ajustementsObligations)
        .insert(
          AjustementsObligationsCompanion.insert(
            obligationId: oOct,
            montant: 8000,
            motif: 'BAISSE EXCEPTIONNELLE',
            date: DateTime(2026, 11, 15),
            auteur: 1, // le gestionnaire seedé « Opérateur ».
            decaissementId: Value(dc),
            statut: StatutEcriture.valide,
          ),
        );
    await db
        .into(db.ajustementsObligations)
        .insert(
          AjustementsObligationsCompanion.insert(
            obligationId: oOct,
            montant: 1000,
            motif: 'CONTRE-PASSÉ',
            date: DateTime(2026, 11, 16),
            auteur: 1,
            statut: StatutEcriture.annule,
          ),
        );

    final lignes = await db.watchAjustementsDuMois(oOct).first;
    expect(lignes, hasLength(1));
    final a = lignes.single;
    expect(a.montant, 8000);
    expect(a.motif, 'BAISSE EXCEPTIONNELLE');
    expect(a.date, DateTime(2026, 11, 15));
    expect(a.auteurNom, 'Opérateur');
    expect(a.decaissementId, dc);
    expect(a.decaissementMontant, 8000);
    expect(a.decaissementDate, DateTime(2026, 11, 15));
    expect(AppFormats.montant(a.montant), '8\u{A0}000\u{A0}Ar');
  });
}
