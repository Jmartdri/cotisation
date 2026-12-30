import 'package:drift/drift.dart';

import '../../domain/values/mois_calendaire.dart';
import '../../domain/values/motifs.dart';
import '../../domain/values/roles.dart';
import '../../domain/values/statuts.dart';

/// Convertisseurs enums <-> texte (les noms Dart sont stockés tels quels).
abstract class _EnumText<T extends Enum> extends TypeConverter<T, String> {
  const _EnumText(this._values);

  final List<T> _values;

  @override
  T fromSql(String fromDb) => _values.firstWhere(
    (e) => e.name == fromDb,
    orElse: () => throw FormatException('Valeur enum inconnue: $fromDb'),
  );

  @override
  String toSql(T value) => value.name;
}

class StatutSessionConverter extends _EnumText<StatutSession> {
  const StatutSessionConverter() : super(StatutSession.values);
}

class StatutSessionMoisConverter extends _EnumText<StatutSessionMois> {
  const StatutSessionMoisConverter() : super(StatutSessionMois.values);
}

class StatutFamilleConverter extends _EnumText<StatutFamille> {
  const StatutFamilleConverter() : super(StatutFamille.values);
}

class StatutAdhesionCotisationConverter
    extends _EnumText<StatutAdhesionCotisation> {
  const StatutAdhesionCotisationConverter()
    : super(StatutAdhesionCotisation.values);
}

class StatutObligationConverter extends _EnumText<StatutObligation> {
  const StatutObligationConverter() : super(StatutObligation.values);
}

class StatutLigneObligationConverter extends _EnumText<StatutLigneObligation> {
  const StatutLigneObligationConverter() : super(StatutLigneObligation.values);
}

class StatutEcritureConverter extends _EnumText<StatutEcriture> {
  const StatutEcritureConverter() : super(StatutEcriture.values);
}

class StatutImputationConverter extends _EnumText<StatutImputation> {
  const StatutImputationConverter() : super(StatutImputation.values);
}

class MoisCalendaireConverter extends _EnumText<MoisCalendaire> {
  const MoisCalendaireConverter() : super(MoisCalendaire.values);
}

class MotifDecaissementConverter extends _EnumText<MotifDecaissement> {
  const MotifDecaissementConverter() : super(MotifDecaissement.values);
}

class MotifFinAdhesionConverter extends _EnumText<MotifFinAdhesion> {
  const MotifFinAdhesionConverter() : super(MotifFinAdhesion.values);
}

class RoleUtilisateurConverter extends _EnumText<RoleUtilisateur> {
  const RoleUtilisateurConverter() : super(RoleUtilisateur.values);
}
