import 'dart:io';

import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/core/theme/app_colors.dart';
import 'package:cotisation/core/widgets/statut_session.dart';
import 'package:cotisation/data/datasources/database.dart' hide SessionMois;
import 'package:cotisation/domain/repositories/savegarde.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/active_session_provider.dart';
import 'package:cotisation/presentation/ouvrir_mois_page.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// Retour terrain 30/12 bis — « une seule session à l'honneur, statut en
/// couleur, titres qui disent vrai » : carte session au libellé + texte teinté
/// + ruban + alerte d'expiration ; switcher pleine largeur texte (plus de
/// pastille) ; « mois en attente » et « en retard » restreints à la session
/// affichée (la première se masque quand la file est vide) ; carte « mois de
/// la session » en rubans S28 avec totaux lus. Horloge figée, semis direct.
void main() {
  late AppDatabase db;
  late ProviderContainer container;
  var maintenant = DateTime(2026, 12, 20);
  late _SavegardeFaute sauvegarde;

  setUp(() async {
    maintenant = DateTime(2026, 12, 20);
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    sauvegarde = _SavegardeFaute()
      ..ms = DateTime(2026, 12, 19).millisecondsSinceEpoch;
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => maintenant),
        savegardeProvider.overrideWithValue(sauvegarde),
      ]),
    );
  });

  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await coqueDeverrouillee(tester, container);
  }

  // --- Semis (mêmes formes que accueil_s01_test) ------------------------------

  Future<int> session(
    String libelle, {
    StatutSession statut = StatutSession.active,
    DateTime? debut,
    DateTime? fin,
  }) => db
      .into(db.sessions)
      .insert(
        SessionsCompanion.insert(
          libelle: libelle,
          dateDebut: debut ?? DateTime(2026, 1, 1),
          dateFin: fin ?? DateTime(2026, 12, 31),
          nbMois: 12,
          statut: statut,
        ),
      );

  Future<int> mois(
    int sessionId, {
    required int sequence,
    required DateTime debut,
    required StatutSessionMois statut,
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

  Future<void> obliger({
    required int adhesionId,
    required int moisId,
    required int baremeId,
    required int du,
    int paye = 0,
  }) => db
      .into(db.obligationMensuelles)
      .insert(
        ObligationMensuellesCompanion.insert(
          adhesionCotisationId: adhesionId,
          sessionMoisId: moisId,
          baremeId: baremeId,
          effectif: 1,
          montantDue: du,
          montantPaye: Value(paye),
          statut: paye >= du
              ? StatutObligation.solde
              : paye > 0
              ? StatutObligation.partiel
              : StatutObligation.enAttente,
        ),
      );

  /// Famille cotisante avec une due du mois ouvert (aucune dette : paye = du).
  Future<void> familleAvecDue(
    String nom,
    int sessionId,
    int moisId,
    int baremeId, {
    required int du,
    int paye = 0,
  }) async {
    final f = await famille(nom);
    final ac = await cotiser(f, sessionId);
    await obliger(
      adhesionId: ac,
      moisId: moisId,
      baremeId: baremeId,
      du: du,
      paye: paye,
    );
  }

  Finder carteSession() => find.byKey(const Key('carte-session-courante'));

  // --- 1. Carte session : titres qui disent vrai -------------------------------

  testWidgets(
    'carte session : titre = libellé, statut en texte teinté (jamais de '
    'pastille), ruban de la couleur du statut',
    (tester) async {
      await session('S-2026');
      await boot(tester);

      final carte = carteSession();
      expect(carte, findsOneWidget);
      // Plus « Session en cours » : c'est le LIBELLÉ qui titre la carte.
      expect(find.text(AppTexts.sessionDuJour), findsNothing);
      expect(
        find.descendant(of: carte, matching: find.text('S-2026')),
        findsOneWidget,
      );
      // Le statut est un texte teinté, jamais une pastille.
      expect(
        find.descendant(
          of: carte,
          matching: find.text(AppTexts.statutSession(StatutSessionUi.active)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: carte, matching: find.byType(Chip)),
        findsNothing,
      );
      final texte = tester.widget<Text>(
        find.descendant(
          of: carte,
          matching: find.text(AppTexts.statutSession(StatutSessionUi.active)),
        ),
      );
      expect(
        texte.style?.color,
        AppSemantiques.registre[Brightness.light]!.info,
        reason: 'bleu = active (arbitrage 30/12)',
      );
      // Ruban de la même couleur ; pas d'alerte : date_fin pas encore passée.
      final ruban = tester.widget<RubanStatut>(
        find.descendant(of: carte, matching: find.byType(RubanStatut)),
      );
      expect(ruban.couleur, texte.style?.color);
      expect(find.byKey(const Key('alerte-session-termee')), findsNothing);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  testWidgets(
    'session active expirée : accueil et S20 disent « terminée depuis le … '
    '— à clôturer » (D35 : rien ne clôture tout seul, l\'écran le dit)',
    (tester) async {
      await session('S-2026');
      maintenant = DateTime(2027, 6, 1);
      await boot(tester);

      final message = AppTexts.sessionTermeeDepuis('31/12/2026');
      expect(
        find.descendant(of: carteSession(), matching: find.text(message)),
        findsOneWidget,
      );

      container.read(navigateurProvider).pousser('/plus/sessions');
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('carte-session-active')),
          matching: find.text(message),
        ),
        findsOneWidget,
      );
      await coquePropre(tester, container, db);
    },
  );

  // --- 2. Switcher pleine largeur : texte teinté, plus de pastille --------------

  testWidgets(
    'switcher : libellé · statut en couleur, tap au centre → feuille de '
    'liste, la sélection suit',
    (tester) async {
      final active = await session('S-2026');
      final brouillon = await session(
        'Session 2027',
        statut: StatutSession.brouillon,
        debut: DateTime(2027, 1, 1),
        fin: DateTime(2027, 12, 31),
      );
      await boot(tester);

      final switcher = find.byKey(const Key('switcher-session'));
      expect(switcher, findsOneWidget);
      expect(
        find.descendant(of: switcher, matching: find.text('S-2026')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: switcher, matching: find.text(' · ')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: switcher,
          matching: find.text(AppTexts.statutSession(StatutSessionUi.active)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: switcher, matching: find.byType(Chip)),
        findsNothing,
      );

      // Tap au centre → feuille de liste des sessions (gardée).
      await tester.tap(switcher);
      await tester.pumpAndSettle();
      expect(find.text('Session 2027'), findsOneWidget);
      await tester.tap(find.text('Session 2027'));
      await tester.pumpAndSettle();

      expect(container.read(sessionCouranteProvider)?.id, brouillon);
      expect(
        find.descendant(
          of: find.byKey(const Key('switcher-session')),
          matching: find.text('Session 2027'),
        ),
        findsOneWidget,
      );
      // Les flèches parcourent toujours (sélecteurs préservés).
      await tester.tap(find.byTooltip(AppTexts.sessionPrecedente));
      await tester.pumpAndSettle();
      expect(container.read(sessionCouranteProvider)?.id, active);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 3. « Mois en attente » : session affichée seulement, sinon masquée --------

  testWidgets(
    "mois en attente : la carte ne parle que de la session affichée et se "
    'masque quand sa file est vide',
    (tester) async {
      final active = await session('S-2026');
      final brouillon = await session(
        'Session 2027',
        statut: StatutSession.brouillon,
        debut: DateTime(2027, 1, 1),
        fin: DateTime(2027, 12, 31),
      );
      // Mois échus SANS aucun tarif → restent dans la file de l'automate.
      await mois(
        active,
        sequence: 11,
        debut: DateTime(2026, 11, 1),
        statut: StatutSessionMois.aVenir,
      );
      await boot(tester);

      // Sélection = repli sur l'active : sa file se montre.
      expect(find.text(AppTexts.moisEnRetardTitre), findsOneWidget);

      // Brouillon affiché : les mois en attente de l'AUTRE session ne le
      // regardent pas → carte masquée (plus de « tout est à jour » muet).
      container.read(activeSessionProvider.notifier).selectionner(brouillon);
      await tester.pumpAndSettle();
      expect(find.text(AppTexts.moisEnRetardTitre), findsNothing);

      // Retour sur l'active : la carte revient.
      container.read(activeSessionProvider.notifier).selectionner(active);
      await tester.pumpAndSettle();
      expect(find.text(AppTexts.moisEnRetardTitre), findsOneWidget);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 4. « En retard » restreint à la session sélectionnée ----------------------

  testWidgets(
    'en retard : seules les familles de la session affichée (deux sessions '
    'sans chevauchement — règle 3 —, la sélection décide)',
    (tester) async {
      final s1 = await session('S-2026');
      final s2 = await session(
        'S-2025',
        debut: DateTime(2025, 1, 1),
        fin: DateTime(2025, 12, 31),
      );
      final m1 = await mois(
        s1,
        sequence: 12,
        debut: DateTime(2026, 12, 1),
        statut: StatutSessionMois.ouvert,
      );
      final m2 = await mois(
        s2,
        sequence: 12,
        debut: DateTime(2025, 12, 1),
        statut: StatutSessionMois.ouvert,
      );
      final b1 = await bareme(s1, 10000);
      final b2 = await bareme(s2, 10000);
      await familleAvecDue('RetardS1', s1, m1, b1, du: 30000);
      await familleAvecDue('RetardS2', s2, m2, b2, du: 20000);

      container.read(activeSessionProvider.notifier).selectionner(s1);
      await boot(tester);

      final bloc = find.byKey(const Key('bloc-en-retard'));
      expect(
        find.descendant(of: bloc, matching: find.text('RetardS1')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: bloc, matching: find.text('RetardS2')),
        findsNothing,
      );

      container.read(activeSessionProvider.notifier).selectionner(s2);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('bloc-en-retard')),
          matching: find.text('RetardS2'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('bloc-en-retard')),
          matching: find.text('RetardS1'),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 5. Carte « mois de la session » : rubans + chiffres + vue d'ensemble ------

  testWidgets(
    'mois de la session : vue d\'ensemble des totaux lus, ruban par statut '
    'd\'échéance, ligne prévu/perçu/reliquat, mois à venir sans chiffres',
    (tester) async {
      final s = await session('S-2026');
      final bar = await bareme(s, 10000);
      final nov = await mois(
        s,
        sequence: 11,
        debut: DateTime(2026, 11, 1),
        statut: StatutSessionMois.ouvert,
      );
      final dec = await mois(
        s,
        sequence: 12,
        debut: DateTime(2026, 12, 1),
        statut: StatutSessionMois.ouvert,
      );
      final janv = await mois(
        s,
        sequence: 13,
        debut: DateTime(2027, 1, 1),
        statut: StatutSessionMois.aVenir,
      );
      // Novembre : une soldée (20 000) + une impayée (10 000) ; décembre : la
      // soldée seule ; janvier à venir (règle 37 : rien).
      await familleAvecDue('Solène', s, nov, bar, du: 20000, paye: 20000);
      await familleAvecDue('Debite', s, nov, bar, du: 10000);
      await familleAvecDue('Solène', s, dec, bar, du: 20000, paye: 20000);
      await boot(tester);

      final sem = AppSemantiques.registre[Brightness.light]!;
      Color rubanDe(int moisId) => tester
          .widget<RubanStatut>(
            find.descendant(
              of: find.byKey(Key('mois-session-$moisId')),
              matching: find.byType(RubanStatut),
            ),
          )
          .couleur;

      // Totaux lus : dû 50 000, perçu 40 000, recouvrement 10 000.
      expect(find.byKey(const Key('vue-ensemble-session')), findsOneWidget);
      expect(find.byKey(const Key('vue-ensemble-chiffres')), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('vue-ensemble-chiffres')))
            .data,
        '${AppTexts.totalDuEcheancier(AppFormats.montant(50000))} · '
        '${AppTexts.totalPercuEcheancier(AppFormats.montant(40000))} · '
        '${AppTexts.totalRecouvrementEcheancier(AppFormats.montant(10000))}',
      );

      // Chiffres par mois facturé, dans la ligne de la carte.
      expect(
        tester.widget<Text>(find.byKey(Key('chiffres-mois-$nov'))).data,
        '${AppTexts.prevuEcheance(AppFormats.montant(30000))} · '
        '${AppTexts.percuEcheance(AppFormats.montant(20000))} · '
        '${AppTexts.reliquatEcheance(AppFormats.montant(10000))}',
      );
      expect(find.byKey(Key('chiffres-mois-$janv')), findsNothing);

      // Rubans : partiel = bleu S28 (info), soldé = vert, à venir = neutre.
      expect(rubanDe(nov), sem.info);
      expect(rubanDe(dec), sem.entree);
      final contexte = tester.element(find.byKey(Key('mois-session-$janv')));
      expect(rubanDe(janv), Theme.of(contexte).colorScheme.outline);

      // Le tap reste le geste vers le détail du mois, même à venir.
      await tester.tap(find.byKey(Key('chiffres-mois-$nov')));
      await tester.pumpAndSettle();
      expect(find.byType(MoisDetailPage), findsOneWidget);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- 6. S20 : rubans de statut sur les trois cartes -----------------------------

  testWidgets(
    'S20 : active, brouillon et clôturées portent le ruban de leur statut '
    '(mêmes couleurs que l\'accueil)',
    (tester) async {
      await session('S-2026');
      await session(
        'Session 2027',
        statut: StatutSession.brouillon,
        debut: DateTime(2027, 1, 1),
        fin: DateTime(2027, 12, 31),
      );
      final clotureeId = await session(
        'S-2025',
        statut: StatutSession.cloturee,
        debut: DateTime(2025, 1, 1),
        fin: DateTime(2025, 12, 31),
      );
      await boot(tester);
      container.read(navigateurProvider).pousser('/plus/sessions');
      await tester.pumpAndSettle();

      final sem = AppSemantiques.registre[Brightness.light]!;
      Color rubanDe(Finder carte) => tester
          .widget<RubanStatut>(
            find.descendant(of: carte, matching: find.byType(RubanStatut)),
          )
          .couleur;
      expect(rubanDe(find.byKey(const Key('carte-session-active'))), sem.info);
      expect(
        rubanDe(find.byKey(const Key('carte-brouillon-reconduction'))),
        sem.attention,
      );
      final contexte = tester.element(
        find.byKey(Key('ligne-session-cloturee-$clotureeId')),
      );
      expect(
        rubanDe(find.byKey(Key('ligne-session-cloturee-$clotureeId'))),
        Theme.of(contexte).colorScheme.outline,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );
}

/// Faute du port de sauvegarde (même seam qu'accueil_s01) : rappel éteint.
class _SavegardeFaute implements Savegarde {
  int? ms;

  @override
  Future<int?> derniereExport() async => ms;

  @override
  Future<void> marquerExport(DateTime instant) async =>
      ms = instant.millisecondsSinceEpoch;

  @override
  Future<File> exporter({
    required Directory repertoire,
    required DateTime date,
  }) async =>
      File('${repertoire.path}\\cotisation-export.db')..writeAsStringSync('x');

  @override
  Future<void> restaurer(String cheminSource, String cheminCible) async {}
}
