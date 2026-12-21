import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../composition/providers.dart';
import '../domain/models/ligne_audit.dart';
import 'active_session_provider.dart';

/// S25 — filtre du journal (README_UI) : objet + période + famille, en ET.
/// La période est un mode ; ses bornes effectives se calculent ici, pas en
/// dure dans l'écran.
enum PeriodeAudit { toutes, ceMois, session }

class FiltreAudit {
  const FiltreAudit({
    this.objet,
    this.periode = PeriodeAudit.toutes,
    this.familleId,
  });

  final ObjetAudit? objet;
  final PeriodeAudit periode;
  final int? familleId;

  FiltreAudit copieAvec({
    ObjetAudit? objet,
    PeriodeAudit? periode,
    int? familleId,
  }) => FiltreAudit(
    objet: objet ?? this.objet,
    periode: periode ?? this.periode,
    familleId: familleId ?? this.familleId,
  );
}

class FiltreAuditNotifier extends Notifier<FiltreAudit> {
  @override
  FiltreAudit build() => const FiltreAudit();

  /// Tap sur le chip déjà actif : le filtre s'éteint (compose librement).
  void toggleObjet(ObjetAudit objet) => state = FiltreAudit(
    objet: state.objet == objet ? null : objet,
    periode: state.periode,
    familleId: state.familleId,
  );

  void togglePeriode(PeriodeAudit periode) => state = FiltreAudit(
    objet: state.objet,
    periode: state.periode == periode ? PeriodeAudit.toutes : periode,
    familleId: state.familleId,
  );

  /// null = « Toutes » (chip de nouveau actif).
  void setFamille(int? familleId) => state = FiltreAudit(
    objet: state.objet,
    periode: state.periode,
    familleId: familleId,
  );
}

final filtreAuditProvider = NotifierProvider<FiltreAuditNotifier, FiltreAudit>(
  FiltreAuditNotifier.new,
);

/// Bornes de la période du filtre (null = non filtré). Née ici plutôt que
/// recopiée depuis caisse_controllers : la version caisse ignore les lignes
/// datées exactement à minuit (la période « Session » commence à minuit).
final bornesAuditProvider = Provider<(DateTime, DateTime)?>((ref) {
  switch (ref.watch(filtreAuditProvider).periode) {
    case PeriodeAudit.toutes:
      return null;
    case PeriodeAudit.ceMois:
      final a = ref.watch(horlogeProvider)();
      return (DateTime(a.year, a.month), DateTime(a.year, a.month + 1));
    case PeriodeAudit.session:
      final s = ref.watch(sessionCouranteProvider);
      if (s == null) return null;
      // `dateFin` est un jour civil inclus ; `>=` en base couvre minuit.
      return (
        DateTime(s.dateDebut.year, s.dateDebut.month, s.dateDebut.day),
        DateTime(s.dateFin.year, s.dateFin.month, s.dateFin.day + 1),
      );
  }
});

/// Lignes affichées : le filtre réduit le `watch` côté base (jamais un
/// filtre en mémoire sur un flux complet).
final lignesAuditProvider = StreamProvider<List<LigneAudit>>((ref) {
  final f = ref.watch(filtreAuditProvider);
  return ref
      .watch(journalAuditRepositoryProvider)
      .watch(
        JournalFiltre(
          objet: f.objet,
          periode: ref.watch(bornesAuditProvider),
          familleId: f.familleId,
        ),
      );
});
