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

/// Tâche 7 (6.4) — polissage transverse des gestes de personnes : l'
/// `ImpactPreview` se peint AU-DESSUS du bouton d'écriture, recalculé live
/// depuis les lectures réelles, absent tant que le formulaire est incomplet ;
/// les boutons reprennent le résultat engagé (patron N2). Horloge figée au
/// 20/11/2026 : l'effet de tout événement du jour est le 1ᵉʳ décembre 2026
/// (mois de novembre ouvert, décembre à venir).
void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => DateTime(2026, 11, 20)),
      ]),
    );
  });

  void vueHaute(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  // --- Semis (mêmes formes que tarif_s22_test) -------------------------------

  Future<int> session() => db
      .into(db.sessions)
      .insert(
        SessionsCompanion.insert(
          libelle: 'S-2026',
          dateDebut: DateTime(2026, 1, 1),
          dateFin: DateTime(2027, 12, 31),
          nbMois: 24,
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
          effectif: 2,
          montantDue: du,
          statut: StatutObligation.enAttente,
        ),
      );

  /// Session active (novembre ouvert, décembre 2026 à venir), tarif 16 000,
  /// famille Rakoto à 2 têtes (Rana, Bina) avec le mois de novembre dû
  /// (32 000 Ar non payés → arriéré lu), et Vojo sans famille (candidat).
  Future<({int f, int idVojo, int idRana})> semis() async {
    final s = await session();
    final bar = await bareme(s, 16000);
    final nov = await mois(s, 11, DateTime(2026, 11, 1));
    await mois(s, 12, DateTime(2026, 12, 1), statut: StatutSessionMois.aVenir);
    final f = await famille('Rakoto');
    final adhesion = await cotiser(f, s);
    final idRana = await adherer(await personne('Rana'), f);
    await adherer(await personne('Bina'), f);
    await obliger(adhesionId: adhesion, moisId: nov, baremeId: bar, du: 32000);
    final idVojo = await personne('Vojo');
    return (f: f, idVojo: idVojo, idRana: idRana);
  }

  Future<void> ouvrirFiche(WidgetTester tester, int familleId) async {
    await coqueDeverrouillee(tester, container);
    container.read(navigateurProvider).pousser('/familles/$familleId');
    await tester.pumpAndSettle();
  }

  /// Monte jusqu'à l'apparition du snack (geste asynchrone, précédent S22).
  Future<void> attendreSnack(WidgetTester tester, String texte) async {
    var garde = 0;
    while (find.text(texte).evaluate().isEmpty && garde++ < 20) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Tap fiable d'un bouton bas de page : on l'amène dans le viewport d'abord
  /// (le tap raté sans `ensureVisible` ne lève qu'un warning sous test).
  Future<void> tapKey(WidgetTester tester, Key key) async {
    final bouton = find.byKey(key);
    await tester.ensureVisible(bouton);
    await tester.pumpAndSettle();
    await tester.tap(bouton);
    await tester.pumpAndSettle();
  }

  Future<void> laisserPartirSnack(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  /// Ouvre le menu d'actions du membre dont le nom est dans la même ligne.
  Future<void> menuMembre(WidgetTester tester, String nom) async {
    final ligne = find.ancestor(
      of: find.text(nom),
      matching: find.byType(ListTile),
    );
    await tester.tap(
      find.descendant(
        of: ligne.last,
        matching: find.byType(PopupMenuButton<String>),
      ),
    );
    await tester.pumpAndSettle();
  }

  // --- S03 : création de famille ---------------------------------------------

  testWidgets(
    'S03 : pas d\'aperçu sur formulaire vide, aperçu des lectures avant de '
    'valider, bouton « Créer la famille »',
    (tester) async {
      await semis();
      vueHaute(tester);
      await coqueDeverrouillee(tester, container);
      container.read(navigateurProvider).pousser('/familles/nouvelle');
      await tester.pumpAndSettle();

      // Formulaire vide : aucune carte d'effets (rien à promettre encore).
      expect(find.byKey(const Key('impact-preview')), findsNothing);

      await tester.enterText(
        find.byKey(const Key('champ-nom-famille')),
        'Rabe',
      );
      await tester.enterText(
        find.byKey(const Key('champ-recherche-membre')),
        'Kro',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('creer-personne-a-la-volee')));
      await tester.pumpAndSettle();

      // Un membre choisi : T13 (terrain 29/12) — le formulaire ne fait QUE
      // créer, la carte d'aperçu vit à l'étape suivante (feuille « Inscrire
      // à la session ») ouverte par le bouton Créer. Les lectures du semis
      // (1 tête × 16 000) s'y peignent, avant toute inscription.
      await tapKey(tester, const Key('bouton-enregistrer-famille'));
      expect(find.byKey(const Key('feuille-inscrire-session')), findsOneWidget);
      final apercu = find.byKey(const Key('impact-preview'));
      expect(apercu, findsOneWidget);
      expect(
        find.descendant(
          of: apercu,
          matching: find.textContaining('Première facture : décembre 2026'),
        ),
        findsOneWidget,
      );
      // Bouton final de la spec S03 (le Créer a mené à l'étape suivante).
      expect(find.text(AppTexts.creerLaFamille), findsNothing);

      // Relecture du port : la famille est créée (l'épreuve est en base).
      final creees = await (db.select(
        db.familles,
      )..where((t) => t.nom.equals('Rabe'))).get();
      expect(creees, hasLength(1));
      expect(creees.single.statut, StatutFamille.active);
      // Refermer l'étape 2 (feuille ouverte par le Créer) avant la coque.
      await tester.tap(find.byKey(const Key('bouton-inscrire-confirmer')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  testWidgets(
    'S09 : pas d\'aperçu sans personne choisie ; choisir rend l\'effet du '
    'moteur et « Ajouter Vojo », le tap écrit',
    (tester) async {
      vueHaute(tester);
      final semis1 = await semis();
      await ouvrirFiche(tester, semis1.f);
      // Hub S04 (6.5) : l'ajout de membre passe par la feuille « + Membre ».
      await tester.tap(find.byKey(const Key('bouton-ajouter-membre')));
      await tester.pumpAndSettle();

      // Aucun candidat choisi : pas de carte.
      expect(find.byKey(const Key('impact-preview')), findsNothing);

      await tester.enterText(
        find.byKey(const Key('champ-ajouter-membre')),
        'Vojo',
      );
      await tester.pumpAndSettle();
      await tapKey(tester, Key('ajouter-personne-${semis1.idVojo}'));

      final apercu = find.byKey(const Key('impact-preview'));
      expect(apercu, findsOneWidget);
      // Effet choisi par le moteur (1ᵉʳ suivant = décembre, premier mois non
      // ouvert) ; dû = 2 têtes lues × 16 000 → 3 × 16 000.
      expect(
        find.descendant(
          of: apercu,
          matching: find.textContaining('1ᵉʳ décembre 2026'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: apercu,
          matching: find.textContaining('32\u00A0000 → 48\u00A0000 Ar'),
        ),
        findsOneWidget,
      );
      // Bouton-résultat : la personne engagée est dans le libellé.
      expect(find.text(AppTexts.ajouterMembreNom('Vojo')), findsOneWidget);

      await tapKey(tester, const Key('bouton-confirmer-ajouter-membre'));
      await attendreSnack(
        tester,
        AppTexts.membreComptera(DateTime(2026, 12, 1)),
      );
      expect(
        find.text(AppTexts.membreComptera(DateTime(2026, 12, 1))),
        findsWidgets,
      );
      await laisserPartirSnack(tester);
      // La feuille s'est refermée sur l'écriture : le membre rejoint la liste
      // de l'onglet Membres (hub S04).
      await tester.tap(find.byKey(const Key('onglet-membres')));
      await tester.pumpAndSettle();
      expect(find.text('Vojo'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- S10 : retirer un membre ----------------------------------------------------

  testWidgets(
    'S10 : aperçu absent avant le motif, « compte encore pour novembre » '
    'après, bouton « Retirer Rana » qui écrit',
    (tester) async {
      final semis1 = await semis();
      await ouvrirFiche(tester, semis1.f);
      // Hub S04 (6.5) : les lignes de membres sont dans l'onglet Membres.
      await tester.tap(find.byKey(const Key('onglet-membres')));
      await tester.pumpAndSettle();

      await menuMembre(tester, 'Rana');
      await tester.tap(find.text(AppTexts.retirerMembre));
      await tester.pumpAndSettle();

      // Feuille ouverte sans motif : formulaire incomplet, pas d'aperçu.
      expect(find.byKey(const Key('impact-preview')), findsNothing);
      expect(find.byKey(const Key('bouton-confirmer-retrait')), findsOneWidget);
      // Bouton-résultat : la personne retirée est dans le libellé.
      expect(find.text(AppTexts.retirerMembreNom('Rana')), findsOneWidget);

      await tester.tap(find.byKey(const Key('motif-retrait')));
      await tester.pumpAndSettle();

      final apercu = find.byKey(const Key('impact-preview'));
      expect(apercu, findsOneWidget);
      expect(
        find.descendant(
          of: apercu,
          matching: find.textContaining('Compte encore pour novembre 2026'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: apercu,
          matching: find.textContaining('32\u00A0000 → 16\u00A0000 Ar'),
        ),
        findsOneWidget,
      );

      await tapKey(tester, const Key('bouton-confirmer-retrait'));
      await attendreSnack(tester, AppTexts.membreRetire);
      await tester.pumpAndSettle();
      // Relecture du moteur : l'adhésion est close au 1ᵉʳ novembre — fin
      // inclusive, novembre est le dernier mois compté (règle 6 neuve, 6.7 ;
      // « compte encore pour novembre » à l'écran dit la même chose).
      final closee = await (db.select(
        db.adhesionFamilles,
      )..where((t) => t.id.equals(semis1.idRana))).getSingle();
      expect(closee.finEffet, DateTime(2026, 11, 1));
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- S12 : marquer la sortie -------------------------------------------------------

  testWidgets(
    'S12 : la confirmation rend les conséquences lues (mois dû, arriérés) '
    'au-dessus du bouton, puis la sortie est effective',
    (tester) async {
      final semis1 = await semis();
      await ouvrirFiche(tester, semis1.f);

      // Hub S04 (6.5) : « Marquer sortie » est entré dans le menu ⋯.
      await tester.tap(find.byKey(const Key('menu-plus-famille')));
      await tester.pumpAndSettle();
      await tapKey(tester, const Key('marquer-sortie'));

      // S12 (6.5 T6) : la confirmation est une feuille haute dont les trois
      // cartes rendent les conséquences LUES, au-dessus du bouton.
      expect(find.byKey(const Key('feuille-resiliation')), findsOneWidget);
      final cartes = find.byKey(const Key('cartes-consequences'));
      expect(cartes, findsOneWidget);
      // Dernier mois dû : le mois courant (novembre), dû en entier.
      expect(
        find.descendant(
          of: find.byKey(const Key('carte-dernier-mois-du')),
          matching: find.textContaining(
            'novembre 2026 (le mois de résiliation est dû en entier)',
          ),
        ),
        findsOneWidget,
      );
      // Arriéré : l'obligation de novembre non payée, lue (pas ressaisie).
      expect(
        find.descendant(
          of: find.byKey(const Key('carte-arrieres-resiliation')),
          matching: find.textContaining(AppFormats.montant(32000)),
        ),
        findsOneWidget,
      );
      // Pas de crédit au semis : la carte crédit est sobre (« aucun crédit »).
      expect(
        find.descendant(
          of: find.byKey(const Key('carte-credit-resiliation')),
          matching: find.text(AppTexts.sortieAucunCredit),
        ),
        findsOneWidget,
      );

      // Le bouton d'alerte passe par le ConfirmSheet avant que le moteur écrive.
      await tapKey(tester, const Key('bouton-resilier-famille'));
      await tester.tap(
        find.widgetWithText(FilledButton, AppTexts.marquerSortie),
      );
      await tester.pumpAndSettle();
      await attendreSnack(tester, AppTexts.familleSortieMarquee);
      await tester.pumpAndSettle();
      // Relecture du port : la famille est passée en sortie (règle 10).
      final sortie = await (db.select(
        db.familles,
      )..where((t) => t.id.equals(semis1.f))).getSingle();
      expect(sortie.statut, StatutFamille.sortie);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );
}
