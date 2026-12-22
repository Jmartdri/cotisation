import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// Repères du semis : octobre soldé EN ENTIER par un encaissement réel,
/// crédit existant — le marbre S07 rejoué aux montants du semis.
typedef Semis = ({
  int f,
  int s,
  int idRana,
  int mOct,
  int mNov,
  int oOct,
  int oNov,
});

/// S07 (6.5, tâche 4) — feuille « Corriger le mois » : aperçu live interrupteur
/// éteint (« Excédent libéré vers le crédit »), SimulationCard 4 lignes aux
/// valeurs LUES du semis une fois l'interrupteur allumé, « Le mois sera
/// annulé. » quand le montant égale le dû net, libellés « Corriger {m} » /
/// « Corriger et rembourser {m} », garde crédit insuffisant (bouton désactivé)
/// et avertissement arriérés non bloquant (C2 provisoire). Parcours complet
/// relu en base : ajustement + décaissement + deux lignes d'audit.
void main() {
  late AppDatabase db;
  late ProviderContainer container;
  final maintenant = DateTime(2026, 11, 20);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => maintenant),
      ]),
    );
  });

  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await coqueDeverrouillee(tester, container);
  }

  /// Ouvre S06 du mois [moisId] depuis l'onglet Mois, puis S07 par le bouton.
  Future<void> ouvrirS07(WidgetTester tester, int familleId, int moisId) async {
    await boot(tester);
    container.read(navigateurProvider).pousser('/familles/$familleId');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('ligne-mois-$moisId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('bouton-corriger-mois')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('feuille-corriger-mois')), findsOneWidget);
  }

  // --- Semis : mêmes briques que mois_s05_s06_test -----------------------------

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

  Future<int> mois(int sessionId, int sequence, DateTime debut) => db
      .into(db.sessionMois)
      .insert(
        SessionMoisCompanion.insert(
          sessionId: sessionId,
          sequence: sequence,
          mois: MoisCalendaire.fromDateTime(debut),
          debut: debut,
          fin: DateTime(debut.year, debut.month + 1, 0),
          statut: StatutSessionMois.ouvert,
        ),
      );

  Future<int> bareme(int sessionId, int montant) => db
      .into(db.baremes)
      .insert(
        BaremesCompanion.insert(
          sessionId: sessionId,
          montant: montant,
          dateDebut: DateTime(2026, 1, 1),
        ),
      );

  Future<int> famille(String nom) => db
      .into(db.familles)
      .insert(
        FamillesCompanion.insert(
          nom: nom,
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

  Future<int> adherer(int personneId, int familleId) => db
      .into(db.adhesionFamilles)
      .insert(
        AdhesionFamillesCompanion.insert(
          personneId: personneId,
          familleId: familleId,
          debut: DateTime(2026, 1, 1),
          debutEffet: DateTime(2026, 1, 1),
        ),
      );

  Future<int> obliger({
    required int adhesionId,
    required int moisId,
    required int baremeId,
    required int effectif,
    required int du,
  }) => db
      .into(db.obligationMensuelles)
      .insert(
        ObligationMensuellesCompanion.insert(
          adhesionCotisationId: adhesionId,
          sessionMoisId: moisId,
          baremeId: baremeId,
          effectif: effectif,
          montantDue: du,
          statut: StatutObligation.enAttente,
        ),
      );

  /// Encaissement RÉEL (VersementService + FIFO) : jamais de peinture.
  Future<void> encaisser(int familleId, int personneId, int montant) =>
      container
          .read(versementServiceProvider)
          .encaisser(
            familleId: familleId,
            payeurPersonneId: personneId,
            montant: Montant.positif(montant),
            date: DateTime(2026, 11, 12),
            encaissePar: 1,
          );

  /// Racine commune : Rakoto à 4 têtes, octobre et novembre figés à 40 000.
  Future<Semis> baseSemis() async {
    final s = await session();
    final bar = await bareme(s, 10000);
    final mOct = await mois(s, 10, DateTime(2026, 10, 1));
    final mNov = await mois(s, 11, DateTime(2026, 11, 1));
    final f = await famille('Rakoto');
    final ac = await cotiser(f, s);
    final rana = await personne('Rana');
    await adherer(rana, f);
    await adherer(await personne('Bina'), f);
    await adherer(await personne('Vola'), f);
    await adherer(await personne('Dana'), f);
    final oOct = await obliger(
      adhesionId: ac,
      moisId: mOct,
      baremeId: bar,
      effectif: 4,
      du: 40000,
    );
    final oNov = await obliger(
      adhesionId: ac,
      moisId: mNov,
      baremeId: bar,
      effectif: 4,
      du: 40000,
    );
    return (
      f: f,
      s: s,
      idRana: rana,
      mOct: mOct,
      mNov: mNov,
      oOct: oOct,
      oNov: oNov,
    );
  }

  /// Semis marbre : 95 000 réellement encaissés → les deux mois soldés EN
  /// ENTIER (40 000 chacun), crédit 15 000. Octobre sera corrigé.
  Future<Semis> semisMarbre() async {
    final r = await baseSemis();
    await encaisser(r.f, r.idRana, 95000);
    return r;
  }

  /// Semis avec arriéré : 50 000 encaissés → octobre soldé, novembre
  /// 10 000/40 000 partiel, crédit 0 (garde crédit + avertissement C2).
  Future<Semis> semisAvecArriere() async {
    final r = await baseSemis();
    await encaisser(r.f, r.idRana, 50000);
    return r;
  }

  /// Saisie du montant au pavé (à l'intérieur de la feuille S07 seulement).
  Future<void> saisir(WidgetTester tester, int montant) async {
    final feuille = find.byKey(const Key('feuille-corriger-mois'));
    final effacer = find.descendant(
      of: feuille,
      matching: find.byTooltip('Effacer'),
    );
    for (var i = 0; i < 10; i++) {
      await tester.tap(effacer);
      await tester.pump();
    }
    for (final c in montant.toString().split('')) {
      await tester.tap(
        find.descendant(of: feuille, matching: find.text(c).last),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<void> taperMotif(WidgetTester tester, String key) => tester.tap(
    find.descendant(
      of: find.byKey(const Key('feuille-corriger-mois')),
      matching: find.byKey(Key(key)),
    ),
  );

  Future<void> valider(WidgetTester tester) => tester.tap(
    find.descendant(
      of: find.byKey(const Key('feuille-corriger-mois')),
      matching: find.byKey(const Key('bouton-valider-correction')),
    ),
  );

  FilledButton bouton(WidgetTester tester) => tester.widget<FilledButton>(
    find.descendant(
      of: find.byKey(const Key('feuille-corriger-mois')),
      matching: find.byKey(const Key('bouton-valider-correction')),
    ),
  );

  Future<Map<String, Object?>> obligationLue(int obligationId) async {
    final row = await db
        .customSelect(
          'SELECT montant_due, montant_paye, statut, '
          '  (SELECT COALESCE(SUM(montant), 0) FROM ajustements_obligations '
          '     WHERE obligation_id = o.id AND statut = ?) as aj '
          'FROM obligation_mensuelles o WHERE id = ?',
          variables: [
            Variable<String>(StatutEcriture.valide.name),
            Variable<int>(obligationId),
          ],
        )
        .getSingle();
    return {
      'duNet': row.read<int>('montant_due') - row.read<int>('aj'),
      'paye': row.read<int>('montant_paye'),
      'statut': row.read<String>('statut'),
    };
  }

  Future<int> soldeLu(int familleId) async {
    final row = await db
        .customSelect(
          'SELECT credit FROM solde_famille WHERE famille_id = ?',
          variables: [Variable<int>(familleId)],
        )
        .getSingle();
    return row.read<int>('credit');
  }

  Future<List<JournalAuditRow>> lignesAuditS07() => (db.select(
    db.journalAudits,
  )..where((t) => t.objet.isIn(const ['Ajustement', 'Decaissement']))).get();

  // --- 1. Marbre complet : parcours avec remboursement, base relue --------------

  testWidgets(
    'S07 marbre : simulation 4 lignes aux valeurs du semis, « Corriger et '
    'rembourser 15 000 Ar » → ajustement + décaissement + 2 lignes d’audit, '
    'S06 et l’onglet Mois rafraîchis',
    (tester) async {
      final r = await semisMarbre();
      await ouvrirS07(tester, r.f, r.mOct);
      final feuille = find.byKey(const Key('feuille-corriger-mois'));

      // En-tête : « Corriger octobre 2026 » + « Dû net 40 000 Ar · payé
      // 40 000 Ar » (dû net et payé LUS — mois soldé en entier par le semis).
      expect(
        find.descendant(
          of: feuille,
          matching: find.text(AppTexts.corrigerMoisTitre('octobre 2026')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: feuille,
          matching: find.text(
            AppTexts.duNetPaye(
              AppFormats.montant(40000),
              AppFormats.montant(40000),
            ),
          ),
        ),
        findsOneWidget,
      );

      // Saisie 15 000 + motif : l'aperçu interrupteur éteint est la ligne du
      // marbre « Dû net 40 000 Ar → 25 000 Ar. Excédent libéré… ».
      await saisir(tester, 15000);
      await taperMotif(tester, 'motif-tarif');
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: feuille,
          matching: find.text(
            AppTexts.apercuLiberation(
              AppFormats.montant(40000),
              AppFormats.montant(25000),
              AppFormats.montant(15000),
            ),
          ),
        ),
        findsOneWidget,
      );

      // Interrupteur allumé → SimulationCard 4 lignes, crédit RÉEL du semis.
      await tester.tap(
        find.descendant(
          of: feuille,
          matching: find.byKey(const Key('interrupteur-rembourser')),
        ),
      );
      await tester.pumpAndSettle();
      for (final (ligneKey, label, valeur) in [
        ('sim-credit-actuel', AppTexts.ligneCreditActuel, 15000),
        ('sim-apres-liberation', AppTexts.ligneApresLiberation, 30000),
        ('sim-apres-remboursement', AppTexts.ligneApresRemboursement, 15000),
        ('sim-sortie-caisse', AppTexts.ligneSortieCaisse, 15000),
      ]) {
        final ligne = find.descendant(
          of: feuille,
          matching: find.byKey(const Key('simulation-corriger')),
        );
        expect(ligne, findsOneWidget);
        expect(
          find.descendant(of: ligne, matching: find.text(label)),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.descendant(
              of: feuille,
              matching: find.byKey(Key(ligneKey)),
            ),
            matching: find.text(AppFormats.montant(valeur)),
          ),
          findsOneWidget,
        );
      }

      // Libellé N2 + validation.
      expect(
        find.descendant(
          of: feuille,
          matching: find.text(
            AppTexts.corrigerBouton(
              AppFormats.montant(15000),
              rembourser: true,
            ),
          ),
        ),
        findsOneWidget,
      );
      final auditAvant = (await lignesAuditS07()).length;
      await valider(tester);
      await tester.pumpAndSettle();

      // Snack de succès et la feuille se referme (S06 reste, rafraîchie).
      expect(find.byKey(const Key('feuille-corriger-mois')), findsNothing);
      expect(find.text(AppTexts.moisCorrigeRembourse), findsOneWidget);

      // Base relue : ajustement 15 000 valide LIÉ à un décaissement
      // rembourse_cotisation 15 000 valide ; obligation 25 000/25 000 soldée ;
      // crédit revenu à 15 000 (30 000 libérés − 15 000 sortis) ; DEUX lignes
      // d'audit de plus (Ajustement + Decaissement).
      final obl = await obligationLue(r.oOct);
      expect(
        (obl['duNet'], obl['paye'], obl['statut']),
        (25000, 25000, 'solde'),
      );
      final ajust = await (db.select(
        db.ajustementsObligations,
      )..where((t) => t.obligationId.equals(r.oOct))).get();
      expect(ajust.single.montant, 15000);
      expect(ajust.single.statut, StatutEcriture.valide);
      expect(ajust.single.motif, 'Erreur de tarif');
      expect(ajust.single.decaissementId, isNotNull);
      final deca = await db.select(db.decaissements).get();
      expect(deca.single.motif, MotifDecaissement.rembourseCotisation);
      expect(deca.single.montant, 15000);
      expect(deca.single.statut, StatutEcriture.valide);
      expect(deca.single.familleId, r.f); // bénéficiaire = la famille
      final audit = await lignesAuditS07();
      expect(audit.length, auditAvant + 2);
      expect(
        audit.map((l) => l.objet),
        containsAll(['Ajustement', 'Decaissement']),
      );
      expect(await soldeLu(r.f), 15000);

      // S06 rafraîchie (25 000 Ar relus) et onglet Mois toujours peint.
      expect(
        find.descendant(
          of: find.byKey(const Key('feuille-mois-detail')),
          matching: find.text(AppFormats.montant(25000)),
        ),
        findsWidgets,
      );
      expect(find.byKey(Key('ligne-mois-${r.mOct}')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 2. Interrupteur éteint : baisse seule, excédent conservé ------------------

  testWidgets(
    'S07 sans remboursement : libellé « Corriger 15 000 Ar », un ajustement '
    'seul en base, crédit 30 000 conservé, aucun décaissement',
    (tester) async {
      final r = await semisMarbre();
      await ouvrirS07(tester, r.f, r.mOct);

      await saisir(tester, 15000);
      await taperMotif(tester, 'motif-effectif');
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('feuille-corriger-mois')),
          matching: find.text(
            AppTexts.corrigerBouton(AppFormats.montant(15000)),
          ),
        ),
        findsOneWidget,
      );
      await valider(tester);
      await tester.pumpAndSettle();
      expect(find.text(AppTexts.moisCorrige), findsOneWidget);

      final obl = await obligationLue(r.oOct);
      expect((obl['duNet'], obl['paye']), (25000, 25000));
      expect(await db.select(db.decaissements).get(), isEmpty);
      expect(await soldeLu(r.f), 30000); // 15 000 libérés, rien ne sort
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 3. Montant = dû net : « Le mois sera annulé. » ----------------------------

  testWidgets(
    'S07 : montant = dû net → « Le mois sera annulé. » et obligation annulée '
    'en base (annulation implicite, net à 0)',
    (tester) async {
      final r = await semisMarbre();
      await ouvrirS07(tester, r.f, r.mOct);

      await saisir(tester, 40000);
      await taperMotif(tester, 'motif-commercial');
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('feuille-corriger-mois')),
          matching: find.text(AppTexts.moisSerAnnule),
        ),
        findsOneWidget,
      );
      await valider(tester);
      await tester.pumpAndSettle();
      final obl = await obligationLue(r.oOct);
      expect((obl['duNet'], obl['statut']), (0, 'annulee'));
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 4. Garde crédit insuffisant + avertissement arriérés (C2) -----------------

  testWidgets(
    'S07 garde : remboursement que la libération ne couvre pas → message '
    '« Crédit insuffisant après libération : {x} disponibles » et bouton '
    'désactivé ; l’arriéré affiche un avertissement non bloquant (C2)',
    (tester) async {
      // Novembre partiel 10 000/40 000, crédit 0 : retirer 15 000 laisse un
      // dû de 25 000 au-dessus du payé → libération nulle, 0 disponible.
      final r = await semisAvecArriere();
      await ouvrirS07(tester, r.f, r.mNov);
      final feuille = find.byKey(const Key('feuille-corriger-mois'));

      // C2 provisoire : 30 000 d'arriéré (novembre lui-même) → avertissement,
      // jamais un blocage.
      expect(
        find.descendant(
          of: feuille,
          matching: find.byKey(const Key('avertissement-arriere')),
        ),
        findsOneWidget,
      );

      await saisir(tester, 15000);
      await taperMotif(tester, 'motif-tarif');
      await tester.tap(
        find.descendant(
          of: feuille,
          matching: find.byKey(const Key('interrupteur-rembourser')),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: feuille,
          matching: find.text(
            AppTexts.creditInsuffisantApresLiberation(AppFormats.montant(0)),
          ),
        ),
        findsOneWidget,
      );
      expect(bouton(tester).onPressed, isNull);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 5. Motif « Autre » : texte libre obligatoire -------------------------------

  testWidgets(
    'S07 motif Autre : le texte libre apparaît et conditionne le bouton ; '
    'c’est lui qui est tracé sur l’ajustement',
    (tester) async {
      final r = await semisMarbre();
      await ouvrirS07(tester, r.f, r.mOct);
      final feuille = find.byKey(const Key('feuille-corriger-mois'));

      await saisir(tester, 10000);
      await taperMotif(tester, 'motif-autre');
      await tester.pumpAndSettle();
      final champ = find.descendant(
        of: feuille,
        matching: find.byKey(const Key('champ-motif-libre')),
      );
      expect(champ, findsOneWidget);
      // Bouton désactivé tant que le texte libre est vide.
      expect(bouton(tester).onPressed, isNull);
      await tester.enterText(champ, 'Geste exceptionnel');
      await tester.pumpAndSettle();
      expect(bouton(tester).onPressed, isNotNull);
      await valider(tester);
      await tester.pumpAndSettle();
      final ajust = await (db.select(
        db.ajustementsObligations,
      )..where((t) => t.obligationId.equals(r.oOct))).get();
      expect(ajust.single.motif, 'Geste exceptionnel');
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 6. O6 : au-delà du dû net, refus à l'écran ----------------------------------

  testWidgets(
    'S07 baisse seule (O6) : montant > dû net → message et bouton désactivé',
    (tester) async {
      final r = await semisMarbre();
      await ouvrirS07(tester, r.f, r.mOct);

      await saisir(tester, 45000);
      await taperMotif(tester, 'motif-tarif');
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('feuille-corriger-mois')),
          matching: find.text(
            AppTexts.montantDepasseDuNet(AppFormats.montant(40000)),
          ),
        ),
        findsOneWidget,
      );
      expect(bouton(tester).onPressed, isNull);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );
}
