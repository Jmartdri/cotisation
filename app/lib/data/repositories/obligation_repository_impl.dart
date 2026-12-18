import 'package:drift/drift.dart';

import '../../domain/models/obligation_mensuelle.dart';
import '../../domain/repositories/obligation_repository.dart';
import '../../domain/values/montant.dart';
import '../../domain/values/statuts.dart';
import '../datasources/database.dart';

/// Implémentation Drift du port des obligations (3.1).
class ObligationRepositoryImpl implements ObligationRepository {
  ObligationRepositoryImpl(this._db);

  final AppDatabase _db;

  @override
  Future<ObligationMensuelle?> parAdhesionEtMois(
    int adhesionCotisationId,
    int sessionMoisId,
  ) async {
    final row =
        await (_db.select(_db.obligationMensuelles)
              ..where(
                (t) =>
                    t.adhesionCotisationId.equals(adhesionCotisationId) &
                    t.sessionMoisId.equals(sessionMoisId) &
                    t.statut.equalsValue(StatutObligation.annulee).not(),
              )
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _toDomain(row);
  }

  @override
  Future<int> inserer(ObligationMensuelle obligation) =>
      _db.into(_db.obligationMensuelles).insert(_companion(obligation));

  ObligationMensuellesCompanion _companion(ObligationMensuelle o) =>
      ObligationMensuellesCompanion.insert(
        adhesionCotisationId: o.adhesionCotisationId,
        sessionMoisId: o.sessionMoisId,
        baremeId: o.baremeId,
        effectif: o.effectif,
        montantDue: o.montantDue.value,
        montantPaye: Value(o.montantPaye.value),
        statut: o.statut,
      );

  ObligationMensuelle _toDomain(ObligationMensuelleRow row) =>
      ObligationMensuelle(
        id: row.id,
        adhesionCotisationId: row.adhesionCotisationId,
        sessionMoisId: row.sessionMoisId,
        baremeId: row.baremeId,
        effectif: row.effectif,
        montantDue: Montant.derive(row.montantDue),
        montantPaye: Montant.derive(row.montantPaye),
        totalAjustements: Montant.zero,
        statut: row.statut,
      );
}
