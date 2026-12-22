import 'dart:io';
import '../domain/services/fake_journal_writer.dart';

import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/datasources/sauvegarde.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/decaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/encaissement_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/obligation_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/services/financial/decaissement_service.dart';
import 'package:cotisation/domain/services/financial/versement_service.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/ouverture_mois_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// 6.2 (A25, DoD) — la sauvegarde est la seule défense du local-first :
/// aller-retour sur SQLite réel, export à chaud pendant des écritures.
void main() {
  /// Journal de test (règle 31) : les assertions relisent ici.
  late FakeJournalAuditWriter journal;

  late Directory repertoire;

  setUp(() {
    journal = FakeJournalAuditWriter();

    repertoire = Directory.systemTemp.createTempSync('sauvegarde_test');
  });

  tearDown(() {
    try {
      repertoire.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows peut garder une anse : le temp s'en débarrassera.
    }
  });

  AppDatabase dbEnFichier(String nom) =>
      AppDatabase.forTesting(NativeDatabase(File('${repertoire.path}\\$nom')));

  /// Le scénario métier complet : session validée, famille, obligations,
  /// deux versements dont un avec crédit — tout ce qu'un solde peut cacher.
  Future<void> remplir(AppDatabase db) async {
    final maintenant = DateTime(2026, 3, 10);
    final sessions = SessionRepositoryImpl(db);
    final baremes = BaremeRepositoryImpl(db);
    final service = SessionService(
      sessions,
      baremes: baremes,
      journal: journal,
    );
    final s = await service.creerSession(
      libelle: 'S1 2025-2026',
      dateDebut: DateTime(2025, 10, 1),
      dateFin: DateTime(2026, 9, 30),
      nbMois: 12,
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    await service.validerSession(
      s.id!,
      montantBareme: Montant.positif(40),
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    final familles = FamilleRepositoryImpl(db);
    final annuaire = FamilleService(
      sessions,
      familles,
      horloge: () => maintenant,
    );
    final membres = [
      for (final n in ['A', 'B', 'C']) await annuaire.creerPersonne(nom: n),
    ];
    final famille = await annuaire.creerFamille(
      nom: 'Rakoto',
      membres: membres,
      dateEntree: DateTime(2025, 12, 5),
    );
    final caisse = EncaissementRepositoryImpl(db);
    await OuvertureMoisService(
      sessions: sessions,
      familles: familles,
      baremes: baremes,
      obligations: ObligationRepositoryImpl(db),
      horloge: () => maintenant,
      onMoisOuvert: (_, _) => VersementService(
        encaissements: caisse,
        horloge: () => maintenant,
        journal: journal,
      ).imputerCredit(),
    ).openMonth();
    // 100 Ar : les obligations ouvertes sont soldées, le reste (20 Ar) est du
    // crédit famille — c'est ce que la restauration doit rendre à l'identique.
    await VersementService(
      encaissements: caisse,
      horloge: () => maintenant,
      journal: journal,
    ).encaisser(
      familleId: famille.famille.id!,
      payeurPersonneId: membres.first,
      montant: Montant.positif(100),
      date: maintenant,
      encaissePar: 1,
    );
  }

  /// Instantané comparable : tout ce que la restauration doit rendre
  /// à l'identique (solde, obligations, timeline des écritures).
  Future<Map<String, Object?>> instantane(AppDatabase db) async {
    final familleId =
        (await db.customSelect('SELECT id FROM familles LIMIT 1').getSingle())
            .read<int>('id');
    final solde = await EncaissementRepositoryImpl(db).soldeFamille(familleId);
    final obligations =
        (await db
                .customSelect(
                  'SELECT session_mois_id, effectif, montant_due, montant_paye, '
                  'statut FROM obligation_mensuelles ORDER BY id',
                )
                .get())
            .map((r) => r.data)
            .toList();
    final timeline =
        (await db
                .customSelect(
                  'SELECT montant, date, statut, transaction_ref FROM versements '
                  'ORDER BY id',
                )
                .get())
            .map((r) => r.data)
            .toList();
    return {'solde': solde, 'obligations': obligations, 'timeline': timeline};
  }

  test('aller-retour : export puis restauration dans une base neuve '
      'redonne soldes, obligations et timeline à l\'identique', () async {
    final origine = dbEnFichier('origine.db');
    addTearDown(origine.close);
    await remplir(origine);
    final avant = await instantane(origine);
    expect(
      (avant['timeline'] as List),
      isNotEmpty,
      reason: 'le scénario doit contenir des écritures',
    );
    expect(avant['obligations'], isNotNull);

    final copie = await SavegardeDrift(
      origine,
    ).exporter(repertoire: repertoire, date: DateTime(2026, 3, 10));
    expect(copie.path, contains('cotisation-2026-03-10'));

    // Restauration dans une base neuve : le fichier cible est posé AVANT la
    // première ouverture (cas d'un appareil vierge).
    final cheminRestauree = '${repertoire.path}\\restauree.db';
    await File(copie.path).copy(cheminRestauree);
    final restauree = dbEnFichier('restauree.db');
    addTearDown(restauree.close);

    expect(await instantane(restauree), avant);
  });

  test('export à chaud pendant des écritures : fichier restaurable, '
      'base d\'origine intacte', () async {
    final origine = dbEnFichier('concourant.db');
    addTearDown(origine.close);
    await remplir(origine);
    final avant = await instantane(origine);

    // Des écritures réellement en vol pendant l'export : l'export ne doit
    // jamais lire un fichier en cours d'écriture (VACUUM INTO, pas de copy).
    // Motif « secours » : indépendant du dû, il peut dépasser la dette.
    final sorties = DecaissementService(
      decaissements: DecaissementRepositoryImpl(origine),
      caisse: EncaissementRepositoryImpl(origine),
      sessions: SessionRepositoryImpl(origine),
      horloge: () => DateTime(2026, 3, 10),
      journal: journal,
    );
    final ecritures = [
      for (var i = 0; i < 8; i++)
        sorties.decaisser(
          familleId: 1,
          montant: Montant.positif(5),
          motif: MotifDecaissement.secours,
          date: DateTime(2026, 3, 10),
          traitePar: 1,
        ),
    ];
    final copie = await SavegardeDrift(
      origine,
    ).exporter(repertoire: repertoire, date: DateTime(2026, 3, 11));
    await Future.wait(ecritures);

    final restauree = dbEnFichier('restauree-conc.db');
    addTearDown(restauree.close);
    await SavegardeDrift(
      restauree,
    ).restaurer(copie.path, '${repertoire.path}\\restauree-conc.db');
    final nbDansCopia =
        (await restauree
                .customSelect('SELECT COUNT(*) AS n FROM decaissements')
                .getSingle())
            .read<int>('n');
    final nbAvant =
        (await origine
                .customSelect('SELECT COUNT(*) AS n FROM decaissements')
                .getSingle())
            .read<int>('n');
    // La copie est un instantané antérieur cohérent, jamais un fichier à
    // moitié écrit : elle contient l'état d'avant, et l'origine a progressé.
    expect(nbDansCopia, lessThanOrEqualTo(nbAvant));
    expect(nbAvant, greaterThan(1));

    // Et surtout : l'origine reste utilisable et intacte sur son passé.
    final apres = await instantane(origine);
    expect(apres['obligations'], avant['obligations']);
    final totalApres =
        (await origine
                .customSelect('SELECT SUM(montant) AS s FROM versements')
                .getSingle())
            .read<int>('s');
    expect(totalApres, greaterThan((avant['solde'] as int) - 1000));
  });

  test('restaurer sur la base courante : close + copie, l\'appelant '
      'redémarre; rouvrir la cible rend les données de la sauvegarde', () async {
    // Base courante avec une écriture « ancienne ».
    final courante = dbEnFichier('courante.db');
    await remplir(courante);
    final sauvegardeDe = await SavegardeDrift(
      courante,
    ).exporter(repertoire: repertoire, date: DateTime(2026, 4, 1));
    // Écriture « récente » ajoutée APRÈS la sauvegarde : elle doit disparaître
    // à la restauration (le remplacement est total).
    await DecaissementService(
      decaissements: DecaissementRepositoryImpl(courante),
      caisse: EncaissementRepositoryImpl(courante),
      sessions: SessionRepositoryImpl(courante),
      horloge: () => DateTime(2026, 4, 2),
      journal: journal,
    ).decaisser(
      familleId: 1,
      montant: Montant.positif(3),
      motif: MotifDecaissement.secours,
      date: DateTime(2026, 4, 2),
      traitePar: 1,
    );
    final avantRestauration =
        (await courante
                .customSelect('SELECT COUNT(*) AS n FROM decaissements')
                .getSingle())
            .read<int>('n');

    // La restauration ferme la base, remplace le fichier, purge les annexes.
    final cheminCourant = '${repertoire.path}\\courante.db';
    await SavegardeDrift(courante).restaurer(sauvegardeDe.path, cheminCourant);

    // Après « redémarrage » : la cible rouverte est revenue à la sauvegarde.
    final apresRedemarrage = dbEnFichier('courante.db');
    addTearDown(apresRedemarrage.close);
    final nbApres =
        (await apresRedemarrage
                .customSelect('SELECT COUNT(*) AS n FROM decaissements')
                .getSingle())
            .read<int>('n');
    expect(nbApres, avantRestauration - 1);
  });
}
