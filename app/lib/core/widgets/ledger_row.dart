import 'package:flutter/material.dart';

import '../../data/datasources/database.dart' show TransactionEntry;
import '../../domain/values/statuts.dart' show StatutEcriture;
import '../format/app_formats.dart';
import '../textes/app_texts.dart';
import '../theme/app_colors.dart';

/// Ligne de ledger partagée (S17 caisse / S11 onglet Argent de la fiche) :
/// date et libellé portés par l'appelant, montant **signé** (entrée « + »,
/// sortie « − », couleurs sémantiques — jamais la couleur seule), statut.
/// Écriture annulée : grisée et barrée ; écriture ressaisie : mention
/// « remplace le versement du {date de l'originale} » (lien C1 lu).
class LedgerRow extends StatelessWidget {
  const LedgerRow({
    required this.entree,
    required this.cle,
    this.ligneSecondaire,
    this.onTap,
    super.key,
  });

  final TransactionEntry entree;
  final Key cle;

  /// Seconde ligne du marbre (date · libellé, famille en S17) — c'est
  /// l'appelant qui la compose : la caisse cite la famille, l'onglet Argent
  /// le payeur ou le motif.
  final String? ligneSecondaire;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = AppSemantiques.de(context);
    final entreeCase = entree.type == 'versement';
    final annulee = entree.statut == StatutEcriture.annule;
    // Annulée : plus de couleur sémantique, gris + barre partout (lisibilité
    // sans couleur — contraste avec la ligne valide).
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
    return ListTile(
      key: cle,
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        entreeCase ? Icons.call_received : Icons.call_made,
        color: couleurSignature,
      ),
      title: Text(
        '${entreeCase ? '+' : '−'}${AppFormats.montant(entree.montant.value)}',
        style: styleAnnule ?? TextStyle(color: couleurSignature),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (ligneSecondaire != null)
            Text(ligneSecondaire!, style: styleAnnule),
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
      trailing: annulee
          ? Text(
              AppTexts.ecritureAnnulee,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            )
          : null,
      onTap: onTap,
    );
  }
}
