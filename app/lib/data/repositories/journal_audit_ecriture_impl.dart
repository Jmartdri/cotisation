import '../../domain/models/journal_audit.dart';
import '../../domain/repositories/journal_audit_ecriture.dart';
import '../datasources/database.dart';

/// Écriture du journal (règle 31) : même insertion que
/// `FamilleRepositoryImpl.journaliser()` — un seul point d'entrée en base.
class JournalAuditWriterDrift implements JournalAuditWriter {
  JournalAuditWriterDrift(this._db);

  final AppDatabase _db;

  @override
  Future<void> journaliser(JournalAudit audit) => _db.journaliser(audit);
}
