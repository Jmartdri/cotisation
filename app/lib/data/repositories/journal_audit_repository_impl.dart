import 'package:drift/drift.dart';

import '../../core/textes/app_texts.dart';
import '../../domain/models/journal_audit.dart';
import '../../domain/models/ligne_audit.dart';
import '../../domain/repositories/journal_audit_repository.dart';
import '../datasources/database.dart';

/// Lecture du journal d'audit (6.3) : jointure auteur, filtres objet/période/
/// famille. Pur lecteur — aucune écriture, jamais de `journaliser()` ici.
class JournalAuditRepositoryImpl implements JournalAuditRepository {
  JournalAuditRepositoryImpl(this._db);

  final AppDatabase _db;

  @override
  Stream<List<LigneAudit>> watch(JournalFiltre filtre) {
    final q =
        _db.select(_db.journalAudits).join([
          leftOuterJoin(
            _db.utilisateurs,
            _db.utilisateurs.id.equalsExp(_db.journalAudits.auteur),
          ),
        ])..orderBy([
          OrderingTerm.desc(_db.journalAudits.date),
          OrderingTerm.desc(_db.journalAudits.id),
        ]);

    final objet = filtre.objet;
    if (objet != null) {
      final connue = switch (objet) {
        ObjetAudit.famille => 'Famille',
        ObjetAudit.personne => 'Personne',
        ObjetAudit.autre => null,
      };
      q.where(
        connue == null
            ? _db.journalAudits.objet.isNotIn(const ['Famille', 'Personne'])
            : _db.journalAudits.objet.equals(connue),
      );
    }
    final periode = filtre.periode;
    if (periode != null) {
      final (debut, fin) = periode;
      q.where(
        _db.journalAudits.date.isBiggerOrEqualValue(debut) &
            _db.journalAudits.date.isSmallerOrEqualValue(fin),
      );
    }
    final familleId = filtre.familleId;
    if (familleId != null) {
      // Ligne de la famille elle-même OU ligne Personne d'un membre, adhé-
      // sions passées comprises (`fin` non borné, règle 30).
      final adhesion = _db.adhesionFamilles;
      final uneColonne = adhesion.personneId;
      final sousRequete = _db.selectOnly(adhesion, distinct: true)
        ..addColumns([uneColonne])
        ..where(
          adhesion.familleId.equals(familleId) &
              adhesion.personneId.equalsExp(_db.journalAudits.objetId),
        );
      final membreDeLaFamille = existsQuery(sousRequete);
      q.where(
        (_db.journalAudits.objet.equals('Famille') &
                _db.journalAudits.objetId.equals(familleId)) |
            (_db.journalAudits.objet.equals('Personne') & membreDeLaFamille),
      );
    }
    return q.watch().map(
      (rows) => [
        for (final r in rows) _toDomain(r.readTable(_db.journalAudits), r),
      ],
    );
  }

  LigneAudit _toDomain(JournalAuditRow row, TypedResult read) => LigneAudit(
    id: row.id,
    date: row.date,
    objet: row.objet,
    objetId: row.objetId,
    operation: OperationAudit.values.byName(row.operation),
    champ: row.champ,
    valeurAvant: row.valeurAvant,
    valeurApres: row.valeurApres,
    auteur: row.auteur,
    auteurNom: read.read(_db.utilisateurs.nom) ?? AppTexts.utilisateurSupprime,
    motif: row.motif,
  );
}
