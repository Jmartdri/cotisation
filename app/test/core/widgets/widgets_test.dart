import 'package:cotisation/core/format/app_formats.dart';
import 'package:cotisation/core/textes/app_texts.dart';
import 'package:cotisation/core/theme/app_colors.dart';
import 'package:cotisation/core/theme/app_dims.dart';
import 'package:cotisation/core/theme/app_theme.dart';
import 'package:cotisation/core/widgets/app_button.dart';
import 'package:cotisation/core/widgets/amount_text.dart';
import 'package:cotisation/core/widgets/empty_state.dart';
import 'package:cotisation/core/widgets/impact_preview.dart';
import 'package:cotisation/core/widgets/section_card.dart';
import 'package:cotisation/core/widgets/status_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

Widget _hache(Widget enfant, {Brightness b = Brightness.light}) => MaterialApp(
  theme: AppTheme.de(b),
  home: Scaffold(body: enfant),
);

/// Les chiffres tabulaires sont-ils actifs sur le texte rendu (style effectif
/// du RichText, celui que le moteur de peinture utilise réellement) ?
bool _chiffresTabulaires(WidgetTester tester, Finder texte) {
  final style = tester.renderObject<RenderParagraph>(texte).text.style;
  return (style?.fontFeatures ?? const []).contains(
    const FontFeature.tabularFigures(),
  );
}

void main() {
  testWidgets('AmountText affiche le montant formaté + Ar (widget test DoD)', (
    tester,
  ) async {
    await tester.pumpWidget(_hache(const AmountText(1250)));
    expect(find.text(AppFormats.montant(1250)), findsOneWidget);
  });

  testWidgets('AmountText colore selon le signe (sémantique entree/sortie)', (
    tester,
  ) async {
    await tester.pumpWidget(_hache(const AmountText(100, solde: true)));
    final positif = tester.widget<Text>(find.byType(Text));
    await tester.pumpWidget(_hache(const AmountText(-100, solde: true)));
    final negatif = tester.widget<Text>(find.byType(Text));
    final s = AppSemantiques.of(Brightness.light);
    expect(positif.style!.color, s.entree);
    expect(negatif.style!.color, s.sortie);
  });

  // Verrou 6.4 : les montants des écrans 6.4 (cartes S20, feuille tarif,
  // récap S23, ImpactPreview) passent par ces deux chemins de rendu — le
  // style effectif doit porter les chiffres tabulaires (Material 3 par
  // défaut aligne mal les colonnes de chiffres).
  testWidgets('AmountText : chiffres tabulaires, solde ou non (verrou 6.4)', (
    tester,
  ) async {
    await tester.pumpWidget(_hache(const AmountText(1250)));
    expect(
      _chiffresTabulaires(tester, find.text(AppFormats.montant(1250))),
      isTrue,
      reason: 'AmountText sans solde hérite du thème',
    );
    await tester.pumpWidget(_hache(const AmountText(1250, solde: true)));
    expect(
      _chiffresTabulaires(tester, find.text(AppFormats.montant(1250))),
      isTrue,
      reason: 'AmountText solde porte le style lui-même',
    );
  });

  testWidgets('ImpactPreview : lignes en chiffres tabulaires (verrou 6.4)', (
    tester,
  ) async {
    await tester.pumpWidget(
      _hache(const ImpactPreview(lignes: ['Tarif 16 000 → 20 000 Ar'])),
    );
    expect(
      _chiffresTabulaires(tester, find.text('Tarif 16 000 → 20 000 Ar')),
      isTrue,
    );
  });

  testWidgets('StatusChip : libellé AppTexts + couleur sémantique', (
    tester,
  ) async {
    await tester.pumpWidget(
      _hache(const StatusChip(StatutSessionUi.brouillon)),
    );
    expect(find.text('Brouillon'), findsOneWidget);
    final chip = tester.widget<Chip>(find.byType(Chip));
    final bg = (chip.backgroundColor)!;
    expect(bg, AppSemantiques.of(Brightness.light).attention);
  });

  testWidgets('SectionCard rend son titre et son contenu', (tester) async {
    await tester.pumpWidget(
      _hache(
        const SectionCard(
          titre: 'Échéancier',
          enfant: Text('contenu', key: Key('corp')),
        ),
      ),
    );
    expect(find.text('Échéancier'), findsOneWidget);
    expect(find.byKey(const Key('corp')), findsOneWidget);
  });

  testWidgets('EmptyState affiche message + action optionnelle', (
    tester,
  ) async {
    var appuye = false;
    await tester.pumpWidget(
      _hache(
        EmptyState(
          message: AppTexts.guiderPremiereSession,
          action: FilledButton(
            onPressed: () => appuye = true,
            child: const Text('Aller'),
          ),
        ),
      ),
    );
    expect(find.text(AppTexts.guiderPremiereSession), findsOneWidget);
    await tester.tap(find.text('Aller'));
    expect(appuye, isTrue);
  });

  testWidgets('AppButton primaire/secondaire/danger existent', (tester) async {
    await tester.pumpWidget(
      _hache(
        Column(
          children: [
            AppButton(
              label: 'P',
              variante: VarianteButton.primaire,
              onPressed: () {},
            ),
            AppButton(
              label: 'S',
              variante: VarianteButton.secondaire,
              onPressed: () {},
            ),
            AppButton(
              label: 'D',
              variante: VarianteButton.danger,
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
    expect(find.text('P'), findsOneWidget);
    expect(find.text('S'), findsOneWidget);
    expect(find.text('D'), findsOneWidget);
  });

  testWidgets('les composants tiennent sans overflow à 360dp', (tester) async {
    tester.view.physicalSize = const Size(AppSizes.ecranEtroit, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _hache(
        const SectionCard(
          titre: 'Échéancier',
          enfant: Column(
            children: [
              AmountText(123456789),
              StatusChip(StatutSessionUi.active),
              EmptyState(message: 'vide'),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
