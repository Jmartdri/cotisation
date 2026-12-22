import 'package:cotisation/data/datasources/database.dart';
import '../domain/services/fake_journal_writer.dart';
import 'package:cotisation/data/repositories/bareme_repository_impl.dart';
import 'package:cotisation/data/repositories/famille_repository_impl.dart';
import 'package:cotisation/data/repositories/session_repository_impl.dart';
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
      dateReelle: DateTime(2026, 2, 10),
    );
    expect(entree.periode.debutEffet, DateTime(2026, 3, 1));

    final r = await mouvements.transfererMembre(
      personneId: jean,
      familleDeId: f.famille.id!,
      familleVersId: g.famille.id!,
      dateReelle: DateTime(2026, 3, 15),
    );
    expect(r.finChezF.periode.finEffet, DateTime(2026, 4, 1));
    expect(r.debutChezG.periode.debutEffet, DateTime(2026, 4, 1));

    // Une seule adhésion en cours, chez G désormais.
    final enCours = await familles.adhesionFamilleEnCours(jean);
    expect(enCours?.id, r.debutChezG.id);
    // Effectif : mars chez F, avril chez G.
    expect(await mouvements.effectifAu(f.famille.id!, DateTime(2026, 3, 1)), 1);
    expect(await mouvements.effectifAu(f.famille.id!, DateTime(2026, 4, 1)), 0);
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
      );
      expect(r.familleSortie, isTrue);

      final famille = await familles.familleParId(f.famille.id!);
      expect(famille!.statut, StatutFamille.sortie);
      // Plus d'adhésion active : terminée en sortie_famille.
      expect(await familles.adhesionActive(f.famille.id!), isNull);
    },
  );
}
