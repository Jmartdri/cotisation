import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/encaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/obligation_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/errors.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/financial/versement_service.dart';
import 'package:cotisation/domain/services/ouverture_mois_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'services/fake_journal_writer.dart';

/// Lot 6.7 T11/T12 (terrain 29/12, arbitrage utilisateur) : quitter la session
/// n'est pas dissoudre la famille — la famille part hors session, dettes
/// gardées, échéances futures jamais dues, membres inchangés ; réintégrer ne
/// change pas les personnes, seulement le côté session/échéances, à une date
/// éditable (défaut = date de l'action).
void main() {
  late FakeJournalAuditWriter journal;
  late AppDatabase db;
  late SessionRepositoryImpl sessionRepo;
  late FamilleRepositoryImpl familles;
  late BaremeRepositoryImpl baremes;
  late EncaissementRepositoryImpl cash;
  late SessionService sessions;
  late FamilleService annuaire;

  final maintenant = DateTime(2026, 12, 26);

  OuvertureMoisService automate() => OuvertureMoisService(
    sessions: sessionRepo,
    familles: familles,
    baremes: baremes,
    obligations: ObligationRepositoryImpl(db),
    horloge: () => maintenant,
    onMoisOuvert: (_, _) => VersementService(
      encaissements: cash,
      horloge: () => maintenant,
      journal: journal,
    ).imputerCredit(),
  );

  setUp(() async {
    journal = FakeJournalAuditWriter();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    sessionRepo = SessionRepositoryImpl(db);
    familles = FamilleRepositoryImpl(db);
    baremes = BaremeRepositoryImpl(db);
    cash = EncaissementRepositoryImpl(db);
    sessions = SessionService(sessionRepo, baremes: baremes, journal: journal);
    annuaire = FamilleService(
      sessionRepo,
      familles,
      horloge: () => maintenant,
      db: db,
    );
  });
  tearDown(() => db.close());

  /// Session active juin 2025 → mai 2026 × 12 ; l'automate ouvre tout ce qui
  /// est atteint (déc 2026 → les 12 mois sont ouverts, janvier 2027 n'existe
  /// pas : les mois « futurs » sont les mois ouverts non échus).
  Future<int> laSession() async {
    final s = (await sessions.creerSession(
      libelle: 'Session 2025',
      dateDebut: DateTime(2025, 6, 1),
      dateFin: DateTime(2026, 5, 31),
      nbMois: 12,
      auteur: 1,
      date: maintenant,
    )).id!;
    await sessions.validerSession(
      s,
      montantBareme: Montant.positif(5000),
      auteur: 1,
      date: maintenant,
    );
    await automate().openMonth();
    return s;
  }

  Future<List<int>> troisPersonnes() async {
    final ids = <int>[];
    for (final nom in ['Be', 'Ka', 'Mi']) {
      ids.add(await annuaire.creerPersonne(nom: nom));
    }
    return ids;
  }

  Future<int> lignesActivesFamille(int familleId) => db
      .customSelect(
        '''SELECT COALESCE(SUM(l.montant),0) AS s FROM obligation_lignes l
         JOIN obligation_mensuelles o ON o.id = l.obligation_id
         JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
         WHERE ac.famille_id = ? AND l.statut = 'active' ''',
        variables: [Variable<int>(familleId)],
      )
      .get()
      .then((rows) => rows.single.read<int>('s'));

  test(
    'T12 — quitter la session : la famille reste active avec ses membres, '
    'sa cotisation est close au mois saisi, les lignes existantes restent dues',
    () async {
      final s = await laSession();
      final ids = await troisPersonnes();
      final f = (await annuaire.creerFamille(
        nom: 'Rabe',
        membres: ids,
        dateEntree: DateTime(2025, 9, 15),
        sessionId: s,
      )).famille.id!;
      final duAvant = await lignesActivesFamille(f);
      expect(duAvant, greaterThan(0));

      await annuaire.quitterSessionFamille(
        familleId: f,
        dateSortie: DateTime(2025, 12, 20),
      );

      final famille = await familles.familleParId(f);
      expect(famille!.estActive, isTrue, reason: 'pas dissoute : hors session');
      expect((await familles.adhesionActive(f)), isNull);
      final cloturee = (await familles.adhesionsDeFamille(f)).single;
      expect(cloturee.periode.finEffet, DateTime(2025, 12, 1));
      expect(cloturee.statutAdhesion.name, 'sortieFamille');
      // Membres inchangés : trois périodes toujours ouvertes.
      expect(
        (await familles.membresDeFamille(f)).where((a) => a.estEnCours),
        hasLength(3),
      );
      // Dettes gardées : le total des lignes actives est intact.
      expect(await lignesActivesFamille(f), duAvant);
      // Audit : la ligne famille nomme la session quittée.
      final audits = await db
          .customSelect(
            "SELECT motif FROM journal_audits WHERE objet = 'Famille' "
            "AND champ = 'session' ",
          )
          .get();
      expect(audits.single.read<String>('motif'), contains('Session 2025'));
    },
  );

  test('T12 — après le départ, l’ouverture du mois ne facture plus la famille '
      'hors session (échéances futures jamais dues)', () async {
    final s = await laSession();
    final ids = await troisPersonnes();
    final f = (await annuaire.creerFamille(
      nom: 'Rabe',
      membres: ids,
      dateEntree: DateTime(2025, 9, 15),
      sessionId: s,
    )).famille.id!;
    await annuaire.quitterSessionFamille(
      familleId: f,
      dateSortie: DateTime(2025, 11, 10),
    );
    final duApres = await lignesActivesFamille(f);
    // Le mois de sortie (nov. 2025) compte : sa ligne reste due (dettes
    // gardées) — vérifié plutôt que supposé par la comparaison brute.
    final nov = await db
        .customSelect(
          '''SELECT COALESCE(SUM(l.montant),0) AS s FROM obligation_lignes l
           JOIN obligation_mensuelles o ON o.id = l.obligation_id
           JOIN session_mois sm ON sm.id = o.session_mois_id
           WHERE sm.debut = ? AND l.statut = 'active' ''',
          variables: [Variable<DateTime>(DateTime(2025, 11, 1))],
        )
        .get();
    expect(
      nov.single.read<int>('s'),
      greaterThan(0),
      reason: 'le mois de sortie reste dû',
    );

    await automate().openMonth();
    expect(await lignesActivesFamille(f), duApres, reason: 'plus rien après');
  });

  test('T12 gardes — quitter refuse la famille déjà hors session et nomme '
      'la session concernée', () async {
    await laSession();
    final ids = await troisPersonnes();
    final f = (await annuaire.creerFamilleHorsSession(
      nom: 'Rabe',
      membres: ids,
    )).id!;
    await expectLater(
      annuaire.quitterSessionFamille(familleId: f, dateSortie: maintenant),
      throwsA(
        isA<ValidationError>().having(
          (e) => e.message,
          'message',
          contains('hors session'),
        ),
      ),
    );
  });

  test(
    'T12 gardes — quitter à une date postérieure à la fin de la session est '
    'refusé et nomme la fin : on ne peut pas quitter une session finie',
    () async {
      final s = await laSession(); // fin 31/05/2026, horloge déc. 2026.
      final ids = await troisPersonnes();
      final f = (await annuaire.creerFamille(
        nom: 'Rabe',
        membres: ids,
        dateEntree: DateTime(2025, 9, 15),
        sessionId: s,
      )).famille.id!;

      await expectLater(
        annuaire.quitterSessionFamille(
          familleId: f,
          dateSortie: DateTime(2026, 12, 26),
        ),
        throwsA(
          isA<ValidationError>().having(
            (e) => e.message,
            'message',
            contains('31/05/2026'),
          ),
        ),
      );
      // Rien n'a été écrit : l'adhésion reste ouverte.
      final ouverte = (await familles.adhesionsDeFamille(f)).single;
      expect(ouverte.periode.finEffet, isNull);
    },
  );

  test(
    'T11 — réintégrer une famille sortie ne change pas ses personnes : '
    'les périodes closes à la sortie sont rouvertes, la nouvelle adhésion '
    'naît au 1er du mois saisi, les mois antérieurs ne sont pas refacturés',
    () async {
      final s = await laSession();
      final ids = await troisPersonnes();
      final f = (await annuaire.creerFamille(
        nom: 'Rabe',
        membres: ids,
        dateEntree: DateTime(2025, 9, 15),
        sessionId: s,
      )).famille.id!;
      // Sortie à l'horloge (déc. 2026) : la couverture s'arrête en décembre
      // 2026, dernier mois ouvert et dernier mois dû.
      await annuaire.marquerFamilleSortie(f, motif: 'Départ temporaire');
      expect(
        (await familles.membresDeFamille(f)).where((a) => a.estEnCours),
        isEmpty,
      );
      final duSortie = await lignesActivesFamille(f);

      await annuaire.reintegrerFamille(
        familleId: f,
        sessionId: s,
        dateReintegration: DateTime(2026, 12, 26),
      );

      final famille = await familles.familleParId(f);
      expect(famille!.estActive, isTrue);
      // Les MÊMES personnes comptent de nouveau (aucune personne ajoutée).
      final rouvertes = (await familles.membresDeFamille(
        f,
      )).where((a) => a.estEnCours);
      expect(rouvertes, hasLength(3));
      for (final a in rouvertes) {
        expect(ids, contains(a.personneId));
        expect(
          a.periode.debutEffet,
          DateTime(2026, 12, 1),
          reason: 'la tête reprend au mois de sortie, jamais refacturé',
        );
      }
      final adhesion = (await familles.adhesionsDeFamille(f)).last;
      expect(adhesion.periode.debutEffet, DateTime(2026, 12, 1));
      // L'ancienne cotisation est soldée par le geste (règle 3 : la fin suit
      // la dernière tête réintégrée, décembre 2026 — sa ligne de décembre
      // reste due au titre de l'histoire, jamais annulée).
      final soldee = (await familles.adhesionsDeFamille(f)).first;
      expect(soldee.statutAdhesion.name, 'sortieFamille');
      expect(soldee.periode.finEffet, DateTime(2026, 12, 1));
      // Reprend sans re-facturer : ni le mois de sortie (déc 2025 déjà porté,
      // ni janv.-fév. 2026 jamais dus par l’adhésion close ne rouvrent.
      final du = await lignesActivesFamille(f);
      expect(du, duSortie, reason: 'rien de re-facturé : rien de nouveau dû');
      // Le mois de la sortie (déc. 2026) n'est pas refacturé par la nouvelle
      // adhésion, et l'horloge (déc. 2026) empêche d'ouvrir janvier : le geste
      // pose l'effet, la réconciliation ne crée de lignes que pour les mois
      // réellement ouverts.
      final dec = await db
          .customSelect(
            '''SELECT COUNT(*) AS n FROM obligation_lignes l
             JOIN obligation_mensuelles o ON o.id = l.obligation_id
             JOIN session_mois sm ON sm.id = o.session_mois_id
             WHERE sm.debut = ? AND l.statut = 'active' ''',
            variables: [Variable<DateTime>(DateTime(2026, 12, 1))],
          )
          .get();
      expect(
        dec.single.read<int>('n'),
        0,
        reason: 'la sortie a clos la couverture en décembre 2026',
      );
    },
  );

  test('T11 gardes — réintégrer exige une famille sortie et une session '
      'sans adhésion active (règle 3)', () async {
    final s = await laSession();
    final ids = await troisPersonnes();
    final active = (await annuaire.creerFamille(
      nom: 'Rabe',
      membres: ids,
      sessionId: s,
    )).famille.id!;
    await expectLater(
      annuaire.reintegrerFamille(
        familleId: active,
        sessionId: s,
        dateReintegration: maintenant,
      ),
      throwsA(isA<IllegalTransitionError>()),
    );
  });
}
