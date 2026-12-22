import '../models/journal_audit.dart';

/// Port d'écriture du journal d'audit (règle 31, 6.4), symétrique du port de
/// lecture 6.3 : les services qui ne tiennent pas `FamilleRepository`
/// journalisent par lui. Écriture unique — la même insertion que
/// `FamilleRepository.journaliser()`.
abstract interface class JournalAuditWriter {
  Future<void> journaliser(JournalAudit audit);
}
