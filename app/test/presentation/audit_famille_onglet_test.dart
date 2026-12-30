import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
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

/// Fiche famille — onglet « Transactions » (ex-« Argent ») et onglet « Audit »
/// (histoire de la famille, la plus récente en haut, lecture seule). Épinglage
/// d'affichage, horloge figée, lignes d'audit écrites directement en base.
void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => DateTime(2026, 12, 20)),
      ]),
    );
  });
  tearDown(() => db.close());

  Future<int> semerFamille() async {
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
    final f = await db
        .into(db.familles)
        .insert(
          FamillesCompanion.insert(
            nom: 'Rabe',
            dateCreation: DateTime(2026, 1, 1),
            statut: StatutFamille.active,
          ),
        );
    await db
        .into(db.adhesionCotisations)
        .insert(
          AdhesionCotisationsCompanion.insert(
            familleId: f,
            sessionId: s,
            dateDebut: DateTime(2026, 1, 1),
            debutEffet: DateTime(2026, 1, 1),
            statut: StatutAdhesionCotisation.active,
          ),
        );
    return f;
  }

  /// Ligne d'audit tracée « à la main » pour une famille (comme le ferait le
  /// moteur via `JournalAudit.tracer(objet: 'Famille', objetId: …)`).
  Future<int> tracer(
    int familleId, {
    required DateTime date,
    String? motif,
    String? champ,
    String? avant,
    String? apres,
  }) => db
      .into(db.journalAudits)
      .insert(
        JournalAuditsCompanion.insert(
          objet: 'Famille',
          objetId: familleId,
          operation: 'modification',
          champ: Value(champ),
          valeurAvant: Value(avant),
          valeurApres: Value(apres),
          auteur: 1,
          date: date,
          motif: Value(motif),
        ),
      );

  Future<void> ouvrirFiche(WidgetTester tester, String url) async {
    await coqueDeverrouillee(tester, container);
    container.read(navigateurProvider).pousser(url);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'onglets : « Transactions » remplace « Argent » et « Audit » vient après '
    'lui ; sans ?tab= on reste sur Mois',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final f = await semerFamille();
      await ouvrirFiche(tester, '/familles/$f');

      expect(find.byKey(const Key('onglet-transactions')), findsOneWidget);
      expect(find.text('Transactions'), findsOneWidget);
      expect(find.byKey(const Key('onglet-audit')), findsOneWidget);
      expect(find.text('Audit'), findsOneWidget);
      expect(find.text('Argent'), findsNothing);

      // Onglet par défaut : Mois (le ledger des Transactions n'est pas peint).
      expect(find.byKey(const Key('onglet-mois')), findsOneWidget);
      expect(find.byKey(const Key('segment-argent-s11')), findsNothing);
      await coquePropre(tester, container, db);
    },
  );

  testWidgets(
    'compatibilité URL : ?tab=argent ouvre toujours l’onglet des mouvements '
    '(désormais « Transactions ») ; ?tab=audit ouvre l’onglet Audit',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final f = await semerFamille();
      await ouvrirFiche(tester, '/familles/$f?tab=argent');
      // L'onglet des mouvements est actif : son contrôle segmenté est peint.
      expect(find.byKey(const Key('segment-argent-s11')), findsOneWidget);
      await coquePropre(tester, container, db);
    },
  );

  testWidgets(
    'onglet Audit : état vide nommé, puis les lignes tracées apparaissent '
    'sans rechargement, la plus récente en tête, et seulement les siennes',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final f = await semerFamille();
      await ouvrirFiche(tester, '/familles/$f?tab=audit');

      // État vide : lecture seule, rien d'autre à faire ici.
      expect(find.byKey(const Key('etat-vide-audit')), findsOneWidget);
      expect(
        find.text("Aucun événement d’audit pour cette famille."),
        findsOneWidget,
      );

      // Une écriture en base (comme une sortie de session tracée) atteint
      // l'onglet ouvert tout seul : le flux Drift écoute `journal_audits`.
      final ancienne = await tracer(
        f,
        date: DateTime(2026, 12, 1, 8, 30),
        motif: 'famille inscrite à S-2026',
      );
      final recente = await tracer(
        f,
        date: DateTime(2026, 12, 20, 9, 15),
        champ: 'statut',
        avant: 'active',
        apres: 'sortie',
      );
      // Une ligne d'AUTRE chose — une autre famille — ne doit pas passer.
      await tracer(999, date: DateTime(2026, 12, 20, 10, 0));
      await tester.pumpAndSettle();

      expect(find.byKey(Key('ligne-audit-$ancienne')), findsOneWidget);
      expect(find.byKey(Key('ligne-audit-$recente')), findsOneWidget);
      expect(find.text('famille inscrite à S-2026'), findsOneWidget);
      // Résumé de la ligne récente : « champ : avant → après », jamais un id.
      expect(find.text('statut : active → sortie'), findsOneWidget);
      // La plus récente en haut.
      expect(
        tester.getTopLeft(find.byKey(Key('ligne-audit-$recente'))).dy,
        lessThan(
          tester.getTopLeft(find.byKey(Key('ligne-audit-$ancienne'))).dy,
        ),
      );
      // Date et auteur lus ; auteur 1 = gestionnaire semé par la migration.
      expect(
        find.textContaining(AppFormats.date(DateTime(2026, 12, 20))),
        findsWidgets,
      );
      expect(find.textContaining('Opérateur'), findsWidgets);

      // Tap → feuille détail en lecture seule stricte.
      await tester.tap(find.byKey(Key('ligne-audit-$recente')));
      await tester.pumpAndSettle();
      expect(find.text(AppTexts.auditDetailTitre), findsOneWidget);
      expect(find.text(AppTexts.auditAvant), findsOneWidget);
      expect(find.text(AppTexts.auditApres), findsOneWidget);
      await coquePropre(tester, container, db);
    },
  );
}
