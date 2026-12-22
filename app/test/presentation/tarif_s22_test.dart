import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// S22 — Changer le tarif (tâche 5 de 6.4) : la feuille ne propose QUE des
/// mois à venir, l'aperçu d'impact est une arithmétique pure (aucune dette
/// touchée) et l'application passe par `changerMontant` du moteur.
/// Horloge figée au 20/11/2026 : oct./nov. semés ouverts, déc. + janv./févr.
/// 2027 à venir.
void main() {
  late AppDatabase db;
  late ProviderContainer container;
  var maintenant = DateTime(2026, 11, 20);

  setUp(() async {
    maintenant = DateTime(2026, 11, 20);
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => maintenant),
      ]),
    );
  });

  /// Boot haute (précédent accueil_s01) + navigation S20 + ouverture S22.
  Future<void> ouvrirFeuille(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await coqueDeverrouillee(tester, container);
    container.read(navigateurProvider).pousser('/plus/sessions');
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('carte-tarif')),
        matching: find.text(AppTexts.changerTarif),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('feuille-tarif')), findsOneWidget);
  }

  // --- Semis (mêmes formes que sessions_s20_test) ------------------------------

  Future<int> session(
    String libelle, {
    StatutSession statut = StatutSession.active,
    DateTime? debut,
    DateTime? fin,
    int nbMois = 12,
  }) => db
      .into(db.sessions)
      .insert(
        SessionsCompanion.insert(
          libelle: libelle,
          dateDebut: debut ?? DateTime(2026, 1, 1),
          dateFin: fin ?? DateTime(2027, 12, 31),
          nbMois: nbMois,
          statut: statut,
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

  Future<int> bareme(int sessionId, int montant, {DateTime? dateDebut}) => db
      .into(db.baremes)
      .insert(
        BaremesCompanion.insert(
          sessionId: sessionId,
          montant: montant,
          dateDebut: dateDebut ?? DateTime(2026, 1, 1),
        ),
      );

  Future<int> famille(
    String nom, {
    StatutFamille statut = StatutFamille.active,
  }) => db
      .into(db.familles)
      .insert(
        FamillesCompanion.insert(
          nom: nom,
          dateCreation: DateTime(2026, 1, 1),
          statut: statut,
        ),
      );

  Future<int> personne(String nom) =>
      db.into(db.personnes).insert(PersonnesCompanion.insert(nom: nom));

  Future<int> cotiser(
    int familleId,
    int sessionId, {
    StatutAdhesionCotisation statut = StatutAdhesionCotisation.active,
    DateTime? debutEffet,
  }) => db
      .into(db.adhesionCotisations)
      .insert(
        AdhesionCotisationsCompanion.insert(
          familleId: familleId,
          sessionId: sessionId,
          dateDebut: debutEffet ?? DateTime(2026, 1, 1),
          debutEffet: debutEffet ?? DateTime(2026, 1, 1),
          statut: statut,
        ),
      );

  Future<void> adherer(
    int personneId,
    int familleId, {
    required DateTime debutEffet,
  }) => db
      .into(db.adhesionFamilles)
      .insert(
        AdhesionFamillesCompanion.insert(
          personneId: personneId,
          familleId: familleId,
          debut: debutEffet,
          debutEffet: debutEffet,
        ),
      );

  Future<void> obliger({
    required int adhesionId,
    required int moisId,
    required int baremeId,
    required int du,
  }) => db
      .into(db.obligationMensuelles)
      .insert(
        ObligationMensuellesCompanion.insert(
          adhesionCotisationId: adhesionId,
          sessionMoisId: moisId,
          baremeId: baremeId,
          effectif: 1,
          montantDue: du,
          statut: StatutObligation.enAttente,
        ),
      );

  /// Session active : 2 mois ouverts (oct./nov. 2026) + 3 à venir (déc. 2026,
  /// janv./févr. 2027), tarif 16 000 Ar depuis janvier, effectif 5 têtes.
  Future<({int s, int bar, int oct, int nov})> semis() async {
    final s = await session('S-2026');
    final bar = await bareme(s, 16000);
    final oct = await mois(s, 10, DateTime(2026, 10, 1));
    final nov = await mois(s, 11, DateTime(2026, 11, 1));
    await mois(s, 12, DateTime(2026, 12, 1), statut: StatutSessionMois.aVenir);
    await mois(s, 13, DateTime(2027, 1, 1), statut: StatutSessionMois.aVenir);
    await mois(s, 14, DateTime(2027, 2, 1), statut: StatutSessionMois.aVenir);
    final f1 = await famille('Rakoto');
    await cotiser(f1, s);
    for (var i = 0; i < 3; i++) {
      await adherer(
        await personne('T$i'),
        f1,
        debutEffet: DateTime(2026, 1, 1),
      );
    }
    final f2 = await famille('Andria');
    await cotiser(f2, s);
    for (var i = 0; i < 2; i++) {
      await adherer(
        await personne('U$i'),
        f2,
        debutEffet: DateTime(2026, 1, 1),
      );
    }
    return (s: s, bar: bar, oct: oct, nov: nov);
  }

  /// Saisie au pavé : purge le pré-remplissage (les retours sur un champ vide
  /// sont sans effet) puis tape [montant] chiffre par chiffre.
  Future<void> saisir(WidgetTester tester, int montant) async {
    final effacer = find.byTooltip('Effacer');
    for (var i = 0; i < 12; i++) {
      await tester.tap(effacer);
      await tester.pump();
    }
    for (final c in montant.toString().split('')) {
      await tester.tap(find.text(c));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  /// Due des obligations d'un mois, en lecture directe drift.
  Future<List<int>> dusDuMois(int moisId) async {
    final lignes = await (db.select(
      db.obligationMensuelles,
    )..where((t) => t.sessionMoisId.equals(moisId))).get();
    return lignes.map((o) => o.montantDue).toList()..sort();
  }

  /// Monte jusqu'à l'apparition du snack (geste asynchrone, précédent S20).
  Future<void> attendreSnack(WidgetTester tester, String texte) async {
    var garde = 0;
    while (find.text(texte).evaluate().isEmpty && garde++ < 20) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  // --- 1. La liste des mois cibles : uniquement les mois à venir -----------------

  testWidgets(
    'feuille tarif : seuls les 3 mois à venir sont proposés, le premier est '
    'présélectionné, aucun mois ouvert',
    (tester) async {
      await semis();
      await ouvrirFeuille(tester);

      final liste = find.descendant(
        of: find.byKey(const Key('feuille-tarif')),
        matching: find.byKey(const Key('liste-mois-cible')),
      );
      expect(liste, findsOneWidget);

      // Exactement les 3 mois à venir, jamais les 2 mois ouverts.
      expect(
        find.descendant(of: liste, matching: find.byType(ChoiceChip)),
        findsNWidgets(3),
      );
      expect(
        find.descendant(
          of: liste,
          matching: find.text(AppFormats.mois(DateTime(2026, 12, 1))),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: liste,
          matching: find.text(AppFormats.mois(DateTime(2027, 1, 1))),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: liste,
          matching: find.text(AppFormats.mois(DateTime(2027, 2, 1))),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: liste,
          matching: find.text(AppFormats.mois(DateTime(2026, 10, 1))),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: liste,
          matching: find.text(AppFormats.mois(DateTime(2026, 11, 1))),
        ),
        findsNothing,
      );

      // Le premier (décembre 2026) est présélectionné, pas les suivants.
      final selectionnes = tester
          .widgetList<ChoiceChip>(
            find.descendant(of: liste, matching: find.byType(ChoiceChip)),
          )
          .map((c) => c.selected)
          .toList();
      expect(selectionnes, [true, false, false]);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 2. Aperçu d'impact recalculé live -------------------------------------------

  testWidgets(
    'impact preview : 16 000 → 20 000, écart × 5 membres, mention des mois '
    'ouverts',
    (tester) async {
      await semis();
      await ouvrirFeuille(tester);

      // Montant courant pré-rempli.
      expect(
        find.descendant(
          of: find.byKey(const Key('feuille-tarif')),
          matching: find.text(AppFormats.montant(16000)),
        ),
        findsOneWidget,
      );

      await saisir(tester, 20000);

      final apercu = find.descendant(
        of: find.byKey(const Key('feuille-tarif')),
        matching: find.byKey(const Key('impact-preview')),
      );
      expect(apercu, findsOneWidget);
      // Le titre de l'aperçu et l'exemple de la spec (espaces insécables
      // d'AppFormats compris dans les valeurs formatées).
      expect(
        find.descendant(of: apercu, matching: find.text(AppTexts.apercuEffets)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: apercu,
          matching: find.textContaining('16\u00A0000 → 20\u00A0000'),
        ),
        findsOneWidget,
      );
      // Écart affiché avec son signe, effectif du semis, impact mensuel.
      expect(
        find.descendant(
          of: apercu,
          matching: find.textContaining('+${AppFormats.montant(4000)}'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: apercu, matching: find.textContaining('5 membres')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: apercu,
          matching: find.textContaining(
            '${AppFormats.montant(20000)} par mois',
          ),
        ),
        findsOneWidget,
      );
      // Mention fixe (la règle, pas une option).
      expect(
        find.descendant(
          of: apercu,
          matching: find.text(AppTexts.moisOuvertsNonModifies),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 3. Appliquer : moteur appelé, obligations ouvertes intactes -------------------

  testWidgets(
    'appliquer à décembre : relecture baremeAppliqueAu = 20 000, snack de '
    'résultat, montants des obligations des mois ouverts identiques',
    (tester) async {
      final (:s, :bar, :oct, :nov) = await semis();
      // Obligations semées sur les deux mois ouverts (16 000 dues chacune).
      final ac = await db.select(db.adhesionCotisations).get();
      await obliger(
        adhesionId: ac.first.id,
        moisId: oct,
        baremeId: bar,
        du: 16000,
      );
      await obliger(
        adhesionId: ac.first.id,
        moisId: nov,
        baremeId: bar,
        du: 16000,
      );
      await obliger(
        adhesionId: ac.last.id,
        moisId: nov,
        baremeId: bar,
        du: 16000,
      );

      final avantOct = await dusDuMois(oct);
      final avantNov = await dusDuMois(nov);

      await ouvrirFeuille(tester);
      await saisir(tester, 20000);

      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('feuille-tarif')),
          matching: find.byKey(const Key('bouton-appliquer')),
        ),
      );
      await attendreSnack(
        tester,
        AppTexts.tarifApplique(AppFormats.mois(DateTime(2026, 12, 1))),
      );
      expect(
        find.text(
          AppTexts.tarifApplique(AppFormats.mois(DateTime(2026, 12, 1))),
        ),
        findsOneWidget,
      );
      await tester.pumpAndSettle();

      // Relecture du moteur : le nouveau barème s'applique bien au 1ᵉʳ décembre.
      final applique = await container
          .read(baremeServiceProvider)
          .baremeAppliqueAu(s, DateTime(2026, 12, 1));
      expect(applique, isNotNull);
      expect(applique!.montant.value, 20000);

      // Non-régression centrale : la feuille n'a rien réécrit sur les mois
      // ouverts (lecture directe drift, avant/après identiques).
      expect(await dusDuMois(oct), avantOct);
      expect(await dusDuMois(nov), avantNov);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 4. Fraîcheur des providers au retour sur la liste ------------------------------

  testWidgets(
    'après application, la carte tarif de S20 affiche le nouveau montant '
    '« depuis décembre »',
    (tester) async {
      await semis();
      await ouvrirFeuille(tester);
      await saisir(tester, 20000);
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('feuille-tarif')),
          matching: find.byKey(const Key('bouton-appliquer')),
        ),
      );
      await attendreSnack(
        tester,
        AppTexts.tarifApplique(AppFormats.mois(DateTime(2026, 12, 1))),
      );
      await tester.pumpAndSettle();

      // La feuille s'est refermée : on est de retour sur la liste S20.
      expect(find.byKey(const Key('feuille-tarif')), findsNothing);
      final carte = find.byKey(const Key('carte-tarif'));
      expect(carte, findsOneWidget);
      expect(
        find.descendant(
          of: carte,
          matching: find.text(
            AppTexts.tarifDepuis(
              AppFormats.montant(20000),
              AppFormats.mois(DateTime(2026, 12, 1)),
            ),
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );
}
