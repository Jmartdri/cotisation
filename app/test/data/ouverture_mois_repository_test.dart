import 'package:cotisation/data/datasources/database.dart';
import '../domain/services/fake_journal_writer.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/obligation_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
import 'package:cotisation/domain/services/famille_service.dart';
import 'package:cotisation/domain/services/ouverture_mois_service.dart';
import 'package:cotisation/domain/services/session_service.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ouverture de mois sur SQLite réel : l'index `ux_obligation_non_annulee`
/// (idempotence réelle), la vue `solde_famille` (le dû est bien né) et la
/// transaction par mois jouent vraiment.
void main() {
  /// Journal de test (règle 31) : les assertions relisent ici.
  late FakeJournalAuditWriter journal = FakeJournalAuditWriter();

  late AppDatabase db;
  late SessionService sessions;
  late FamilleService annuaire;
  late FamilleRepositoryImpl familles;
  late SessionRepositoryImpl sessionRepo;
  late BaremeRepositoryImpl baremes;

  OuvertureMoisService automateA(DateTime maintenant) => OuvertureMoisService(
    sessions: sessionRepo,
    familles: familles,
    baremes: baremes,
    obligations: ObligationRepositoryImpl(db),
    horloge: () => maintenant,
  );

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    sessionRepo = SessionRepositoryImpl(db);
    familles = FamilleRepositoryImpl(db);
    baremes = BaremeRepositoryImpl(db);
    sessions = SessionService(sessionRepo, baremes: baremes, journal: journal);
    final s = await sessions.creerSession(
      libelle: 'S1 2026',
      dateDebut: DateTime(2026, 10, 1),
      dateFin: DateTime(2027, 3, 31),
      nbMois: 6,
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    await sessions.validerSession(
      s.id!,
      montantBareme: Montant.positif(10000),
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    annuaire = FamilleService(sessionRepo, familles, horloge: _horloge);
  });
  tearDown(() => db.close());

  test(
    'ouverture reelle : obligation figee (effet au 1er -> facture au mois d apres)',
    () async {
      // Admission 05/10 (regle 5) : les fondateurs comptent a partir du 01/11.
      // Premier cycle au 01/11 -> l obligation de novembre est figee (2 tetes).
      final p1 = await annuaire.creerPersonne(nom: 'A');
      final p2 = await annuaire.creerPersonne(nom: 'B');
      await annuaire.creerFamille(
        nom: 'R',
        membres: [p1, p2],
        dateEntree: DateTime(2026, 10, 5),
      );

      final aNovembre = automateA(DateTime(2026, 11, 1));
      final r = await aNovembre.openMonth();
      // Octobre puis novembre ouverts ; seule novembre facture (octobre : 0 tete).
      expect(r.moisOuverts, hasLength(2));
      final o = r.obligations.single.obligation;
      expect(o.effectif, 2);
      expect(o.montantDue.value, 20000);

      // L obligation est nee en base, figee, en_attente.
      final rows = await db.select(db.obligationMensuelles).get();
      expect(rows, hasLength(1));
      expect(rows.single.montantDue, 20000);
      expect(rows.single.statut, StatutObligation.enAttente);
    },
  );

  test(
    'idempotence reelle : seconde execution ne cree rien (index unique)',
    () async {
      final p = await annuaire.creerPersonne(nom: 'A');
      await annuaire.creerFamille(
        nom: 'R',
        membres: [p],
        dateEntree: DateTime(2026, 10, 5),
      );
      final aNovembre = automateA(DateTime(2026, 11, 1));
      await aNovembre.openMonth();
      final second = await aNovembre.openMonth();
      expect(second.rienAFaire, isTrue);
      final rows = await db.select(db.obligationMensuelles).get();
      expect(rows, hasLength(1));
    },
  );
}

DateTime _horloge() => DateTime(2026, 10, 1);
