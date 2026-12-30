import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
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

/// Règle 37 (30/12) — « N'afficher que ce qui existe » : l'onglet Mois ne
/// montre jamais un mois SANS FACTURE hors de la période d'adhésion de la
/// famille dans la session. Une famille sortie (adhésion close au 1ᵉʳ du mois
/// de sortie) garde sa facture impayée de sortie visible, mais ne voit plus
/// les mois futurs « À venir » ; une famille active les voit toujours.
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

  Future<int> semer({
    required DateTime? finEffet,
    required StatutAdhesionCotisation statut,
  }) async {
    final s = await db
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
    final bar = await db
        .into(db.baremes)
        .insert(
          BaremesCompanion.insert(
            sessionId: s,
            montant: 10000,
            dateDebut: DateTime(2026, 1, 1),
          ),
        );
    Future<int> mois(
      int sequence,
      DateTime debut, {
      StatutSessionMois statut = StatutSessionMois.ouvert,
    }) => db
        .into(db.sessionMois)
        .insert(
          SessionMoisCompanion.insert(
            sessionId: s,
            sequence: sequence,
            mois: MoisCalendaire.fromDateTime(debut),
            debut: debut,
            fin: DateTime(debut.year, debut.month + 1, 0),
            statut: statut,
          ),
        );
    await mois(10, DateTime(2026, 10, 1));
    final mNov = await mois(11, DateTime(2026, 11, 1));
    await mois(12, DateTime(2026, 12, 1), statut: StatutSessionMois.aVenir);
    final f = await db
        .into(db.familles)
        .insert(
          FamillesCompanion.insert(
            nom: 'Rabe',
            dateCreation: DateTime(2026, 1, 1),
            statut: StatutFamille.active,
          ),
        );
    final ac = await db
        .into(db.adhesionCotisations)
        .insert(
          AdhesionCotisationsCompanion.insert(
            familleId: f,
            sessionId: s,
            dateDebut: DateTime(2026, 1, 1),
            debutEffet: DateTime(2026, 1, 1),
            finEffet: Value(finEffet),
            statut: statut,
          ),
        );
    // Facture impayée de novembre (mois de sortie) — dette à préserver.
    await db
        .into(db.obligationMensuelles)
        .insert(
          ObligationMensuellesCompanion.insert(
            adhesionCotisationId: ac,
            sessionMoisId: mNov,
            baremeId: bar,
            effectif: 2,
            montantDue: 20000,
            statut: StatutObligation.enAttente,
          ),
        );
    return f;
  }

  Future<void> ouvrirFiche(WidgetTester tester, int familleId) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await coqueDeverrouillee(tester, container);
    container.read(navigateurProvider).pousser('/familles/$familleId');
    await tester.pumpAndSettle();
  }

  testWidgets(
    'famille sortie (adhésion close au 1ᵉʳ novembre) : la fiche garde la '
    'facture impayée de sortie et le mois ouvert couvert « En attente », '
    "mais ne montre AUCUN mois futur hors couverture",
    (tester) async {
      final f = await semer(
        finEffet: DateTime(2026, 11, 1),
        statut: StatutAdhesionCotisation.sortieFamille,
      );
      await ouvrirFiche(tester, f);
      final lues = await tester.runAsync(() => db.watchMoisFamille(f, 1).first);
      final ids = {for (final l in lues!) l.debut.month: l.sessionMoisId};

      // Dette préservée : la facture de novembre reste affichée.
      expect(find.byKey(Key('ligne-mois-${ids[11]}')), findsOneWidget);
      // Mois ouvert couvert (octobre, sans facture) : ligne + ruban « En attente »
      // (la légende partagée porte le mot, la pastille-texte n'existe plus).
      expect(find.byKey(Key('ligne-mois-${ids[10]}')), findsOneWidget);
      expect(find.byKey(Key('ruban-mois-${ids[10]}')), findsOneWidget);
      // Exactement deux lignes de mois (octobre couvert + novembre facturé),
      // aucun mois futur hors couverture.
      expect(
        find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key as ValueKey<String>).value.startsWith('ligne-mois-'),
        ),
        findsNWidgets(2),
      );
      // Règle 37 : décembre (à venir, hors couverture) n'existe pas pour elle.
      expect(lues.map((l) => l.debut.month), isNot(contains(12)));
      expect(
        find.text(AppTexts.moisOuvreLe(AppFormats.mois(DateTime(2026, 12, 1)))),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );

  testWidgets(
    'famille active (adhésion ouverte) : ses mois « À venir » dans sa '
    'couverture restent affichés — le filtre ne touche pas les actifs',
    (tester) async {
      final f = await semer(
        finEffet: null,
        statut: StatutAdhesionCotisation.active,
      );
      await ouvrirFiche(tester, f);
      final lues = await tester.runAsync(() => db.watchMoisFamille(f, 1).first);
      final dec = lues!.firstWhere((l) => l.debut.month == 12);

      expect(
        find.descendant(
          of: find.byKey(Key('ligne-mois-${dec.sessionMoisId}')),
          matching: find.text(
            AppTexts.moisOuvreLe(AppFormats.mois(DateTime(2026, 12, 1))),
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await coquePropre(tester, container, db);
    },
  );
}
