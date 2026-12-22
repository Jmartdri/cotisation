import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_controller.dart';
import 'verrou_controllers.dart';
import 'verrou_page.dart';

/// Garde GLOBAL de session (6.3, task 6) : posé AU-DESSUS du routeur, il
/// remplace TOUTE la navigation (coque ET routes poussées) par la porte S27
/// quand [porteFermee] est vrai. Une route poussée (fiche, formulaire,
/// sous-écran de Plus) vit au-dessus du shell : sans ce garde, un verrou
/// réarmé pendant qu'elle est ouverte la laisserait visible et interactive
/// avec une session valide — des écritures passeraient porte fermée.
///
/// Ne regarde JAMAIS `demarrageOuvertureProvider` : le rattrapage A23
/// n'appartient qu'au shell (coque montée = déverrouillée). Le garde global
/// ne fait que laisser passer ou masquer le sous-arbre du routeur.
///
/// La levée ([ControleurVerrou.lever], état false) démonte la porte dans le
/// même frame : la décision est un booléen piloté par l'état, jamais une
/// navigation post-frame.
class GardeGlobal extends ConsumerWidget {
  const GardeGlobal({required this.enfant, super.key});

  /// Sous-arbre du routeur (chaque page, push compris), peint tel quel quand
  /// la porte est ouverte.
  final Widget enfant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final identite = ref.watch(authControllerProvider);
    // Le verrou n'est lu qu'ici, identité déjà résolue : son armement à froid
    // juge alors un vrai PIN posé, jamais une identité fictive.
    final verrou = ref.watch(controleurVerrouProvider);
    if (identite.isLoading) {
      // Restauration à froid : ni porte (elle jugerait pose vs saisie sur une
      // identité fictive), ni navigation (son contenu attend l'identité).
      return const Scaffold(body: SizedBox.shrink());
    }
    if (porteFermee(identite, verrou)) {
      // Le sous-arbre du routeur (et son Navigator/Overlay) est retiré :
      // la porte est peinte dans SON PROPRE Navigator, sinon son champ PIN
      // (EditableText) n'a aucun Overlay et casse le framework dès qu'on
      // interagit avec lui.
      return Navigator(
        pages: const [MaterialPage(child: VerrouPage(mode: VerrouMode.porte))],
        onDidRemovePage: (_) {},
      );
    }
    return enfant;
  }
}
