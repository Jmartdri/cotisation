import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/core/theme/app_theme.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/repositories/encaissement_repository_impl.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/montant.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Parcours F4 sortie (README_UI S18) : un seul formulaire, le motif décide.
/// Session 2026 validée au 19/12/2026 (11 mois ouverts janv→nov, Rakoto
/// 1 tête × 10 000 Ar), crédit créé par encaissement hors écran.
void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late int familleId;
  late int personneId;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        horlogeProvider.overrideWithValue(() => DateTime(2026, 12, 19)),
      ],
    );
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
    final annuaire = container.read(familleServiceProvider);
    personneId = await annuaire.creerPersonne(nom: 'Awa');
    final creee = await annuaire.creerFamille(
      nom: 'Rakoto',
      membres: [personneId],
      dateEntree: DateTime(2026, 1, 5),
    );
    familleId = creee.famille.id!;
    await container.read(ouvertureMoisServiceProvider).openMonth();
  });

  tearDown(() async {
    container.dispose();
    await db.close().timeout(const Duration(seconds: 5));
  });

  Future<void> boot(WidgetTester tester) async {
    // Fenêtre haute : le formulaire (ListView paresseux) doit construire
    // toute sa colonne — session, aperçu, sélecteur de mois.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.de(Brightness.light),
          routerConfig: container.read(goRouterProvider),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> taper(WidgetTester tester, String chiffres) async {
    for (final c in chiffres.split('')) {
      await tester.tap(find.widgetWithText(InkWell, c).last);
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  /// Crédit hors écran : tout est lettré d'abord (dette 110 000).
  Future<void> crediter(int montant) => container
      .read(versementServiceProvider)
      .encaisser(
        familleId: familleId,
        payeurPersonneId: personneId,
        montant: Montant.positif(montant),
        date: DateTime(2026, 12, 19),
        encaissePar: 1,
      );

  testWidgets(
    'Rembourser le crédit : « Tout » préremplit, écriture rattachée à la session',
    (tester) async {
      await crediter(150000); // lettres 110 000, crédit 40 000
      await boot(tester);
      container
          .read(goRouterProvider)
          .push('/decaissement/nouveau?familleId=$familleId');
      await tester.pumpAndSettle();

      // Famille en puce, session en lecture seule (O1), motif crédit par défaut.
      expect(find.byKey(const Key('puce-famille')), findsOneWidget);
      expect(find.text('Rakoto'), findsWidgets);
      expect(
        find.text('Session 2026'),
        findsOneWidget,
        reason: 'la session qui couvre le 19/12/2026 s affiche d elle-même',
      );

      await tester.tap(find.byKey(const Key('bouton-tout')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          AppTexts.apercuCredit(
            AppFormats.montant(40000),
            AppFormats.montant(0),
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('bouton-decaisser')));
      await tester.pumpAndSettle();
      expect(
        find.text(AppTexts.decaissementEnregistre(AppFormats.montant(40000))),
        findsOneWidget,
      );

      final d = await db.select(db.decaissements).getSingle();
      expect((d.motif, d.montant), (MotifDecaissement.rembourseCredit, 40000));
      final session = await db.select(db.sessions).getSingle();
      expect(d.sessionId, session.id);
      expect(await EncaissementRepositoryImpl(db).soldeFamille(familleId), 0);
      await tester.pump();
    },
  );

  testWidgets('Secours : sans effet sur le crédit, bénéficiaire tracé', (
    tester,
  ) async {
    await crediter(150000);
    await boot(tester);
    container
        .read(goRouterProvider)
        .push('/decaissement/nouveau?familleId=$familleId');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('motif-secours')));
    await tester.pumpAndSettle();
    expect(find.text(AppTexts.sansEffetCredit), findsOneWidget);

    await tester.tap(find.byKey(Key('beneficiaire-$personneId')));
    await tester.pumpAndSettle();
    await taper(tester, '15000');

    await tester.tap(find.byKey(const Key('bouton-decaisser')));
    await tester.pumpAndSettle();

    final d = await db.select(db.decaissements).getSingle();
    expect((d.motif, d.montant), (MotifDecaissement.secours, 15000));
    final ben = await db.select(db.decaissementBeneficiaires).get();
    expect(ben.map((b) => b.personneId), [personneId]);
    // Le crédit reste intact : 150 000 − 110 000 = 40 000.
    expect(await EncaissementRepositoryImpl(db).soldeFamille(familleId), 40000);
    await tester.pump();
  });

  testWidgets(
    'Rembourser une cotisation : simulation 3 lignes puis transaction règle 26',
    (tester) async {
      await crediter(200000); // lettres 110 000, crédit 90 000
      await boot(tester);
      container
          .read(goRouterProvider)
          .push(
            '/decaissement/nouveau?familleId=$familleId'
            '&motif=rembourseCotisation',
          );
      await tester.pumpAndSettle();

      // Choix du mois : seules les obligations payées sont proposées
      // (l'obligation démarre au mois suivant l'entrée, donc février).
      final dropdown = find.byType(DropdownButton<int>);
      await tester.ensureVisible(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('février 2026').last);
      await tester.pumpAndSettle();

      await taper(tester, '6000');

      expect(find.text(AppTexts.simulationTitre), findsOneWidget);
      expect(find.text(AppTexts.ligneCreditAvant), findsOneWidget);
      expect(find.text(AppTexts.ligneApresLiberation), findsOneWidget);
      expect(find.text(AppTexts.ligneApresRemboursement), findsOneWidget);
      expect(
        find.text(AppFormats.montant(96000)),
        findsOneWidget,
        reason: 'crédit 90 000 + 6 000 libérés avant la sortie',
      );

      await tester.tap(find.byKey(const Key('bouton-decaisser')));
      await tester.pumpAndSettle();

      final d = await db.select(db.decaissements).getSingle();
      expect(
        (d.motif, d.montant),
        (MotifDecaissement.rembourseCotisation, 6000),
      );
      final ajust = await db.select(db.ajustementsObligations).getSingle();
      expect(ajust.motif, 'remboursement de cotisation');
      expect(ajust.decaissementId, d.id);
      // Février : dû 10 000 − 6 000 = 4 000, payé libéré à 4 000, soldé.
      final fevrier = await db
          .customSelect(
            'SELECT montant_paye, statut FROM obligation_detail '
            'WHERE famille_id = ? AND mois_debut = ?',
            variables: [
              Variable<int>(familleId),
              Variable<DateTime>(DateTime(2026, 2, 1)),
            ],
          )
          .getSingle();
      expect(
        (fevrier.read<int>('montant_paye'), fevrier.read<String>('statut')),
        (4000, 'solde'),
      );
      expect(
        await EncaissementRepositoryImpl(db).soldeFamille(familleId),
        90000,
        reason: 'crédit 90 000, libéré 6 000, sorti 6 000',
      );
      await tester.pump();
    },
  );
}
