import 'package:cotisation/domain/models/journal_audit.dart';
import 'package:cotisation/domain/repositories/journal_audit_ecriture.dart';

/// Double de test du port d'écriture du journal (règle 31) : conserve les
/// lignes dans l'ordre pour les assertions des services testés sans base.
class FakeJournalAuditWriter implements JournalAuditWriter {
  final List<JournalAudit> journal = [];

  @override
  Future<void> journaliser(JournalAudit audit) async => journal.add(audit);
}
