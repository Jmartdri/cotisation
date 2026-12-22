import 'package:cotisation/domain/models/adhesion_cotisation.dart';
import 'package:cotisation/domain/models/adhesion_famille.dart';
import 'package:cotisation/domain/models/bareme.dart';
import 'package:cotisation/domain/models/famille.dart';
import 'package:cotisation/domain/models/journal_audit.dart';
import 'package:cotisation/domain/models/obligation_mensuelle.dart';
import 'package:cotisation/domain/models/session.dart';
import 'package:cotisation/domain/models/session_mois.dart';
import 'package:cotisation/domain/repositories/obligation_repository.dart';
import 'package:cotisation/domain/services/ouverture_mois_service.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/periode_effet.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'bareme_service_test.dart' show FakeBaremeRepository;
import 'famille_service_fakes.dart';

/// Double du port des obligations (meme contrat que l'index
/// ux_obligation_non_annulee : une seule obligation non annulee par
/// adhesion x mois).
class FakeObligationRepository implements ObligationRepository {
  final Map<int, ObligationMensuelle> lignes = {};
  int _id = 500;

  @override
  Future<ObligationMensuelle?> parAdhesionEtMois(
    int adhesionCotisationId,
    int sessionMoisId,
  ) async => lignes.values
      .where(
        (o) =>
            o.adhesionCotisationId == adhesionCotisationId &&
            o.sessionMoisId == sessionMoisId &&
            !o.estAnnulee,
      )
      .firstOrNull;

  @override
  Future<int> inserer(ObligationMensuelle obligation) async {
    final doublon = await parAdhesionEtMois(
      obligation.adhesionCotisationId,
      obligation.sessionMoisId,
    );
    if (doublon != null) {
      throw StateError('ux_obligation_non_annulee (duplicate)');
    }
    final id = ++_id;
    lignes[id] = obligation.copyWith(id: id);
    return id;
  }
}

void main() {
  late FakeSessionRepository sessions;
  late FakeFamilleRepository familles;
  late FakeBaremeRepository baremes;
  late FakeObligationRepository obligations;

  // Session active S1 : 01/10/2026 -> 31/03/2027, 6 mois.
  final seance = Session(
    id: 1,
    libelle: 'S1',
    dateDebut: DateTime(2026, 10, 1),
    dateFin: DateTime(2027, 3, 31),
    nbMois: 6,
    statut: StatutSession.active,
  );
  List<SessionMois> echeancier() => List.generate(6, (i) {
    final debut = DateTime(2026, 10 + i, 1);
    return SessionMois(
      id: 100 + i,
      sessionId: 1,
      sequence: i + 1,
      mois: MoisCalendaire.fromDateTime(debut),
      debut: debut,
      fin: DateTime(2026, 10 + i + 1, 1).subtract(const Duration(days: 1)),
      statut: StatutSessionMois.aVenir,
    );
  });

  OuvertureMoisService service(DateTime maintenant) => OuvertureMoisService(
    sessions: sessions,
    familles: familles,
    baremes: baremes,
    obligations: obligations,
    horloge: () => maintenant,
  );

  setUp(() {
    sessions = FakeSessionRepository(
      1,
      StatutSession.active,
      mois: echeancier(),
    );
    sessions.sessions[1] = seance;
    sessions.moisParSession[1] = echeancier();
    familles = FakeFamilleRepository();
    baremes = FakeBaremeRepository();
    obligations = FakeObligationRepository();
    familles.obligationsDuPort = obligations;
    // Bareme 10 000 par tete depuis le debut de la session.
    baremes.lignes[7] = Bareme(
      id: 7,
      sessionId: 1,
      montant: Montant.positif(10000),
      dateDebut: DateTime(2026, 10, 1),
      actif: true,
    );
    // Famille 10 : 2 membres au 1er (fondateurs, effet 01/09).
    familles.familles[10] = Famille(
      id: 10,
      nom: 'R',
      dateCreation: DateTime(2026, 9, 1),
      statut: StatutFamille.active,
    );
    familles.adhesions[1] = AdhesionCotisation(
      id: 1,
      familleId: 10,
      sessionId: 1,
      dateDebut: DateTime(2026, 10, 1),
      periode: PeriodeEffet(debutEffet: DateTime(2026, 10, 1)),
    );
    for (final id in [20, 21]) {
      familles.membres[id] = AdhesionFamille(
        id: id,
        personneId: id,
        familleId: 10,
        debut: DateTime(2026, 9, 1),
        periode: PeriodeEffet(debutEffet: DateTime(2026, 9, 1)),
      );
    }
  });

  test(
    'ouverture du 1er : obligation figee (effectif x bareme) + mois ouvert',
    () async {
      final r = await service(DateTime(2026, 10, 1)).openMonth();
      expect(r.moisOuverts, [(1, DateTime(2026, 10, 1))]);
      final o = obligations.lignes.values.single;
      expect(o.effectif, 2);
      expect(o.montantDue.value, 20000);
      expect(o.statut, StatutObligation.enAttente);
      expect(o.baremeId, 7);
      expect(familles.moisOuverts.single.estOuvert, isTrue);
      expect(familles.moisOuverts.single.ouvertLe, DateTime(2026, 10, 1));
    },
  );

  test('idempotent : deux executions = une seule obligation', () async {
    final s = service(DateTime(2026, 10, 1));
    await s.openMonth();
    final second = await s.openMonth();
    expect(second.rienAFaire, isTrue);
    expect(obligations.lignes, hasLength(1));
  });

  test('rattrapage : mois passes ouverts dans l ordre chronologique', () async {
    // L app redemarre le 3 decembre : oct + nov + dec dus.
    final r = await service(DateTime(2026, 12, 3)).openMonth();
    expect(r.moisOuverts.map((m) => m.$2), [
      DateTime(2026, 10, 1),
      DateTime(2026, 11, 1),
      DateTime(2026, 12, 1),
    ]);
    expect(obligations.lignes, hasLength(3));
  });

  test(
    'rien ne bouge dans un mois ouvert : effet au 1er seulement (regles 5-6)',
    () async {
      await service(DateTime(2026, 10, 1)).openMonth();
      // Entree le 15/10 (effet 01/11) et sortie le 20/10 (effet 01/11 egalement).
      familles.membres[22] = AdhesionFamille(
        id: 22,
        personneId: 22,
        familleId: 10,
        debut: DateTime(2026, 10, 15),
        periode: PeriodeEffet(debutEffet: DateTime(2026, 11, 1)),
      );
      familles.membres[21] = familles.membres[21]!
          .cloturer(
            finReelle: DateTime(2026, 10, 20),
            motif: MotifFinAdhesion.retrait,
          )
          .copyWithPeriode(
            PeriodeEffet(
              debutEffet: familles.membres[21]!.periode.debutEffet,
              finEffet: DateTime(2026, 11, 1),
            ),
          );

      await service(DateTime(2026, 11, 1)).openMonth();

      final octobre = obligations.lignes.values.firstWhere(
        (o) => o.sessionMoisId == 100,
      );
      final novembre = obligations.lignes.values.firstWhere(
        (o) => o.sessionMoisId == 101,
      );
      expect(octobre.effectif, 2); // fige : le 15/10 ne compte pas en octobre
      expect(novembre.effectif, 2); // 20 parti, 22 arrive : 20 - 1 + 1
    },
  );

  test('famille vide : aucun 1er couvert -> aucune obligation', () async {
    familles.membres.remove(20);
    familles.membres.remove(21);
    final r = await service(DateTime(2026, 10, 1)).openMonth();
    expect(r.obligations, isEmpty);
    // Le mois est quand meme ouvert : l automate ne tourne pas en boucle.
    expect(r.moisOuverts, hasLength(1));
  });

  test(
    'session brouillon : ses mois ne s ouvrent jamais (draft non facture)',
    () async {
      // Un mois est genere des la creation de la session, mais il ne devient
      // facturables qu'a la validation. Tant que la session est brouillon,
      // l automate la saute : aucun mois ouvert, aucune obligation.
      sessions.sessions[1] = seance.copyWith(statut: StatutSession.brouillon);
      final r = await service(DateTime(2026, 12, 1)).openMonth();
      expect(r.rienAFaire, isTrue);
      expect(familles.moisOuverts, isEmpty);
      expect(r.obligations, isEmpty);
    },
  );

  test(
    'bareme absent -> mois non ouvert, aucune obligation (jamais de mois a 0)',
    () async {
      baremes.lignes.clear();
      final r = await service(DateTime(2026, 10, 1)).openMonth();
      // L'automate ne fait plus echouer le cycle pour un bareme manquant : il
      // saute le mois, qui reste `aVenir` et sera facture des qu'un bareme le
      // couvre. Ouvrir un mois a 0 serait irrattrapable.
      expect(r.rienAFaire, isTrue);
      expect(familles.moisOuverts, isEmpty);
      expect(r.obligations, isEmpty);
    },
  );

  test(
    'bascule O4 avant facturation : nouvelle session facturee des son 1er mois',
    () async {
      // Seance S2 brouillon 2027, famille reconduite (planifiee effet 01/01/2027).
      sessions.sessions[2] = Session(
        id: 2,
        libelle: 'S2',
        dateDebut: DateTime(2027, 1, 1),
        dateFin: DateTime(2027, 12, 31),
        nbMois: 12,
        statut: StatutSession.active,
      );
      sessions.moisParSession[2] = [
        SessionMois(
          id: 200,
          sessionId: 2,
          sequence: 1,
          mois: MoisCalendaire.fromNumero(1),
          debut: DateTime(2027, 1, 1),
          fin: DateTime(2027, 1, 31),
          statut: StatutSessionMois.aVenir,
        ),
      ];
      baremes.lignes[8] = Bareme(
        id: 8,
        sessionId: 2,
        montant: Montant.positif(12000),
        dateDebut: DateTime(2027, 1, 1),
        actif: true,
      );
      familles.adhesions[2] = AdhesionCotisation(
        id: 2,
        familleId: 10,
        sessionId: 2,
        dateDebut: DateTime(2027, 1, 1),
        periode: PeriodeEffet(debutEffet: DateTime(2027, 1, 1)),
        statutAdhesion: StatutAdhesionCotisation.planifiee,
      );

      final r = await service(DateTime(2027, 1, 1)).openMonth();

      // Bascule : l ancienne est venue_a_terme, la nouvelle active (D10).
      expect(
        familles.adhesions[1]!.statutAdhesion,
        StatutAdhesionCotisation.venueATerme,
      );
      expect((await familles.adhesionActive(10))!.sessionId, 2);
      // Decembre 2026 facture avant (rattrapage) ; janvier facture sur la
      // NOUVELLE adhesion, bareme S2.
      final janvier = r.obligations
          .lastWhere((o) => o.obligation.sessionMoisId == 200)
          .obligation;
      expect(janvier.adhesionCotisationId, 2);
      expect(janvier.baremeId, 8);
      expect(janvier.montantDue.value, 24000);
    },
  );

  test('session échue : l\'automate ne clôture JAMAIS (arbitrage 19/12), '
      'il ouvre seulement les mois dus', () async {
    sessions.sessions[1] = seance.copyWith(
      dateFin: DateTime(2026, 10, 31),
      nbMois: 1,
    );
    sessions.moisParSession[1] = [echeancier().first];
    // Décembre : dateFin passée → plus de clôture automatique ; le seul
    // mois reste ouvert normalement (saisie des données anciennes).
    final r = await service(DateTime(2026, 12, 1)).openMonth();
    expect(sessions.sessions[1]!.statut, StatutSession.active);
    expect(r.rienAFaire, isFalse);
    expect(r.moisOuverts, hasLength(1));
  });

  test(
    'hook onMoisOuvert appele par mois ouvert (accroche 4.1 credit)',
    () async {
      final appels = <(int, DateTime)>[];
      final s = OuvertureMoisService(
        sessions: sessions,
        familles: familles,
        baremes: baremes,
        obligations: obligations,
        horloge: () => DateTime(2026, 11, 1),
        onMoisOuvert: (sessionId, premier) async =>
            appels.add((sessionId, premier)),
      );
      await s.openMonth();
      expect(appels, [(1, DateTime(2026, 10, 1)), (1, DateTime(2026, 11, 1))]);
    },
  );

  test('effectifAu : requete D2 telle que vue par l UI (3.2)', () async {
    expect(
      await service(
        DateTime(2026, 10, 1),
      ).effectifAu(10, DateTime(2026, 10, 1)),
      2,
    );
    expect(
      await service(DateTime(2026, 10, 1)).effectifAu(10, DateTime(2026, 9, 1)),
      2,
    );
    expect(
      await service(
        DateTime(2026, 10, 1),
      ).effectifAu(99, DateTime(2026, 10, 1)),
      0,
    );
  });

  test('règle 31 : la bascule O4 se trace en lignes groupées, dans la transaction '
      'du cycle, date d’audit tronquée à minuit (C1 + M3)', () async {
    // S2 active dès le 01/01/2027 ; deux familles planifiées : la 10 (reconduite,
    // une adhésion active S1 qui vient à terme le 31/12/2026) et la 11 (inscrite
    // directement, sans adhésion antérieure).
    sessions.sessions[2] = Session(
      id: 2,
      libelle: 'S2',
      dateDebut: DateTime(2027, 1, 1),
      dateFin: DateTime(2027, 12, 31),
      nbMois: 12,
      statut: StatutSession.active,
    );
    sessions.moisParSession[2] = [
      SessionMois(
        id: 200,
        sessionId: 2,
        sequence: 1,
        mois: MoisCalendaire.fromNumero(1),
        debut: DateTime(2027, 1, 1),
        fin: DateTime(2027, 1, 31),
        statut: StatutSessionMois.aVenir,
      ),
    ];
    baremes.lignes[8] = Bareme(
      id: 8,
      sessionId: 2,
      montant: Montant.positif(12000),
      dateDebut: DateTime(2027, 1, 1),
      actif: true,
    );
    familles.familles[11] = Famille(
      id: 11,
      nom: 'T',
      dateCreation: DateTime(2026, 9, 1),
      statut: StatutFamille.active,
    );
    familles.membres[23] = AdhesionFamille(
      id: 23,
      personneId: 23,
      familleId: 11,
      debut: DateTime(2026, 9, 1),
      periode: PeriodeEffet(debutEffet: DateTime(2026, 9, 1)),
    );
    familles.adhesions[2] = AdhesionCotisation(
      id: 2,
      familleId: 10,
      sessionId: 2,
      dateDebut: DateTime(2027, 1, 1),
      periode: PeriodeEffet(debutEffet: DateTime(2027, 1, 1)),
      statutAdhesion: StatutAdhesionCotisation.planifiee,
    );
    familles.adhesions[3] = AdhesionCotisation(
      id: 3,
      familleId: 11,
      sessionId: 2,
      dateDebut: DateTime(2027, 1, 1),
      periode: PeriodeEffet(debutEffet: DateTime(2027, 1, 1)),
      statutAdhesion: StatutAdhesionCotisation.planifiee,
    );

    // Horloge à 9 h 15 : toute date d’audit doit sortir tronquée à minuit.
    await service(DateTime(2027, 1, 1, 9, 15)).openMonth();

    // Une ligne groupée par mouvement, pas une par famille (bruit dans S25).
    final bascules = familles.journal
        .where(
          (j) =>
              j.objet == 'Adhesion' &&
              j.operation == OperationAudit.modification,
        )
        .toList();
    expect(bascules, hasLength(2));
    final activees = bascules.singleWhere((j) => j.valeurApres == 'active');
    expect(activees.champ, 'statut');
    expect(activees.valeurAvant, 'planifiee');
    expect(activees.motif, contains('2 cotisations activées'));
    expect(activees.motif, contains('S2'));
    final termees = bascules.singleWhere(
      (j) => j.valeurApres == StatutAdhesionCotisation.venueATerme.name,
    );
    expect(termees.valeurAvant, StatutAdhesionCotisation.active.name);
    expect(termees.motif, contains('1 cotisation venue à terme'));
    // Auteur = celui de la ligne d’ouverture (pattern O1).
    expect(bascules.every((l) => l.auteur == 1), isTrue);
    // M3 : ouverture + bascule, toutes les dates tronquées à minuit.
    expect(
      familles.journal.every((l) => l.date == DateTime(2027, 1, 1)),
      isTrue,
      reason: 'aucune ligne ne doit porter 9 h 15',
    );
  });

  test('règle 31 : une ligne Mois par mois ouvert, résumé lisible signé par '
      'l’automate', () async {
    final r = await service(DateTime(2026, 12, 3)).openMonth();
    expect(r.moisOuverts, hasLength(3));
    final lignes = familles.journal.where((j) => j.objet == 'Mois').toList();
    expect(lignes, hasLength(3));
    // Rattrapage sans utilisateur connecté : l’automate signe comme
    // l’opérateur local (O1 documenté sur le service).
    expect(lignes.every((l) => l.auteur == 1), isTrue);
    expect(lignes.first.operation, OperationAudit.creation);
    expect(lignes.first.motif, 'mois de octobre 2026 ouvert : 1 cotisation');
    expect(lignes.last.motif, 'mois de décembre 2026 ouvert : 1 cotisation');
  });
}
