import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_controller.dart';
import 'verrou_controllers.dart';
import 'verrou_page.dart';

/// Garde GLOBAL (6.7 T6) : peint la porte S27 en couche au-dessus du routeur,
/// sans le remplacer — le sous-arbre reste monté porte fermée (State survit).
class GardeGlobal extends ConsumerStatefulWidget {
  const GardeGlobal({required this.enfant, super.key});

  /// Sous-arbre du routeur (chaque page, push compris).
  final Widget enfant;

  @override
  ConsumerState<GardeGlobal> createState() => _GardeGlobalState();
}

class _GardeGlobalState extends ConsumerState<GardeGlobal> {
  /// Le blanc n'existe qu'à la restauration à froid ; plus tard ce serait un
  /// login derrière la porte, et le peindre démonterait VerrouPage en plein PIN.
  bool _identiteResolue = false;

  @override
  Widget build(BuildContext context) {
    final identite = ref.watch(authControllerProvider);
    final verrou = ref.watch(controleurVerrouProvider);
    if (!_identiteResolue) {
      if (identite.isLoading) {
        return const Scaffold(body: SizedBox.shrink());
      }
      _identiteResolue = true;
    }
    final porte = porteFermee(identite, verrou);
    // Sous-arbre vivant sous trois verrous complémentaires : Focus (focus +
    // clavier), Absorb+Ignore (tap), Offstage (peinture).
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: porte,
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            descendantsAreFocusable: !porte,
            child: AbsorbPointer(
              absorbing: porte,
              child: IgnorePointer(ignoring: porte, child: widget.enfant),
            ),
          ),
        ),
        if (porte)
          Navigator(
            // La porte a son propre Navigator : son champ PIN trouve l'Overlay
            // dont EditableText a besoin, les pages du routeur en étant hors arbre.
            key: const Key('garde-porte'),
            pages: const [
              MaterialPage(child: VerrouPage(mode: VerrouMode.porte)),
            ],
            onDidRemovePage: (_) {},
          ),
      ],
    );
  }
}
