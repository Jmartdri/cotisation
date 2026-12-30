import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/data/datasources/drift_variable.dart';
import 'package:cotisation/domain/values/mois_calendaire.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/active_session_provider.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// Lot 6.7 T13 (terrain 29/12, arbitrage utilisateur) : une famille peut
/// tenir PLUSIEURS sessions. La feuille « Inscrire à la session » liste les
/// sessions actives non encore tenues (« Autres sessions », chip « à venir »
/// pour celles qui commencent après aujourd'hui) ; le tap inscrit séance
/// tenante — une session à venir naît `planifiee`, effet au 1ᵉʳ du mois de
/// son début. Horloge figée au 10/10/2025.
void main() {
  late AppDatabase db;
  late ProviderContainer container;
  final maintenant = DateTime(2025, 10, 10);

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

  tearDown(() async {
    container.dispose();
    await db.close().timeout(const Duration(seconds: 5));
  });

  Future<int> semerSession({
    required String libelle,
    required DateTime debut,
    required DateTime fin,
    required List<int> moisOuverts,
  }) async {
    final s = await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            libelle: libelle,
            dateDebut: debut,
            dateFin: fin,
            nbMois: 12,
            statut: StatutSession.active,
          ),
        );
    await db
        .into(db.baremes)
        .insert(
          BaremesCompanion.insert(
            sessionId: s,
            montant: 10000,
            dateDebut: debut,
          ),
        );
    for (final m in moisOuverts) {
      final b = DateTime(debut.year, debut.month + m, 1);
      await db
          .into(db.sessionMois)
          .insert(
            SessionMoisCompanion.insert(
              sessionId: s,
              sequence: m + 1,
              mois: MoisCalendaire.fromDateTime(b),
              debut: b,
              fin: DateTime(b.year, b.month + 1, 0),
              statut: StatutSessionMois.ouvert,
            ),
          );
    }
    return s;
  }

  Future<int> semerFamilleHorsSession() async {
    final f = await db
        .into(db.familles)
        .insert(
          FamillesCompanion.insert(
            nom: 'Fahra',
            dateCreation: DateTime(2025, 1, 1),
            statut: StatutFamille.active,
          ),
        );
    final rabe = await db
        .into(db.personnes)
        .insert(PersonnesCompanion.insert(nom: 'Rabe'));
    await db
        .into(db.adhesionFamilles)
        .insert(
          AdhesionFamillesCompanion.insert(
            personneId: rabe,
            familleId: f,
            debut: DateTime(2025, 1, 1),
            debutEffet: DateTime(2025, 1, 1),
          ),
        );
    return f;
  }

  Future<void> ouvrirFeuille(WidgetTester tester, int familleId) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await coqueDeverrouillee(tester, container);
    container.read(goRouterProvider).push('/familles/$familleId');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu-plus-famille')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu-inscrire-session')));
    await tester.pumpAndSettle();
  }

  Future<void> attendreSnack(WidgetTester tester, String texte) async {
    var garde = 0;
    while (find.text(texte).evaluate().isEmpty && garde++ < 20) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('feuille Inscrire : la session à venir se propose avec sa chip '
      'et le tap la fait naître planifiée (effet au 1er du mois de début)', (
    tester,
  ) async {
    final enCours = await semerSession(
      libelle: 'S-2025',
      debut: DateTime(2025, 1, 1),
      fin: DateTime(2025, 12, 31),
      moisOuverts: [9],
    );
    final aVenir = await semerSession(
      libelle: 'S-2026',
      debut: DateTime(2026, 1, 1),
      fin: DateTime(2026, 12, 31),
      moisOuverts: const [],
    );
    container.read(activeSessionProvider.notifier).selectionner(enCours);
    final fahra = await semerFamilleHorsSession();
    await ouvrirFeuille(tester, fahra);

    expect(find.byKey(const Key('feuille-inscrire-session')), findsOneWidget);
    // La session à venir se propose sous « Autres sessions », marquée.
    expect(find.byKey(const Key('autres-sessions-titre')), findsOneWidget);
    final ligne = find.byKey(Key('autre-session-$aVenir'));
    expect(ligne, findsOneWidget);
    expect(
      find.descendant(of: ligne, matching: find.text(AppTexts.sessionAVenir)),
      findsOneWidget,
    );

    await tester.tap(ligne);
    await attendreSnack(tester, AppTexts.familleInscriteSession);
    await tester.pumpAndSettle();

    // Base : la seconde adhésion naît planifiée, effet au 1ᵉʳ du mois du
    // début de session — le jour du geste ne facture jamais à l'avance.
    List<AdhesionCotisationRow> adhesions = const [];
    await tester.runAsync(() async {
      adhesions = await (db.select(
        db.adhesionCotisations,
      )..where((t) => t.familleId.equals(fahra))).get();
    });
    expect(adhesions, hasLength(1));
    expect(adhesions.single.sessionId, aVenir);
    expect(
      adhesions.single.statut,
      StatutAdhesionCotisation.planifiee,
      reason: 'la session n\'a pas commencé : planifiée, jamais active',
    );
    expect(adhesions.single.debutEffet, DateTime(2026, 1, 1));
    expect(adhesions.single.dateDebut, maintenant);
    // Aucune ligne d'obligance à l'avance pour la session à venir.
    var lignes = 0;
    await tester.runAsync(() async {
      lignes =
          (await db
                  .customSelect(
                    '''SELECT COUNT(*) AS n FROM obligation_lignes l
             JOIN obligation_mensuelles o ON o.id = l.obligation_id
             JOIN adhesion_cotisations ac ON ac.id = o.adhesion_cotisation_id
             WHERE ac.session_id = ?''',
                    variables: [DriftVariable.sqlInt(aVenir)],
                  )
                  .get())
              .single
              .read<int>('n');
    });
    expect(
      lignes,
      0,
      reason: 'rien d\'avance — l\'automate éveilla à l\'heure',
    );

    // La tenue quitte la liste des proposables (flux famille rejoué).
    expect(find.byKey(Key('autre-session-$aVenir')), findsNothing);
    expect(tester.takeException(), isNull);
    await coquePropre(tester, container, db);
  });
}
