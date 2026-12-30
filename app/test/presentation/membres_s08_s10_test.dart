import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/core/theme/app_colors.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// S08/S09/S10 + D36 (6.5 T5) — onglet Membres conforme (en-tête effectif
/// projeté, chips d'événement, « Modifier la personne », anciens membres),
/// ajout harmonisé (famille actuelle du candidat, transfert prérempli,
/// événement tardif → S07), retirer la dernière tête → feuille résiliation,
/// transfert à double aperçu F/G + dernière tête → case « Résilier F », et
/// interrupteur D36 de S03. Horloge figée au 10/03/2026 : janvier-mars 2026
/// ouverts, avril 2026 = premier mois non ouvert ; tarif 16 000.
void main() {
  late AppDatabase db;
  late ProviderContainer container;
  final maintenant = DateTime(2026, 3, 10);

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

  Future<void> ouvrirFiche(WidgetTester tester, int familleId) async {
    await boot(tester);
    container.read(navigateurProvider).pousser('/familles/$familleId');
    await tester.pumpAndSettle();
  }

  Future<void> ouvrirMembres(WidgetTester tester, int familleId) async {
    await ouvrirFiche(tester, familleId);
    await tester.tap(find.byKey(const Key('onglet-membres')));
    await tester.pumpAndSettle();
  }

  // --- Semis (mêmes formes que famille_hub_s04_test) ---------------------------

  Future<int> session({StatutSession statut = StatutSession.active}) => db
      .into(db.sessions)
      .insert(
        SessionsCompanion.insert(
          libelle: 'S-2026',
          dateDebut: DateTime(2026, 1, 1),
          dateFin: DateTime(2027, 3, 31),
          nbMois: 15,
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

  Future<void> moisSession() async {
    final s = await (db.select(db.sessions)).getSingle();
    await mois(s.id, 1, DateTime(2026, 1, 1));
    await mois(s.id, 2, DateTime(2026, 2, 1));
    await mois(s.id, 3, DateTime(2026, 3, 1));
    await mois(s.id, 4, DateTime(2026, 4, 1), statut: StatutSessionMois.aVenir);
  }

  Future<int> bareme(int sessionId, int montant) => db
      .into(db.baremes)
      .insert(
        BaremesCompanion.insert(
          sessionId: sessionId,
          montant: montant,
          dateDebut: DateTime(2026, 1, 1),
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

  Future<int> adherer(
    int personneId,
    int familleId, {
    DateTime? debutEffet,
    DateTime? finEffet,
    MotifFinAdhesion? motifFin,
  }) => db
      .into(db.adhesionFamilles)
      .insert(
        AdhesionFamillesCompanion.insert(
          personneId: personneId,
          familleId: familleId,
          debut: debutEffet ?? DateTime(2026, 1, 1),
          debutEffet: debutEffet ?? DateTime(2026, 1, 1),
          finEffet: Value(finEffet),
          motifFin: Value(motifFin),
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

  /// Session active + barème 16 000 + janv./févr./mars ouverts, avril à venir.
  Future<({int s, int bar})> socle() async {
    final s = await session();
    final bar = await bareme(s, 16000);
    await moisSession();
    return (s: s, bar: bar);
  }

  /// Monte jusqu'à l'apparition du snack (geste asynchrone, précédent S22).
  Future<void> attendreSnack(WidgetTester tester, String texte) async {
    var garde = 0;
    while (find.text(texte).evaluate().isEmpty && garde++ < 20) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> laisserPartirSnack(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(key));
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

  String sansUnite(String montant) => montant.replaceFirst('\u00A0Ar', '');

  // --- 1. S08 : en-tête effectif projeté + chips d'événement --------------------

  testWidgets(
    'S08 : « Effectif actuel 3 · au 1ᵉʳ avril 2026 → 4 » (valeurs du semis) et '
    'chip verte « arrive le 1ᵉʳ avril » sur l\'adhésion à effet futur',
    (tester) async {
      final socle1 = await socle();
      final f = await famille('Rakoto');
      await cotiser(f, socle1.s);
      await adherer(await personne('Rana'), f);
      await adherer(await personne('Bina'), f);
      await adherer(await personne('Tojo'), f);
      await adherer(
        await personne('Vojo'),
        f,
        debutEffet: DateTime(2026, 4, 1),
      );
      await ouvrirMembres(tester, f);

      // En-tête : effectif actuel LU (3 têtes au 1ᵉʳ mars) + effectif projeté
      // au 1ᵉʳ du prochain mois non ouvert (4) — même source que le bandeau T2.
      final entete = find.byKey(const Key('entete-effectif-s08'));
      expect(entete, findsOneWidget);
      expect(
        find.descendant(
          of: entete,
          matching: find.text(AppTexts.effectifEnTeteS08(3, 'avril 2026', 4)),
        ),
        findsOneWidget,
      );

      // Chip d'arrivée (verte) + « depuis avril 2026 » sur la ligne de Vojo.
      final chip = find.byKey(const Key('chip-arrive-4'));
      expect(chip, findsOneWidget);
      expect(
        find.descendant(
          of: chip,
          matching: find.text(AppTexts.chipMembreArrive(DateTime(2026, 4, 1))),
        ),
        findsOneWidget,
      );
      final s = AppSemantiques.de(tester.element(chip));
      expect(
        tester.widget<Chip>(chip).backgroundColor,
        s.entree.withValues(alpha: 0.15),
      );
      expect(
        find.text(AppTexts.depuisLe(AppFormats.mois(DateTime(2026, 4, 1)))),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  testWidgets(
    'S08 : chip ambrée « quitte le 1ᵉʳ avril » sur la ligne du membre parti à '
    'effet futur (il compte encore ce mois-ci)',
    (tester) async {
      final socle1 = await socle();
      final f = await famille('Andria');
      await cotiser(f, socle1.s);
      await adherer(await personne('Rana'), f);
      await adherer(
        await personne('Bina'),
        f,
        finEffet: DateTime(2026, 4, 1),
        motifFin: MotifFinAdhesion.retrait,
      );
      await ouvrirMembres(tester, f);

      final chip = find.byKey(const Key('chip-quitte-2'));
      expect(chip, findsOneWidget);
      expect(
        find.descendant(
          of: chip,
          matching: find.text(AppTexts.chipMembreQuitte(DateTime(2026, 4, 1))),
        ),
        findsOneWidget,
      );
      final s = AppSemantiques.de(tester.element(chip));
      expect(
        tester.widget<Chip>(chip).backgroundColor,
        s.attention.withValues(alpha: 0.15),
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 2. Menu de ligne : « Modifier la personne » → fiche S24 ------------------

  testWidgets(
    'S08 : « Modifier la personne » du menu de ligne arrive sur la fiche S24 '
    'de la personne',
    (tester) async {
      final socle1 = await socle();
      final f = await famille('Rakoto');
      await cotiser(f, socle1.s);
      final idRana = await personne('Rana');
      await adherer(idRana, f);
      await ouvrirMembres(tester, f);

      await menuMembre(tester, 'Rana');
      expect(find.byKey(const Key('menu-modifier-personne')), findsOneWidget);
      await tester.tap(find.text(AppTexts.modifierLaPersonne));
      await tester.pumpAndSettle();

      // Fiche S24 : identité + famille actuelle (lecture S24 existante).
      expect(find.text('Rana'), findsOneWidget);
      expect(find.byKey(const Key('famille-actuelle')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('famille-actuelle')),
          matching: find.text('Rakoto'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 3. Section repliée « Anciens membres » ------------------------------------

  testWidgets(
    'S08 : membre déjà parti (fin d\'effet atteinte) absent de la liste '
    'principale, listé dans « Anciens membres » avec période et motif',
    (tester) async {
      final socle1 = await socle();
      final f = await famille('Beta');
      await cotiser(f, socle1.s);
      await adherer(await personne('Rana'), f);
      await adherer(
        await personne('Bina'),
        f,
        finEffet: DateTime(2026, 2, 1),
        motifFin: MotifFinAdhesion.transfert,
      );
      await ouvrirMembres(tester, f);

      // Liste principale : Rana seule ; Bina n'est pas rendue.
      expect(find.text('Rana'), findsOneWidget);
      expect(find.text('Bina'), findsNothing);

      // Section repliée : ouverte par tap, la ligne porte la période et le
      // motif (libellé ui_mapper existant).
      await tester.tap(find.text(AppTexts.anciensMembres));
      await tester.pumpAndSettle();
      expect(find.text('Bina'), findsOneWidget);
      expect(
        find.text(AppTexts.periodeDeAMois('janvier 2026', 'février 2026')),
        findsOneWidget,
      );
      expect(find.text(AppTexts.motifTransfert), findsOneWidget);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 4. S09 ajouter : personne ailleurs → avertissement + transfert prérempli --

  testWidgets(
    'S09 : le candidat déjà membre d\'une autre famille est affiché avec sa '
    'famille, l\'ajout est refusé à l\'écran et « Proposer un transfert » '
    'ouvre S10 prérempli (membre = la personne, destination = famille courante)',
    (tester) async {
      final socle1 = await socle();
      final f = await famille('Rakoto');
      await cotiser(f, socle1.s);
      await adherer(await personne('Rana'), f);
      await adherer(await personne('Bina'), f);
      final ailleurs = await famille('Andria');
      await cotiser(ailleurs, socle1.s);
      final idVojo = await personne('Vojo');
      await adherer(idVojo, ailleurs);

      await ouvrirFiche(tester, f);
      await tester.tap(find.byKey(const Key('bouton-ajouter-membre')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('champ-ajouter-membre')),
        'Vojo',
      );
      await tester.pumpAndSettle();

      // La famille actuelle du candidat est affichée sous son nom.
      final ligne = find.byKey(Key('ajouter-personne-$idVojo'));
      expect(
        find.descendant(of: ligne, matching: find.text('Andria')),
        findsOneWidget,
      );
      await tapKey(tester, Key('ajouter-personne-$idVojo'));

      // Avertissement + proposition de transfert ; l'ajout (qui échouerait —
      // règle 10) est désactivé.
      expect(
        find.text(AppTexts.membreDejaDansFamille('Andria')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('bouton-proposer-transfert')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const Key('bouton-confirmer-ajouter-membre')),
            )
            .onPressed,
        isNull,
      );

      await tapKey(tester, const Key('bouton-proposer-transfert'));

      // S10 prérempli : double aperçu (Andria se vide, Rakoto s'étoffe).
      final apercu = find.byKey(const Key('impact-preview'));
      expect(apercu, findsOneWidget);
      expect(
        find.descendant(
          of: apercu,
          matching: find.text(
            AppTexts.apercuTransfertFamille(
              'Andria',
              sansUnite(AppFormats.montant(16000)),
              sansUnite(AppFormats.montant(0)),
              'avril 2026',
            ),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: apercu,
          matching: find.text(
            AppTexts.apercuTransfertFamille(
              'Rakoto',
              sansUnite(AppFormats.montant(32000)),
              sansUnite(AppFormats.montant(48000)),
              'avril 2026',
            ),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: apercu,
          matching: find.text(AppTexts.mentionTransfertSansArgent),
        ),
        findsOneWidget,
      );
      expect(
        find.text(AppTexts.transfererNomVers('Vojo', 'Rakoto')),
        findsOneWidget,
      );

      // Andria n'aura plus de membre → la case « Résilier Andria » est cochée
      // par défaut ; on la décoche : aucune feuille résiliation ne s'ouvrira.
      expect(
        tester
            .widget<CheckboxListTile>(
              find.byKey(const Key('case-resilier-famille')),
            )
            .value,
        isTrue,
      );
      await tapKey(tester, const Key('case-resilier-famille'));

      await tapKey(tester, const Key('bouton-confirmer-transfert'));
      await attendreSnack(tester, AppTexts.membreTransfere);
      await laisserPartirSnack(tester);

      // Relecture du port : Vojo est passé chez Rakoto. Andria est soldée par
      // le moteur en se vidant (§4.6, règle 10) — la case ne pilote que le
      // rendu de la résiliation, jamais l'écriture du départ.
      final chezRakoto =
          await (db.select(db.adhesionFamilles)
                ..where((t) => t.personneId.equals(idVojo))
                ..where((t) => t.finEffet.isNull()))
              .get();
      expect(chezRakoto.single.familleId, f);
      final andria = await (db.select(
        db.familles,
      )..where((t) => t.id.equals(ailleurs))).getSingle();
      expect(andria.statut, StatutFamille.sortie);
      // Case décochée : aucune suite de résiliation à l'écran.
      expect(find.text(AppTexts.marquerSortie), findsNothing);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 4 bis. S09 événement tardif : aperçu + « Corriger {mois ouvert} » ----------

  testWidgets(
    'S09 : quand le mois d\'effet normal est déjà ouvert, l\'aperçu dit '
    '« Effet le 1ᵉʳ … (… est déjà ouvert) » et « Corriger … » ouvre la '
    'feuille S07 de ce mois',
    (tester) async {
      final socle1 = await socle();
      // Règle 7 (6.7) : l'événement d'aujourd'hui (10 mars) aurait son effet
      // au 1ᵉʳ mars, déjà ouvert ici → l'effet glisse au 1ᵉʳ avril (premier
      // mois non ouvert) et l'aperçu propose de corriger mars.

      final f = await famille('Rakoto');
      final ac = await cotiser(f, socle1.s);
      await adherer(await personne('Rana'), f);
      await adherer(await personne('Bina'), f);
      final mar = await (db.select(
        db.sessionMois,
      )..where((t) => t.debut.equals(DateTime(2026, 3, 1)))).getSingle();
      await obliger(
        adhesionId: ac,
        moisId: mar.id,
        baremeId: socle1.bar,
        du: 32000,
      );
      await ouvrirFiche(tester, f);
      await tester.tap(find.byKey(const Key('bouton-ajouter-membre')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('champ-ajouter-membre')),
        'Vojo',
      );
      await tester.pumpAndSettle();
      // (le tap crée la personne « Vojo » à la volée et la choisit)
      await tapKey(tester, const Key('creer-personne-a-la-volee'));

      final apercu = find.byKey(const Key('impact-preview'));
      expect(apercu, findsOneWidget);
      expect(
        find.descendant(
          of: apercu,
          matching: find.textContaining('(mars 2026 est déjà ouvert)'),
        ),
        findsOneWidget,
      );

      // Lien de régularisation → feuille S07 du mois ouvert.
      await tapKey(tester, const Key('lien-corriger-mois-ouvert'));
      expect(
        find.descendant(
          of: find.byKey(const Key('feuille-corriger-mois')),
          matching: find.text(AppTexts.corrigerMoisTitre('mars 2026')),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 4 ter. I3 (revue 6.5) : aperçu membres au tarif du mois d'effet --------

  testWidgets(
    'S09 : barème 20 000 programmé au 1ᵉʳ mai, effet au 1ᵉʳ avril — l\'aperçu '
    'de l\'ajout calcule au tarif du MOIS D\'EFFET (16 000), pas au « courant »',
    (tester) async {
      final s = await socle();
      // « Passage de témoin » version S22 : le 16 000 est borné au 30 avril
      // et désactivé, le 20 000 actif démarre au 1ᵉʳ mai — POSTÉRIEUR au mois
      // d'effet (1ᵉʳ avril), que couvre encore le 16 000. Le « tarif courant »
      // de l'écran (version active) est donc 20 000 : l'aperçu ne doit pas
      // s'en contenter.
      await (db.update(db.baremes)..where((b) => b.id.equals(s.bar))).write(
        BaremesCompanion(
          dateFin: Value(DateTime(2026, 4, 30)),
          actif: const Value(false),
        ),
      );
      await db
          .into(db.baremes)
          .insert(
            BaremesCompanion.insert(
              sessionId: s.s,
              montant: 20000,
              dateDebut: DateTime(2026, 5, 1),
            ),
          );

      final f = await famille('Rakoto');
      await cotiser(f, s.s);
      await adherer(await personne('Rana'), f);
      await ouvrirFiche(tester, f);
      await tester.tap(find.byKey(const Key('bouton-ajouter-membre')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('champ-ajouter-membre')),
        'Vojo',
      );
      await tester.pumpAndSettle();
      await tapKey(tester, const Key('creer-personne-a-la-volee'));

      final apercu = find.byKey(const Key('impact-preview'));
      expect(apercu, findsOneWidget);
      // 1 → 2 têtes × 16 000 (barème qui couvre le 1ᵉʳ avril), jamais × 20 000.
      // Mars (le mois courant) étant ouvert, l'ajout est un événement tardif
      // (6.7) — la ligne tardif calcule au même tarif du mois d'effet.
      expect(
        find.descendant(
          of: apercu,
          matching: find.text(
            AppTexts.impactAjoutMembreTardif(
              AppTexts.effetLe(DateTime(2026, 4, 1)),
              AppFormats.mois(DateTime(2026, 3, 1)),
              sansUnite(AppFormats.montant(16000)),
              sansUnite(AppFormats.montant(32000)),
            ),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: apercu, matching: find.textContaining('20 000')),
        findsNothing,
        reason:
            'le tarif programmé après l\'effet ne doit pas teinter l\'aperçu',
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 5. Retirer la dernière tête → feuille résiliation --------------------------

  testWidgets('S09 : retirer la dernière tête — le bouton « Continuer vers la '
      'résiliation » ouvre la feuille résiliation de la famille préremplie '
      '(pas un simple message), la confirmation marque la sortie', (
    tester,
  ) async {
    final socle1 = await socle();
    final f = await famille('Solo');
    await cotiser(f, socle1.s);
    final pUniq = await personne('Uniq');
    final idUniq = await adherer(pUniq, f);
    await ouvrirMembres(tester, f);

    await menuMembre(tester, 'Uniq');
    await tester.tap(find.text(AppTexts.retirerMembre));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppTexts.motifRetrait));
    await tester.pumpAndSettle();

    // Carte d'alerte existante (6.4) + bouton qui devient la bascule S12.
    expect(find.text(AppTexts.impactDernierMembre), findsOneWidget);
    expect(find.text(AppTexts.continuerVersResiliation), findsOneWidget);
    await tapKey(tester, const Key('bouton-confirmer-retrait'));

    // La feuille résiliation S12 (6.5 T6) s'ouvre, famille préremplie ; le
    // retrait seul n'a rien écrit (c'est la résiliation qui conclut).
    expect(find.byKey(const Key('feuille-resiliation')), findsOneWidget);
    expect(find.byKey(const Key('bouton-resilier-famille')), findsOneWidget);
    final avant = await (db.select(
      db.adhesionFamilles,
    )..where((t) => t.id.equals(idUniq))).getSingle();
    expect(avant.finEffet, isNull);

    // Le bouton d'alerte passe par le ConfirmSheet avant que le moteur écrive.
    await tapKey(tester, const Key('bouton-resilier-famille'));
    await tester.tap(find.widgetWithText(FilledButton, AppTexts.marquerSortie));
    await tester.pumpAndSettle();
    await attendreSnack(tester, AppTexts.familleSortieMarquee);
    var statutApres = StatutFamille.active;
    AdhesionFamilleRow? cloturee;
    String? motifAudit;
    await tester.runAsync(() async {
      final sortie = await (db.select(
        db.familles,
      )..where((t) => t.id.equals(f))).getSingle();
      statutApres = sortie.statut;
      // B1 (revue 6.5) — la clôture solde ses adhésions : la dernière tête a
      // sa fin d'effet posée (sans ça, l'index unique l'attache à jamais).
      cloturee = await (db.select(
        db.adhesionFamilles,
      )..where((t) => t.id.equals(idUniq))).getSingle();
      // I2 : le motif choisi à la feuille de retrait est porté par la ligne
      // relue, jamais jeté entre S09 et S12.
      motifAudit =
          (await (db.select(
                db.journalAudits,
              )..where((t) => t.objet.equals('Famille'))).get())
              .map((l) => l.motif ?? '')
              .join(' | ');
    });
    expect(statutApres, StatutFamille.sortie);
    expect(
      cloturee!.finEffet,
      isNotNull,
      reason: 'adhésion soldée par la sortie (B1)',
    );
    expect(cloturee!.motifFin, MotifFinAdhesion.retrait);
    expect(
      motifAudit,
      contains(AppTexts.motifRetrait),
      reason: 'le motif choisi à la feuille de retrait ressort au journal',
    );

    // Impasse B1 levée : la personne libérée par la sortie peut rejoindre une
    // autre famille (relue ouverte chez « Deux », aucun OverlapError). Le
    // service tourne dans la zone du test, comme les gestes S10 — la même
    // transaction sous runAsync n'aboutit jamais (faux positif de harness).
    final deux = await famille('Deux');
    await cotiser(deux, socle1.s);
    await container
        .read(membershipServiceProvider)
        .ajouterMembre(
          familleId: deux,
          personneId: pUniq,
          auteur: 1,
          date: maintenant,
        );
    final nouvelle =
        await (db.select(db.adhesionFamilles)
              ..where((t) => t.personneId.equals(pUniq))
              ..where((t) => t.finEffet.isNull()))
            .getSingle();
    expect(nouvelle.familleId, deux);
    expect(tester.takeException(), isNull);
    await coquePropre(tester, container, db);
  });

  // --- 6. S10 transférer : double aperçu + dernière tête ----------------------------

  testWidgets(
    'S10 : double ImpactPreview F/G aux montants du semis + mention fixe + '
    'bouton nominatif « Transférer Rana vers Raso »',
    (tester) async {
      final socle1 = await socle();
      final f = await famille('Rakoto');
      await cotiser(f, socle1.s);
      await adherer(await personne('Rana'), f);
      await adherer(await personne('Bina'), f);
      final raso = await famille('Raso');
      await cotiser(raso, socle1.s);
      await adherer(await personne('X1'), raso);
      await ouvrirMembres(tester, f);

      await menuMembre(tester, 'Rana');
      await tester.tap(find.text(AppTexts.transfertMembre));
      await tester.pumpAndSettle();
      await tapKey(tester, Key('destination-transfert-$raso'));

      final apercu = find.byKey(const Key('impact-preview'));
      expect(
        find.descendant(
          of: apercu,
          matching: find.text(
            AppTexts.apercuTransfertFamille(
              'Rakoto',
              sansUnite(AppFormats.montant(32000)),
              sansUnite(AppFormats.montant(16000)),
              'avril 2026',
            ),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: apercu,
          matching: find.text(
            AppTexts.apercuTransfertFamille(
              'Raso',
              sansUnite(AppFormats.montant(16000)),
              sansUnite(AppFormats.montant(32000)),
              'avril 2026',
            ),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: apercu,
          matching: find.text(AppTexts.mentionTransfertSansArgent),
        ),
        findsOneWidget,
      );
      expect(
        find.text(AppTexts.transfererNomVers('Rana', 'Raso')),
        findsOneWidget,
      );
      // Rakoto garde une tête : pas de bandeau « plus de membre » ici.
      expect(
        find.byKey(const Key('bandeau-transfert-derniere-tete')),
        findsNothing,
      );

      await tapKey(tester, const Key('bouton-confirmer-transfert'));
      await attendreSnack(tester, AppTexts.membreTransfere);

      // Relecture du moteur : clôture chez F — la marche glisse au 1ᵉʳ avril
      // (mars ouvert, règle 7) ; sous la convention inclusive 6.7, F porte
      // finEffet au 1ᵉʳ mars, son dernier mois compté. Seule la ligne fermée
      // porte la trace, Bina reste ouverte.
      final fermee =
          await (db.select(db.adhesionFamilles)
                ..where((t) => t.familleId.equals(f))
                ..where((t) => t.finEffet.isNotNull()))
              .getSingle();
      expect(fermee.finEffet, DateTime(2026, 3, 1));
      expect(fermee.motifFin, MotifFinAdhesion.transfert);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  testWidgets(
    'S10 : dernière tête de F — bandeau « F n\'aura plus de membre » + case '
    '« Résilier F » cochée par défaut → la résiliation s\'enchaîne après le '
    'transfert',
    (tester) async {
      final socle1 = await socle();
      final f = await famille('Solo');
      await cotiser(f, socle1.s);
      await adherer(await personne('Uniq'), f);
      final raso = await famille('Raso');
      await cotiser(raso, socle1.s);
      await adherer(await personne('X1'), raso);
      await ouvrirMembres(tester, f);

      await menuMembre(tester, 'Uniq');
      await tester.tap(find.text(AppTexts.transfertMembre));
      await tester.pumpAndSettle();
      await tapKey(tester, Key('destination-transfert-$raso'));

      expect(
        find.byKey(const Key('bandeau-transfert-derniere-tete')),
        findsOneWidget,
      );
      expect(find.text(AppTexts.bandeauPlusDeMembre('Solo')), findsOneWidget);
      expect(
        tester
            .widget<CheckboxListTile>(
              find.byKey(const Key('case-resilier-famille')),
            )
            .value,
        isTrue,
      );
      expect(find.text(AppTexts.resilierFamilleNom('Solo')), findsOneWidget);

      await tapKey(tester, const Key('bouton-confirmer-transfert'));
      await attendreSnack(tester, AppTexts.membreTransfere);
      await laisserPartirSnack(tester);

      // Enchaînement (soudure T5, 6.5 T6) : le moteur a soldé F en le vidant
      // (§4.6) ; la case cochée rend la main au S12 de F en mode figé — le
      // bouton rend la résiliation acquise, rien n'est rejoué à l'écran.
      expect(find.byKey(const Key('feuille-resiliation')), findsOneWidget);
      expect(
        find.byKey(const Key('bandeau-resiliation-deja-soldee')),
        findsOneWidget,
      );
      await tapKey(tester, const Key('bouton-enregistrer-resiliation'));
      await attendreSnack(tester, AppTexts.familleSortieMarquee);
      final sortie = await (db.select(
        db.familles,
      )..where((t) => t.id.equals(f))).getSingle();
      expect(sortie.statut, StatutFamille.sortie);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 7. D36 → T13 : plus d'interrupteur, l'étape décide -----------------------

  testWidgets(
    'T13 (remplace D36 hors session) : sans session active, le formulaire ne '
    'propose plus rien (création seule) ; l\'étape suivante nomme la cause',
    (tester) async {
      // Aucune session en base : rien à quoi inscrire la famille.
      await boot(tester);
      container.read(navigateurProvider).pousser('/familles/nouvelle');
      await tester.pumpAndSettle();

      // T13 (terrain 29/12) : l'interrupteur a quitté le formulaire — créer
      // ne fait QUE créer, l'adhésion est l'étape suivante.
      expect(
        find.byKey(const Key('interrupteur-inscrire-session')),
        findsNothing,
      );

      await tester.enterText(
        find.byKey(const Key('champ-nom-famille')),
        'SansSession',
      );
      await tester.enterText(
        find.byKey(const Key('champ-recherche-membre')),
        'Nouv',
      );
      await tester.pumpAndSettle();
      await tapKey(tester, const Key('creer-personne-a-la-volee'));
      await tapKey(tester, const Key('bouton-enregistrer-famille'));
      await tester.pumpAndSettle();

      // L'étape se pose et NOMME la cause (jamais muette, D2).
      expect(find.byKey(const Key('feuille-inscrire-session')), findsOneWidget);
      expect(
        find.byKey(const Key('message-inscrire-sans-session')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  testWidgets(
    'T13 (remplace D36 avec session) : le formulaire crée toujours hors '
    'session ; l\'étape suivante inscrit (relue en base)',
    (tester) async {
      await socle();
      await boot(tester);
      container.read(navigateurProvider).pousser('/familles/nouvelle');
      await tester.pumpAndSettle();

      // Plus d'interrupteur, plus de carte d'aperçu dans le formulaire.
      expect(
        find.byKey(const Key('interrupteur-inscrire-session')),
        findsNothing,
      );
      expect(find.byKey(const Key('impact-preview')), findsNothing);

      await tester.enterText(
        find.byKey(const Key('champ-nom-famille')),
        'HorsSession',
      );
      await tester.enterText(
        find.byKey(const Key('champ-recherche-membre')),
        'Nouv',
      );
      await tester.pumpAndSettle();
      await tapKey(tester, const Key('creer-personne-a-la-volee'));
      await tapKey(tester, const Key('bouton-enregistrer-famille'));
      await tester.pumpAndSettle();

      // Relecture de la base à l'instant de la création : famille créée,
      // AUCUNE adhésion encore (l'étape ne l'a pas posée), membres rattachés.
      final creee = await (db.select(
        db.familles,
      )..where((t) => t.nom.equals('HorsSession'))).getSingle();
      expect(creee.statut, StatutFamille.active);
      var adhesions = await (db.select(
        db.adhesionCotisations,
      )..where((t) => t.familleId.equals(creee.id))).get();
      expect(adhesions, isEmpty);
      final membres = await (db.select(
        db.adhesionFamilles,
      )..where((t) => t.familleId.equals(creee.id))).get();
      expect(membres, hasLength(1));

      // L'étape suivante est ouverte, la carte du moteur s'y peint ; le tap
      // d'inscription écrit l'adhésion (T13 : créer puis inscrire).
      expect(find.byKey(const Key('feuille-inscrire-session')), findsOneWidget);
      expect(find.byKey(const Key('impact-preview')), findsOneWidget);
      await tester.tap(find.byKey(const Key('bouton-inscrire-confirmer')));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      adhesions = await (db.select(
        db.adhesionCotisations,
      )..where((t) => t.familleId.equals(creee.id))).get();
      expect(adhesions, hasLength(1));
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );
}
