import 'package:flutter/material.dart';

import '../../data/datasources/database.dart' show TransactionEntry;
import '../../domain/values/statuts.dart' show StatutEcriture;
import '../format/app_formats.dart';
import '../textes/app_texts.dart';
import '../theme/app_colors.dart';

/// Ligne de ledger partagée (S17 caisse / S11 onglet Argent) :
/// - `leading` : flèche entrée (↑) / sortie (↓) colorée
/// - `title` : libellé identifiant l'écriture (famille en Caisse, payeur/motif en S11)
/// - `subtitle` : date (+ motif en Caisse, + mention « remplace le… » en S11)
/// - `trailing` : **montant signé à droite** (chiffres tabulaires, couleur entrée/sortie)
///   ; annulée = montant barré + 'Annulée' dessous
class LedgerRow extends StatelessWidget {
  const LedgerRow({
    required this.entree,
    required this.cle,
    required this.titre,
    required this.sousTitre,
    this.onTap,
    super.key,
  });

  final TransactionEntry entree;
  final Key cle;
  final String titre;
  final String sousTitre;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = AppSemantiques.de(context);
    final entreeCase = entree.type == 'versement';
    final annulee = entree.statut == StatutEcriture.annule;
    final styleAnnule = annulee
        ? const TextStyle(
            color: Colors.grey,
            decoration: TextDecoration.lineThrough,
            decorationColor: Colors.grey,
          )
        : null;
    final couleurSignature = annulee
        ? Colors.grey
        : (entreeCase ? s.entree : s.sortie);
    final mention = entree.remplaceDate == null
        ? null
        : entree.type == 'versement'
        ? AppTexts.remplaceVersementDu(AppFormats.date(entree.remplaceDate!))
        : AppTexts.remplaceDecaissementDu(
            AppFormats.date(entree.remplaceDate!),
          );
    final montantTexte =
        '${entreeCase ? '+' : '−'}${AppFormats.montant(entree.montant.value)}';

    return ListTile(
      key: cle,
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        entreeCase ? Icons.call_received : Icons.call_made,
        color: couleurSignature,
      ),
      title: Text(titre, style: styleAnnule),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(sousTitre, style: styleAnnule),
          if (mention != null)
            Text(
              mention,
              style: (styleAnnule ?? const TextStyle()).copyWith(
                fontSize: 12,
                fontStyle: FontStyle.italic,
              ),
            ),
        ],
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            montantTexte,
            style:
                styleAnnule ??
                TextStyle(
                  color: couleurSignature,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
          if (annulee)
            Text(
              AppTexts.ecritureAnnulee,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
        ],
      ),
      onTap: onTap,
    );
  }
}
