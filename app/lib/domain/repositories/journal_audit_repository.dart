import '../models/ligne_audit.dart';

/// Port de lecture du journal d'audit (6.3) — pur lecteur, aucune écriture.
abstract interface class JournalAuditRepository {
  /// Lignes filtrées, date décroissante.
  Stream<List<LigneAudit>> watch(JournalFiltre filtre);
}
