import 'package:cotisation/composition/providers.dart';
import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/data/datasources/database.dart';
import 'package:cotisation/domain/models/ligne_audit.dart';
import 'package:cotisation/domain/values/motifs.dart';
import 'package:cotisation/domain/values/statuts.dart';
import 'package:cotisation/presentation/pages/personne_detail_page.dart';
import 'package:cotisation/presentation/preferences_store.dart';
import 'package:cotisation/presentation/routes.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coque_test_helper.dart';

/// S24 (6.4) — Fiche personne : nom, famille actuelle (ou « sans famille »),
/// succession des adhésions avec périodes et motif de départ, coordonnées
/// éditées dans une feuille et tracées (règle 31). Aucune suppression.
void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PreferencesStore.initialiser();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: overridesCoque(db, [
        horlogeProvider.overrideWithValue(() => DateTime(2026, 12, 21)),
      ]),
    );
  });

  // Pas de tearDown : la fermeture container+db se fait dans le corps du
  // test via `coquePropre` (précédent accueil_s01_test).

  Future<int> personne(String nom, {String? coordonnees}) => db
      .into(db.personnes)
      .insert(
        PersonnesCompanion.insert(nom: nom, coordonnees: Value(coordonnees)),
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

  Future<void> adhesion({
    required int personneId,
    required int familleId,
    required DateTime debutEffet,
    DateTime? finEffet,
    MotifFinAdhesion? motifFin,
  }) => db
      .into(db.adhesionFamilles)
      .insert(
        AdhesionFamillesCompanion.insert(
          personneId: personneId,
          familleId: familleId,
          debut: debutEffet,
          debutEffet: debutEffet,
          finEffet: Value(finEffet),
          motifFin: Value(motifFin),
        ),
      );

  testWidgets('fiche : nom, famille actuelle, adhésions successives avec '
      'périodes et motif', (tester) async {
    final f1 = await famille('Rakoto');
    final f2 = await famille('Ranaivo');
    final a = await personne('Bina');
    await adhesion(
      personneId: a,
      familleId: f1,
      debutEffet: DateTime(2025, 1, 1),
      finEffet: DateTime(2026, 1, 1),
      motifFin: MotifFinAdhesion.transfert,
    );
    await adhesion(
      personneId: a,
      familleId: f2,
      debutEffet: DateTime(2026, 2, 1),
    );

    await coqueDeverrouillee(tester, container);
    container.read(goRouterProvider).go('/plus/personnes');
    await tester.pumpAndSettle();

    // Tap sur la ligne de l'annuaire → fiche poussée.
    await tester.tap(find.byKey(Key('fiche-personne-$a')));
    await tester.pumpAndSettle();

    // La fiche est bien peinte ; l'annuaire reste vivant dessous (route
    // maintenue) : les finders du nom se bornent à la fiche.
    expect(find.byType(PersonneDetailPage), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PersonneDetailPage),
        matching: find.text('Bina'),
      ),
      findsOneWidget,
    );
    // Famille actuelle = celle dont l'effet couvre l'horloge (F2, pas F1).
    expect(
      find.descendant(
        of: find.byKey(const Key('famille-actuelle')),
        matching: find.text('Ranaivo'),
      ),
      findsOneWidget,
    );
    // Succession : les deux adhésions, périodes d'effet et motif traduit.
    expect(
      find.byKey(const Key('liste-adhesions-successives')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('liste-adhesions-successives')),
        matching: find.textContaining(AppFormats.date(DateTime(2025, 1, 1))),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('liste-adhesions-successives')),
        matching: find.textContaining(AppFormats.date(DateTime(2026, 1, 1))),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('liste-adhesions-successives')),
        matching: find.textContaining(AppTexts.motifTransfert),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('liste-adhesions-successives')),
        matching: find.textContaining(AppTexts.periodeEnCours),
      ),
      findsOneWidget,
    );
    await coquePropre(tester, container, db);
  });

  testWidgets('personne sans famille → « sans famille »', (tester) async {
    final b = await personne('Cyrielle');
    await coqueDeverrouillee(tester, container);
    container.read(goRouterProvider).go('/plus/personnes/$b');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sans-famille')), findsOneWidget);
    expect(find.text(AppTexts.sansFamille), findsOneWidget);
    await coquePropre(tester, container, db);
  });

  testWidgets('coordonnées : feuille → enregistrer → fiche à jour sans '
      'reboot + ligne d’audit tracée', (tester) async {
    final a = await personne('Bina', coordonnees: '034 00 000');
    await coqueDeverrouillee(tester, container);
    container.read(goRouterProvider).go('/plus/personnes/$a');
    await tester.pumpAndSettle();
    expect(find.text('034 00 000'), findsOneWidget);

    await tester.tap(find.byKey(const Key('ligne-coordonnees')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('feuille-coordonnees')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('champ-coordonnees')),
      '038 11 222',
    );
    await tester.tap(find.byKey(const Key('bouton-enregistrer-coordonnees')));
    await tester.pumpAndSettle();

    // Feuille fermée, fiche mise à jour SANS reboot (le provider est
    // invalidé, la relecture repart de la base).
    expect(find.byKey(const Key('feuille-coordonnees')), findsNothing);
    expect(find.text('038 11 222'), findsOneWidget);

    // Règle 31 : la ligne est lisible par le port de lecture de la 6.3.
    // Lecture hors fake-async : `watch().first` annule la souscription et le
    // timer de fermeture de drift (durée 0) ne répond jamais sous le faux
    // horloge — `runAsync` est le même filet que `coquePropre`.
    final lignes = (await tester.runAsync(
      () => container
          .read(journalAuditRepositoryProvider)
          .watch(const JournalFiltre(objet: ObjetAudit.personne))
          .first,
    ))!;
    expect(
      lignes.map((l) => l.resume()),
      contains('coordonnees : 034 00 000 → 038 11 222'),
    );
    await coquePropre(tester, container, db);
  });

  testWidgets('aucune action de suppression dans la fiche', (tester) async {
    final b = await personne('Cyrielle');
    await coqueDeverrouillee(tester, container);
    container.read(goRouterProvider).go('/plus/personnes/$b');
    await tester.pumpAndSettle();

    // La fiche est affichée (le test regarde bien la fiche)…
    expect(find.text('Cyrielle'), findsOneWidget);
    // …et nulle part le mot « supprimer » ni une icône corbeille.
    expect(find.textContaining(AppTexts.supprimer), findsNothing);
    expect(find.byIcon(Icons.delete), findsNothing);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
    await coquePropre(tester, container, db);
  });
}
