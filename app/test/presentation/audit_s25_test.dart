import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/models/journal_audit.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/roles.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/audit_page.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// S25 (6.3) — Journal d'audit : liste date/objet/résumé/auteur, filtres
/// objet + période + famille composables, feuille détail lecture seule,
/// flux live après un renommage. Jamais d'action d'écriture dans la page.
void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => DateTime(2026, 12, 21)),
      ]),
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close().timeout(const Duration(seconds: 5));
  });

  Future<int> utilisateur(String nom) => db
      .into(db.utilisateurs)
      .insert(
        UtilisateursCompanion.insert(
          nom: nom,
          role: RoleUtilisateur.operateur,
          dateCreation: DateTime(2026, 1, 1),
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

  /// Session active couvrant l'horloge figée (le service famille exige une
  /// session validée).
  Future<void> session() async {
    final sessions = container.read(sessionServiceProvider);
    final s = await sessions.creerSession(
      libelle: 'Session 2026',
      dateDebut: DateTime(2026, 1, 1),
      dateFin: DateTime(2026, 12, 31),
      nbMois: 12,
      montantBareme: Montant.positif(10000),
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
    await sessions.validerSession(
      s.id!,
      montantBareme: Montant.positif(10000),
      auteur: 1,
      date: DateTime(2026, 1, 1),
    );
  }

  Future<void> tracer({
    required String objet,
    required int objetId,
    OperationAudit operation = OperationAudit.modification,
    required int auteur,
    required DateTime date,
    String? champ,
    String? valeurAvant,
    String? valeurApres,
    String? motif,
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
      motif: motif,
    ),
  );

  Future<void> boot(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: AuditPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('S25 liste date, objet, resume, auteur', (tester) async {
    final alice = await utilisateur('Alice');
    await tracer(
      objet: 'Famille',
      objetId: 7,
      auteur: alice,
      date: DateTime(2026, 12, 20, 14, 30),
      champ: 'nom',
      valeurAvant: 'Rakoto',
      valeurApres: 'Rakotoarivelo',
    );
    await boot(tester);

    expect(find.text('nom : Rakoto → Rakotoarivelo'), findsOneWidget);
    // L'étiquette du filtre objet porte le même mot : la tuile se compte
    // par sa clé, pas par le mot seul.
    expect(find.byKey(const Key('ligne-audit-1')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('ligne-audit-1')),
        matching: find.textContaining(AppFormats.date(DateTime(2026, 12, 20))),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('ligne-audit-1')),
        matching: find.textContaining('Famille'),
      ),
      findsOneWidget,
    );
    // Le sous-titre affiche le libellé FR (« Famille »), jamais la valeur
    // brute de la base : l'étiquette du chip de filtre porte le même mot, la
    // tuile se compte par sa clé.
    expect(
      find.descendant(
        of: find.byKey(const Key('ligne-audit-1')),
        matching: find.textContaining('Famille · '),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'filtres composables : objet Personne + période excluent le reste',
    (tester) async {
      final alice = await utilisateur('Alice');
      await tracer(
        objet: 'Personne',
        objetId: 1,
        auteur: alice,
        date: DateTime(2026, 12, 15),
      );
      await tracer(
        objet: 'Personne',
        objetId: 2,
        auteur: alice,
        date: DateTime(2026, 11, 2),
      );
      await tracer(
        objet: 'Famille',
        objetId: 1,
        auteur: alice,
        date: DateTime(2026, 12, 16),
      );
      await boot(tester);
      expect(find.byKey(const Key('ligne-audit-1')), findsOneWidget);

      await tester.tap(find.byKey(const Key('filtre-objet-personne')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('filtre-periode-ceMois')));
      await tester.pumpAndSettle();

      // Reste la ligne Personne de décembre ; ni celle de novembre, ni la
      // ligne Famille du même mois.
      expect(find.byKey(const Key('ligne-audit-1')), findsOneWidget);
      expect(find.byKey(const Key('ligne-audit-2')), findsNothing);
      expect(find.byKey(const Key('ligne-audit-3')), findsNothing);
    },
  );

  testWidgets('période Session : bornes incluses aux minuits, pas de '
      'débordement', (tester) async {
    // Session 01/01 → 31/12/2026 (jour civil inclus).
    await session();
    final alice = await utilisateur('Alice');
    await tracer(
      objet: 'Famille',
      objetId: 1,
      auteur: alice,
      date: DateTime(2026, 1, 1),
    );
    await tracer(
      objet: 'Famille',
      objetId: 2,
      auteur: alice,
      date: DateTime(2026, 12, 31, 23, 59, 59),
    );
    await tracer(
      objet: 'Famille',
      objetId: 3,
      auteur: alice,
      date: DateTime(2027, 1, 1),
    );
    await boot(tester);
    // Règle 31 : la session validée a elle-même écrit 3 lignes (création,
    // tarif, statut) — les lignes Famille testées portent les ids 4 à 6.
    expect(find.byKey(const Key('ligne-audit-6')), findsOneWidget);

    await tester.tap(find.byKey(const Key('filtre-periode-session')));
    await tester.pumpAndSettle();

    // La borne est le dernier jour civil à la seconde près : le premier
    // minuit de la session et la dernière seconde du 31/12 restent, le
    // minuit du 01/01/2027 (lendemain de la fin) tombe.
    expect(find.byKey(const Key('ligne-audit-4')), findsOneWidget);
    expect(find.byKey(const Key('ligne-audit-5')), findsOneWidget);
    expect(find.byKey(const Key('ligne-audit-6')), findsNothing);
  });

  testWidgets('filtre famille : les personnes du passé de la famille restent', (
    tester,
  ) async {
    final alice = await utilisateur('Alice');
    final f1 = await famille('Rakoto');
    final f2 = await famille('Ranaivo');
    final intra = await personne('Awa');
    final sortie = await personne('Bina');
    final etrangere = await personne('Cyrielle');
    await adherence(personneId: intra, familleId: f1);
    await adherence(
      personneId: sortie,
      familleId: f1,
      fin: DateTime(2026, 6, 1),
    );
    await adherence(personneId: etrangere, familleId: f2);
    await tracer(
      objet: 'Famille',
      objetId: f1,
      auteur: alice,
      date: DateTime(2026, 12, 1),
    );
    await tracer(
      objet: 'Personne',
      objetId: intra,
      auteur: alice,
      date: DateTime(2026, 12, 2),
    );
    await tracer(
      objet: 'Personne',
      objetId: sortie,
      auteur: alice,
      date: DateTime(2026, 12, 3),
    );
    await tracer(
      objet: 'Personne',
      objetId: etrangere,
      auteur: alice,
      date: DateTime(2026, 12, 4),
    );
    await boot(tester);
    expect(find.byKey(const Key('ligne-audit-4')), findsOneWidget);

    await tester.tap(find.byKey(const Key('filtre-famille')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rakoto'));
    await tester.pumpAndSettle();

    // La famille elle-même + les personnes de ses adhésions, sortie comprise.
    expect(find.byKey(const Key('ligne-audit-1')), findsOneWidget);
    expect(find.byKey(const Key('ligne-audit-2')), findsOneWidget);
    expect(find.byKey(const Key('ligne-audit-3')), findsOneWidget);
    expect(find.byKey(const Key('ligne-audit-4')), findsNothing);
  });

  testWidgets('tap ligne → feuille détail avant/après + motif, lecture seule', (
    tester,
  ) async {
    final alice = await utilisateur('Alice');
    await tracer(
      objet: 'Famille',
      objetId: 7,
      auteur: alice,
      date: DateTime(2026, 12, 20, 14, 30),
      champ: 'nom',
      valeurAvant: 'Rakoto',
      valeurApres: 'Rakotoarivelo',
      motif: 'Correction d’orthographe',
    );
    await boot(tester);

    await tester.tap(find.byKey(const Key('ligne-audit-1')));
    await tester.pumpAndSettle();

    expect(find.text(AppTexts.auditDetailTitre), findsOneWidget);
    expect(find.text(AppTexts.auditAvant), findsOneWidget);
    expect(find.text('Rakoto'), findsOneWidget);
    expect(find.text(AppTexts.auditApres), findsOneWidget);
    expect(find.text('Rakotoarivelo'), findsOneWidget);
    expect(find.text(AppTexts.auditMotif), findsOneWidget);
    expect(find.text('Correction d’orthographe'), findsOneWidget);
    expect(find.text('Alice'), findsOneWidget);

    // Lecture seule stricte, vérifiée DANS la feuille. Les finder Flutter
    // s'arrêtent aux frontières de route : `find.descendant` global ne voit
    // pas le contenu d'une route modale. On parcourt les éléments du
    // BottomSheet (le sous-arbre de la feuille) — les chips de la page ne
    // peuvent pas y figurer, ils sont sous la barrière.
    expect(find.byType(BottomSheet), findsOneWidget);
    final elementsFeuille = <Element>[];
    void voir(Element e) {
      elementsFeuille.add(e);
      e.visitChildren(voir);
    }

    voir(tester.element(find.byType(BottomSheet)));
    final boutons = [
      for (final e in elementsFeuille)
        if (e.widget case final ButtonStyleButton b) b,
    ];
    expect(
      boutons.any((b) => b.key == const Key('bouton-fermer-detail')),
      isTrue,
      reason: 'la feuille doit être vue par le test',
    );
    final actifs = boutons.where((b) => b.onPressed != null).toList();
    expect(actifs, hasLength(1));
    expect(
      actifs.single.key,
      const Key('bouton-fermer-detail'),
      reason: 'la feuille ne déclenche rien d’autre que Fermer',
    );
    for (final e in elementsFeuille) {
      if (e.widget case final ListTile tuile) {
        expect(tuile.onTap, isNull);
      }
    }

    await tester.tap(find.text(AppTexts.fermer));
    await tester.pumpAndSettle();
    expect(find.text(AppTexts.auditDetailTitre), findsNothing);
  });

  testWidgets('auteur supprimé : étiquette, pas l’id', (tester) async {
    final alice = await utilisateur('Alice');
    await tracer(
      objet: 'Personne',
      objetId: 1,
      auteur: alice,
      date: DateTime(2026, 12, 10),
    );
    await db.delete(db.utilisateurs).go();
    await boot(tester);
    expect(find.textContaining(AppTexts.utilisateurSupprime), findsOneWidget);
    expect(find.textContaining(' #'), findsNothing);
  });

  testWidgets(
    'entrée Plus « Journal d’audit » n’est plus bientôt : tap → S25',
    (tester) async {
      // Coque déverrouillée par le helper (task 6) : session simulée avec
      // PIN, verrou levé — sans changer le sens du test.
      await coqueDeverrouillee(tester, container);

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(AppTexts.plus),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bientôt disponible'), findsNothing);

      await tester.scrollUntilVisible(
        find.text(AppTexts.journalAudit),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(AppTexts.journalAudit).last);
      await tester.pumpAndSettle();

      expect(find.byType(AuditPage), findsOneWidget);
      expect(find.text(AppTexts.auditFiltreObjet), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('après un renommage via l’app, la ligne apparaît sans '
      'rechargement', (tester) async {
    await boot(tester);
    expect(find.text('nom : Rakoto → Rakotoarivelo'), findsNothing);

    // Renommage réel par le service (l'écriture passe par le journal).
    await session();
    final annuaire = container.read(familleServiceProvider);
    final creee = await annuaire.creerFamille(
      nom: 'Rakoto',
      membres: const [],
      dateEntree: DateTime(2026, 1, 5),
    );
    await annuaire.changerNomFamille(
      familleId: creee.famille.id!,
      nouveauNom: 'Rakotoarivelo',
      auteur: annuaire.auteur,
      date: DateTime(2026, 12, 21),
    );
    await tester.pumpAndSettle();

    // Le watch réactif pousse la nouvelle ligne : aucun rechargement manuel.
    expect(find.text('nom : Rakoto → Rakotoarivelo'), findsOneWidget);
  });

  testWidgets('règle 31 : le filtre objet propose « Session » et ne garde que '
      'les écritures de session', (tester) async {
    await session();
    final alice = await utilisateur('Alice');
    await tracer(
      objet: 'Famille',
      objetId: 1,
      auteur: alice,
      date: DateTime(2026, 12, 20),
    );
    await boot(tester);

    // Le chip existe parmi les objets filtrables (liste élargie en 6.4).
    expect(find.byKey(const Key('filtre-objet-session')), findsOneWidget);
    expect(find.text(AppTexts.auditObjetSession), findsWidgets);

    await tester.tap(find.byKey(const Key('filtre-objet-session')));
    await tester.pumpAndSettle();

    // Les deux écritures de la session (création + validation) restent, la
    // ligne Famille tombe. Le résumé de la création est le motif lisible.
    expect(
      find.text('Session « Session 2026 » créée (12 mois)'),
      findsOneWidget,
    );
    expect(find.text('statut : brouillon → active'), findsOneWidget);
    expect(find.byKey(const Key('ligne-audit-4')), findsNothing);
  });
}
