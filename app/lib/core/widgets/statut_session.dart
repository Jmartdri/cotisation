import 'package:flutter/material.dart';

import '../../domain/models/session.dart';
import '../textes/app_texts.dart';
import '../theme/app_colors.dart';
import '../theme/app_dims.dart';

/// Arbitrage 30/12 — couleurs de statut de session : bleu = active, gris =
/// clôturée, orange = brouillon. Une seule source pour l'accueil, le
/// sélecteur et S20 (ruban et texte teinté partagent la même couleur).
Color couleurStatutSession(BuildContext context, StatutSessionUi statut) {
  final s = AppSemantiques.de(context);
  return switch (statut) {
    StatutSessionUi.active => s.info,
    StatutSessionUi.cloturee => Theme.of(context).colorScheme.outline,
    StatutSessionUi.brouillon => s.attention,
  };
}

/// Statut de session en **texte teinté** (jamais de pastille sur la carte ni
/// dans le sélecteur) — ellipse si la place manque.
class TexteStatutSession extends StatelessWidget {
  const TexteStatutSession(this.statut, {super.key});

  final StatutSessionUi statut;

  @override
  Widget build(BuildContext context) => Text(
    AppTexts.statutSession(statut),
    overflow: TextOverflow.ellipsis,
    style: TextStyle(color: couleurStatutSession(context, statut)),
  );
}

/// Vrai si `dateFin` (dernier jour couvert, minuit) est franchi d'au moins un
/// jour : la session est terminée sans être clôturée (D35 : rien ne clôture
/// tout seul, c'est l'écran qui doit le dire).
bool sessionTermee(Session session, DateTime maintenant) =>
    maintenant.difference(session.dateFin).inDays >= 1;

/// Ruban de statut : fin liseré à gauche de la carte (patron S28), jamais de
/// fond coloré.
class RubanStatut extends StatelessWidget {
  const RubanStatut({required this.couleur, required this.enfant, super.key});

  final Color couleur;
  final Widget enfant;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(width: AppSizes.ruban, color: couleur),
        Expanded(child: enfant),
      ],
    ),
  );
}
