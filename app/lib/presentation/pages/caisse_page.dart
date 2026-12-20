import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/textes/app_texts.dart';
import '../../core/theme/app_dims.dart';
import '../../core/widgets/section_card.dart';

/// S17 — Caisse (version N1) : en-tête de solde et explication. Le journal
/// des écritures (LedgerRow) et le calcul du solde arrivent avec N2/N4
/// (écrans versement et décaissement) ; afficher un solde figé à 0 serait
/// un mensonge dès la première pièce.
class CaissePage extends ConsumerWidget {
  const CaissePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      children: const [
        SectionCard(
          titre: AppTexts.soldeDeCaisse,
          enfant: Text(AppTexts.aideSoldeCaisse),
        ),
        SizedBox(height: AppSpacing.m),
        Padding(
          padding: EdgeInsets.all(AppSpacing.l),
          child: Text(AppTexts.ecrituresAucune),
        ),
      ],
    );
  }
}
