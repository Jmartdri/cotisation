import 'dart:io';

import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart' hide SessionMois;
import 'package:cotisation/domain/models/session_mois.dart';
import 'package:cotisation/domain/repositories/savegarde.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/ouvrir_mois_page.dart';
import 'package:cotisation/presentation/pages/bareme_page.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:cotisation/presentation/ui_mapper.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// T6 (6.6) — accueil parlant (R4/R8) : chaque mois de la session porte son
/// statut dérivé (ouvert / à venir / venu à terme, D1ter jamais persisté), la
/// carte d'attente nomme le mois ET la cause quand aucun tarif ne couvre
/// (D0ter/R9-c), et le bloc « Mois en cours » ne disparaît plus en silence
/// quand une session active n'a aucun mois ouvert. Horloge figée au
/// 20/12/2026, semis direct en base AVANT le boot (piège fake-async connu).
void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late _SavegardeFaute sauvegarde;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    sauvegarde = _SavegardeFaute()
      ..ms = DateTime(2026, 12, 19).millisecondsSinceEpoch;
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => DateTime(2026, 12, 20)),
        savegardeProvider.overrideWithValue(sauvegarde),
      ]),
    );
  });

  /// Surface haute : la ListView de l'accueil construit paresseusement.
  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await coqueDeverrouillee(tester, container);
  }

  // --- Semis ----------------------------------------------------------------

  Future<int> sessionActive({
    DateTime? debut,
    DateTime? fin,
    int nbMois = 12,
  }) => db
      .into(db.sessions)
      .insert(
        SessionsCompanion.insert(
          libelle: 'S-Test',
          dateDebut: debut ?? DateTime(2026, 1, 1),
          dateFin: fin ?? DateTime(2026, 12, 31),
          nbMois: nbMois,
          statut: StatutSession.active,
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

  // --- 0. Libellé dérivé (D1ter) : unité pure --------------------------------

  test('statutMoisLabel : ouvert / venu à terme / à venir, jamais persisté', () {
    final maintenant = DateTime(2026, 12, 20);
    final ouvert = SessionMois.creer(
      sessionId: 1,
      sequence: 1,
      debut: DateTime(2026, 1, 1),
    ).ouvrir(le: maintenant);
    final echu = SessionMois.creer(
      sessionId: 1,
      sequence: 2,
      debut: DateTime(2026, 12, 1),
    );
    final futur = SessionMois.creer(
      sessionId: 1,
      sequence: 12,
      debut: DateTime(2027, 1, 1),
    );
    expect(statutMoisLabel(ouvert, maintenant), AppTexts.statutMoisOuvert);
    expect(statutMoisLabel(echu, maintenant), AppTexts.statutMoisVenuATerme);
    expect(statutMoisLabel(futur, maintenant), AppTexts.statutMoisAVenir);
    // Le statut en base n'a pas bougé : « venu à terme » n'existe qu'à l'écran.
    expect(echu.statut, StatutSessionMois.aVenir);
  });

  // --- a. Chaque ligne porte son libellé, l'appui mène au détail -------------

  testWidgets(
    'lignes de mois : libellé de statut par ligne, tap → détail /mois/{id}',
    (tester) async {
      final s = await sessionActive();
      final janv = await mois(
        s,
        sequence: 1,
        debut: DateTime(2026, 1, 1),
        statut: StatutSessionMois.ouvert,
      );
      final fevr = await mois(
        s,
        sequence: 2,
        debut: DateTime(2026, 2, 1),
        statut: StatutSessionMois.aVenir,
      );
      final dec = await mois(
        s,
        sequence: 12,
        debut: DateTime(2026, 12, 1),
        statut: StatutSessionMois.aVenir,
      );

      await boot(tester);

      // Sans tarif, l'automate n'ouvre pas : les deux `aVenir` échus restent
      // tels quels et l'écran dit la vérité — plus de liste muette.
      expect(
        tester.widget<Text>(find.byKey(Key('statut-mois-$janv'))).data,
        AppTexts.statutMoisOuvert,
      );
      expect(
        tester.widget<Text>(find.byKey(Key('statut-mois-$fevr'))).data,
        AppTexts.statutMoisVenuATerme,
      );
      expect(
        tester.widget<Text>(find.byKey(Key('statut-mois-$dec'))).data,
        AppTexts.statutMoisVenuATerme,
      );

      // Appui carte → détail du mois (D5 : aucun bouton « Ouvrir le mois »).
      await tester.tap(find.byKey(Key('statut-mois-$janv')));
      await tester.pumpAndSettle();
      expect(find.byType(MoisDetailPage), findsOneWidget);

      container.read(navigateurProvider).aller('/accueil');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('statut-mois-$fevr')));
      await tester.pumpAndSettle();
      expect(find.byType(MoisDetailPage), findsOneWidget);

      expect(find.text(AppTexts.ouvrirLeMois), findsNothing);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  // --- b. Carte d'attente : le mois ET la cause, plus de carte muette --------

  testWidgets(
    'mois échus sans aucun tarif : la carte nomme le mois et la cause',
    (tester) async {
      final s = await sessionActive(
        debut: DateTime(2025, 1, 1),
        fin: DateTime(2025, 12, 31),
      );
      for (var i = 0; i < 12; i++) {
        await mois(
          s,
          sequence: i + 1,
          debut: DateTime(2025, i + 1, 1),
          statut: StatutSessionMois.aVenir,
        );
      }

      await boot(tester);

      // Le plus ancien en attente est nommé, avec la cause en toutes lettres.
      final ligne = find.byKey(const Key('ligne-mois-bloque'));
      expect(ligne, findsOneWidget);
      expect(
        tester.widget<Text>(ligne).data,
        AppTexts.moisBloqueSansTarif(AppFormats.mois(DateTime(2025, 1, 1))),
      );

      // Et la carte renvoie vers le tarif de la session (route S22).
      await tester.tap(find.text(AppTexts.lienTarifSession));
      await tester.pumpAndSettle();
      expect(find.byType(BaremePage), findsOneWidget);
      await coquePropre(tester, container, db);
    },
  );

  // --- c. Fin du silence : message explicite au lieu de SizedBox.shrink ------

  testWidgets(
    'session active sans mois ouvert : message explicite avec la cause',
    (tester) async {
      final s = await sessionActive(
        debut: DateTime(2025, 1, 1),
        fin: DateTime(2025, 12, 31),
      );
      for (var i = 0; i < 12; i++) {
        await mois(
          s,
          sequence: i + 1,
          debut: DateTime(2025, i + 1, 1),
          statut: StatutSessionMois.aVenir,
        );
      }

      await boot(tester);

      final message = find.byKey(const Key('message-aucun-mois-ouvert'));
      expect(message, findsOneWidget);
      expect(
        find.descendant(
          of: message,
          matching: find.text(AppTexts.aucunMoisOuvertMessage),
        ),
        findsOneWidget,
      );
      // La cause est reprise dans le message (moisSansTarif non vide).
      expect(
        find.descendant(
          of: message,
          matching: find.text(
            AppTexts.moisBloqueSansTarif(AppFormats.mois(DateTime(2025, 1, 1))),
          ),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('bloc-mois-en-cours')), findsNothing);
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  testWidgets(
    'session active sans aucun mois : message sans cause, jamais le silence',
    (tester) async {
      await sessionActive();

      await boot(tester);

      expect(
        find.byKey(const Key('message-aucun-mois-ouvert')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('message-aucun-mois-ouvert')),
          matching: find.text(AppTexts.aucunMoisOuvertMessage),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('aucun tarif ne couvre'), findsNothing);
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
