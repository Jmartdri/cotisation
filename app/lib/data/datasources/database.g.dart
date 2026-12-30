// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $SessionsTable extends Sessions
    with TableInfo<$SessionsTable, SessionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _libelleMeta = const VerificationMeta(
    'libelle',
  );
  @override
  late final GeneratedColumn<String> libelle = GeneratedColumn<String>(
    'libelle',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateDebutMeta = const VerificationMeta(
    'dateDebut',
  );
  @override
  late final GeneratedColumn<DateTime> dateDebut = GeneratedColumn<DateTime>(
    'date_debut',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateFinMeta = const VerificationMeta(
    'dateFin',
  );
  @override
  late final GeneratedColumn<DateTime> dateFin = GeneratedColumn<DateTime>(
    'date_fin',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nbMoisMeta = const VerificationMeta('nbMois');
  @override
  late final GeneratedColumn<int> nbMois = GeneratedColumn<int>(
    'nb_mois',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<StatutSession, String> statut =
      GeneratedColumn<String>(
        'statut',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<StatutSession>($SessionsTable.$converterstatut);
  @override
  List<GeneratedColumn> get $columns => [
    id,
    libelle,
    dateDebut,
    dateFin,
    nbMois,
    statut,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<SessionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('libelle')) {
      context.handle(
        _libelleMeta,
        libelle.isAcceptableOrUnknown(data['libelle']!, _libelleMeta),
      );
    } else if (isInserting) {
      context.missing(_libelleMeta);
    }
    if (data.containsKey('date_debut')) {
      context.handle(
        _dateDebutMeta,
        dateDebut.isAcceptableOrUnknown(data['date_debut']!, _dateDebutMeta),
      );
    } else if (isInserting) {
      context.missing(_dateDebutMeta);
    }
    if (data.containsKey('date_fin')) {
      context.handle(
        _dateFinMeta,
        dateFin.isAcceptableOrUnknown(data['date_fin']!, _dateFinMeta),
      );
    } else if (isInserting) {
      context.missing(_dateFinMeta);
    }
    if (data.containsKey('nb_mois')) {
      context.handle(
        _nbMoisMeta,
        nbMois.isAcceptableOrUnknown(data['nb_mois']!, _nbMoisMeta),
      );
    } else if (isInserting) {
      context.missing(_nbMoisMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SessionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      libelle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}libelle'],
      )!,
      dateDebut: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date_debut'],
      )!,
      dateFin: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date_fin'],
      )!,
      nbMois: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}nb_mois'],
      )!,
      statut: $SessionsTable.$converterstatut.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}statut'],
        )!,
      ),
    );
  }

  @override
  $SessionsTable createAlias(String alias) {
    return $SessionsTable(attachedDatabase, alias);
  }

  static TypeConverter<StatutSession, String> $converterstatut =
      const StatutSessionConverter();
}

class SessionRow extends DataClass implements Insertable<SessionRow> {
  final int id;
  final String libelle;
  final DateTime dateDebut;
  final DateTime dateFin;
  final int nbMois;
  final StatutSession statut;
  const SessionRow({
    required this.id,
    required this.libelle,
    required this.dateDebut,
    required this.dateFin,
    required this.nbMois,
    required this.statut,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['libelle'] = Variable<String>(libelle);
    map['date_debut'] = Variable<DateTime>(dateDebut);
    map['date_fin'] = Variable<DateTime>(dateFin);
    map['nb_mois'] = Variable<int>(nbMois);
    {
      map['statut'] = Variable<String>(
        $SessionsTable.$converterstatut.toSql(statut),
      );
    }
    return map;
  }

  SessionsCompanion toCompanion(bool nullToAbsent) {
    return SessionsCompanion(
      id: Value(id),
      libelle: Value(libelle),
      dateDebut: Value(dateDebut),
      dateFin: Value(dateFin),
      nbMois: Value(nbMois),
      statut: Value(statut),
    );
  }

  factory SessionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionRow(
      id: serializer.fromJson<int>(json['id']),
      libelle: serializer.fromJson<String>(json['libelle']),
      dateDebut: serializer.fromJson<DateTime>(json['dateDebut']),
      dateFin: serializer.fromJson<DateTime>(json['dateFin']),
      nbMois: serializer.fromJson<int>(json['nbMois']),
      statut: serializer.fromJson<StatutSession>(json['statut']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'libelle': serializer.toJson<String>(libelle),
      'dateDebut': serializer.toJson<DateTime>(dateDebut),
      'dateFin': serializer.toJson<DateTime>(dateFin),
      'nbMois': serializer.toJson<int>(nbMois),
      'statut': serializer.toJson<StatutSession>(statut),
    };
  }

  SessionRow copyWith({
    int? id,
    String? libelle,
    DateTime? dateDebut,
    DateTime? dateFin,
    int? nbMois,
    StatutSession? statut,
  }) => SessionRow(
    id: id ?? this.id,
    libelle: libelle ?? this.libelle,
    dateDebut: dateDebut ?? this.dateDebut,
    dateFin: dateFin ?? this.dateFin,
    nbMois: nbMois ?? this.nbMois,
    statut: statut ?? this.statut,
  );
  SessionRow copyWithCompanion(SessionsCompanion data) {
    return SessionRow(
      id: data.id.present ? data.id.value : this.id,
      libelle: data.libelle.present ? data.libelle.value : this.libelle,
      dateDebut: data.dateDebut.present ? data.dateDebut.value : this.dateDebut,
      dateFin: data.dateFin.present ? data.dateFin.value : this.dateFin,
      nbMois: data.nbMois.present ? data.nbMois.value : this.nbMois,
      statut: data.statut.present ? data.statut.value : this.statut,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionRow(')
          ..write('id: $id, ')
          ..write('libelle: $libelle, ')
          ..write('dateDebut: $dateDebut, ')
          ..write('dateFin: $dateFin, ')
          ..write('nbMois: $nbMois, ')
          ..write('statut: $statut')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, libelle, dateDebut, dateFin, nbMois, statut);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionRow &&
          other.id == this.id &&
          other.libelle == this.libelle &&
          other.dateDebut == this.dateDebut &&
          other.dateFin == this.dateFin &&
          other.nbMois == this.nbMois &&
          other.statut == this.statut);
}

class SessionsCompanion extends UpdateCompanion<SessionRow> {
  final Value<int> id;
  final Value<String> libelle;
  final Value<DateTime> dateDebut;
  final Value<DateTime> dateFin;
  final Value<int> nbMois;
  final Value<StatutSession> statut;
  const SessionsCompanion({
    this.id = const Value.absent(),
    this.libelle = const Value.absent(),
    this.dateDebut = const Value.absent(),
    this.dateFin = const Value.absent(),
    this.nbMois = const Value.absent(),
    this.statut = const Value.absent(),
  });
  SessionsCompanion.insert({
    this.id = const Value.absent(),
    required String libelle,
    required DateTime dateDebut,
    required DateTime dateFin,
    required int nbMois,
    required StatutSession statut,
  }) : libelle = Value(libelle),
       dateDebut = Value(dateDebut),
       dateFin = Value(dateFin),
       nbMois = Value(nbMois),
       statut = Value(statut);
  static Insertable<SessionRow> custom({
    Expression<int>? id,
    Expression<String>? libelle,
    Expression<DateTime>? dateDebut,
    Expression<DateTime>? dateFin,
    Expression<int>? nbMois,
    Expression<String>? statut,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (libelle != null) 'libelle': libelle,
      if (dateDebut != null) 'date_debut': dateDebut,
      if (dateFin != null) 'date_fin': dateFin,
      if (nbMois != null) 'nb_mois': nbMois,
      if (statut != null) 'statut': statut,
    });
  }

  SessionsCompanion copyWith({
    Value<int>? id,
    Value<String>? libelle,
    Value<DateTime>? dateDebut,
    Value<DateTime>? dateFin,
    Value<int>? nbMois,
    Value<StatutSession>? statut,
  }) {
    return SessionsCompanion(
      id: id ?? this.id,
      libelle: libelle ?? this.libelle,
      dateDebut: dateDebut ?? this.dateDebut,
      dateFin: dateFin ?? this.dateFin,
      nbMois: nbMois ?? this.nbMois,
      statut: statut ?? this.statut,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (libelle.present) {
      map['libelle'] = Variable<String>(libelle.value);
    }
    if (dateDebut.present) {
      map['date_debut'] = Variable<DateTime>(dateDebut.value);
    }
    if (dateFin.present) {
      map['date_fin'] = Variable<DateTime>(dateFin.value);
    }
    if (nbMois.present) {
      map['nb_mois'] = Variable<int>(nbMois.value);
    }
    if (statut.present) {
      map['statut'] = Variable<String>(
        $SessionsTable.$converterstatut.toSql(statut.value),
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionsCompanion(')
          ..write('id: $id, ')
          ..write('libelle: $libelle, ')
          ..write('dateDebut: $dateDebut, ')
          ..write('dateFin: $dateFin, ')
          ..write('nbMois: $nbMois, ')
          ..write('statut: $statut')
          ..write(')'))
        .toString();
  }
}

class $BaremesTable extends Baremes with TableInfo<$BaremesTable, BaremeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BaremesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES sessions (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _montantMeta = const VerificationMeta(
    'montant',
  );
  @override
  late final GeneratedColumn<int> montant = GeneratedColumn<int>(
    'montant',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateDebutMeta = const VerificationMeta(
    'dateDebut',
  );
  @override
  late final GeneratedColumn<DateTime> dateDebut = GeneratedColumn<DateTime>(
    'date_debut',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateFinMeta = const VerificationMeta(
    'dateFin',
  );
  @override
  late final GeneratedColumn<DateTime> dateFin = GeneratedColumn<DateTime>(
    'date_fin',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _actifMeta = const VerificationMeta('actif');
  @override
  late final GeneratedColumn<bool> actif = GeneratedColumn<bool>(
    'actif',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("actif" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sessionId,
    montant,
    dateDebut,
    dateFin,
    actif,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'baremes';
  @override
  VerificationContext validateIntegrity(
    Insertable<BaremeRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('montant')) {
      context.handle(
        _montantMeta,
        montant.isAcceptableOrUnknown(data['montant']!, _montantMeta),
      );
    } else if (isInserting) {
      context.missing(_montantMeta);
    }
    if (data.containsKey('date_debut')) {
      context.handle(
        _dateDebutMeta,
        dateDebut.isAcceptableOrUnknown(data['date_debut']!, _dateDebutMeta),
      );
    } else if (isInserting) {
      context.missing(_dateDebutMeta);
    }
    if (data.containsKey('date_fin')) {
      context.handle(
        _dateFinMeta,
        dateFin.isAcceptableOrUnknown(data['date_fin']!, _dateFinMeta),
      );
    }
    if (data.containsKey('actif')) {
      context.handle(
        _actifMeta,
        actif.isAcceptableOrUnknown(data['actif']!, _actifMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BaremeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BaremeRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}session_id'],
      )!,
      montant: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}montant'],
      )!,
      dateDebut: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date_debut'],
      )!,
      dateFin: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date_fin'],
      ),
      actif: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}actif'],
      )!,
    );
  }

  @override
  $BaremesTable createAlias(String alias) {
    return $BaremesTable(attachedDatabase, alias);
  }
}

class BaremeRow extends DataClass implements Insertable<BaremeRow> {
  final int id;
  final int sessionId;
  final int montant;
  final DateTime dateDebut;
  final DateTime? dateFin;
  final bool actif;
  const BaremeRow({
    required this.id,
    required this.sessionId,
    required this.montant,
    required this.dateDebut,
    this.dateFin,
    required this.actif,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['session_id'] = Variable<int>(sessionId);
    map['montant'] = Variable<int>(montant);
    map['date_debut'] = Variable<DateTime>(dateDebut);
    if (!nullToAbsent || dateFin != null) {
      map['date_fin'] = Variable<DateTime>(dateFin);
    }
    map['actif'] = Variable<bool>(actif);
    return map;
  }

  BaremesCompanion toCompanion(bool nullToAbsent) {
    return BaremesCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      montant: Value(montant),
      dateDebut: Value(dateDebut),
      dateFin: dateFin == null && nullToAbsent
          ? const Value.absent()
          : Value(dateFin),
      actif: Value(actif),
    );
  }

  factory BaremeRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BaremeRow(
      id: serializer.fromJson<int>(json['id']),
      sessionId: serializer.fromJson<int>(json['sessionId']),
      montant: serializer.fromJson<int>(json['montant']),
      dateDebut: serializer.fromJson<DateTime>(json['dateDebut']),
      dateFin: serializer.fromJson<DateTime?>(json['dateFin']),
      actif: serializer.fromJson<bool>(json['actif']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sessionId': serializer.toJson<int>(sessionId),
      'montant': serializer.toJson<int>(montant),
      'dateDebut': serializer.toJson<DateTime>(dateDebut),
      'dateFin': serializer.toJson<DateTime?>(dateFin),
      'actif': serializer.toJson<bool>(actif),
    };
  }

  BaremeRow copyWith({
    int? id,
    int? sessionId,
    int? montant,
    DateTime? dateDebut,
    Value<DateTime?> dateFin = const Value.absent(),
    bool? actif,
  }) => BaremeRow(
    id: id ?? this.id,
    sessionId: sessionId ?? this.sessionId,
    montant: montant ?? this.montant,
    dateDebut: dateDebut ?? this.dateDebut,
    dateFin: dateFin.present ? dateFin.value : this.dateFin,
    actif: actif ?? this.actif,
  );
  BaremeRow copyWithCompanion(BaremesCompanion data) {
    return BaremeRow(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      montant: data.montant.present ? data.montant.value : this.montant,
      dateDebut: data.dateDebut.present ? data.dateDebut.value : this.dateDebut,
      dateFin: data.dateFin.present ? data.dateFin.value : this.dateFin,
      actif: data.actif.present ? data.actif.value : this.actif,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BaremeRow(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('montant: $montant, ')
          ..write('dateDebut: $dateDebut, ')
          ..write('dateFin: $dateFin, ')
          ..write('actif: $actif')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, sessionId, montant, dateDebut, dateFin, actif);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BaremeRow &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.montant == this.montant &&
          other.dateDebut == this.dateDebut &&
          other.dateFin == this.dateFin &&
          other.actif == this.actif);
}

class BaremesCompanion extends UpdateCompanion<BaremeRow> {
  final Value<int> id;
  final Value<int> sessionId;
  final Value<int> montant;
  final Value<DateTime> dateDebut;
  final Value<DateTime?> dateFin;
  final Value<bool> actif;
  const BaremesCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.montant = const Value.absent(),
    this.dateDebut = const Value.absent(),
    this.dateFin = const Value.absent(),
    this.actif = const Value.absent(),
  });
  BaremesCompanion.insert({
    this.id = const Value.absent(),
    required int sessionId,
    required int montant,
    required DateTime dateDebut,
    this.dateFin = const Value.absent(),
    this.actif = const Value.absent(),
  }) : sessionId = Value(sessionId),
       montant = Value(montant),
       dateDebut = Value(dateDebut);
  static Insertable<BaremeRow> custom({
    Expression<int>? id,
    Expression<int>? sessionId,
    Expression<int>? montant,
    Expression<DateTime>? dateDebut,
    Expression<DateTime>? dateFin,
    Expression<bool>? actif,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (montant != null) 'montant': montant,
      if (dateDebut != null) 'date_debut': dateDebut,
      if (dateFin != null) 'date_fin': dateFin,
      if (actif != null) 'actif': actif,
    });
  }

  BaremesCompanion copyWith({
    Value<int>? id,
    Value<int>? sessionId,
    Value<int>? montant,
    Value<DateTime>? dateDebut,
    Value<DateTime?>? dateFin,
    Value<bool>? actif,
  }) {
    return BaremesCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      montant: montant ?? this.montant,
      dateDebut: dateDebut ?? this.dateDebut,
      dateFin: dateFin ?? this.dateFin,
      actif: actif ?? this.actif,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (montant.present) {
      map['montant'] = Variable<int>(montant.value);
    }
    if (dateDebut.present) {
      map['date_debut'] = Variable<DateTime>(dateDebut.value);
    }
    if (dateFin.present) {
      map['date_fin'] = Variable<DateTime>(dateFin.value);
    }
    if (actif.present) {
      map['actif'] = Variable<bool>(actif.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BaremesCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('montant: $montant, ')
          ..write('dateDebut: $dateDebut, ')
          ..write('dateFin: $dateFin, ')
          ..write('actif: $actif')
          ..write(')'))
        .toString();
  }
}

class $SessionMoisTable extends SessionMois
    with TableInfo<$SessionMoisTable, SessionMoisRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionMoisTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES sessions (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _sequenceMeta = const VerificationMeta(
    'sequence',
  );
  @override
  late final GeneratedColumn<int> sequence = GeneratedColumn<int>(
    'sequence',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<MoisCalendaire, String> mois =
      GeneratedColumn<String>(
        'mois',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<MoisCalendaire>($SessionMoisTable.$convertermois);
  static const VerificationMeta _debutMeta = const VerificationMeta('debut');
  @override
  late final GeneratedColumn<DateTime> debut = GeneratedColumn<DateTime>(
    'debut',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _finMeta = const VerificationMeta('fin');
  @override
  late final GeneratedColumn<DateTime> fin = GeneratedColumn<DateTime>(
    'fin',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<StatutSessionMois, String>
  statut = GeneratedColumn<String>(
    'statut',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<StatutSessionMois>($SessionMoisTable.$converterstatut);
  static const VerificationMeta _ouvertLeMeta = const VerificationMeta(
    'ouvertLe',
  );
  @override
  late final GeneratedColumn<DateTime> ouvertLe = GeneratedColumn<DateTime>(
    'ouvert_le',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sessionId,
    sequence,
    mois,
    debut,
    fin,
    statut,
    ouvertLe,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'session_mois';
  @override
  VerificationContext validateIntegrity(
    Insertable<SessionMoisRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('sequence')) {
      context.handle(
        _sequenceMeta,
        sequence.isAcceptableOrUnknown(data['sequence']!, _sequenceMeta),
      );
    } else if (isInserting) {
      context.missing(_sequenceMeta);
    }
    if (data.containsKey('debut')) {
      context.handle(
        _debutMeta,
        debut.isAcceptableOrUnknown(data['debut']!, _debutMeta),
      );
    } else if (isInserting) {
      context.missing(_debutMeta);
    }
    if (data.containsKey('fin')) {
      context.handle(
        _finMeta,
        fin.isAcceptableOrUnknown(data['fin']!, _finMeta),
      );
    } else if (isInserting) {
      context.missing(_finMeta);
    }
    if (data.containsKey('ouvert_le')) {
      context.handle(
        _ouvertLeMeta,
        ouvertLe.isAcceptableOrUnknown(data['ouvert_le']!, _ouvertLeMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {sessionId, sequence},
  ];
  @override
  SessionMoisRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionMoisRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}session_id'],
      )!,
      sequence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sequence'],
      )!,
      mois: $SessionMoisTable.$convertermois.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}mois'],
        )!,
      ),
      debut: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}debut'],
      )!,
      fin: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}fin'],
      )!,
      statut: $SessionMoisTable.$converterstatut.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}statut'],
        )!,
      ),
      ouvertLe: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ouvert_le'],
      ),
    );
  }

  @override
  $SessionMoisTable createAlias(String alias) {
    return $SessionMoisTable(attachedDatabase, alias);
  }

  static TypeConverter<MoisCalendaire, String> $convertermois =
      const MoisCalendaireConverter();
  static TypeConverter<StatutSessionMois, String> $converterstatut =
      const StatutSessionMoisConverter();
}

class SessionMoisRow extends DataClass implements Insertable<SessionMoisRow> {
  final int id;
  final int sessionId;
  final int sequence;
  final MoisCalendaire mois;
  final DateTime debut;
  final DateTime fin;
  final StatutSessionMois statut;
  final DateTime? ouvertLe;
  const SessionMoisRow({
    required this.id,
    required this.sessionId,
    required this.sequence,
    required this.mois,
    required this.debut,
    required this.fin,
    required this.statut,
    this.ouvertLe,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['session_id'] = Variable<int>(sessionId);
    map['sequence'] = Variable<int>(sequence);
    {
      map['mois'] = Variable<String>(
        $SessionMoisTable.$convertermois.toSql(mois),
      );
    }
    map['debut'] = Variable<DateTime>(debut);
    map['fin'] = Variable<DateTime>(fin);
    {
      map['statut'] = Variable<String>(
        $SessionMoisTable.$converterstatut.toSql(statut),
      );
    }
    if (!nullToAbsent || ouvertLe != null) {
      map['ouvert_le'] = Variable<DateTime>(ouvertLe);
    }
    return map;
  }

  SessionMoisCompanion toCompanion(bool nullToAbsent) {
    return SessionMoisCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      sequence: Value(sequence),
      mois: Value(mois),
      debut: Value(debut),
      fin: Value(fin),
      statut: Value(statut),
      ouvertLe: ouvertLe == null && nullToAbsent
          ? const Value.absent()
          : Value(ouvertLe),
    );
  }

  factory SessionMoisRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionMoisRow(
      id: serializer.fromJson<int>(json['id']),
      sessionId: serializer.fromJson<int>(json['sessionId']),
      sequence: serializer.fromJson<int>(json['sequence']),
      mois: serializer.fromJson<MoisCalendaire>(json['mois']),
      debut: serializer.fromJson<DateTime>(json['debut']),
      fin: serializer.fromJson<DateTime>(json['fin']),
      statut: serializer.fromJson<StatutSessionMois>(json['statut']),
      ouvertLe: serializer.fromJson<DateTime?>(json['ouvertLe']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sessionId': serializer.toJson<int>(sessionId),
      'sequence': serializer.toJson<int>(sequence),
      'mois': serializer.toJson<MoisCalendaire>(mois),
      'debut': serializer.toJson<DateTime>(debut),
      'fin': serializer.toJson<DateTime>(fin),
      'statut': serializer.toJson<StatutSessionMois>(statut),
      'ouvertLe': serializer.toJson<DateTime?>(ouvertLe),
    };
  }

  SessionMoisRow copyWith({
    int? id,
    int? sessionId,
    int? sequence,
    MoisCalendaire? mois,
    DateTime? debut,
    DateTime? fin,
    StatutSessionMois? statut,
    Value<DateTime?> ouvertLe = const Value.absent(),
  }) => SessionMoisRow(
    id: id ?? this.id,
    sessionId: sessionId ?? this.sessionId,
    sequence: sequence ?? this.sequence,
    mois: mois ?? this.mois,
    debut: debut ?? this.debut,
    fin: fin ?? this.fin,
    statut: statut ?? this.statut,
    ouvertLe: ouvertLe.present ? ouvertLe.value : this.ouvertLe,
  );
  SessionMoisRow copyWithCompanion(SessionMoisCompanion data) {
    return SessionMoisRow(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      sequence: data.sequence.present ? data.sequence.value : this.sequence,
      mois: data.mois.present ? data.mois.value : this.mois,
      debut: data.debut.present ? data.debut.value : this.debut,
      fin: data.fin.present ? data.fin.value : this.fin,
      statut: data.statut.present ? data.statut.value : this.statut,
      ouvertLe: data.ouvertLe.present ? data.ouvertLe.value : this.ouvertLe,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionMoisRow(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('sequence: $sequence, ')
          ..write('mois: $mois, ')
          ..write('debut: $debut, ')
          ..write('fin: $fin, ')
          ..write('statut: $statut, ')
          ..write('ouvertLe: $ouvertLe')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, sessionId, sequence, mois, debut, fin, statut, ouvertLe);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionMoisRow &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.sequence == this.sequence &&
          other.mois == this.mois &&
          other.debut == this.debut &&
          other.fin == this.fin &&
          other.statut == this.statut &&
          other.ouvertLe == this.ouvertLe);
}

class SessionMoisCompanion extends UpdateCompanion<SessionMoisRow> {
  final Value<int> id;
  final Value<int> sessionId;
  final Value<int> sequence;
  final Value<MoisCalendaire> mois;
  final Value<DateTime> debut;
  final Value<DateTime> fin;
  final Value<StatutSessionMois> statut;
  final Value<DateTime?> ouvertLe;
  const SessionMoisCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.sequence = const Value.absent(),
    this.mois = const Value.absent(),
    this.debut = const Value.absent(),
    this.fin = const Value.absent(),
    this.statut = const Value.absent(),
    this.ouvertLe = const Value.absent(),
  });
  SessionMoisCompanion.insert({
    this.id = const Value.absent(),
    required int sessionId,
    required int sequence,
    required MoisCalendaire mois,
    required DateTime debut,
    required DateTime fin,
    required StatutSessionMois statut,
    this.ouvertLe = const Value.absent(),
  }) : sessionId = Value(sessionId),
       sequence = Value(sequence),
       mois = Value(mois),
       debut = Value(debut),
       fin = Value(fin),
       statut = Value(statut);
  static Insertable<SessionMoisRow> custom({
    Expression<int>? id,
    Expression<int>? sessionId,
    Expression<int>? sequence,
    Expression<String>? mois,
    Expression<DateTime>? debut,
    Expression<DateTime>? fin,
    Expression<String>? statut,
    Expression<DateTime>? ouvertLe,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (sequence != null) 'sequence': sequence,
      if (mois != null) 'mois': mois,
      if (debut != null) 'debut': debut,
      if (fin != null) 'fin': fin,
      if (statut != null) 'statut': statut,
      if (ouvertLe != null) 'ouvert_le': ouvertLe,
    });
  }

  SessionMoisCompanion copyWith({
    Value<int>? id,
    Value<int>? sessionId,
    Value<int>? sequence,
    Value<MoisCalendaire>? mois,
    Value<DateTime>? debut,
    Value<DateTime>? fin,
    Value<StatutSessionMois>? statut,
    Value<DateTime?>? ouvertLe,
  }) {
    return SessionMoisCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      sequence: sequence ?? this.sequence,
      mois: mois ?? this.mois,
      debut: debut ?? this.debut,
      fin: fin ?? this.fin,
      statut: statut ?? this.statut,
      ouvertLe: ouvertLe ?? this.ouvertLe,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (sequence.present) {
      map['sequence'] = Variable<int>(sequence.value);
    }
    if (mois.present) {
      map['mois'] = Variable<String>(
        $SessionMoisTable.$convertermois.toSql(mois.value),
      );
    }
    if (debut.present) {
      map['debut'] = Variable<DateTime>(debut.value);
    }
    if (fin.present) {
      map['fin'] = Variable<DateTime>(fin.value);
    }
    if (statut.present) {
      map['statut'] = Variable<String>(
        $SessionMoisTable.$converterstatut.toSql(statut.value),
      );
    }
    if (ouvertLe.present) {
      map['ouvert_le'] = Variable<DateTime>(ouvertLe.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionMoisCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('sequence: $sequence, ')
          ..write('mois: $mois, ')
          ..write('debut: $debut, ')
          ..write('fin: $fin, ')
          ..write('statut: $statut, ')
          ..write('ouvertLe: $ouvertLe')
          ..write(')'))
        .toString();
  }
}

class $PersonnesTable extends Personnes
    with TableInfo<$PersonnesTable, PersonneRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PersonnesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nomMeta = const VerificationMeta('nom');
  @override
  late final GeneratedColumn<String> nom = GeneratedColumn<String>(
    'nom',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _prenomMeta = const VerificationMeta('prenom');
  @override
  late final GeneratedColumn<String> prenom = GeneratedColumn<String>(
    'prenom',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _coordonneesMeta = const VerificationMeta(
    'coordonnees',
  );
  @override
  late final GeneratedColumn<String> coordonnees = GeneratedColumn<String>(
    'coordonnees',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [id, nom, prenom, coordonnees];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'personnes';
  @override
  VerificationContext validateIntegrity(
    Insertable<PersonneRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('nom')) {
      context.handle(
        _nomMeta,
        nom.isAcceptableOrUnknown(data['nom']!, _nomMeta),
      );
    } else if (isInserting) {
      context.missing(_nomMeta);
    }
    if (data.containsKey('prenom')) {
      context.handle(
        _prenomMeta,
        prenom.isAcceptableOrUnknown(data['prenom']!, _prenomMeta),
      );
    }
    if (data.containsKey('coordonnees')) {
      context.handle(
        _coordonneesMeta,
        coordonnees.isAcceptableOrUnknown(
          data['coordonnees']!,
          _coordonneesMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PersonneRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PersonneRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      nom: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nom'],
      )!,
      prenom: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}prenom'],
      ),
      coordonnees: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}coordonnees'],
      ),
    );
  }

  @override
  $PersonnesTable createAlias(String alias) {
    return $PersonnesTable(attachedDatabase, alias);
  }
}

class PersonneRow extends DataClass implements Insertable<PersonneRow> {
  final int id;
  final String nom;
  final String? prenom;

  /// 6.4 (S24) : coordonnées libres (téléphone, adresse…) ; `NULL` = non
  /// renseignées — les lignes d'avant la v5 le sont toutes.
  final String? coordonnees;
  const PersonneRow({
    required this.id,
    required this.nom,
    this.prenom,
    this.coordonnees,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['nom'] = Variable<String>(nom);
    if (!nullToAbsent || prenom != null) {
      map['prenom'] = Variable<String>(prenom);
    }
    if (!nullToAbsent || coordonnees != null) {
      map['coordonnees'] = Variable<String>(coordonnees);
    }
    return map;
  }

  PersonnesCompanion toCompanion(bool nullToAbsent) {
    return PersonnesCompanion(
      id: Value(id),
      nom: Value(nom),
      prenom: prenom == null && nullToAbsent
          ? const Value.absent()
          : Value(prenom),
      coordonnees: coordonnees == null && nullToAbsent
          ? const Value.absent()
          : Value(coordonnees),
    );
  }

  factory PersonneRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PersonneRow(
      id: serializer.fromJson<int>(json['id']),
      nom: serializer.fromJson<String>(json['nom']),
      prenom: serializer.fromJson<String?>(json['prenom']),
      coordonnees: serializer.fromJson<String?>(json['coordonnees']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'nom': serializer.toJson<String>(nom),
      'prenom': serializer.toJson<String?>(prenom),
      'coordonnees': serializer.toJson<String?>(coordonnees),
    };
  }

  PersonneRow copyWith({
    int? id,
    String? nom,
    Value<String?> prenom = const Value.absent(),
    Value<String?> coordonnees = const Value.absent(),
  }) => PersonneRow(
    id: id ?? this.id,
    nom: nom ?? this.nom,
    prenom: prenom.present ? prenom.value : this.prenom,
    coordonnees: coordonnees.present ? coordonnees.value : this.coordonnees,
  );
  PersonneRow copyWithCompanion(PersonnesCompanion data) {
    return PersonneRow(
      id: data.id.present ? data.id.value : this.id,
      nom: data.nom.present ? data.nom.value : this.nom,
      prenom: data.prenom.present ? data.prenom.value : this.prenom,
      coordonnees: data.coordonnees.present
          ? data.coordonnees.value
          : this.coordonnees,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PersonneRow(')
          ..write('id: $id, ')
          ..write('nom: $nom, ')
          ..write('prenom: $prenom, ')
          ..write('coordonnees: $coordonnees')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, nom, prenom, coordonnees);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PersonneRow &&
          other.id == this.id &&
          other.nom == this.nom &&
          other.prenom == this.prenom &&
          other.coordonnees == this.coordonnees);
}

class PersonnesCompanion extends UpdateCompanion<PersonneRow> {
  final Value<int> id;
  final Value<String> nom;
  final Value<String?> prenom;
  final Value<String?> coordonnees;
  const PersonnesCompanion({
    this.id = const Value.absent(),
    this.nom = const Value.absent(),
    this.prenom = const Value.absent(),
    this.coordonnees = const Value.absent(),
  });
  PersonnesCompanion.insert({
    this.id = const Value.absent(),
    required String nom,
    this.prenom = const Value.absent(),
    this.coordonnees = const Value.absent(),
  }) : nom = Value(nom);
  static Insertable<PersonneRow> custom({
    Expression<int>? id,
    Expression<String>? nom,
    Expression<String>? prenom,
    Expression<String>? coordonnees,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nom != null) 'nom': nom,
      if (prenom != null) 'prenom': prenom,
      if (coordonnees != null) 'coordonnees': coordonnees,
    });
  }

  PersonnesCompanion copyWith({
    Value<int>? id,
    Value<String>? nom,
    Value<String?>? prenom,
    Value<String?>? coordonnees,
  }) {
    return PersonnesCompanion(
      id: id ?? this.id,
      nom: nom ?? this.nom,
      prenom: prenom ?? this.prenom,
      coordonnees: coordonnees ?? this.coordonnees,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (nom.present) {
      map['nom'] = Variable<String>(nom.value);
    }
    if (prenom.present) {
      map['prenom'] = Variable<String>(prenom.value);
    }
    if (coordonnees.present) {
      map['coordonnees'] = Variable<String>(coordonnees.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PersonnesCompanion(')
          ..write('id: $id, ')
          ..write('nom: $nom, ')
          ..write('prenom: $prenom, ')
          ..write('coordonnees: $coordonnees')
          ..write(')'))
        .toString();
  }
}

class $FamillesTable extends Familles
    with TableInfo<$FamillesTable, FamilleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FamillesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nomMeta = const VerificationMeta('nom');
  @override
  late final GeneratedColumn<String> nom = GeneratedColumn<String>(
    'nom',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateCreationMeta = const VerificationMeta(
    'dateCreation',
  );
  @override
  late final GeneratedColumn<DateTime> dateCreation = GeneratedColumn<DateTime>(
    'date_creation',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<StatutFamille, String> statut =
      GeneratedColumn<String>(
        'statut',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<StatutFamille>($FamillesTable.$converterstatut);
  @override
  List<GeneratedColumn> get $columns => [id, nom, dateCreation, statut];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'familles';
  @override
  VerificationContext validateIntegrity(
    Insertable<FamilleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('nom')) {
      context.handle(
        _nomMeta,
        nom.isAcceptableOrUnknown(data['nom']!, _nomMeta),
      );
    } else if (isInserting) {
      context.missing(_nomMeta);
    }
    if (data.containsKey('date_creation')) {
      context.handle(
        _dateCreationMeta,
        dateCreation.isAcceptableOrUnknown(
          data['date_creation']!,
          _dateCreationMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_dateCreationMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FamilleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FamilleRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      nom: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nom'],
      )!,
      dateCreation: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date_creation'],
      )!,
      statut: $FamillesTable.$converterstatut.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}statut'],
        )!,
      ),
    );
  }

  @override
  $FamillesTable createAlias(String alias) {
    return $FamillesTable(attachedDatabase, alias);
  }

  static TypeConverter<StatutFamille, String> $converterstatut =
      const StatutFamilleConverter();
}

class FamilleRow extends DataClass implements Insertable<FamilleRow> {
  final int id;
  final String nom;
  final DateTime dateCreation;
  final StatutFamille statut;
  const FamilleRow({
    required this.id,
    required this.nom,
    required this.dateCreation,
    required this.statut,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['nom'] = Variable<String>(nom);
    map['date_creation'] = Variable<DateTime>(dateCreation);
    {
      map['statut'] = Variable<String>(
        $FamillesTable.$converterstatut.toSql(statut),
      );
    }
    return map;
  }

  FamillesCompanion toCompanion(bool nullToAbsent) {
    return FamillesCompanion(
      id: Value(id),
      nom: Value(nom),
      dateCreation: Value(dateCreation),
      statut: Value(statut),
    );
  }

  factory FamilleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FamilleRow(
      id: serializer.fromJson<int>(json['id']),
      nom: serializer.fromJson<String>(json['nom']),
      dateCreation: serializer.fromJson<DateTime>(json['dateCreation']),
      statut: serializer.fromJson<StatutFamille>(json['statut']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'nom': serializer.toJson<String>(nom),
      'dateCreation': serializer.toJson<DateTime>(dateCreation),
      'statut': serializer.toJson<StatutFamille>(statut),
    };
  }

  FamilleRow copyWith({
    int? id,
    String? nom,
    DateTime? dateCreation,
    StatutFamille? statut,
  }) => FamilleRow(
    id: id ?? this.id,
    nom: nom ?? this.nom,
    dateCreation: dateCreation ?? this.dateCreation,
    statut: statut ?? this.statut,
  );
  FamilleRow copyWithCompanion(FamillesCompanion data) {
    return FamilleRow(
      id: data.id.present ? data.id.value : this.id,
      nom: data.nom.present ? data.nom.value : this.nom,
      dateCreation: data.dateCreation.present
          ? data.dateCreation.value
          : this.dateCreation,
      statut: data.statut.present ? data.statut.value : this.statut,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FamilleRow(')
          ..write('id: $id, ')
          ..write('nom: $nom, ')
          ..write('dateCreation: $dateCreation, ')
          ..write('statut: $statut')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, nom, dateCreation, statut);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FamilleRow &&
          other.id == this.id &&
          other.nom == this.nom &&
          other.dateCreation == this.dateCreation &&
          other.statut == this.statut);
}

class FamillesCompanion extends UpdateCompanion<FamilleRow> {
  final Value<int> id;
  final Value<String> nom;
  final Value<DateTime> dateCreation;
  final Value<StatutFamille> statut;
  const FamillesCompanion({
    this.id = const Value.absent(),
    this.nom = const Value.absent(),
    this.dateCreation = const Value.absent(),
    this.statut = const Value.absent(),
  });
  FamillesCompanion.insert({
    this.id = const Value.absent(),
    required String nom,
    required DateTime dateCreation,
    required StatutFamille statut,
  }) : nom = Value(nom),
       dateCreation = Value(dateCreation),
       statut = Value(statut);
  static Insertable<FamilleRow> custom({
    Expression<int>? id,
    Expression<String>? nom,
    Expression<DateTime>? dateCreation,
    Expression<String>? statut,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nom != null) 'nom': nom,
      if (dateCreation != null) 'date_creation': dateCreation,
      if (statut != null) 'statut': statut,
    });
  }

  FamillesCompanion copyWith({
    Value<int>? id,
    Value<String>? nom,
    Value<DateTime>? dateCreation,
    Value<StatutFamille>? statut,
  }) {
    return FamillesCompanion(
      id: id ?? this.id,
      nom: nom ?? this.nom,
      dateCreation: dateCreation ?? this.dateCreation,
      statut: statut ?? this.statut,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (nom.present) {
      map['nom'] = Variable<String>(nom.value);
    }
    if (dateCreation.present) {
      map['date_creation'] = Variable<DateTime>(dateCreation.value);
    }
    if (statut.present) {
      map['statut'] = Variable<String>(
        $FamillesTable.$converterstatut.toSql(statut.value),
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FamillesCompanion(')
          ..write('id: $id, ')
          ..write('nom: $nom, ')
          ..write('dateCreation: $dateCreation, ')
          ..write('statut: $statut')
          ..write(')'))
        .toString();
  }
}

class $AdhesionFamillesTable extends AdhesionFamilles
    with TableInfo<$AdhesionFamillesTable, AdhesionFamilleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AdhesionFamillesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _personneIdMeta = const VerificationMeta(
    'personneId',
  );
  @override
  late final GeneratedColumn<int> personneId = GeneratedColumn<int>(
    'personne_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES personnes (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _familleIdMeta = const VerificationMeta(
    'familleId',
  );
  @override
  late final GeneratedColumn<int> familleId = GeneratedColumn<int>(
    'famille_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES familles (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _debutMeta = const VerificationMeta('debut');
  @override
  late final GeneratedColumn<DateTime> debut = GeneratedColumn<DateTime>(
    'debut',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _debutEffetMeta = const VerificationMeta(
    'debutEffet',
  );
  @override
  late final GeneratedColumn<DateTime> debutEffet = GeneratedColumn<DateTime>(
    'debut_effet',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _finMeta = const VerificationMeta('fin');
  @override
  late final GeneratedColumn<DateTime> fin = GeneratedColumn<DateTime>(
    'fin',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _finEffetMeta = const VerificationMeta(
    'finEffet',
  );
  @override
  late final GeneratedColumn<DateTime> finEffet = GeneratedColumn<DateTime>(
    'fin_effet',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<MotifFinAdhesion?, String>
  motifFin =
      GeneratedColumn<String>(
        'motif_fin',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<MotifFinAdhesion?>(
        $AdhesionFamillesTable.$convertermotifFinn,
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    personneId,
    familleId,
    debut,
    debutEffet,
    fin,
    finEffet,
    motifFin,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'adhesion_familles';
  @override
  VerificationContext validateIntegrity(
    Insertable<AdhesionFamilleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('personne_id')) {
      context.handle(
        _personneIdMeta,
        personneId.isAcceptableOrUnknown(data['personne_id']!, _personneIdMeta),
      );
    } else if (isInserting) {
      context.missing(_personneIdMeta);
    }
    if (data.containsKey('famille_id')) {
      context.handle(
        _familleIdMeta,
        familleId.isAcceptableOrUnknown(data['famille_id']!, _familleIdMeta),
      );
    } else if (isInserting) {
      context.missing(_familleIdMeta);
    }
    if (data.containsKey('debut')) {
      context.handle(
        _debutMeta,
        debut.isAcceptableOrUnknown(data['debut']!, _debutMeta),
      );
    } else if (isInserting) {
      context.missing(_debutMeta);
    }
    if (data.containsKey('debut_effet')) {
      context.handle(
        _debutEffetMeta,
        debutEffet.isAcceptableOrUnknown(data['debut_effet']!, _debutEffetMeta),
      );
    } else if (isInserting) {
      context.missing(_debutEffetMeta);
    }
    if (data.containsKey('fin')) {
      context.handle(
        _finMeta,
        fin.isAcceptableOrUnknown(data['fin']!, _finMeta),
      );
    }
    if (data.containsKey('fin_effet')) {
      context.handle(
        _finEffetMeta,
        finEffet.isAcceptableOrUnknown(data['fin_effet']!, _finEffetMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AdhesionFamilleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AdhesionFamilleRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      personneId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}personne_id'],
      )!,
      familleId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}famille_id'],
      )!,
      debut: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}debut'],
      )!,
      debutEffet: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}debut_effet'],
      )!,
      fin: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}fin'],
      ),
      finEffet: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}fin_effet'],
      ),
      motifFin: $AdhesionFamillesTable.$convertermotifFinn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}motif_fin'],
        ),
      ),
    );
  }

  @override
  $AdhesionFamillesTable createAlias(String alias) {
    return $AdhesionFamillesTable(attachedDatabase, alias);
  }

  static TypeConverter<MotifFinAdhesion, String> $convertermotifFin =
      const MotifFinAdhesionConverter();
  static TypeConverter<MotifFinAdhesion?, String?> $convertermotifFinn =
      NullAwareTypeConverter.wrap($convertermotifFin);
}

class AdhesionFamilleRow extends DataClass
    implements Insertable<AdhesionFamilleRow> {
  final int id;
  final int personneId;
  final int familleId;
  final DateTime debut;
  final DateTime debutEffet;
  final DateTime? fin;
  final DateTime? finEffet;
  final MotifFinAdhesion? motifFin;
  const AdhesionFamilleRow({
    required this.id,
    required this.personneId,
    required this.familleId,
    required this.debut,
    required this.debutEffet,
    this.fin,
    this.finEffet,
    this.motifFin,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['personne_id'] = Variable<int>(personneId);
    map['famille_id'] = Variable<int>(familleId);
    map['debut'] = Variable<DateTime>(debut);
    map['debut_effet'] = Variable<DateTime>(debutEffet);
    if (!nullToAbsent || fin != null) {
      map['fin'] = Variable<DateTime>(fin);
    }
    if (!nullToAbsent || finEffet != null) {
      map['fin_effet'] = Variable<DateTime>(finEffet);
    }
    if (!nullToAbsent || motifFin != null) {
      map['motif_fin'] = Variable<String>(
        $AdhesionFamillesTable.$convertermotifFinn.toSql(motifFin),
      );
    }
    return map;
  }

  AdhesionFamillesCompanion toCompanion(bool nullToAbsent) {
    return AdhesionFamillesCompanion(
      id: Value(id),
      personneId: Value(personneId),
      familleId: Value(familleId),
      debut: Value(debut),
      debutEffet: Value(debutEffet),
      fin: fin == null && nullToAbsent ? const Value.absent() : Value(fin),
      finEffet: finEffet == null && nullToAbsent
          ? const Value.absent()
          : Value(finEffet),
      motifFin: motifFin == null && nullToAbsent
          ? const Value.absent()
          : Value(motifFin),
    );
  }

  factory AdhesionFamilleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AdhesionFamilleRow(
      id: serializer.fromJson<int>(json['id']),
      personneId: serializer.fromJson<int>(json['personneId']),
      familleId: serializer.fromJson<int>(json['familleId']),
      debut: serializer.fromJson<DateTime>(json['debut']),
      debutEffet: serializer.fromJson<DateTime>(json['debutEffet']),
      fin: serializer.fromJson<DateTime?>(json['fin']),
      finEffet: serializer.fromJson<DateTime?>(json['finEffet']),
      motifFin: serializer.fromJson<MotifFinAdhesion?>(json['motifFin']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'personneId': serializer.toJson<int>(personneId),
      'familleId': serializer.toJson<int>(familleId),
      'debut': serializer.toJson<DateTime>(debut),
      'debutEffet': serializer.toJson<DateTime>(debutEffet),
      'fin': serializer.toJson<DateTime?>(fin),
      'finEffet': serializer.toJson<DateTime?>(finEffet),
      'motifFin': serializer.toJson<MotifFinAdhesion?>(motifFin),
    };
  }

  AdhesionFamilleRow copyWith({
    int? id,
    int? personneId,
    int? familleId,
    DateTime? debut,
    DateTime? debutEffet,
    Value<DateTime?> fin = const Value.absent(),
    Value<DateTime?> finEffet = const Value.absent(),
    Value<MotifFinAdhesion?> motifFin = const Value.absent(),
  }) => AdhesionFamilleRow(
    id: id ?? this.id,
    personneId: personneId ?? this.personneId,
    familleId: familleId ?? this.familleId,
    debut: debut ?? this.debut,
    debutEffet: debutEffet ?? this.debutEffet,
    fin: fin.present ? fin.value : this.fin,
    finEffet: finEffet.present ? finEffet.value : this.finEffet,
    motifFin: motifFin.present ? motifFin.value : this.motifFin,
  );
  AdhesionFamilleRow copyWithCompanion(AdhesionFamillesCompanion data) {
    return AdhesionFamilleRow(
      id: data.id.present ? data.id.value : this.id,
      personneId: data.personneId.present
          ? data.personneId.value
          : this.personneId,
      familleId: data.familleId.present ? data.familleId.value : this.familleId,
      debut: data.debut.present ? data.debut.value : this.debut,
      debutEffet: data.debutEffet.present
          ? data.debutEffet.value
          : this.debutEffet,
      fin: data.fin.present ? data.fin.value : this.fin,
      finEffet: data.finEffet.present ? data.finEffet.value : this.finEffet,
      motifFin: data.motifFin.present ? data.motifFin.value : this.motifFin,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AdhesionFamilleRow(')
          ..write('id: $id, ')
          ..write('personneId: $personneId, ')
          ..write('familleId: $familleId, ')
          ..write('debut: $debut, ')
          ..write('debutEffet: $debutEffet, ')
          ..write('fin: $fin, ')
          ..write('finEffet: $finEffet, ')
          ..write('motifFin: $motifFin')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    personneId,
    familleId,
    debut,
    debutEffet,
    fin,
    finEffet,
    motifFin,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AdhesionFamilleRow &&
          other.id == this.id &&
          other.personneId == this.personneId &&
          other.familleId == this.familleId &&
          other.debut == this.debut &&
          other.debutEffet == this.debutEffet &&
          other.fin == this.fin &&
          other.finEffet == this.finEffet &&
          other.motifFin == this.motifFin);
}

class AdhesionFamillesCompanion extends UpdateCompanion<AdhesionFamilleRow> {
  final Value<int> id;
  final Value<int> personneId;
  final Value<int> familleId;
  final Value<DateTime> debut;
  final Value<DateTime> debutEffet;
  final Value<DateTime?> fin;
  final Value<DateTime?> finEffet;
  final Value<MotifFinAdhesion?> motifFin;
  const AdhesionFamillesCompanion({
    this.id = const Value.absent(),
    this.personneId = const Value.absent(),
    this.familleId = const Value.absent(),
    this.debut = const Value.absent(),
    this.debutEffet = const Value.absent(),
    this.fin = const Value.absent(),
    this.finEffet = const Value.absent(),
    this.motifFin = const Value.absent(),
  });
  AdhesionFamillesCompanion.insert({
    this.id = const Value.absent(),
    required int personneId,
    required int familleId,
    required DateTime debut,
    required DateTime debutEffet,
    this.fin = const Value.absent(),
    this.finEffet = const Value.absent(),
    this.motifFin = const Value.absent(),
  }) : personneId = Value(personneId),
       familleId = Value(familleId),
       debut = Value(debut),
       debutEffet = Value(debutEffet);
  static Insertable<AdhesionFamilleRow> custom({
    Expression<int>? id,
    Expression<int>? personneId,
    Expression<int>? familleId,
    Expression<DateTime>? debut,
    Expression<DateTime>? debutEffet,
    Expression<DateTime>? fin,
    Expression<DateTime>? finEffet,
    Expression<String>? motifFin,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (personneId != null) 'personne_id': personneId,
      if (familleId != null) 'famille_id': familleId,
      if (debut != null) 'debut': debut,
      if (debutEffet != null) 'debut_effet': debutEffet,
      if (fin != null) 'fin': fin,
      if (finEffet != null) 'fin_effet': finEffet,
      if (motifFin != null) 'motif_fin': motifFin,
    });
  }

  AdhesionFamillesCompanion copyWith({
    Value<int>? id,
    Value<int>? personneId,
    Value<int>? familleId,
    Value<DateTime>? debut,
    Value<DateTime>? debutEffet,
    Value<DateTime?>? fin,
    Value<DateTime?>? finEffet,
    Value<MotifFinAdhesion?>? motifFin,
  }) {
    return AdhesionFamillesCompanion(
      id: id ?? this.id,
      personneId: personneId ?? this.personneId,
      familleId: familleId ?? this.familleId,
      debut: debut ?? this.debut,
      debutEffet: debutEffet ?? this.debutEffet,
      fin: fin ?? this.fin,
      finEffet: finEffet ?? this.finEffet,
      motifFin: motifFin ?? this.motifFin,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (personneId.present) {
      map['personne_id'] = Variable<int>(personneId.value);
    }
    if (familleId.present) {
      map['famille_id'] = Variable<int>(familleId.value);
    }
    if (debut.present) {
      map['debut'] = Variable<DateTime>(debut.value);
    }
    if (debutEffet.present) {
      map['debut_effet'] = Variable<DateTime>(debutEffet.value);
    }
    if (fin.present) {
      map['fin'] = Variable<DateTime>(fin.value);
    }
    if (finEffet.present) {
      map['fin_effet'] = Variable<DateTime>(finEffet.value);
    }
    if (motifFin.present) {
      map['motif_fin'] = Variable<String>(
        $AdhesionFamillesTable.$convertermotifFinn.toSql(motifFin.value),
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AdhesionFamillesCompanion(')
          ..write('id: $id, ')
          ..write('personneId: $personneId, ')
          ..write('familleId: $familleId, ')
          ..write('debut: $debut, ')
          ..write('debutEffet: $debutEffet, ')
          ..write('fin: $fin, ')
          ..write('finEffet: $finEffet, ')
          ..write('motifFin: $motifFin')
          ..write(')'))
        .toString();
  }
}

class $AdhesionCotisationsTable extends AdhesionCotisations
    with TableInfo<$AdhesionCotisationsTable, AdhesionCotisationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AdhesionCotisationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _familleIdMeta = const VerificationMeta(
    'familleId',
  );
  @override
  late final GeneratedColumn<int> familleId = GeneratedColumn<int>(
    'famille_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES familles (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES sessions (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _dateDebutMeta = const VerificationMeta(
    'dateDebut',
  );
  @override
  late final GeneratedColumn<DateTime> dateDebut = GeneratedColumn<DateTime>(
    'date_debut',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _debutEffetMeta = const VerificationMeta(
    'debutEffet',
  );
  @override
  late final GeneratedColumn<DateTime> debutEffet = GeneratedColumn<DateTime>(
    'debut_effet',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateFinMeta = const VerificationMeta(
    'dateFin',
  );
  @override
  late final GeneratedColumn<DateTime> dateFin = GeneratedColumn<DateTime>(
    'date_fin',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _finEffetMeta = const VerificationMeta(
    'finEffet',
  );
  @override
  late final GeneratedColumn<DateTime> finEffet = GeneratedColumn<DateTime>(
    'fin_effet',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<StatutAdhesionCotisation, String>
  statut =
      GeneratedColumn<String>(
        'statut',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<StatutAdhesionCotisation>(
        $AdhesionCotisationsTable.$converterstatut,
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    familleId,
    sessionId,
    dateDebut,
    debutEffet,
    dateFin,
    finEffet,
    statut,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'adhesion_cotisations';
  @override
  VerificationContext validateIntegrity(
    Insertable<AdhesionCotisationRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('famille_id')) {
      context.handle(
        _familleIdMeta,
        familleId.isAcceptableOrUnknown(data['famille_id']!, _familleIdMeta),
      );
    } else if (isInserting) {
      context.missing(_familleIdMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('date_debut')) {
      context.handle(
        _dateDebutMeta,
        dateDebut.isAcceptableOrUnknown(data['date_debut']!, _dateDebutMeta),
      );
    } else if (isInserting) {
      context.missing(_dateDebutMeta);
    }
    if (data.containsKey('debut_effet')) {
      context.handle(
        _debutEffetMeta,
        debutEffet.isAcceptableOrUnknown(data['debut_effet']!, _debutEffetMeta),
      );
    } else if (isInserting) {
      context.missing(_debutEffetMeta);
    }
    if (data.containsKey('date_fin')) {
      context.handle(
        _dateFinMeta,
        dateFin.isAcceptableOrUnknown(data['date_fin']!, _dateFinMeta),
      );
    }
    if (data.containsKey('fin_effet')) {
      context.handle(
        _finEffetMeta,
        finEffet.isAcceptableOrUnknown(data['fin_effet']!, _finEffetMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AdhesionCotisationRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AdhesionCotisationRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      familleId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}famille_id'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}session_id'],
      )!,
      dateDebut: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date_debut'],
      )!,
      debutEffet: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}debut_effet'],
      )!,
      dateFin: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date_fin'],
      ),
      finEffet: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}fin_effet'],
      ),
      statut: $AdhesionCotisationsTable.$converterstatut.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}statut'],
        )!,
      ),
    );
  }

  @override
  $AdhesionCotisationsTable createAlias(String alias) {
    return $AdhesionCotisationsTable(attachedDatabase, alias);
  }

  static TypeConverter<StatutAdhesionCotisation, String> $converterstatut =
      const StatutAdhesionCotisationConverter();
}

class AdhesionCotisationRow extends DataClass
    implements Insertable<AdhesionCotisationRow> {
  final int id;
  final int familleId;
  final int sessionId;
  final DateTime dateDebut;
  final DateTime debutEffet;
  final DateTime? dateFin;
  final DateTime? finEffet;
  final StatutAdhesionCotisation statut;
  const AdhesionCotisationRow({
    required this.id,
    required this.familleId,
    required this.sessionId,
    required this.dateDebut,
    required this.debutEffet,
    this.dateFin,
    this.finEffet,
    required this.statut,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['famille_id'] = Variable<int>(familleId);
    map['session_id'] = Variable<int>(sessionId);
    map['date_debut'] = Variable<DateTime>(dateDebut);
    map['debut_effet'] = Variable<DateTime>(debutEffet);
    if (!nullToAbsent || dateFin != null) {
      map['date_fin'] = Variable<DateTime>(dateFin);
    }
    if (!nullToAbsent || finEffet != null) {
      map['fin_effet'] = Variable<DateTime>(finEffet);
    }
    {
      map['statut'] = Variable<String>(
        $AdhesionCotisationsTable.$converterstatut.toSql(statut),
      );
    }
    return map;
  }

  AdhesionCotisationsCompanion toCompanion(bool nullToAbsent) {
    return AdhesionCotisationsCompanion(
      id: Value(id),
      familleId: Value(familleId),
      sessionId: Value(sessionId),
      dateDebut: Value(dateDebut),
      debutEffet: Value(debutEffet),
      dateFin: dateFin == null && nullToAbsent
          ? const Value.absent()
          : Value(dateFin),
      finEffet: finEffet == null && nullToAbsent
          ? const Value.absent()
          : Value(finEffet),
      statut: Value(statut),
    );
  }

  factory AdhesionCotisationRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AdhesionCotisationRow(
      id: serializer.fromJson<int>(json['id']),
      familleId: serializer.fromJson<int>(json['familleId']),
      sessionId: serializer.fromJson<int>(json['sessionId']),
      dateDebut: serializer.fromJson<DateTime>(json['dateDebut']),
      debutEffet: serializer.fromJson<DateTime>(json['debutEffet']),
      dateFin: serializer.fromJson<DateTime?>(json['dateFin']),
      finEffet: serializer.fromJson<DateTime?>(json['finEffet']),
      statut: serializer.fromJson<StatutAdhesionCotisation>(json['statut']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'familleId': serializer.toJson<int>(familleId),
      'sessionId': serializer.toJson<int>(sessionId),
      'dateDebut': serializer.toJson<DateTime>(dateDebut),
      'debutEffet': serializer.toJson<DateTime>(debutEffet),
      'dateFin': serializer.toJson<DateTime?>(dateFin),
      'finEffet': serializer.toJson<DateTime?>(finEffet),
      'statut': serializer.toJson<StatutAdhesionCotisation>(statut),
    };
  }

  AdhesionCotisationRow copyWith({
    int? id,
    int? familleId,
    int? sessionId,
    DateTime? dateDebut,
    DateTime? debutEffet,
    Value<DateTime?> dateFin = const Value.absent(),
    Value<DateTime?> finEffet = const Value.absent(),
    StatutAdhesionCotisation? statut,
  }) => AdhesionCotisationRow(
    id: id ?? this.id,
    familleId: familleId ?? this.familleId,
    sessionId: sessionId ?? this.sessionId,
    dateDebut: dateDebut ?? this.dateDebut,
    debutEffet: debutEffet ?? this.debutEffet,
    dateFin: dateFin.present ? dateFin.value : this.dateFin,
    finEffet: finEffet.present ? finEffet.value : this.finEffet,
    statut: statut ?? this.statut,
  );
  AdhesionCotisationRow copyWithCompanion(AdhesionCotisationsCompanion data) {
    return AdhesionCotisationRow(
      id: data.id.present ? data.id.value : this.id,
      familleId: data.familleId.present ? data.familleId.value : this.familleId,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      dateDebut: data.dateDebut.present ? data.dateDebut.value : this.dateDebut,
      debutEffet: data.debutEffet.present
          ? data.debutEffet.value
          : this.debutEffet,
      dateFin: data.dateFin.present ? data.dateFin.value : this.dateFin,
      finEffet: data.finEffet.present ? data.finEffet.value : this.finEffet,
      statut: data.statut.present ? data.statut.value : this.statut,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AdhesionCotisationRow(')
          ..write('id: $id, ')
          ..write('familleId: $familleId, ')
          ..write('sessionId: $sessionId, ')
          ..write('dateDebut: $dateDebut, ')
          ..write('debutEffet: $debutEffet, ')
          ..write('dateFin: $dateFin, ')
          ..write('finEffet: $finEffet, ')
          ..write('statut: $statut')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    familleId,
    sessionId,
    dateDebut,
    debutEffet,
    dateFin,
    finEffet,
    statut,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AdhesionCotisationRow &&
          other.id == this.id &&
          other.familleId == this.familleId &&
          other.sessionId == this.sessionId &&
          other.dateDebut == this.dateDebut &&
          other.debutEffet == this.debutEffet &&
          other.dateFin == this.dateFin &&
          other.finEffet == this.finEffet &&
          other.statut == this.statut);
}

class AdhesionCotisationsCompanion
    extends UpdateCompanion<AdhesionCotisationRow> {
  final Value<int> id;
  final Value<int> familleId;
  final Value<int> sessionId;
  final Value<DateTime> dateDebut;
  final Value<DateTime> debutEffet;
  final Value<DateTime?> dateFin;
  final Value<DateTime?> finEffet;
  final Value<StatutAdhesionCotisation> statut;
  const AdhesionCotisationsCompanion({
    this.id = const Value.absent(),
    this.familleId = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.dateDebut = const Value.absent(),
    this.debutEffet = const Value.absent(),
    this.dateFin = const Value.absent(),
    this.finEffet = const Value.absent(),
    this.statut = const Value.absent(),
  });
  AdhesionCotisationsCompanion.insert({
    this.id = const Value.absent(),
    required int familleId,
    required int sessionId,
    required DateTime dateDebut,
    required DateTime debutEffet,
    this.dateFin = const Value.absent(),
    this.finEffet = const Value.absent(),
    required StatutAdhesionCotisation statut,
  }) : familleId = Value(familleId),
       sessionId = Value(sessionId),
       dateDebut = Value(dateDebut),
       debutEffet = Value(debutEffet),
       statut = Value(statut);
  static Insertable<AdhesionCotisationRow> custom({
    Expression<int>? id,
    Expression<int>? familleId,
    Expression<int>? sessionId,
    Expression<DateTime>? dateDebut,
    Expression<DateTime>? debutEffet,
    Expression<DateTime>? dateFin,
    Expression<DateTime>? finEffet,
    Expression<String>? statut,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (familleId != null) 'famille_id': familleId,
      if (sessionId != null) 'session_id': sessionId,
      if (dateDebut != null) 'date_debut': dateDebut,
      if (debutEffet != null) 'debut_effet': debutEffet,
      if (dateFin != null) 'date_fin': dateFin,
      if (finEffet != null) 'fin_effet': finEffet,
      if (statut != null) 'statut': statut,
    });
  }

  AdhesionCotisationsCompanion copyWith({
    Value<int>? id,
    Value<int>? familleId,
    Value<int>? sessionId,
    Value<DateTime>? dateDebut,
    Value<DateTime>? debutEffet,
    Value<DateTime?>? dateFin,
    Value<DateTime?>? finEffet,
    Value<StatutAdhesionCotisation>? statut,
  }) {
    return AdhesionCotisationsCompanion(
      id: id ?? this.id,
      familleId: familleId ?? this.familleId,
      sessionId: sessionId ?? this.sessionId,
      dateDebut: dateDebut ?? this.dateDebut,
      debutEffet: debutEffet ?? this.debutEffet,
      dateFin: dateFin ?? this.dateFin,
      finEffet: finEffet ?? this.finEffet,
      statut: statut ?? this.statut,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (familleId.present) {
      map['famille_id'] = Variable<int>(familleId.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (dateDebut.present) {
      map['date_debut'] = Variable<DateTime>(dateDebut.value);
    }
    if (debutEffet.present) {
      map['debut_effet'] = Variable<DateTime>(debutEffet.value);
    }
    if (dateFin.present) {
      map['date_fin'] = Variable<DateTime>(dateFin.value);
    }
    if (finEffet.present) {
      map['fin_effet'] = Variable<DateTime>(finEffet.value);
    }
    if (statut.present) {
      map['statut'] = Variable<String>(
        $AdhesionCotisationsTable.$converterstatut.toSql(statut.value),
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AdhesionCotisationsCompanion(')
          ..write('id: $id, ')
          ..write('familleId: $familleId, ')
          ..write('sessionId: $sessionId, ')
          ..write('dateDebut: $dateDebut, ')
          ..write('debutEffet: $debutEffet, ')
          ..write('dateFin: $dateFin, ')
          ..write('finEffet: $finEffet, ')
          ..write('statut: $statut')
          ..write(')'))
        .toString();
  }
}

class $ObligationMensuellesTable extends ObligationMensuelles
    with TableInfo<$ObligationMensuellesTable, ObligationMensuelleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ObligationMensuellesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _adhesionCotisationIdMeta =
      const VerificationMeta('adhesionCotisationId');
  @override
  late final GeneratedColumn<int> adhesionCotisationId = GeneratedColumn<int>(
    'adhesion_cotisation_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES adhesion_cotisations (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _sessionMoisIdMeta = const VerificationMeta(
    'sessionMoisId',
  );
  @override
  late final GeneratedColumn<int> sessionMoisId = GeneratedColumn<int>(
    'session_mois_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES session_mois (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _baremeIdMeta = const VerificationMeta(
    'baremeId',
  );
  @override
  late final GeneratedColumn<int> baremeId = GeneratedColumn<int>(
    'bareme_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES baremes (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _effectifMeta = const VerificationMeta(
    'effectif',
  );
  @override
  late final GeneratedColumn<int> effectif = GeneratedColumn<int>(
    'effectif',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _montantDueMeta = const VerificationMeta(
    'montantDue',
  );
  @override
  late final GeneratedColumn<int> montantDue = GeneratedColumn<int>(
    'montant_due',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _montantPayeMeta = const VerificationMeta(
    'montantPaye',
  );
  @override
  late final GeneratedColumn<int> montantPaye = GeneratedColumn<int>(
    'montant_paye',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  late final GeneratedColumnWithTypeConverter<StatutObligation, String> statut =
      GeneratedColumn<String>(
        'statut',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<StatutObligation>(
        $ObligationMensuellesTable.$converterstatut,
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    adhesionCotisationId,
    sessionMoisId,
    baremeId,
    effectif,
    montantDue,
    montantPaye,
    statut,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'obligation_mensuelles';
  @override
  VerificationContext validateIntegrity(
    Insertable<ObligationMensuelleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('adhesion_cotisation_id')) {
      context.handle(
        _adhesionCotisationIdMeta,
        adhesionCotisationId.isAcceptableOrUnknown(
          data['adhesion_cotisation_id']!,
          _adhesionCotisationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_adhesionCotisationIdMeta);
    }
    if (data.containsKey('session_mois_id')) {
      context.handle(
        _sessionMoisIdMeta,
        sessionMoisId.isAcceptableOrUnknown(
          data['session_mois_id']!,
          _sessionMoisIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sessionMoisIdMeta);
    }
    if (data.containsKey('bareme_id')) {
      context.handle(
        _baremeIdMeta,
        baremeId.isAcceptableOrUnknown(data['bareme_id']!, _baremeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_baremeIdMeta);
    }
    if (data.containsKey('effectif')) {
      context.handle(
        _effectifMeta,
        effectif.isAcceptableOrUnknown(data['effectif']!, _effectifMeta),
      );
    } else if (isInserting) {
      context.missing(_effectifMeta);
    }
    if (data.containsKey('montant_due')) {
      context.handle(
        _montantDueMeta,
        montantDue.isAcceptableOrUnknown(data['montant_due']!, _montantDueMeta),
      );
    } else if (isInserting) {
      context.missing(_montantDueMeta);
    }
    if (data.containsKey('montant_paye')) {
      context.handle(
        _montantPayeMeta,
        montantPaye.isAcceptableOrUnknown(
          data['montant_paye']!,
          _montantPayeMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ObligationMensuelleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ObligationMensuelleRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      adhesionCotisationId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}adhesion_cotisation_id'],
      )!,
      sessionMoisId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}session_mois_id'],
      )!,
      baremeId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bareme_id'],
      )!,
      effectif: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}effectif'],
      )!,
      montantDue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}montant_due'],
      )!,
      montantPaye: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}montant_paye'],
      )!,
      statut: $ObligationMensuellesTable.$converterstatut.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}statut'],
        )!,
      ),
    );
  }

  @override
  $ObligationMensuellesTable createAlias(String alias) {
    return $ObligationMensuellesTable(attachedDatabase, alias);
  }

  static TypeConverter<StatutObligation, String> $converterstatut =
      const StatutObligationConverter();
}

class ObligationMensuelleRow extends DataClass
    implements Insertable<ObligationMensuelleRow> {
  final int id;
  final int adhesionCotisationId;
  final int sessionMoisId;
  final int baremeId;
  final int effectif;
  final int montantDue;
  final int montantPaye;
  final StatutObligation statut;
  const ObligationMensuelleRow({
    required this.id,
    required this.adhesionCotisationId,
    required this.sessionMoisId,
    required this.baremeId,
    required this.effectif,
    required this.montantDue,
    required this.montantPaye,
    required this.statut,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['adhesion_cotisation_id'] = Variable<int>(adhesionCotisationId);
    map['session_mois_id'] = Variable<int>(sessionMoisId);
    map['bareme_id'] = Variable<int>(baremeId);
    map['effectif'] = Variable<int>(effectif);
    map['montant_due'] = Variable<int>(montantDue);
    map['montant_paye'] = Variable<int>(montantPaye);
    {
      map['statut'] = Variable<String>(
        $ObligationMensuellesTable.$converterstatut.toSql(statut),
      );
    }
    return map;
  }

  ObligationMensuellesCompanion toCompanion(bool nullToAbsent) {
    return ObligationMensuellesCompanion(
      id: Value(id),
      adhesionCotisationId: Value(adhesionCotisationId),
      sessionMoisId: Value(sessionMoisId),
      baremeId: Value(baremeId),
      effectif: Value(effectif),
      montantDue: Value(montantDue),
      montantPaye: Value(montantPaye),
      statut: Value(statut),
    );
  }

  factory ObligationMensuelleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ObligationMensuelleRow(
      id: serializer.fromJson<int>(json['id']),
      adhesionCotisationId: serializer.fromJson<int>(
        json['adhesionCotisationId'],
      ),
      sessionMoisId: serializer.fromJson<int>(json['sessionMoisId']),
      baremeId: serializer.fromJson<int>(json['baremeId']),
      effectif: serializer.fromJson<int>(json['effectif']),
      montantDue: serializer.fromJson<int>(json['montantDue']),
      montantPaye: serializer.fromJson<int>(json['montantPaye']),
      statut: serializer.fromJson<StatutObligation>(json['statut']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'adhesionCotisationId': serializer.toJson<int>(adhesionCotisationId),
      'sessionMoisId': serializer.toJson<int>(sessionMoisId),
      'baremeId': serializer.toJson<int>(baremeId),
      'effectif': serializer.toJson<int>(effectif),
      'montantDue': serializer.toJson<int>(montantDue),
      'montantPaye': serializer.toJson<int>(montantPaye),
      'statut': serializer.toJson<StatutObligation>(statut),
    };
  }

  ObligationMensuelleRow copyWith({
    int? id,
    int? adhesionCotisationId,
    int? sessionMoisId,
    int? baremeId,
    int? effectif,
    int? montantDue,
    int? montantPaye,
    StatutObligation? statut,
  }) => ObligationMensuelleRow(
    id: id ?? this.id,
    adhesionCotisationId: adhesionCotisationId ?? this.adhesionCotisationId,
    sessionMoisId: sessionMoisId ?? this.sessionMoisId,
    baremeId: baremeId ?? this.baremeId,
    effectif: effectif ?? this.effectif,
    montantDue: montantDue ?? this.montantDue,
    montantPaye: montantPaye ?? this.montantPaye,
    statut: statut ?? this.statut,
  );
  ObligationMensuelleRow copyWithCompanion(ObligationMensuellesCompanion data) {
    return ObligationMensuelleRow(
      id: data.id.present ? data.id.value : this.id,
      adhesionCotisationId: data.adhesionCotisationId.present
          ? data.adhesionCotisationId.value
          : this.adhesionCotisationId,
      sessionMoisId: data.sessionMoisId.present
          ? data.sessionMoisId.value
          : this.sessionMoisId,
      baremeId: data.baremeId.present ? data.baremeId.value : this.baremeId,
      effectif: data.effectif.present ? data.effectif.value : this.effectif,
      montantDue: data.montantDue.present
          ? data.montantDue.value
          : this.montantDue,
      montantPaye: data.montantPaye.present
          ? data.montantPaye.value
          : this.montantPaye,
      statut: data.statut.present ? data.statut.value : this.statut,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ObligationMensuelleRow(')
          ..write('id: $id, ')
          ..write('adhesionCotisationId: $adhesionCotisationId, ')
          ..write('sessionMoisId: $sessionMoisId, ')
          ..write('baremeId: $baremeId, ')
          ..write('effectif: $effectif, ')
          ..write('montantDue: $montantDue, ')
          ..write('montantPaye: $montantPaye, ')
          ..write('statut: $statut')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    adhesionCotisationId,
    sessionMoisId,
    baremeId,
    effectif,
    montantDue,
    montantPaye,
    statut,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ObligationMensuelleRow &&
          other.id == this.id &&
          other.adhesionCotisationId == this.adhesionCotisationId &&
          other.sessionMoisId == this.sessionMoisId &&
          other.baremeId == this.baremeId &&
          other.effectif == this.effectif &&
          other.montantDue == this.montantDue &&
          other.montantPaye == this.montantPaye &&
          other.statut == this.statut);
}

class ObligationMensuellesCompanion
    extends UpdateCompanion<ObligationMensuelleRow> {
  final Value<int> id;
  final Value<int> adhesionCotisationId;
  final Value<int> sessionMoisId;
  final Value<int> baremeId;
  final Value<int> effectif;
  final Value<int> montantDue;
  final Value<int> montantPaye;
  final Value<StatutObligation> statut;
  const ObligationMensuellesCompanion({
    this.id = const Value.absent(),
    this.adhesionCotisationId = const Value.absent(),
    this.sessionMoisId = const Value.absent(),
    this.baremeId = const Value.absent(),
    this.effectif = const Value.absent(),
    this.montantDue = const Value.absent(),
    this.montantPaye = const Value.absent(),
    this.statut = const Value.absent(),
  });
  ObligationMensuellesCompanion.insert({
    this.id = const Value.absent(),
    required int adhesionCotisationId,
    required int sessionMoisId,
    required int baremeId,
    required int effectif,
    required int montantDue,
    this.montantPaye = const Value.absent(),
    required StatutObligation statut,
  }) : adhesionCotisationId = Value(adhesionCotisationId),
       sessionMoisId = Value(sessionMoisId),
       baremeId = Value(baremeId),
       effectif = Value(effectif),
       montantDue = Value(montantDue),
       statut = Value(statut);
  static Insertable<ObligationMensuelleRow> custom({
    Expression<int>? id,
    Expression<int>? adhesionCotisationId,
    Expression<int>? sessionMoisId,
    Expression<int>? baremeId,
    Expression<int>? effectif,
    Expression<int>? montantDue,
    Expression<int>? montantPaye,
    Expression<String>? statut,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (adhesionCotisationId != null)
        'adhesion_cotisation_id': adhesionCotisationId,
      if (sessionMoisId != null) 'session_mois_id': sessionMoisId,
      if (baremeId != null) 'bareme_id': baremeId,
      if (effectif != null) 'effectif': effectif,
      if (montantDue != null) 'montant_due': montantDue,
      if (montantPaye != null) 'montant_paye': montantPaye,
      if (statut != null) 'statut': statut,
    });
  }

  ObligationMensuellesCompanion copyWith({
    Value<int>? id,
    Value<int>? adhesionCotisationId,
    Value<int>? sessionMoisId,
    Value<int>? baremeId,
    Value<int>? effectif,
    Value<int>? montantDue,
    Value<int>? montantPaye,
    Value<StatutObligation>? statut,
  }) {
    return ObligationMensuellesCompanion(
      id: id ?? this.id,
      adhesionCotisationId: adhesionCotisationId ?? this.adhesionCotisationId,
      sessionMoisId: sessionMoisId ?? this.sessionMoisId,
      baremeId: baremeId ?? this.baremeId,
      effectif: effectif ?? this.effectif,
      montantDue: montantDue ?? this.montantDue,
      montantPaye: montantPaye ?? this.montantPaye,
      statut: statut ?? this.statut,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (adhesionCotisationId.present) {
      map['adhesion_cotisation_id'] = Variable<int>(adhesionCotisationId.value);
    }
    if (sessionMoisId.present) {
      map['session_mois_id'] = Variable<int>(sessionMoisId.value);
    }
    if (baremeId.present) {
      map['bareme_id'] = Variable<int>(baremeId.value);
    }
    if (effectif.present) {
      map['effectif'] = Variable<int>(effectif.value);
    }
    if (montantDue.present) {
      map['montant_due'] = Variable<int>(montantDue.value);
    }
    if (montantPaye.present) {
      map['montant_paye'] = Variable<int>(montantPaye.value);
    }
    if (statut.present) {
      map['statut'] = Variable<String>(
        $ObligationMensuellesTable.$converterstatut.toSql(statut.value),
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ObligationMensuellesCompanion(')
          ..write('id: $id, ')
          ..write('adhesionCotisationId: $adhesionCotisationId, ')
          ..write('sessionMoisId: $sessionMoisId, ')
          ..write('baremeId: $baremeId, ')
          ..write('effectif: $effectif, ')
          ..write('montantDue: $montantDue, ')
          ..write('montantPaye: $montantPaye, ')
          ..write('statut: $statut')
          ..write(')'))
        .toString();
  }
}

class $ObligationLignesTable extends ObligationLignes
    with TableInfo<$ObligationLignesTable, ObligationLigneRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ObligationLignesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _obligationIdMeta = const VerificationMeta(
    'obligationId',
  );
  @override
  late final GeneratedColumn<int> obligationId = GeneratedColumn<int>(
    'obligation_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES obligation_mensuelles (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _membreIdMeta = const VerificationMeta(
    'membreId',
  );
  @override
  late final GeneratedColumn<int> membreId = GeneratedColumn<int>(
    'membre_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES personnes (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _montantMeta = const VerificationMeta(
    'montant',
  );
  @override
  late final GeneratedColumn<int> montant = GeneratedColumn<int>(
    'montant',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<StatutLigneObligation, String>
  statut =
      GeneratedColumn<String>(
        'statut',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<StatutLigneObligation>(
        $ObligationLignesTable.$converterstatut,
      );
  static const VerificationMeta _creeMeta = const VerificationMeta('cree');
  @override
  late final GeneratedColumn<DateTime> cree = GeneratedColumn<DateTime>(
    'cree',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    obligationId,
    membreId,
    montant,
    statut,
    cree,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'obligation_lignes';
  @override
  VerificationContext validateIntegrity(
    Insertable<ObligationLigneRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('obligation_id')) {
      context.handle(
        _obligationIdMeta,
        obligationId.isAcceptableOrUnknown(
          data['obligation_id']!,
          _obligationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_obligationIdMeta);
    }
    if (data.containsKey('membre_id')) {
      context.handle(
        _membreIdMeta,
        membreId.isAcceptableOrUnknown(data['membre_id']!, _membreIdMeta),
      );
    }
    if (data.containsKey('montant')) {
      context.handle(
        _montantMeta,
        montant.isAcceptableOrUnknown(data['montant']!, _montantMeta),
      );
    } else if (isInserting) {
      context.missing(_montantMeta);
    }
    if (data.containsKey('cree')) {
      context.handle(
        _creeMeta,
        cree.isAcceptableOrUnknown(data['cree']!, _creeMeta),
      );
    } else if (isInserting) {
      context.missing(_creeMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ObligationLigneRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ObligationLigneRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      obligationId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}obligation_id'],
      )!,
      membreId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}membre_id'],
      ),
      montant: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}montant'],
      )!,
      statut: $ObligationLignesTable.$converterstatut.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}statut'],
        )!,
      ),
      cree: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}cree'],
      )!,
    );
  }

  @override
  $ObligationLignesTable createAlias(String alias) {
    return $ObligationLignesTable(attachedDatabase, alias);
  }

  static TypeConverter<StatutLigneObligation, String> $converterstatut =
      const StatutLigneObligationConverter();
}

class ObligationLigneRow extends DataClass
    implements Insertable<ObligationLigneRow> {
  final int id;
  final int obligationId;
  final int? membreId;
  final int montant;
  final StatutLigneObligation statut;

  /// Mois que la ligne représente (l'ouverture l'ignore, la migration
  /// l'affecte au 1ᵉʳ du mois facturé — date de naissance de la ligne).
  final DateTime cree;
  const ObligationLigneRow({
    required this.id,
    required this.obligationId,
    this.membreId,
    required this.montant,
    required this.statut,
    required this.cree,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['obligation_id'] = Variable<int>(obligationId);
    if (!nullToAbsent || membreId != null) {
      map['membre_id'] = Variable<int>(membreId);
    }
    map['montant'] = Variable<int>(montant);
    {
      map['statut'] = Variable<String>(
        $ObligationLignesTable.$converterstatut.toSql(statut),
      );
    }
    map['cree'] = Variable<DateTime>(cree);
    return map;
  }

  ObligationLignesCompanion toCompanion(bool nullToAbsent) {
    return ObligationLignesCompanion(
      id: Value(id),
      obligationId: Value(obligationId),
      membreId: membreId == null && nullToAbsent
          ? const Value.absent()
          : Value(membreId),
      montant: Value(montant),
      statut: Value(statut),
      cree: Value(cree),
    );
  }

  factory ObligationLigneRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ObligationLigneRow(
      id: serializer.fromJson<int>(json['id']),
      obligationId: serializer.fromJson<int>(json['obligationId']),
      membreId: serializer.fromJson<int?>(json['membreId']),
      montant: serializer.fromJson<int>(json['montant']),
      statut: serializer.fromJson<StatutLigneObligation>(json['statut']),
      cree: serializer.fromJson<DateTime>(json['cree']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'obligationId': serializer.toJson<int>(obligationId),
      'membreId': serializer.toJson<int?>(membreId),
      'montant': serializer.toJson<int>(montant),
      'statut': serializer.toJson<StatutLigneObligation>(statut),
      'cree': serializer.toJson<DateTime>(cree),
    };
  }

  ObligationLigneRow copyWith({
    int? id,
    int? obligationId,
    Value<int?> membreId = const Value.absent(),
    int? montant,
    StatutLigneObligation? statut,
    DateTime? cree,
  }) => ObligationLigneRow(
    id: id ?? this.id,
    obligationId: obligationId ?? this.obligationId,
    membreId: membreId.present ? membreId.value : this.membreId,
    montant: montant ?? this.montant,
    statut: statut ?? this.statut,
    cree: cree ?? this.cree,
  );
  ObligationLigneRow copyWithCompanion(ObligationLignesCompanion data) {
    return ObligationLigneRow(
      id: data.id.present ? data.id.value : this.id,
      obligationId: data.obligationId.present
          ? data.obligationId.value
          : this.obligationId,
      membreId: data.membreId.present ? data.membreId.value : this.membreId,
      montant: data.montant.present ? data.montant.value : this.montant,
      statut: data.statut.present ? data.statut.value : this.statut,
      cree: data.cree.present ? data.cree.value : this.cree,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ObligationLigneRow(')
          ..write('id: $id, ')
          ..write('obligationId: $obligationId, ')
          ..write('membreId: $membreId, ')
          ..write('montant: $montant, ')
          ..write('statut: $statut, ')
          ..write('cree: $cree')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, obligationId, membreId, montant, statut, cree);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ObligationLigneRow &&
          other.id == this.id &&
          other.obligationId == this.obligationId &&
          other.membreId == this.membreId &&
          other.montant == this.montant &&
          other.statut == this.statut &&
          other.cree == this.cree);
}

class ObligationLignesCompanion extends UpdateCompanion<ObligationLigneRow> {
  final Value<int> id;
  final Value<int> obligationId;
  final Value<int?> membreId;
  final Value<int> montant;
  final Value<StatutLigneObligation> statut;
  final Value<DateTime> cree;
  const ObligationLignesCompanion({
    this.id = const Value.absent(),
    this.obligationId = const Value.absent(),
    this.membreId = const Value.absent(),
    this.montant = const Value.absent(),
    this.statut = const Value.absent(),
    this.cree = const Value.absent(),
  });
  ObligationLignesCompanion.insert({
    this.id = const Value.absent(),
    required int obligationId,
    this.membreId = const Value.absent(),
    required int montant,
    required StatutLigneObligation statut,
    required DateTime cree,
  }) : obligationId = Value(obligationId),
       montant = Value(montant),
       statut = Value(statut),
       cree = Value(cree);
  static Insertable<ObligationLigneRow> custom({
    Expression<int>? id,
    Expression<int>? obligationId,
    Expression<int>? membreId,
    Expression<int>? montant,
    Expression<String>? statut,
    Expression<DateTime>? cree,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (obligationId != null) 'obligation_id': obligationId,
      if (membreId != null) 'membre_id': membreId,
      if (montant != null) 'montant': montant,
      if (statut != null) 'statut': statut,
      if (cree != null) 'cree': cree,
    });
  }

  ObligationLignesCompanion copyWith({
    Value<int>? id,
    Value<int>? obligationId,
    Value<int?>? membreId,
    Value<int>? montant,
    Value<StatutLigneObligation>? statut,
    Value<DateTime>? cree,
  }) {
    return ObligationLignesCompanion(
      id: id ?? this.id,
      obligationId: obligationId ?? this.obligationId,
      membreId: membreId ?? this.membreId,
      montant: montant ?? this.montant,
      statut: statut ?? this.statut,
      cree: cree ?? this.cree,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (obligationId.present) {
      map['obligation_id'] = Variable<int>(obligationId.value);
    }
    if (membreId.present) {
      map['membre_id'] = Variable<int>(membreId.value);
    }
    if (montant.present) {
      map['montant'] = Variable<int>(montant.value);
    }
    if (statut.present) {
      map['statut'] = Variable<String>(
        $ObligationLignesTable.$converterstatut.toSql(statut.value),
      );
    }
    if (cree.present) {
      map['cree'] = Variable<DateTime>(cree.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ObligationLignesCompanion(')
          ..write('id: $id, ')
          ..write('obligationId: $obligationId, ')
          ..write('membreId: $membreId, ')
          ..write('montant: $montant, ')
          ..write('statut: $statut, ')
          ..write('cree: $cree')
          ..write(')'))
        .toString();
  }
}

class $UtilisateursTable extends Utilisateurs
    with TableInfo<$UtilisateursTable, UtilisateurRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UtilisateursTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nomMeta = const VerificationMeta('nom');
  @override
  late final GeneratedColumn<String> nom = GeneratedColumn<String>(
    'nom',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<RoleUtilisateur, String> role =
      GeneratedColumn<String>(
        'role',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<RoleUtilisateur>($UtilisateursTable.$converterrole);
  static const VerificationMeta _pinStockMeta = const VerificationMeta(
    'pinStock',
  );
  @override
  late final GeneratedColumn<String> pinStock = GeneratedColumn<String>(
    'pin_stock',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dateCreationMeta = const VerificationMeta(
    'dateCreation',
  );
  @override
  late final GeneratedColumn<DateTime> dateCreation = GeneratedColumn<DateTime>(
    'date_creation',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, nom, role, pinStock, dateCreation];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'utilisateurs';
  @override
  VerificationContext validateIntegrity(
    Insertable<UtilisateurRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('nom')) {
      context.handle(
        _nomMeta,
        nom.isAcceptableOrUnknown(data['nom']!, _nomMeta),
      );
    } else if (isInserting) {
      context.missing(_nomMeta);
    }
    if (data.containsKey('pin_stock')) {
      context.handle(
        _pinStockMeta,
        pinStock.isAcceptableOrUnknown(data['pin_stock']!, _pinStockMeta),
      );
    }
    if (data.containsKey('date_creation')) {
      context.handle(
        _dateCreationMeta,
        dateCreation.isAcceptableOrUnknown(
          data['date_creation']!,
          _dateCreationMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_dateCreationMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  UtilisateurRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UtilisateurRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      nom: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nom'],
      )!,
      role: $UtilisateursTable.$converterrole.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}role'],
        )!,
      ),
      pinStock: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pin_stock'],
      ),
      dateCreation: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date_creation'],
      )!,
    );
  }

  @override
  $UtilisateursTable createAlias(String alias) {
    return $UtilisateursTable(attachedDatabase, alias);
  }

  static TypeConverter<RoleUtilisateur, String> $converterrole =
      const RoleUtilisateurConverter();
}

class UtilisateurRow extends DataClass implements Insertable<UtilisateurRow> {
  final int id;
  final String nom;
  final RoleUtilisateur role;

  /// Enveloppe PBKDF2 (sel inclus) — jamais le PIN. `NULL` = PIN non posé
  /// (compte gestionnaire seedé en migration, avant l'écran S27 de 6.3).
  final String? pinStock;
  final DateTime dateCreation;
  const UtilisateurRow({
    required this.id,
    required this.nom,
    required this.role,
    this.pinStock,
    required this.dateCreation,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['nom'] = Variable<String>(nom);
    {
      map['role'] = Variable<String>(
        $UtilisateursTable.$converterrole.toSql(role),
      );
    }
    if (!nullToAbsent || pinStock != null) {
      map['pin_stock'] = Variable<String>(pinStock);
    }
    map['date_creation'] = Variable<DateTime>(dateCreation);
    return map;
  }

  UtilisateursCompanion toCompanion(bool nullToAbsent) {
    return UtilisateursCompanion(
      id: Value(id),
      nom: Value(nom),
      role: Value(role),
      pinStock: pinStock == null && nullToAbsent
          ? const Value.absent()
          : Value(pinStock),
      dateCreation: Value(dateCreation),
    );
  }

  factory UtilisateurRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UtilisateurRow(
      id: serializer.fromJson<int>(json['id']),
      nom: serializer.fromJson<String>(json['nom']),
      role: serializer.fromJson<RoleUtilisateur>(json['role']),
      pinStock: serializer.fromJson<String?>(json['pinStock']),
      dateCreation: serializer.fromJson<DateTime>(json['dateCreation']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'nom': serializer.toJson<String>(nom),
      'role': serializer.toJson<RoleUtilisateur>(role),
      'pinStock': serializer.toJson<String?>(pinStock),
      'dateCreation': serializer.toJson<DateTime>(dateCreation),
    };
  }

  UtilisateurRow copyWith({
    int? id,
    String? nom,
    RoleUtilisateur? role,
    Value<String?> pinStock = const Value.absent(),
    DateTime? dateCreation,
  }) => UtilisateurRow(
    id: id ?? this.id,
    nom: nom ?? this.nom,
    role: role ?? this.role,
    pinStock: pinStock.present ? pinStock.value : this.pinStock,
    dateCreation: dateCreation ?? this.dateCreation,
  );
  UtilisateurRow copyWithCompanion(UtilisateursCompanion data) {
    return UtilisateurRow(
      id: data.id.present ? data.id.value : this.id,
      nom: data.nom.present ? data.nom.value : this.nom,
      role: data.role.present ? data.role.value : this.role,
      pinStock: data.pinStock.present ? data.pinStock.value : this.pinStock,
      dateCreation: data.dateCreation.present
          ? data.dateCreation.value
          : this.dateCreation,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UtilisateurRow(')
          ..write('id: $id, ')
          ..write('nom: $nom, ')
          ..write('role: $role, ')
          ..write('pinStock: $pinStock, ')
          ..write('dateCreation: $dateCreation')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, nom, role, pinStock, dateCreation);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UtilisateurRow &&
          other.id == this.id &&
          other.nom == this.nom &&
          other.role == this.role &&
          other.pinStock == this.pinStock &&
          other.dateCreation == this.dateCreation);
}

class UtilisateursCompanion extends UpdateCompanion<UtilisateurRow> {
  final Value<int> id;
  final Value<String> nom;
  final Value<RoleUtilisateur> role;
  final Value<String?> pinStock;
  final Value<DateTime> dateCreation;
  const UtilisateursCompanion({
    this.id = const Value.absent(),
    this.nom = const Value.absent(),
    this.role = const Value.absent(),
    this.pinStock = const Value.absent(),
    this.dateCreation = const Value.absent(),
  });
  UtilisateursCompanion.insert({
    this.id = const Value.absent(),
    required String nom,
    required RoleUtilisateur role,
    this.pinStock = const Value.absent(),
    required DateTime dateCreation,
  }) : nom = Value(nom),
       role = Value(role),
       dateCreation = Value(dateCreation);
  static Insertable<UtilisateurRow> custom({
    Expression<int>? id,
    Expression<String>? nom,
    Expression<String>? role,
    Expression<String>? pinStock,
    Expression<DateTime>? dateCreation,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nom != null) 'nom': nom,
      if (role != null) 'role': role,
      if (pinStock != null) 'pin_stock': pinStock,
      if (dateCreation != null) 'date_creation': dateCreation,
    });
  }

  UtilisateursCompanion copyWith({
    Value<int>? id,
    Value<String>? nom,
    Value<RoleUtilisateur>? role,
    Value<String?>? pinStock,
    Value<DateTime>? dateCreation,
  }) {
    return UtilisateursCompanion(
      id: id ?? this.id,
      nom: nom ?? this.nom,
      role: role ?? this.role,
      pinStock: pinStock ?? this.pinStock,
      dateCreation: dateCreation ?? this.dateCreation,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (nom.present) {
      map['nom'] = Variable<String>(nom.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(
        $UtilisateursTable.$converterrole.toSql(role.value),
      );
    }
    if (pinStock.present) {
      map['pin_stock'] = Variable<String>(pinStock.value);
    }
    if (dateCreation.present) {
      map['date_creation'] = Variable<DateTime>(dateCreation.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UtilisateursCompanion(')
          ..write('id: $id, ')
          ..write('nom: $nom, ')
          ..write('role: $role, ')
          ..write('pinStock: $pinStock, ')
          ..write('dateCreation: $dateCreation')
          ..write(')'))
        .toString();
  }
}

class $DecaissementsTable extends Decaissements
    with TableInfo<$DecaissementsTable, DecaissementRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DecaissementsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES sessions (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _familleIdMeta = const VerificationMeta(
    'familleId',
  );
  @override
  late final GeneratedColumn<int> familleId = GeneratedColumn<int>(
    'famille_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES familles (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _montantMeta = const VerificationMeta(
    'montant',
  );
  @override
  late final GeneratedColumn<int> montant = GeneratedColumn<int>(
    'montant',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<MotifDecaissement, String> motif =
      GeneratedColumn<String>(
        'motif',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<MotifDecaissement>($DecaissementsTable.$convertermotif);
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<DateTime> date = GeneratedColumn<DateTime>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _traiteParMeta = const VerificationMeta(
    'traitePar',
  );
  @override
  late final GeneratedColumn<int> traitePar = GeneratedColumn<int>(
    'traite_par',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES utilisateurs (id) ON DELETE RESTRICT',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<StatutEcriture, String> statut =
      GeneratedColumn<String>(
        'statut',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<StatutEcriture>($DecaissementsTable.$converterstatut);
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _remplaceIdMeta = const VerificationMeta(
    'remplaceId',
  );
  @override
  late final GeneratedColumn<int> remplaceId = GeneratedColumn<int>(
    'remplace_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES decaissements (id)',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sessionId,
    familleId,
    montant,
    motif,
    date,
    traitePar,
    statut,
    note,
    remplaceId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'decaissements';
  @override
  VerificationContext validateIntegrity(
    Insertable<DecaissementRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('famille_id')) {
      context.handle(
        _familleIdMeta,
        familleId.isAcceptableOrUnknown(data['famille_id']!, _familleIdMeta),
      );
    } else if (isInserting) {
      context.missing(_familleIdMeta);
    }
    if (data.containsKey('montant')) {
      context.handle(
        _montantMeta,
        montant.isAcceptableOrUnknown(data['montant']!, _montantMeta),
      );
    } else if (isInserting) {
      context.missing(_montantMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('traite_par')) {
      context.handle(
        _traiteParMeta,
        traitePar.isAcceptableOrUnknown(data['traite_par']!, _traiteParMeta),
      );
    } else if (isInserting) {
      context.missing(_traiteParMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('remplace_id')) {
      context.handle(
        _remplaceIdMeta,
        remplaceId.isAcceptableOrUnknown(data['remplace_id']!, _remplaceIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DecaissementRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DecaissementRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}session_id'],
      )!,
      familleId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}famille_id'],
      )!,
      montant: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}montant'],
      )!,
      motif: $DecaissementsTable.$convertermotif.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}motif'],
        )!,
      ),
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date'],
      )!,
      traitePar: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}traite_par'],
      )!,
      statut: $DecaissementsTable.$converterstatut.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}statut'],
        )!,
      ),
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
      remplaceId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}remplace_id'],
      ),
    );
  }

  @override
  $DecaissementsTable createAlias(String alias) {
    return $DecaissementsTable(attachedDatabase, alias);
  }

  static TypeConverter<MotifDecaissement, String> $convertermotif =
      const MotifDecaissementConverter();
  static TypeConverter<StatutEcriture, String> $converterstatut =
      const StatutEcritureConverter();
}

class DecaissementRow extends DataClass implements Insertable<DecaissementRow> {
  final int id;
  final int sessionId;
  final int familleId;
  final int montant;
  final MotifDecaissement motif;
  final DateTime date;

  /// 5.2 : idem `encaisse_par` — auteur réel de la sortie.
  final int traitePar;
  final StatutEcriture statut;

  /// Note libre d'information (S18) — ne porte jamais de montant.
  final String? note;

  /// C1 provisoire (a), idem Versement.
  final int? remplaceId;
  const DecaissementRow({
    required this.id,
    required this.sessionId,
    required this.familleId,
    required this.montant,
    required this.motif,
    required this.date,
    required this.traitePar,
    required this.statut,
    this.note,
    this.remplaceId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['session_id'] = Variable<int>(sessionId);
    map['famille_id'] = Variable<int>(familleId);
    map['montant'] = Variable<int>(montant);
    {
      map['motif'] = Variable<String>(
        $DecaissementsTable.$convertermotif.toSql(motif),
      );
    }
    map['date'] = Variable<DateTime>(date);
    map['traite_par'] = Variable<int>(traitePar);
    {
      map['statut'] = Variable<String>(
        $DecaissementsTable.$converterstatut.toSql(statut),
      );
    }
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    if (!nullToAbsent || remplaceId != null) {
      map['remplace_id'] = Variable<int>(remplaceId);
    }
    return map;
  }

  DecaissementsCompanion toCompanion(bool nullToAbsent) {
    return DecaissementsCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      familleId: Value(familleId),
      montant: Value(montant),
      motif: Value(motif),
      date: Value(date),
      traitePar: Value(traitePar),
      statut: Value(statut),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      remplaceId: remplaceId == null && nullToAbsent
          ? const Value.absent()
          : Value(remplaceId),
    );
  }

  factory DecaissementRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DecaissementRow(
      id: serializer.fromJson<int>(json['id']),
      sessionId: serializer.fromJson<int>(json['sessionId']),
      familleId: serializer.fromJson<int>(json['familleId']),
      montant: serializer.fromJson<int>(json['montant']),
      motif: serializer.fromJson<MotifDecaissement>(json['motif']),
      date: serializer.fromJson<DateTime>(json['date']),
      traitePar: serializer.fromJson<int>(json['traitePar']),
      statut: serializer.fromJson<StatutEcriture>(json['statut']),
      note: serializer.fromJson<String?>(json['note']),
      remplaceId: serializer.fromJson<int?>(json['remplaceId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sessionId': serializer.toJson<int>(sessionId),
      'familleId': serializer.toJson<int>(familleId),
      'montant': serializer.toJson<int>(montant),
      'motif': serializer.toJson<MotifDecaissement>(motif),
      'date': serializer.toJson<DateTime>(date),
      'traitePar': serializer.toJson<int>(traitePar),
      'statut': serializer.toJson<StatutEcriture>(statut),
      'note': serializer.toJson<String?>(note),
      'remplaceId': serializer.toJson<int?>(remplaceId),
    };
  }

  DecaissementRow copyWith({
    int? id,
    int? sessionId,
    int? familleId,
    int? montant,
    MotifDecaissement? motif,
    DateTime? date,
    int? traitePar,
    StatutEcriture? statut,
    Value<String?> note = const Value.absent(),
    Value<int?> remplaceId = const Value.absent(),
  }) => DecaissementRow(
    id: id ?? this.id,
    sessionId: sessionId ?? this.sessionId,
    familleId: familleId ?? this.familleId,
    montant: montant ?? this.montant,
    motif: motif ?? this.motif,
    date: date ?? this.date,
    traitePar: traitePar ?? this.traitePar,
    statut: statut ?? this.statut,
    note: note.present ? note.value : this.note,
    remplaceId: remplaceId.present ? remplaceId.value : this.remplaceId,
  );
  DecaissementRow copyWithCompanion(DecaissementsCompanion data) {
    return DecaissementRow(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      familleId: data.familleId.present ? data.familleId.value : this.familleId,
      montant: data.montant.present ? data.montant.value : this.montant,
      motif: data.motif.present ? data.motif.value : this.motif,
      date: data.date.present ? data.date.value : this.date,
      traitePar: data.traitePar.present ? data.traitePar.value : this.traitePar,
      statut: data.statut.present ? data.statut.value : this.statut,
      note: data.note.present ? data.note.value : this.note,
      remplaceId: data.remplaceId.present
          ? data.remplaceId.value
          : this.remplaceId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DecaissementRow(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('familleId: $familleId, ')
          ..write('montant: $montant, ')
          ..write('motif: $motif, ')
          ..write('date: $date, ')
          ..write('traitePar: $traitePar, ')
          ..write('statut: $statut, ')
          ..write('note: $note, ')
          ..write('remplaceId: $remplaceId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    sessionId,
    familleId,
    montant,
    motif,
    date,
    traitePar,
    statut,
    note,
    remplaceId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DecaissementRow &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.familleId == this.familleId &&
          other.montant == this.montant &&
          other.motif == this.motif &&
          other.date == this.date &&
          other.traitePar == this.traitePar &&
          other.statut == this.statut &&
          other.note == this.note &&
          other.remplaceId == this.remplaceId);
}

class DecaissementsCompanion extends UpdateCompanion<DecaissementRow> {
  final Value<int> id;
  final Value<int> sessionId;
  final Value<int> familleId;
  final Value<int> montant;
  final Value<MotifDecaissement> motif;
  final Value<DateTime> date;
  final Value<int> traitePar;
  final Value<StatutEcriture> statut;
  final Value<String?> note;
  final Value<int?> remplaceId;
  const DecaissementsCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.familleId = const Value.absent(),
    this.montant = const Value.absent(),
    this.motif = const Value.absent(),
    this.date = const Value.absent(),
    this.traitePar = const Value.absent(),
    this.statut = const Value.absent(),
    this.note = const Value.absent(),
    this.remplaceId = const Value.absent(),
  });
  DecaissementsCompanion.insert({
    this.id = const Value.absent(),
    required int sessionId,
    required int familleId,
    required int montant,
    required MotifDecaissement motif,
    required DateTime date,
    required int traitePar,
    required StatutEcriture statut,
    this.note = const Value.absent(),
    this.remplaceId = const Value.absent(),
  }) : sessionId = Value(sessionId),
       familleId = Value(familleId),
       montant = Value(montant),
       motif = Value(motif),
       date = Value(date),
       traitePar = Value(traitePar),
       statut = Value(statut);
  static Insertable<DecaissementRow> custom({
    Expression<int>? id,
    Expression<int>? sessionId,
    Expression<int>? familleId,
    Expression<int>? montant,
    Expression<String>? motif,
    Expression<DateTime>? date,
    Expression<int>? traitePar,
    Expression<String>? statut,
    Expression<String>? note,
    Expression<int>? remplaceId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (familleId != null) 'famille_id': familleId,
      if (montant != null) 'montant': montant,
      if (motif != null) 'motif': motif,
      if (date != null) 'date': date,
      if (traitePar != null) 'traite_par': traitePar,
      if (statut != null) 'statut': statut,
      if (note != null) 'note': note,
      if (remplaceId != null) 'remplace_id': remplaceId,
    });
  }

  DecaissementsCompanion copyWith({
    Value<int>? id,
    Value<int>? sessionId,
    Value<int>? familleId,
    Value<int>? montant,
    Value<MotifDecaissement>? motif,
    Value<DateTime>? date,
    Value<int>? traitePar,
    Value<StatutEcriture>? statut,
    Value<String?>? note,
    Value<int?>? remplaceId,
  }) {
    return DecaissementsCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      familleId: familleId ?? this.familleId,
      montant: montant ?? this.montant,
      motif: motif ?? this.motif,
      date: date ?? this.date,
      traitePar: traitePar ?? this.traitePar,
      statut: statut ?? this.statut,
      note: note ?? this.note,
      remplaceId: remplaceId ?? this.remplaceId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (familleId.present) {
      map['famille_id'] = Variable<int>(familleId.value);
    }
    if (montant.present) {
      map['montant'] = Variable<int>(montant.value);
    }
    if (motif.present) {
      map['motif'] = Variable<String>(
        $DecaissementsTable.$convertermotif.toSql(motif.value),
      );
    }
    if (date.present) {
      map['date'] = Variable<DateTime>(date.value);
    }
    if (traitePar.present) {
      map['traite_par'] = Variable<int>(traitePar.value);
    }
    if (statut.present) {
      map['statut'] = Variable<String>(
        $DecaissementsTable.$converterstatut.toSql(statut.value),
      );
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (remplaceId.present) {
      map['remplace_id'] = Variable<int>(remplaceId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DecaissementsCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('familleId: $familleId, ')
          ..write('montant: $montant, ')
          ..write('motif: $motif, ')
          ..write('date: $date, ')
          ..write('traitePar: $traitePar, ')
          ..write('statut: $statut, ')
          ..write('note: $note, ')
          ..write('remplaceId: $remplaceId')
          ..write(')'))
        .toString();
  }
}

class $AjustementsObligationsTable extends AjustementsObligations
    with TableInfo<$AjustementsObligationsTable, AjustementObligationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AjustementsObligationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _obligationIdMeta = const VerificationMeta(
    'obligationId',
  );
  @override
  late final GeneratedColumn<int> obligationId = GeneratedColumn<int>(
    'obligation_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES obligation_mensuelles (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _montantMeta = const VerificationMeta(
    'montant',
  );
  @override
  late final GeneratedColumn<int> montant = GeneratedColumn<int>(
    'montant',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _motifMeta = const VerificationMeta('motif');
  @override
  late final GeneratedColumn<String> motif = GeneratedColumn<String>(
    'motif',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<DateTime> date = GeneratedColumn<DateTime>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _auteurMeta = const VerificationMeta('auteur');
  @override
  late final GeneratedColumn<int> auteur = GeneratedColumn<int>(
    'auteur',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _decaissementIdMeta = const VerificationMeta(
    'decaissementId',
  );
  @override
  late final GeneratedColumn<int> decaissementId = GeneratedColumn<int>(
    'decaissement_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES decaissements (id) ON DELETE RESTRICT',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<StatutEcriture, String> statut =
      GeneratedColumn<String>(
        'statut',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<StatutEcriture>(
        $AjustementsObligationsTable.$converterstatut,
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    obligationId,
    montant,
    motif,
    date,
    auteur,
    decaissementId,
    statut,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ajustements_obligations';
  @override
  VerificationContext validateIntegrity(
    Insertable<AjustementObligationRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('obligation_id')) {
      context.handle(
        _obligationIdMeta,
        obligationId.isAcceptableOrUnknown(
          data['obligation_id']!,
          _obligationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_obligationIdMeta);
    }
    if (data.containsKey('montant')) {
      context.handle(
        _montantMeta,
        montant.isAcceptableOrUnknown(data['montant']!, _montantMeta),
      );
    } else if (isInserting) {
      context.missing(_montantMeta);
    }
    if (data.containsKey('motif')) {
      context.handle(
        _motifMeta,
        motif.isAcceptableOrUnknown(data['motif']!, _motifMeta),
      );
    } else if (isInserting) {
      context.missing(_motifMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('auteur')) {
      context.handle(
        _auteurMeta,
        auteur.isAcceptableOrUnknown(data['auteur']!, _auteurMeta),
      );
    } else if (isInserting) {
      context.missing(_auteurMeta);
    }
    if (data.containsKey('decaissement_id')) {
      context.handle(
        _decaissementIdMeta,
        decaissementId.isAcceptableOrUnknown(
          data['decaissement_id']!,
          _decaissementIdMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AjustementObligationRow map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AjustementObligationRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      obligationId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}obligation_id'],
      )!,
      montant: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}montant'],
      )!,
      motif: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}motif'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date'],
      )!,
      auteur: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}auteur'],
      )!,
      decaissementId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}decaissement_id'],
      ),
      statut: $AjustementsObligationsTable.$converterstatut.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}statut'],
        )!,
      ),
    );
  }

  @override
  $AjustementsObligationsTable createAlias(String alias) {
    return $AjustementsObligationsTable(attachedDatabase, alias);
  }

  static TypeConverter<StatutEcriture, String> $converterstatut =
      const StatutEcritureConverter();
}

class AjustementObligationRow extends DataClass
    implements Insertable<AjustementObligationRow> {
  final int id;
  final int obligationId;
  final int montant;
  final String motif;
  final DateTime date;
  final int auteur;
  final int? decaissementId;
  final StatutEcriture statut;
  const AjustementObligationRow({
    required this.id,
    required this.obligationId,
    required this.montant,
    required this.motif,
    required this.date,
    required this.auteur,
    this.decaissementId,
    required this.statut,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['obligation_id'] = Variable<int>(obligationId);
    map['montant'] = Variable<int>(montant);
    map['motif'] = Variable<String>(motif);
    map['date'] = Variable<DateTime>(date);
    map['auteur'] = Variable<int>(auteur);
    if (!nullToAbsent || decaissementId != null) {
      map['decaissement_id'] = Variable<int>(decaissementId);
    }
    {
      map['statut'] = Variable<String>(
        $AjustementsObligationsTable.$converterstatut.toSql(statut),
      );
    }
    return map;
  }

  AjustementsObligationsCompanion toCompanion(bool nullToAbsent) {
    return AjustementsObligationsCompanion(
      id: Value(id),
      obligationId: Value(obligationId),
      montant: Value(montant),
      motif: Value(motif),
      date: Value(date),
      auteur: Value(auteur),
      decaissementId: decaissementId == null && nullToAbsent
          ? const Value.absent()
          : Value(decaissementId),
      statut: Value(statut),
    );
  }

  factory AjustementObligationRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AjustementObligationRow(
      id: serializer.fromJson<int>(json['id']),
      obligationId: serializer.fromJson<int>(json['obligationId']),
      montant: serializer.fromJson<int>(json['montant']),
      motif: serializer.fromJson<String>(json['motif']),
      date: serializer.fromJson<DateTime>(json['date']),
      auteur: serializer.fromJson<int>(json['auteur']),
      decaissementId: serializer.fromJson<int?>(json['decaissementId']),
      statut: serializer.fromJson<StatutEcriture>(json['statut']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'obligationId': serializer.toJson<int>(obligationId),
      'montant': serializer.toJson<int>(montant),
      'motif': serializer.toJson<String>(motif),
      'date': serializer.toJson<DateTime>(date),
      'auteur': serializer.toJson<int>(auteur),
      'decaissementId': serializer.toJson<int?>(decaissementId),
      'statut': serializer.toJson<StatutEcriture>(statut),
    };
  }

  AjustementObligationRow copyWith({
    int? id,
    int? obligationId,
    int? montant,
    String? motif,
    DateTime? date,
    int? auteur,
    Value<int?> decaissementId = const Value.absent(),
    StatutEcriture? statut,
  }) => AjustementObligationRow(
    id: id ?? this.id,
    obligationId: obligationId ?? this.obligationId,
    montant: montant ?? this.montant,
    motif: motif ?? this.motif,
    date: date ?? this.date,
    auteur: auteur ?? this.auteur,
    decaissementId: decaissementId.present
        ? decaissementId.value
        : this.decaissementId,
    statut: statut ?? this.statut,
  );
  AjustementObligationRow copyWithCompanion(
    AjustementsObligationsCompanion data,
  ) {
    return AjustementObligationRow(
      id: data.id.present ? data.id.value : this.id,
      obligationId: data.obligationId.present
          ? data.obligationId.value
          : this.obligationId,
      montant: data.montant.present ? data.montant.value : this.montant,
      motif: data.motif.present ? data.motif.value : this.motif,
      date: data.date.present ? data.date.value : this.date,
      auteur: data.auteur.present ? data.auteur.value : this.auteur,
      decaissementId: data.decaissementId.present
          ? data.decaissementId.value
          : this.decaissementId,
      statut: data.statut.present ? data.statut.value : this.statut,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AjustementObligationRow(')
          ..write('id: $id, ')
          ..write('obligationId: $obligationId, ')
          ..write('montant: $montant, ')
          ..write('motif: $motif, ')
          ..write('date: $date, ')
          ..write('auteur: $auteur, ')
          ..write('decaissementId: $decaissementId, ')
          ..write('statut: $statut')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    obligationId,
    montant,
    motif,
    date,
    auteur,
    decaissementId,
    statut,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AjustementObligationRow &&
          other.id == this.id &&
          other.obligationId == this.obligationId &&
          other.montant == this.montant &&
          other.motif == this.motif &&
          other.date == this.date &&
          other.auteur == this.auteur &&
          other.decaissementId == this.decaissementId &&
          other.statut == this.statut);
}

class AjustementsObligationsCompanion
    extends UpdateCompanion<AjustementObligationRow> {
  final Value<int> id;
  final Value<int> obligationId;
  final Value<int> montant;
  final Value<String> motif;
  final Value<DateTime> date;
  final Value<int> auteur;
  final Value<int?> decaissementId;
  final Value<StatutEcriture> statut;
  const AjustementsObligationsCompanion({
    this.id = const Value.absent(),
    this.obligationId = const Value.absent(),
    this.montant = const Value.absent(),
    this.motif = const Value.absent(),
    this.date = const Value.absent(),
    this.auteur = const Value.absent(),
    this.decaissementId = const Value.absent(),
    this.statut = const Value.absent(),
  });
  AjustementsObligationsCompanion.insert({
    this.id = const Value.absent(),
    required int obligationId,
    required int montant,
    required String motif,
    required DateTime date,
    required int auteur,
    this.decaissementId = const Value.absent(),
    required StatutEcriture statut,
  }) : obligationId = Value(obligationId),
       montant = Value(montant),
       motif = Value(motif),
       date = Value(date),
       auteur = Value(auteur),
       statut = Value(statut);
  static Insertable<AjustementObligationRow> custom({
    Expression<int>? id,
    Expression<int>? obligationId,
    Expression<int>? montant,
    Expression<String>? motif,
    Expression<DateTime>? date,
    Expression<int>? auteur,
    Expression<int>? decaissementId,
    Expression<String>? statut,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (obligationId != null) 'obligation_id': obligationId,
      if (montant != null) 'montant': montant,
      if (motif != null) 'motif': motif,
      if (date != null) 'date': date,
      if (auteur != null) 'auteur': auteur,
      if (decaissementId != null) 'decaissement_id': decaissementId,
      if (statut != null) 'statut': statut,
    });
  }

  AjustementsObligationsCompanion copyWith({
    Value<int>? id,
    Value<int>? obligationId,
    Value<int>? montant,
    Value<String>? motif,
    Value<DateTime>? date,
    Value<int>? auteur,
    Value<int?>? decaissementId,
    Value<StatutEcriture>? statut,
  }) {
    return AjustementsObligationsCompanion(
      id: id ?? this.id,
      obligationId: obligationId ?? this.obligationId,
      montant: montant ?? this.montant,
      motif: motif ?? this.motif,
      date: date ?? this.date,
      auteur: auteur ?? this.auteur,
      decaissementId: decaissementId ?? this.decaissementId,
      statut: statut ?? this.statut,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (obligationId.present) {
      map['obligation_id'] = Variable<int>(obligationId.value);
    }
    if (montant.present) {
      map['montant'] = Variable<int>(montant.value);
    }
    if (motif.present) {
      map['motif'] = Variable<String>(motif.value);
    }
    if (date.present) {
      map['date'] = Variable<DateTime>(date.value);
    }
    if (auteur.present) {
      map['auteur'] = Variable<int>(auteur.value);
    }
    if (decaissementId.present) {
      map['decaissement_id'] = Variable<int>(decaissementId.value);
    }
    if (statut.present) {
      map['statut'] = Variable<String>(
        $AjustementsObligationsTable.$converterstatut.toSql(statut.value),
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AjustementsObligationsCompanion(')
          ..write('id: $id, ')
          ..write('obligationId: $obligationId, ')
          ..write('montant: $montant, ')
          ..write('motif: $motif, ')
          ..write('date: $date, ')
          ..write('auteur: $auteur, ')
          ..write('decaissementId: $decaissementId, ')
          ..write('statut: $statut')
          ..write(')'))
        .toString();
  }
}

class $VersementsTable extends Versements
    with TableInfo<$VersementsTable, VersementRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VersementsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _familleIdMeta = const VerificationMeta(
    'familleId',
  );
  @override
  late final GeneratedColumn<int> familleId = GeneratedColumn<int>(
    'famille_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES familles (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _payeurPersonneIdMeta = const VerificationMeta(
    'payeurPersonneId',
  );
  @override
  late final GeneratedColumn<int> payeurPersonneId = GeneratedColumn<int>(
    'payeur_personne_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES personnes (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _montantMeta = const VerificationMeta(
    'montant',
  );
  @override
  late final GeneratedColumn<int> montant = GeneratedColumn<int>(
    'montant',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<DateTime> date = GeneratedColumn<DateTime>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _transactionRefMeta = const VerificationMeta(
    'transactionRef',
  );
  @override
  late final GeneratedColumn<String> transactionRef = GeneratedColumn<String>(
    'transaction_ref',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _encaisseParMeta = const VerificationMeta(
    'encaissePar',
  );
  @override
  late final GeneratedColumn<int> encaissePar = GeneratedColumn<int>(
    'encaisse_par',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES utilisateurs (id) ON DELETE RESTRICT',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<StatutEcriture, String> statut =
      GeneratedColumn<String>(
        'statut',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<StatutEcriture>($VersementsTable.$converterstatut);
  static const VerificationMeta _remplaceIdMeta = const VerificationMeta(
    'remplaceId',
  );
  @override
  late final GeneratedColumn<int> remplaceId = GeneratedColumn<int>(
    'remplace_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES versements (id)',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    familleId,
    payeurPersonneId,
    montant,
    date,
    transactionRef,
    encaissePar,
    statut,
    remplaceId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'versements';
  @override
  VerificationContext validateIntegrity(
    Insertable<VersementRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('famille_id')) {
      context.handle(
        _familleIdMeta,
        familleId.isAcceptableOrUnknown(data['famille_id']!, _familleIdMeta),
      );
    } else if (isInserting) {
      context.missing(_familleIdMeta);
    }
    if (data.containsKey('payeur_personne_id')) {
      context.handle(
        _payeurPersonneIdMeta,
        payeurPersonneId.isAcceptableOrUnknown(
          data['payeur_personne_id']!,
          _payeurPersonneIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payeurPersonneIdMeta);
    }
    if (data.containsKey('montant')) {
      context.handle(
        _montantMeta,
        montant.isAcceptableOrUnknown(data['montant']!, _montantMeta),
      );
    } else if (isInserting) {
      context.missing(_montantMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('transaction_ref')) {
      context.handle(
        _transactionRefMeta,
        transactionRef.isAcceptableOrUnknown(
          data['transaction_ref']!,
          _transactionRefMeta,
        ),
      );
    }
    if (data.containsKey('encaisse_par')) {
      context.handle(
        _encaisseParMeta,
        encaissePar.isAcceptableOrUnknown(
          data['encaisse_par']!,
          _encaisseParMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_encaisseParMeta);
    }
    if (data.containsKey('remplace_id')) {
      context.handle(
        _remplaceIdMeta,
        remplaceId.isAcceptableOrUnknown(data['remplace_id']!, _remplaceIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  VersementRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return VersementRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      familleId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}famille_id'],
      )!,
      payeurPersonneId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}payeur_personne_id'],
      )!,
      montant: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}montant'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date'],
      )!,
      transactionRef: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transaction_ref'],
      ),
      encaissePar: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}encaisse_par'],
      )!,
      statut: $VersementsTable.$converterstatut.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}statut'],
        )!,
      ),
      remplaceId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}remplace_id'],
      ),
    );
  }

  @override
  $VersementsTable createAlias(String alias) {
    return $VersementsTable(attachedDatabase, alias);
  }

  static TypeConverter<StatutEcriture, String> $converterstatut =
      const StatutEcritureConverter();
}

class VersementRow extends DataClass implements Insertable<VersementRow> {
  final int id;
  final int familleId;
  final int payeurPersonneId;
  final int montant;
  final DateTime date;
  final String? transactionRef;

  /// 5.2 : l'auteur est un utilisateur réel — plus jamais d'entier libre.
  final int encaissePar;
  final StatutEcriture statut;

  /// C1 provisoire (a) : nouvelle Ã©criture â†’ ancienne qu'elle remplace.
  final int? remplaceId;
  const VersementRow({
    required this.id,
    required this.familleId,
    required this.payeurPersonneId,
    required this.montant,
    required this.date,
    this.transactionRef,
    required this.encaissePar,
    required this.statut,
    this.remplaceId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['famille_id'] = Variable<int>(familleId);
    map['payeur_personne_id'] = Variable<int>(payeurPersonneId);
    map['montant'] = Variable<int>(montant);
    map['date'] = Variable<DateTime>(date);
    if (!nullToAbsent || transactionRef != null) {
      map['transaction_ref'] = Variable<String>(transactionRef);
    }
    map['encaisse_par'] = Variable<int>(encaissePar);
    {
      map['statut'] = Variable<String>(
        $VersementsTable.$converterstatut.toSql(statut),
      );
    }
    if (!nullToAbsent || remplaceId != null) {
      map['remplace_id'] = Variable<int>(remplaceId);
    }
    return map;
  }

  VersementsCompanion toCompanion(bool nullToAbsent) {
    return VersementsCompanion(
      id: Value(id),
      familleId: Value(familleId),
      payeurPersonneId: Value(payeurPersonneId),
      montant: Value(montant),
      date: Value(date),
      transactionRef: transactionRef == null && nullToAbsent
          ? const Value.absent()
          : Value(transactionRef),
      encaissePar: Value(encaissePar),
      statut: Value(statut),
      remplaceId: remplaceId == null && nullToAbsent
          ? const Value.absent()
          : Value(remplaceId),
    );
  }

  factory VersementRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return VersementRow(
      id: serializer.fromJson<int>(json['id']),
      familleId: serializer.fromJson<int>(json['familleId']),
      payeurPersonneId: serializer.fromJson<int>(json['payeurPersonneId']),
      montant: serializer.fromJson<int>(json['montant']),
      date: serializer.fromJson<DateTime>(json['date']),
      transactionRef: serializer.fromJson<String?>(json['transactionRef']),
      encaissePar: serializer.fromJson<int>(json['encaissePar']),
      statut: serializer.fromJson<StatutEcriture>(json['statut']),
      remplaceId: serializer.fromJson<int?>(json['remplaceId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'familleId': serializer.toJson<int>(familleId),
      'payeurPersonneId': serializer.toJson<int>(payeurPersonneId),
      'montant': serializer.toJson<int>(montant),
      'date': serializer.toJson<DateTime>(date),
      'transactionRef': serializer.toJson<String?>(transactionRef),
      'encaissePar': serializer.toJson<int>(encaissePar),
      'statut': serializer.toJson<StatutEcriture>(statut),
      'remplaceId': serializer.toJson<int?>(remplaceId),
    };
  }

  VersementRow copyWith({
    int? id,
    int? familleId,
    int? payeurPersonneId,
    int? montant,
    DateTime? date,
    Value<String?> transactionRef = const Value.absent(),
    int? encaissePar,
    StatutEcriture? statut,
    Value<int?> remplaceId = const Value.absent(),
  }) => VersementRow(
    id: id ?? this.id,
    familleId: familleId ?? this.familleId,
    payeurPersonneId: payeurPersonneId ?? this.payeurPersonneId,
    montant: montant ?? this.montant,
    date: date ?? this.date,
    transactionRef: transactionRef.present
        ? transactionRef.value
        : this.transactionRef,
    encaissePar: encaissePar ?? this.encaissePar,
    statut: statut ?? this.statut,
    remplaceId: remplaceId.present ? remplaceId.value : this.remplaceId,
  );
  VersementRow copyWithCompanion(VersementsCompanion data) {
    return VersementRow(
      id: data.id.present ? data.id.value : this.id,
      familleId: data.familleId.present ? data.familleId.value : this.familleId,
      payeurPersonneId: data.payeurPersonneId.present
          ? data.payeurPersonneId.value
          : this.payeurPersonneId,
      montant: data.montant.present ? data.montant.value : this.montant,
      date: data.date.present ? data.date.value : this.date,
      transactionRef: data.transactionRef.present
          ? data.transactionRef.value
          : this.transactionRef,
      encaissePar: data.encaissePar.present
          ? data.encaissePar.value
          : this.encaissePar,
      statut: data.statut.present ? data.statut.value : this.statut,
      remplaceId: data.remplaceId.present
          ? data.remplaceId.value
          : this.remplaceId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('VersementRow(')
          ..write('id: $id, ')
          ..write('familleId: $familleId, ')
          ..write('payeurPersonneId: $payeurPersonneId, ')
          ..write('montant: $montant, ')
          ..write('date: $date, ')
          ..write('transactionRef: $transactionRef, ')
          ..write('encaissePar: $encaissePar, ')
          ..write('statut: $statut, ')
          ..write('remplaceId: $remplaceId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    familleId,
    payeurPersonneId,
    montant,
    date,
    transactionRef,
    encaissePar,
    statut,
    remplaceId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VersementRow &&
          other.id == this.id &&
          other.familleId == this.familleId &&
          other.payeurPersonneId == this.payeurPersonneId &&
          other.montant == this.montant &&
          other.date == this.date &&
          other.transactionRef == this.transactionRef &&
          other.encaissePar == this.encaissePar &&
          other.statut == this.statut &&
          other.remplaceId == this.remplaceId);
}

class VersementsCompanion extends UpdateCompanion<VersementRow> {
  final Value<int> id;
  final Value<int> familleId;
  final Value<int> payeurPersonneId;
  final Value<int> montant;
  final Value<DateTime> date;
  final Value<String?> transactionRef;
  final Value<int> encaissePar;
  final Value<StatutEcriture> statut;
  final Value<int?> remplaceId;
  const VersementsCompanion({
    this.id = const Value.absent(),
    this.familleId = const Value.absent(),
    this.payeurPersonneId = const Value.absent(),
    this.montant = const Value.absent(),
    this.date = const Value.absent(),
    this.transactionRef = const Value.absent(),
    this.encaissePar = const Value.absent(),
    this.statut = const Value.absent(),
    this.remplaceId = const Value.absent(),
  });
  VersementsCompanion.insert({
    this.id = const Value.absent(),
    required int familleId,
    required int payeurPersonneId,
    required int montant,
    required DateTime date,
    this.transactionRef = const Value.absent(),
    required int encaissePar,
    required StatutEcriture statut,
    this.remplaceId = const Value.absent(),
  }) : familleId = Value(familleId),
       payeurPersonneId = Value(payeurPersonneId),
       montant = Value(montant),
       date = Value(date),
       encaissePar = Value(encaissePar),
       statut = Value(statut);
  static Insertable<VersementRow> custom({
    Expression<int>? id,
    Expression<int>? familleId,
    Expression<int>? payeurPersonneId,
    Expression<int>? montant,
    Expression<DateTime>? date,
    Expression<String>? transactionRef,
    Expression<int>? encaissePar,
    Expression<String>? statut,
    Expression<int>? remplaceId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (familleId != null) 'famille_id': familleId,
      if (payeurPersonneId != null) 'payeur_personne_id': payeurPersonneId,
      if (montant != null) 'montant': montant,
      if (date != null) 'date': date,
      if (transactionRef != null) 'transaction_ref': transactionRef,
      if (encaissePar != null) 'encaisse_par': encaissePar,
      if (statut != null) 'statut': statut,
      if (remplaceId != null) 'remplace_id': remplaceId,
    });
  }

  VersementsCompanion copyWith({
    Value<int>? id,
    Value<int>? familleId,
    Value<int>? payeurPersonneId,
    Value<int>? montant,
    Value<DateTime>? date,
    Value<String?>? transactionRef,
    Value<int>? encaissePar,
    Value<StatutEcriture>? statut,
    Value<int?>? remplaceId,
  }) {
    return VersementsCompanion(
      id: id ?? this.id,
      familleId: familleId ?? this.familleId,
      payeurPersonneId: payeurPersonneId ?? this.payeurPersonneId,
      montant: montant ?? this.montant,
      date: date ?? this.date,
      transactionRef: transactionRef ?? this.transactionRef,
      encaissePar: encaissePar ?? this.encaissePar,
      statut: statut ?? this.statut,
      remplaceId: remplaceId ?? this.remplaceId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (familleId.present) {
      map['famille_id'] = Variable<int>(familleId.value);
    }
    if (payeurPersonneId.present) {
      map['payeur_personne_id'] = Variable<int>(payeurPersonneId.value);
    }
    if (montant.present) {
      map['montant'] = Variable<int>(montant.value);
    }
    if (date.present) {
      map['date'] = Variable<DateTime>(date.value);
    }
    if (transactionRef.present) {
      map['transaction_ref'] = Variable<String>(transactionRef.value);
    }
    if (encaissePar.present) {
      map['encaisse_par'] = Variable<int>(encaissePar.value);
    }
    if (statut.present) {
      map['statut'] = Variable<String>(
        $VersementsTable.$converterstatut.toSql(statut.value),
      );
    }
    if (remplaceId.present) {
      map['remplace_id'] = Variable<int>(remplaceId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VersementsCompanion(')
          ..write('id: $id, ')
          ..write('familleId: $familleId, ')
          ..write('payeurPersonneId: $payeurPersonneId, ')
          ..write('montant: $montant, ')
          ..write('date: $date, ')
          ..write('transactionRef: $transactionRef, ')
          ..write('encaissePar: $encaissePar, ')
          ..write('statut: $statut, ')
          ..write('remplaceId: $remplaceId')
          ..write(')'))
        .toString();
  }
}

class $DecaissementBeneficiairesTable extends DecaissementBeneficiaires
    with
        TableInfo<
          $DecaissementBeneficiairesTable,
          DecaissementBeneficiaireRow
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DecaissementBeneficiairesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _decaissementIdMeta = const VerificationMeta(
    'decaissementId',
  );
  @override
  late final GeneratedColumn<int> decaissementId = GeneratedColumn<int>(
    'decaissement_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES decaissements (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _personneIdMeta = const VerificationMeta(
    'personneId',
  );
  @override
  late final GeneratedColumn<int> personneId = GeneratedColumn<int>(
    'personne_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES personnes (id) ON DELETE RESTRICT',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [decaissementId, personneId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'decaissement_beneficiaires';
  @override
  VerificationContext validateIntegrity(
    Insertable<DecaissementBeneficiaireRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('decaissement_id')) {
      context.handle(
        _decaissementIdMeta,
        decaissementId.isAcceptableOrUnknown(
          data['decaissement_id']!,
          _decaissementIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_decaissementIdMeta);
    }
    if (data.containsKey('personne_id')) {
      context.handle(
        _personneIdMeta,
        personneId.isAcceptableOrUnknown(data['personne_id']!, _personneIdMeta),
      );
    } else if (isInserting) {
      context.missing(_personneIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {decaissementId, personneId};
  @override
  DecaissementBeneficiaireRow map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DecaissementBeneficiaireRow(
      decaissementId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}decaissement_id'],
      )!,
      personneId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}personne_id'],
      )!,
    );
  }

  @override
  $DecaissementBeneficiairesTable createAlias(String alias) {
    return $DecaissementBeneficiairesTable(attachedDatabase, alias);
  }
}

class DecaissementBeneficiaireRow extends DataClass
    implements Insertable<DecaissementBeneficiaireRow> {
  final int decaissementId;
  final int personneId;
  const DecaissementBeneficiaireRow({
    required this.decaissementId,
    required this.personneId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['decaissement_id'] = Variable<int>(decaissementId);
    map['personne_id'] = Variable<int>(personneId);
    return map;
  }

  DecaissementBeneficiairesCompanion toCompanion(bool nullToAbsent) {
    return DecaissementBeneficiairesCompanion(
      decaissementId: Value(decaissementId),
      personneId: Value(personneId),
    );
  }

  factory DecaissementBeneficiaireRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DecaissementBeneficiaireRow(
      decaissementId: serializer.fromJson<int>(json['decaissementId']),
      personneId: serializer.fromJson<int>(json['personneId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'decaissementId': serializer.toJson<int>(decaissementId),
      'personneId': serializer.toJson<int>(personneId),
    };
  }

  DecaissementBeneficiaireRow copyWith({
    int? decaissementId,
    int? personneId,
  }) => DecaissementBeneficiaireRow(
    decaissementId: decaissementId ?? this.decaissementId,
    personneId: personneId ?? this.personneId,
  );
  DecaissementBeneficiaireRow copyWithCompanion(
    DecaissementBeneficiairesCompanion data,
  ) {
    return DecaissementBeneficiaireRow(
      decaissementId: data.decaissementId.present
          ? data.decaissementId.value
          : this.decaissementId,
      personneId: data.personneId.present
          ? data.personneId.value
          : this.personneId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DecaissementBeneficiaireRow(')
          ..write('decaissementId: $decaissementId, ')
          ..write('personneId: $personneId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(decaissementId, personneId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DecaissementBeneficiaireRow &&
          other.decaissementId == this.decaissementId &&
          other.personneId == this.personneId);
}

class DecaissementBeneficiairesCompanion
    extends UpdateCompanion<DecaissementBeneficiaireRow> {
  final Value<int> decaissementId;
  final Value<int> personneId;
  final Value<int> rowid;
  const DecaissementBeneficiairesCompanion({
    this.decaissementId = const Value.absent(),
    this.personneId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DecaissementBeneficiairesCompanion.insert({
    required int decaissementId,
    required int personneId,
    this.rowid = const Value.absent(),
  }) : decaissementId = Value(decaissementId),
       personneId = Value(personneId);
  static Insertable<DecaissementBeneficiaireRow> custom({
    Expression<int>? decaissementId,
    Expression<int>? personneId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (decaissementId != null) 'decaissement_id': decaissementId,
      if (personneId != null) 'personne_id': personneId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DecaissementBeneficiairesCompanion copyWith({
    Value<int>? decaissementId,
    Value<int>? personneId,
    Value<int>? rowid,
  }) {
    return DecaissementBeneficiairesCompanion(
      decaissementId: decaissementId ?? this.decaissementId,
      personneId: personneId ?? this.personneId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (decaissementId.present) {
      map['decaissement_id'] = Variable<int>(decaissementId.value);
    }
    if (personneId.present) {
      map['personne_id'] = Variable<int>(personneId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DecaissementBeneficiairesCompanion(')
          ..write('decaissementId: $decaissementId, ')
          ..write('personneId: $personneId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ImputationsTable extends Imputations
    with TableInfo<$ImputationsTable, ImputationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ImputationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _versementIdMeta = const VerificationMeta(
    'versementId',
  );
  @override
  late final GeneratedColumn<int> versementId = GeneratedColumn<int>(
    'versement_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES versements (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _obligationIdMeta = const VerificationMeta(
    'obligationId',
  );
  @override
  late final GeneratedColumn<int> obligationId = GeneratedColumn<int>(
    'obligation_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES obligation_mensuelles (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _montantMeta = const VerificationMeta(
    'montant',
  );
  @override
  late final GeneratedColumn<int> montant = GeneratedColumn<int>(
    'montant',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _seqFifoMeta = const VerificationMeta(
    'seqFifo',
  );
  @override
  late final GeneratedColumn<int> seqFifo = GeneratedColumn<int>(
    'seq_fifo',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<DateTime> date = GeneratedColumn<DateTime>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<StatutImputation, String> statut =
      GeneratedColumn<String>(
        'statut',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<StatutImputation>($ImputationsTable.$converterstatut);
  @override
  List<GeneratedColumn> get $columns => [
    id,
    versementId,
    obligationId,
    montant,
    seqFifo,
    date,
    statut,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'imputations';
  @override
  VerificationContext validateIntegrity(
    Insertable<ImputationRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('versement_id')) {
      context.handle(
        _versementIdMeta,
        versementId.isAcceptableOrUnknown(
          data['versement_id']!,
          _versementIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_versementIdMeta);
    }
    if (data.containsKey('obligation_id')) {
      context.handle(
        _obligationIdMeta,
        obligationId.isAcceptableOrUnknown(
          data['obligation_id']!,
          _obligationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_obligationIdMeta);
    }
    if (data.containsKey('montant')) {
      context.handle(
        _montantMeta,
        montant.isAcceptableOrUnknown(data['montant']!, _montantMeta),
      );
    } else if (isInserting) {
      context.missing(_montantMeta);
    }
    if (data.containsKey('seq_fifo')) {
      context.handle(
        _seqFifoMeta,
        seqFifo.isAcceptableOrUnknown(data['seq_fifo']!, _seqFifoMeta),
      );
    } else if (isInserting) {
      context.missing(_seqFifoMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ImputationRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ImputationRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      versementId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}versement_id'],
      )!,
      obligationId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}obligation_id'],
      )!,
      montant: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}montant'],
      )!,
      seqFifo: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq_fifo'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date'],
      )!,
      statut: $ImputationsTable.$converterstatut.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}statut'],
        )!,
      ),
    );
  }

  @override
  $ImputationsTable createAlias(String alias) {
    return $ImputationsTable(attachedDatabase, alias);
  }

  static TypeConverter<StatutImputation, String> $converterstatut =
      const StatutImputationConverter();
}

class ImputationRow extends DataClass implements Insertable<ImputationRow> {
  final int id;
  final int versementId;
  final int obligationId;
  final int montant;
  final int seqFifo;
  final DateTime date;
  final StatutImputation statut;
  const ImputationRow({
    required this.id,
    required this.versementId,
    required this.obligationId,
    required this.montant,
    required this.seqFifo,
    required this.date,
    required this.statut,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['versement_id'] = Variable<int>(versementId);
    map['obligation_id'] = Variable<int>(obligationId);
    map['montant'] = Variable<int>(montant);
    map['seq_fifo'] = Variable<int>(seqFifo);
    map['date'] = Variable<DateTime>(date);
    {
      map['statut'] = Variable<String>(
        $ImputationsTable.$converterstatut.toSql(statut),
      );
    }
    return map;
  }

  ImputationsCompanion toCompanion(bool nullToAbsent) {
    return ImputationsCompanion(
      id: Value(id),
      versementId: Value(versementId),
      obligationId: Value(obligationId),
      montant: Value(montant),
      seqFifo: Value(seqFifo),
      date: Value(date),
      statut: Value(statut),
    );
  }

  factory ImputationRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ImputationRow(
      id: serializer.fromJson<int>(json['id']),
      versementId: serializer.fromJson<int>(json['versementId']),
      obligationId: serializer.fromJson<int>(json['obligationId']),
      montant: serializer.fromJson<int>(json['montant']),
      seqFifo: serializer.fromJson<int>(json['seqFifo']),
      date: serializer.fromJson<DateTime>(json['date']),
      statut: serializer.fromJson<StatutImputation>(json['statut']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'versementId': serializer.toJson<int>(versementId),
      'obligationId': serializer.toJson<int>(obligationId),
      'montant': serializer.toJson<int>(montant),
      'seqFifo': serializer.toJson<int>(seqFifo),
      'date': serializer.toJson<DateTime>(date),
      'statut': serializer.toJson<StatutImputation>(statut),
    };
  }

  ImputationRow copyWith({
    int? id,
    int? versementId,
    int? obligationId,
    int? montant,
    int? seqFifo,
    DateTime? date,
    StatutImputation? statut,
  }) => ImputationRow(
    id: id ?? this.id,
    versementId: versementId ?? this.versementId,
    obligationId: obligationId ?? this.obligationId,
    montant: montant ?? this.montant,
    seqFifo: seqFifo ?? this.seqFifo,
    date: date ?? this.date,
    statut: statut ?? this.statut,
  );
  ImputationRow copyWithCompanion(ImputationsCompanion data) {
    return ImputationRow(
      id: data.id.present ? data.id.value : this.id,
      versementId: data.versementId.present
          ? data.versementId.value
          : this.versementId,
      obligationId: data.obligationId.present
          ? data.obligationId.value
          : this.obligationId,
      montant: data.montant.present ? data.montant.value : this.montant,
      seqFifo: data.seqFifo.present ? data.seqFifo.value : this.seqFifo,
      date: data.date.present ? data.date.value : this.date,
      statut: data.statut.present ? data.statut.value : this.statut,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ImputationRow(')
          ..write('id: $id, ')
          ..write('versementId: $versementId, ')
          ..write('obligationId: $obligationId, ')
          ..write('montant: $montant, ')
          ..write('seqFifo: $seqFifo, ')
          ..write('date: $date, ')
          ..write('statut: $statut')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    versementId,
    obligationId,
    montant,
    seqFifo,
    date,
    statut,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ImputationRow &&
          other.id == this.id &&
          other.versementId == this.versementId &&
          other.obligationId == this.obligationId &&
          other.montant == this.montant &&
          other.seqFifo == this.seqFifo &&
          other.date == this.date &&
          other.statut == this.statut);
}

class ImputationsCompanion extends UpdateCompanion<ImputationRow> {
  final Value<int> id;
  final Value<int> versementId;
  final Value<int> obligationId;
  final Value<int> montant;
  final Value<int> seqFifo;
  final Value<DateTime> date;
  final Value<StatutImputation> statut;
  const ImputationsCompanion({
    this.id = const Value.absent(),
    this.versementId = const Value.absent(),
    this.obligationId = const Value.absent(),
    this.montant = const Value.absent(),
    this.seqFifo = const Value.absent(),
    this.date = const Value.absent(),
    this.statut = const Value.absent(),
  });
  ImputationsCompanion.insert({
    this.id = const Value.absent(),
    required int versementId,
    required int obligationId,
    required int montant,
    required int seqFifo,
    required DateTime date,
    required StatutImputation statut,
  }) : versementId = Value(versementId),
       obligationId = Value(obligationId),
       montant = Value(montant),
       seqFifo = Value(seqFifo),
       date = Value(date),
       statut = Value(statut);
  static Insertable<ImputationRow> custom({
    Expression<int>? id,
    Expression<int>? versementId,
    Expression<int>? obligationId,
    Expression<int>? montant,
    Expression<int>? seqFifo,
    Expression<DateTime>? date,
    Expression<String>? statut,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (versementId != null) 'versement_id': versementId,
      if (obligationId != null) 'obligation_id': obligationId,
      if (montant != null) 'montant': montant,
      if (seqFifo != null) 'seq_fifo': seqFifo,
      if (date != null) 'date': date,
      if (statut != null) 'statut': statut,
    });
  }

  ImputationsCompanion copyWith({
    Value<int>? id,
    Value<int>? versementId,
    Value<int>? obligationId,
    Value<int>? montant,
    Value<int>? seqFifo,
    Value<DateTime>? date,
    Value<StatutImputation>? statut,
  }) {
    return ImputationsCompanion(
      id: id ?? this.id,
      versementId: versementId ?? this.versementId,
      obligationId: obligationId ?? this.obligationId,
      montant: montant ?? this.montant,
      seqFifo: seqFifo ?? this.seqFifo,
      date: date ?? this.date,
      statut: statut ?? this.statut,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (versementId.present) {
      map['versement_id'] = Variable<int>(versementId.value);
    }
    if (obligationId.present) {
      map['obligation_id'] = Variable<int>(obligationId.value);
    }
    if (montant.present) {
      map['montant'] = Variable<int>(montant.value);
    }
    if (seqFifo.present) {
      map['seq_fifo'] = Variable<int>(seqFifo.value);
    }
    if (date.present) {
      map['date'] = Variable<DateTime>(date.value);
    }
    if (statut.present) {
      map['statut'] = Variable<String>(
        $ImputationsTable.$converterstatut.toSql(statut.value),
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ImputationsCompanion(')
          ..write('id: $id, ')
          ..write('versementId: $versementId, ')
          ..write('obligationId: $obligationId, ')
          ..write('montant: $montant, ')
          ..write('seqFifo: $seqFifo, ')
          ..write('date: $date, ')
          ..write('statut: $statut')
          ..write(')'))
        .toString();
  }
}

class $JournalAuditsTable extends JournalAudits
    with TableInfo<$JournalAuditsTable, JournalAuditRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $JournalAuditsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _objetMeta = const VerificationMeta('objet');
  @override
  late final GeneratedColumn<String> objet = GeneratedColumn<String>(
    'objet',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _objetIdMeta = const VerificationMeta(
    'objetId',
  );
  @override
  late final GeneratedColumn<int> objetId = GeneratedColumn<int>(
    'objet_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationMeta = const VerificationMeta(
    'operation',
  );
  @override
  late final GeneratedColumn<String> operation = GeneratedColumn<String>(
    'operation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _champMeta = const VerificationMeta('champ');
  @override
  late final GeneratedColumn<String> champ = GeneratedColumn<String>(
    'champ',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _valeurAvantMeta = const VerificationMeta(
    'valeurAvant',
  );
  @override
  late final GeneratedColumn<String> valeurAvant = GeneratedColumn<String>(
    'valeur_avant',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _valeurApresMeta = const VerificationMeta(
    'valeurApres',
  );
  @override
  late final GeneratedColumn<String> valeurApres = GeneratedColumn<String>(
    'valeur_apres',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _auteurMeta = const VerificationMeta('auteur');
  @override
  late final GeneratedColumn<int> auteur = GeneratedColumn<int>(
    'auteur',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<DateTime> date = GeneratedColumn<DateTime>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _motifMeta = const VerificationMeta('motif');
  @override
  late final GeneratedColumn<String> motif = GeneratedColumn<String>(
    'motif',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    objet,
    objetId,
    operation,
    champ,
    valeurAvant,
    valeurApres,
    auteur,
    date,
    motif,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'journal_audits';
  @override
  VerificationContext validateIntegrity(
    Insertable<JournalAuditRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('objet')) {
      context.handle(
        _objetMeta,
        objet.isAcceptableOrUnknown(data['objet']!, _objetMeta),
      );
    } else if (isInserting) {
      context.missing(_objetMeta);
    }
    if (data.containsKey('objet_id')) {
      context.handle(
        _objetIdMeta,
        objetId.isAcceptableOrUnknown(data['objet_id']!, _objetIdMeta),
      );
    } else if (isInserting) {
      context.missing(_objetIdMeta);
    }
    if (data.containsKey('operation')) {
      context.handle(
        _operationMeta,
        operation.isAcceptableOrUnknown(data['operation']!, _operationMeta),
      );
    } else if (isInserting) {
      context.missing(_operationMeta);
    }
    if (data.containsKey('champ')) {
      context.handle(
        _champMeta,
        champ.isAcceptableOrUnknown(data['champ']!, _champMeta),
      );
    }
    if (data.containsKey('valeur_avant')) {
      context.handle(
        _valeurAvantMeta,
        valeurAvant.isAcceptableOrUnknown(
          data['valeur_avant']!,
          _valeurAvantMeta,
        ),
      );
    }
    if (data.containsKey('valeur_apres')) {
      context.handle(
        _valeurApresMeta,
        valeurApres.isAcceptableOrUnknown(
          data['valeur_apres']!,
          _valeurApresMeta,
        ),
      );
    }
    if (data.containsKey('auteur')) {
      context.handle(
        _auteurMeta,
        auteur.isAcceptableOrUnknown(data['auteur']!, _auteurMeta),
      );
    } else if (isInserting) {
      context.missing(_auteurMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('motif')) {
      context.handle(
        _motifMeta,
        motif.isAcceptableOrUnknown(data['motif']!, _motifMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  JournalAuditRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return JournalAuditRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      objet: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}objet'],
      )!,
      objetId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}objet_id'],
      )!,
      operation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation'],
      )!,
      champ: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}champ'],
      ),
      valeurAvant: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}valeur_avant'],
      ),
      valeurApres: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}valeur_apres'],
      ),
      auteur: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}auteur'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date'],
      )!,
      motif: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}motif'],
      ),
    );
  }

  @override
  $JournalAuditsTable createAlias(String alias) {
    return $JournalAuditsTable(attachedDatabase, alias);
  }
}

class JournalAuditRow extends DataClass implements Insertable<JournalAuditRow> {
  final int id;
  final String objet;
  final int objetId;
  final String operation;
  final String? champ;
  final String? valeurAvant;
  final String? valeurApres;
  final int auteur;
  final DateTime date;
  final String? motif;
  const JournalAuditRow({
    required this.id,
    required this.objet,
    required this.objetId,
    required this.operation,
    this.champ,
    this.valeurAvant,
    this.valeurApres,
    required this.auteur,
    required this.date,
    this.motif,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['objet'] = Variable<String>(objet);
    map['objet_id'] = Variable<int>(objetId);
    map['operation'] = Variable<String>(operation);
    if (!nullToAbsent || champ != null) {
      map['champ'] = Variable<String>(champ);
    }
    if (!nullToAbsent || valeurAvant != null) {
      map['valeur_avant'] = Variable<String>(valeurAvant);
    }
    if (!nullToAbsent || valeurApres != null) {
      map['valeur_apres'] = Variable<String>(valeurApres);
    }
    map['auteur'] = Variable<int>(auteur);
    map['date'] = Variable<DateTime>(date);
    if (!nullToAbsent || motif != null) {
      map['motif'] = Variable<String>(motif);
    }
    return map;
  }

  JournalAuditsCompanion toCompanion(bool nullToAbsent) {
    return JournalAuditsCompanion(
      id: Value(id),
      objet: Value(objet),
      objetId: Value(objetId),
      operation: Value(operation),
      champ: champ == null && nullToAbsent
          ? const Value.absent()
          : Value(champ),
      valeurAvant: valeurAvant == null && nullToAbsent
          ? const Value.absent()
          : Value(valeurAvant),
      valeurApres: valeurApres == null && nullToAbsent
          ? const Value.absent()
          : Value(valeurApres),
      auteur: Value(auteur),
      date: Value(date),
      motif: motif == null && nullToAbsent
          ? const Value.absent()
          : Value(motif),
    );
  }

  factory JournalAuditRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return JournalAuditRow(
      id: serializer.fromJson<int>(json['id']),
      objet: serializer.fromJson<String>(json['objet']),
      objetId: serializer.fromJson<int>(json['objetId']),
      operation: serializer.fromJson<String>(json['operation']),
      champ: serializer.fromJson<String?>(json['champ']),
      valeurAvant: serializer.fromJson<String?>(json['valeurAvant']),
      valeurApres: serializer.fromJson<String?>(json['valeurApres']),
      auteur: serializer.fromJson<int>(json['auteur']),
      date: serializer.fromJson<DateTime>(json['date']),
      motif: serializer.fromJson<String?>(json['motif']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'objet': serializer.toJson<String>(objet),
      'objetId': serializer.toJson<int>(objetId),
      'operation': serializer.toJson<String>(operation),
      'champ': serializer.toJson<String?>(champ),
      'valeurAvant': serializer.toJson<String?>(valeurAvant),
      'valeurApres': serializer.toJson<String?>(valeurApres),
      'auteur': serializer.toJson<int>(auteur),
      'date': serializer.toJson<DateTime>(date),
      'motif': serializer.toJson<String?>(motif),
    };
  }

  JournalAuditRow copyWith({
    int? id,
    String? objet,
    int? objetId,
    String? operation,
    Value<String?> champ = const Value.absent(),
    Value<String?> valeurAvant = const Value.absent(),
    Value<String?> valeurApres = const Value.absent(),
    int? auteur,
    DateTime? date,
    Value<String?> motif = const Value.absent(),
  }) => JournalAuditRow(
    id: id ?? this.id,
    objet: objet ?? this.objet,
    objetId: objetId ?? this.objetId,
    operation: operation ?? this.operation,
    champ: champ.present ? champ.value : this.champ,
    valeurAvant: valeurAvant.present ? valeurAvant.value : this.valeurAvant,
    valeurApres: valeurApres.present ? valeurApres.value : this.valeurApres,
    auteur: auteur ?? this.auteur,
    date: date ?? this.date,
    motif: motif.present ? motif.value : this.motif,
  );
  JournalAuditRow copyWithCompanion(JournalAuditsCompanion data) {
    return JournalAuditRow(
      id: data.id.present ? data.id.value : this.id,
      objet: data.objet.present ? data.objet.value : this.objet,
      objetId: data.objetId.present ? data.objetId.value : this.objetId,
      operation: data.operation.present ? data.operation.value : this.operation,
      champ: data.champ.present ? data.champ.value : this.champ,
      valeurAvant: data.valeurAvant.present
          ? data.valeurAvant.value
          : this.valeurAvant,
      valeurApres: data.valeurApres.present
          ? data.valeurApres.value
          : this.valeurApres,
      auteur: data.auteur.present ? data.auteur.value : this.auteur,
      date: data.date.present ? data.date.value : this.date,
      motif: data.motif.present ? data.motif.value : this.motif,
    );
  }

  @override
  String toString() {
    return (StringBuffer('JournalAuditRow(')
          ..write('id: $id, ')
          ..write('objet: $objet, ')
          ..write('objetId: $objetId, ')
          ..write('operation: $operation, ')
          ..write('champ: $champ, ')
          ..write('valeurAvant: $valeurAvant, ')
          ..write('valeurApres: $valeurApres, ')
          ..write('auteur: $auteur, ')
          ..write('date: $date, ')
          ..write('motif: $motif')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    objet,
    objetId,
    operation,
    champ,
    valeurAvant,
    valeurApres,
    auteur,
    date,
    motif,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JournalAuditRow &&
          other.id == this.id &&
          other.objet == this.objet &&
          other.objetId == this.objetId &&
          other.operation == this.operation &&
          other.champ == this.champ &&
          other.valeurAvant == this.valeurAvant &&
          other.valeurApres == this.valeurApres &&
          other.auteur == this.auteur &&
          other.date == this.date &&
          other.motif == this.motif);
}

class JournalAuditsCompanion extends UpdateCompanion<JournalAuditRow> {
  final Value<int> id;
  final Value<String> objet;
  final Value<int> objetId;
  final Value<String> operation;
  final Value<String?> champ;
  final Value<String?> valeurAvant;
  final Value<String?> valeurApres;
  final Value<int> auteur;
  final Value<DateTime> date;
  final Value<String?> motif;
  const JournalAuditsCompanion({
    this.id = const Value.absent(),
    this.objet = const Value.absent(),
    this.objetId = const Value.absent(),
    this.operation = const Value.absent(),
    this.champ = const Value.absent(),
    this.valeurAvant = const Value.absent(),
    this.valeurApres = const Value.absent(),
    this.auteur = const Value.absent(),
    this.date = const Value.absent(),
    this.motif = const Value.absent(),
  });
  JournalAuditsCompanion.insert({
    this.id = const Value.absent(),
    required String objet,
    required int objetId,
    required String operation,
    this.champ = const Value.absent(),
    this.valeurAvant = const Value.absent(),
    this.valeurApres = const Value.absent(),
    required int auteur,
    required DateTime date,
    this.motif = const Value.absent(),
  }) : objet = Value(objet),
       objetId = Value(objetId),
       operation = Value(operation),
       auteur = Value(auteur),
       date = Value(date);
  static Insertable<JournalAuditRow> custom({
    Expression<int>? id,
    Expression<String>? objet,
    Expression<int>? objetId,
    Expression<String>? operation,
    Expression<String>? champ,
    Expression<String>? valeurAvant,
    Expression<String>? valeurApres,
    Expression<int>? auteur,
    Expression<DateTime>? date,
    Expression<String>? motif,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (objet != null) 'objet': objet,
      if (objetId != null) 'objet_id': objetId,
      if (operation != null) 'operation': operation,
      if (champ != null) 'champ': champ,
      if (valeurAvant != null) 'valeur_avant': valeurAvant,
      if (valeurApres != null) 'valeur_apres': valeurApres,
      if (auteur != null) 'auteur': auteur,
      if (date != null) 'date': date,
      if (motif != null) 'motif': motif,
    });
  }

  JournalAuditsCompanion copyWith({
    Value<int>? id,
    Value<String>? objet,
    Value<int>? objetId,
    Value<String>? operation,
    Value<String?>? champ,
    Value<String?>? valeurAvant,
    Value<String?>? valeurApres,
    Value<int>? auteur,
    Value<DateTime>? date,
    Value<String?>? motif,
  }) {
    return JournalAuditsCompanion(
      id: id ?? this.id,
      objet: objet ?? this.objet,
      objetId: objetId ?? this.objetId,
      operation: operation ?? this.operation,
      champ: champ ?? this.champ,
      valeurAvant: valeurAvant ?? this.valeurAvant,
      valeurApres: valeurApres ?? this.valeurApres,
      auteur: auteur ?? this.auteur,
      date: date ?? this.date,
      motif: motif ?? this.motif,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (objet.present) {
      map['objet'] = Variable<String>(objet.value);
    }
    if (objetId.present) {
      map['objet_id'] = Variable<int>(objetId.value);
    }
    if (operation.present) {
      map['operation'] = Variable<String>(operation.value);
    }
    if (champ.present) {
      map['champ'] = Variable<String>(champ.value);
    }
    if (valeurAvant.present) {
      map['valeur_avant'] = Variable<String>(valeurAvant.value);
    }
    if (valeurApres.present) {
      map['valeur_apres'] = Variable<String>(valeurApres.value);
    }
    if (auteur.present) {
      map['auteur'] = Variable<int>(auteur.value);
    }
    if (date.present) {
      map['date'] = Variable<DateTime>(date.value);
    }
    if (motif.present) {
      map['motif'] = Variable<String>(motif.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('JournalAuditsCompanion(')
          ..write('id: $id, ')
          ..write('objet: $objet, ')
          ..write('objetId: $objetId, ')
          ..write('operation: $operation, ')
          ..write('champ: $champ, ')
          ..write('valeurAvant: $valeurAvant, ')
          ..write('valeurApres: $valeurApres, ')
          ..write('auteur: $auteur, ')
          ..write('date: $date, ')
          ..write('motif: $motif')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $SessionsTable sessions = $SessionsTable(this);
  late final $BaremesTable baremes = $BaremesTable(this);
  late final $SessionMoisTable sessionMois = $SessionMoisTable(this);
  late final $PersonnesTable personnes = $PersonnesTable(this);
  late final $FamillesTable familles = $FamillesTable(this);
  late final $AdhesionFamillesTable adhesionFamilles = $AdhesionFamillesTable(
    this,
  );
  late final $AdhesionCotisationsTable adhesionCotisations =
      $AdhesionCotisationsTable(this);
  late final $ObligationMensuellesTable obligationMensuelles =
      $ObligationMensuellesTable(this);
  late final $ObligationLignesTable obligationLignes = $ObligationLignesTable(
    this,
  );
  late final $UtilisateursTable utilisateurs = $UtilisateursTable(this);
  late final $DecaissementsTable decaissements = $DecaissementsTable(this);
  late final $AjustementsObligationsTable ajustementsObligations =
      $AjustementsObligationsTable(this);
  late final $VersementsTable versements = $VersementsTable(this);
  late final $DecaissementBeneficiairesTable decaissementBeneficiaires =
      $DecaissementBeneficiairesTable(this);
  late final $ImputationsTable imputations = $ImputationsTable(this);
  late final $JournalAuditsTable journalAudits = $JournalAuditsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    sessions,
    baremes,
    sessionMois,
    personnes,
    familles,
    adhesionFamilles,
    adhesionCotisations,
    obligationMensuelles,
    obligationLignes,
    utilisateurs,
    decaissements,
    ajustementsObligations,
    versements,
    decaissementBeneficiaires,
    imputations,
    journalAudits,
  ];
}

typedef $$SessionsTableCreateCompanionBuilder =
    SessionsCompanion Function({
      Value<int> id,
      required String libelle,
      required DateTime dateDebut,
      required DateTime dateFin,
      required int nbMois,
      required StatutSession statut,
    });
typedef $$SessionsTableUpdateCompanionBuilder =
    SessionsCompanion Function({
      Value<int> id,
      Value<String> libelle,
      Value<DateTime> dateDebut,
      Value<DateTime> dateFin,
      Value<int> nbMois,
      Value<StatutSession> statut,
    });

final class $$SessionsTableReferences
    extends BaseReferences<_$AppDatabase, $SessionsTable, SessionRow> {
  $$SessionsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$BaremesTable, List<BaremeRow>> _baremesRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.baremes,
    aliasName: $_aliasNameGenerator(db.sessions.id, db.baremes.sessionId),
  );

  $$BaremesTableProcessedTableManager get baremesRefs {
    final manager = $$BaremesTableTableManager(
      $_db,
      $_db.baremes,
    ).filter((f) => f.sessionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_baremesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SessionMoisTable, List<SessionMoisRow>>
  _sessionMoisRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.sessionMois,
    aliasName: $_aliasNameGenerator(db.sessions.id, db.sessionMois.sessionId),
  );

  $$SessionMoisTableProcessedTableManager get sessionMoisRefs {
    final manager = $$SessionMoisTableTableManager(
      $_db,
      $_db.sessionMois,
    ).filter((f) => f.sessionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_sessionMoisRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $AdhesionCotisationsTable,
    List<AdhesionCotisationRow>
  >
  _adhesionCotisationsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.adhesionCotisations,
        aliasName: $_aliasNameGenerator(
          db.sessions.id,
          db.adhesionCotisations.sessionId,
        ),
      );

  $$AdhesionCotisationsTableProcessedTableManager get adhesionCotisationsRefs {
    final manager = $$AdhesionCotisationsTableTableManager(
      $_db,
      $_db.adhesionCotisations,
    ).filter((f) => f.sessionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _adhesionCotisationsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$DecaissementsTable, List<DecaissementRow>>
  _decaissementsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.decaissements,
    aliasName: $_aliasNameGenerator(db.sessions.id, db.decaissements.sessionId),
  );

  $$DecaissementsTableProcessedTableManager get decaissementsRefs {
    final manager = $$DecaissementsTableTableManager(
      $_db,
      $_db.decaissements,
    ).filter((f) => f.sessionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_decaissementsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SessionsTableFilterComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get libelle => $composableBuilder(
    column: $table.libelle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dateDebut => $composableBuilder(
    column: $table.dateDebut,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dateFin => $composableBuilder(
    column: $table.dateFin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get nbMois => $composableBuilder(
    column: $table.nbMois,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<StatutSession, StatutSession, String>
  get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  Expression<bool> baremesRefs(
    Expression<bool> Function($$BaremesTableFilterComposer f) f,
  ) {
    final $$BaremesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.baremes,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BaremesTableFilterComposer(
            $db: $db,
            $table: $db.baremes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> sessionMoisRefs(
    Expression<bool> Function($$SessionMoisTableFilterComposer f) f,
  ) {
    final $$SessionMoisTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sessionMois,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionMoisTableFilterComposer(
            $db: $db,
            $table: $db.sessionMois,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> adhesionCotisationsRefs(
    Expression<bool> Function($$AdhesionCotisationsTableFilterComposer f) f,
  ) {
    final $$AdhesionCotisationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.adhesionCotisations,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AdhesionCotisationsTableFilterComposer(
            $db: $db,
            $table: $db.adhesionCotisations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> decaissementsRefs(
    Expression<bool> Function($$DecaissementsTableFilterComposer f) f,
  ) {
    final $$DecaissementsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.decaissements,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecaissementsTableFilterComposer(
            $db: $db,
            $table: $db.decaissements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get libelle => $composableBuilder(
    column: $table.libelle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dateDebut => $composableBuilder(
    column: $table.dateDebut,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dateFin => $composableBuilder(
    column: $table.dateFin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nbMois => $composableBuilder(
    column: $table.nbMois,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get libelle =>
      $composableBuilder(column: $table.libelle, builder: (column) => column);

  GeneratedColumn<DateTime> get dateDebut =>
      $composableBuilder(column: $table.dateDebut, builder: (column) => column);

  GeneratedColumn<DateTime> get dateFin =>
      $composableBuilder(column: $table.dateFin, builder: (column) => column);

  GeneratedColumn<int> get nbMois =>
      $composableBuilder(column: $table.nbMois, builder: (column) => column);

  GeneratedColumnWithTypeConverter<StatutSession, String> get statut =>
      $composableBuilder(column: $table.statut, builder: (column) => column);

  Expression<T> baremesRefs<T extends Object>(
    Expression<T> Function($$BaremesTableAnnotationComposer a) f,
  ) {
    final $$BaremesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.baremes,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BaremesTableAnnotationComposer(
            $db: $db,
            $table: $db.baremes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> sessionMoisRefs<T extends Object>(
    Expression<T> Function($$SessionMoisTableAnnotationComposer a) f,
  ) {
    final $$SessionMoisTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sessionMois,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionMoisTableAnnotationComposer(
            $db: $db,
            $table: $db.sessionMois,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> adhesionCotisationsRefs<T extends Object>(
    Expression<T> Function($$AdhesionCotisationsTableAnnotationComposer a) f,
  ) {
    final $$AdhesionCotisationsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.adhesionCotisations,
          getReferencedColumn: (t) => t.sessionId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$AdhesionCotisationsTableAnnotationComposer(
                $db: $db,
                $table: $db.adhesionCotisations,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> decaissementsRefs<T extends Object>(
    Expression<T> Function($$DecaissementsTableAnnotationComposer a) f,
  ) {
    final $$DecaissementsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.decaissements,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecaissementsTableAnnotationComposer(
            $db: $db,
            $table: $db.decaissements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SessionsTable,
          SessionRow,
          $$SessionsTableFilterComposer,
          $$SessionsTableOrderingComposer,
          $$SessionsTableAnnotationComposer,
          $$SessionsTableCreateCompanionBuilder,
          $$SessionsTableUpdateCompanionBuilder,
          (SessionRow, $$SessionsTableReferences),
          SessionRow,
          PrefetchHooks Function({
            bool baremesRefs,
            bool sessionMoisRefs,
            bool adhesionCotisationsRefs,
            bool decaissementsRefs,
          })
        > {
  $$SessionsTableTableManager(_$AppDatabase db, $SessionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> libelle = const Value.absent(),
                Value<DateTime> dateDebut = const Value.absent(),
                Value<DateTime> dateFin = const Value.absent(),
                Value<int> nbMois = const Value.absent(),
                Value<StatutSession> statut = const Value.absent(),
              }) => SessionsCompanion(
                id: id,
                libelle: libelle,
                dateDebut: dateDebut,
                dateFin: dateFin,
                nbMois: nbMois,
                statut: statut,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String libelle,
                required DateTime dateDebut,
                required DateTime dateFin,
                required int nbMois,
                required StatutSession statut,
              }) => SessionsCompanion.insert(
                id: id,
                libelle: libelle,
                dateDebut: dateDebut,
                dateFin: dateFin,
                nbMois: nbMois,
                statut: statut,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SessionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                baremesRefs = false,
                sessionMoisRefs = false,
                adhesionCotisationsRefs = false,
                decaissementsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (baremesRefs) db.baremes,
                    if (sessionMoisRefs) db.sessionMois,
                    if (adhesionCotisationsRefs) db.adhesionCotisations,
                    if (decaissementsRefs) db.decaissements,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (baremesRefs)
                        await $_getPrefetchedData<
                          SessionRow,
                          $SessionsTable,
                          BaremeRow
                        >(
                          currentTable: table,
                          referencedTable: $$SessionsTableReferences
                              ._baremesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SessionsTableReferences(
                                db,
                                table,
                                p0,
                              ).baremesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.sessionId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (sessionMoisRefs)
                        await $_getPrefetchedData<
                          SessionRow,
                          $SessionsTable,
                          SessionMoisRow
                        >(
                          currentTable: table,
                          referencedTable: $$SessionsTableReferences
                              ._sessionMoisRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SessionsTableReferences(
                                db,
                                table,
                                p0,
                              ).sessionMoisRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.sessionId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (adhesionCotisationsRefs)
                        await $_getPrefetchedData<
                          SessionRow,
                          $SessionsTable,
                          AdhesionCotisationRow
                        >(
                          currentTable: table,
                          referencedTable: $$SessionsTableReferences
                              ._adhesionCotisationsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SessionsTableReferences(
                                db,
                                table,
                                p0,
                              ).adhesionCotisationsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.sessionId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (decaissementsRefs)
                        await $_getPrefetchedData<
                          SessionRow,
                          $SessionsTable,
                          DecaissementRow
                        >(
                          currentTable: table,
                          referencedTable: $$SessionsTableReferences
                              ._decaissementsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SessionsTableReferences(
                                db,
                                table,
                                p0,
                              ).decaissementsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.sessionId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$SessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SessionsTable,
      SessionRow,
      $$SessionsTableFilterComposer,
      $$SessionsTableOrderingComposer,
      $$SessionsTableAnnotationComposer,
      $$SessionsTableCreateCompanionBuilder,
      $$SessionsTableUpdateCompanionBuilder,
      (SessionRow, $$SessionsTableReferences),
      SessionRow,
      PrefetchHooks Function({
        bool baremesRefs,
        bool sessionMoisRefs,
        bool adhesionCotisationsRefs,
        bool decaissementsRefs,
      })
    >;
typedef $$BaremesTableCreateCompanionBuilder =
    BaremesCompanion Function({
      Value<int> id,
      required int sessionId,
      required int montant,
      required DateTime dateDebut,
      Value<DateTime?> dateFin,
      Value<bool> actif,
    });
typedef $$BaremesTableUpdateCompanionBuilder =
    BaremesCompanion Function({
      Value<int> id,
      Value<int> sessionId,
      Value<int> montant,
      Value<DateTime> dateDebut,
      Value<DateTime?> dateFin,
      Value<bool> actif,
    });

final class $$BaremesTableReferences
    extends BaseReferences<_$AppDatabase, $BaremesTable, BaremeRow> {
  $$BaremesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SessionsTable _sessionIdTable(_$AppDatabase db) => db.sessions
      .createAlias($_aliasNameGenerator(db.baremes.sessionId, db.sessions.id));

  $$SessionsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<int>('session_id')!;

    final manager = $$SessionsTableTableManager(
      $_db,
      $_db.sessions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<
    $ObligationMensuellesTable,
    List<ObligationMensuelleRow>
  >
  _obligationMensuellesRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.obligationMensuelles,
        aliasName: $_aliasNameGenerator(
          db.baremes.id,
          db.obligationMensuelles.baremeId,
        ),
      );

  $$ObligationMensuellesTableProcessedTableManager
  get obligationMensuellesRefs {
    final manager = $$ObligationMensuellesTableTableManager(
      $_db,
      $_db.obligationMensuelles,
    ).filter((f) => f.baremeId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _obligationMensuellesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$BaremesTableFilterComposer
    extends Composer<_$AppDatabase, $BaremesTable> {
  $$BaremesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get montant => $composableBuilder(
    column: $table.montant,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dateDebut => $composableBuilder(
    column: $table.dateDebut,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dateFin => $composableBuilder(
    column: $table.dateFin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get actif => $composableBuilder(
    column: $table.actif,
    builder: (column) => ColumnFilters(column),
  );

  $$SessionsTableFilterComposer get sessionId {
    final $$SessionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableFilterComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> obligationMensuellesRefs(
    Expression<bool> Function($$ObligationMensuellesTableFilterComposer f) f,
  ) {
    final $$ObligationMensuellesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.obligationMensuelles,
      getReferencedColumn: (t) => t.baremeId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ObligationMensuellesTableFilterComposer(
            $db: $db,
            $table: $db.obligationMensuelles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$BaremesTableOrderingComposer
    extends Composer<_$AppDatabase, $BaremesTable> {
  $$BaremesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get montant => $composableBuilder(
    column: $table.montant,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dateDebut => $composableBuilder(
    column: $table.dateDebut,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dateFin => $composableBuilder(
    column: $table.dateFin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get actif => $composableBuilder(
    column: $table.actif,
    builder: (column) => ColumnOrderings(column),
  );

  $$SessionsTableOrderingComposer get sessionId {
    final $$SessionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableOrderingComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BaremesTableAnnotationComposer
    extends Composer<_$AppDatabase, $BaremesTable> {
  $$BaremesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get montant =>
      $composableBuilder(column: $table.montant, builder: (column) => column);

  GeneratedColumn<DateTime> get dateDebut =>
      $composableBuilder(column: $table.dateDebut, builder: (column) => column);

  GeneratedColumn<DateTime> get dateFin =>
      $composableBuilder(column: $table.dateFin, builder: (column) => column);

  GeneratedColumn<bool> get actif =>
      $composableBuilder(column: $table.actif, builder: (column) => column);

  $$SessionsTableAnnotationComposer get sessionId {
    final $$SessionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableAnnotationComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> obligationMensuellesRefs<T extends Object>(
    Expression<T> Function($$ObligationMensuellesTableAnnotationComposer a) f,
  ) {
    final $$ObligationMensuellesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.obligationMensuelles,
          getReferencedColumn: (t) => t.baremeId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ObligationMensuellesTableAnnotationComposer(
                $db: $db,
                $table: $db.obligationMensuelles,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$BaremesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BaremesTable,
          BaremeRow,
          $$BaremesTableFilterComposer,
          $$BaremesTableOrderingComposer,
          $$BaremesTableAnnotationComposer,
          $$BaremesTableCreateCompanionBuilder,
          $$BaremesTableUpdateCompanionBuilder,
          (BaremeRow, $$BaremesTableReferences),
          BaremeRow,
          PrefetchHooks Function({
            bool sessionId,
            bool obligationMensuellesRefs,
          })
        > {
  $$BaremesTableTableManager(_$AppDatabase db, $BaremesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BaremesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BaremesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BaremesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> sessionId = const Value.absent(),
                Value<int> montant = const Value.absent(),
                Value<DateTime> dateDebut = const Value.absent(),
                Value<DateTime?> dateFin = const Value.absent(),
                Value<bool> actif = const Value.absent(),
              }) => BaremesCompanion(
                id: id,
                sessionId: sessionId,
                montant: montant,
                dateDebut: dateDebut,
                dateFin: dateFin,
                actif: actif,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int sessionId,
                required int montant,
                required DateTime dateDebut,
                Value<DateTime?> dateFin = const Value.absent(),
                Value<bool> actif = const Value.absent(),
              }) => BaremesCompanion.insert(
                id: id,
                sessionId: sessionId,
                montant: montant,
                dateDebut: dateDebut,
                dateFin: dateFin,
                actif: actif,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$BaremesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({sessionId = false, obligationMensuellesRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (obligationMensuellesRefs) db.obligationMensuelles,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (sessionId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.sessionId,
                                    referencedTable: $$BaremesTableReferences
                                        ._sessionIdTable(db),
                                    referencedColumn: $$BaremesTableReferences
                                        ._sessionIdTable(db)
                                        .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (obligationMensuellesRefs)
                        await $_getPrefetchedData<
                          BaremeRow,
                          $BaremesTable,
                          ObligationMensuelleRow
                        >(
                          currentTable: table,
                          referencedTable: $$BaremesTableReferences
                              ._obligationMensuellesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BaremesTableReferences(
                                db,
                                table,
                                p0,
                              ).obligationMensuellesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.baremeId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$BaremesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BaremesTable,
      BaremeRow,
      $$BaremesTableFilterComposer,
      $$BaremesTableOrderingComposer,
      $$BaremesTableAnnotationComposer,
      $$BaremesTableCreateCompanionBuilder,
      $$BaremesTableUpdateCompanionBuilder,
      (BaremeRow, $$BaremesTableReferences),
      BaremeRow,
      PrefetchHooks Function({bool sessionId, bool obligationMensuellesRefs})
    >;
typedef $$SessionMoisTableCreateCompanionBuilder =
    SessionMoisCompanion Function({
      Value<int> id,
      required int sessionId,
      required int sequence,
      required MoisCalendaire mois,
      required DateTime debut,
      required DateTime fin,
      required StatutSessionMois statut,
      Value<DateTime?> ouvertLe,
    });
typedef $$SessionMoisTableUpdateCompanionBuilder =
    SessionMoisCompanion Function({
      Value<int> id,
      Value<int> sessionId,
      Value<int> sequence,
      Value<MoisCalendaire> mois,
      Value<DateTime> debut,
      Value<DateTime> fin,
      Value<StatutSessionMois> statut,
      Value<DateTime?> ouvertLe,
    });

final class $$SessionMoisTableReferences
    extends BaseReferences<_$AppDatabase, $SessionMoisTable, SessionMoisRow> {
  $$SessionMoisTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SessionsTable _sessionIdTable(_$AppDatabase db) =>
      db.sessions.createAlias(
        $_aliasNameGenerator(db.sessionMois.sessionId, db.sessions.id),
      );

  $$SessionsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<int>('session_id')!;

    final manager = $$SessionsTableTableManager(
      $_db,
      $_db.sessions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<
    $ObligationMensuellesTable,
    List<ObligationMensuelleRow>
  >
  _obligationMensuellesRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.obligationMensuelles,
        aliasName: $_aliasNameGenerator(
          db.sessionMois.id,
          db.obligationMensuelles.sessionMoisId,
        ),
      );

  $$ObligationMensuellesTableProcessedTableManager
  get obligationMensuellesRefs {
    final manager = $$ObligationMensuellesTableTableManager(
      $_db,
      $_db.obligationMensuelles,
    ).filter((f) => f.sessionMoisId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _obligationMensuellesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SessionMoisTableFilterComposer
    extends Composer<_$AppDatabase, $SessionMoisTable> {
  $$SessionMoisTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<MoisCalendaire, MoisCalendaire, String>
  get mois => $composableBuilder(
    column: $table.mois,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<DateTime> get debut => $composableBuilder(
    column: $table.debut,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get fin => $composableBuilder(
    column: $table.fin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<StatutSessionMois, StatutSessionMois, String>
  get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<DateTime> get ouvertLe => $composableBuilder(
    column: $table.ouvertLe,
    builder: (column) => ColumnFilters(column),
  );

  $$SessionsTableFilterComposer get sessionId {
    final $$SessionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableFilterComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> obligationMensuellesRefs(
    Expression<bool> Function($$ObligationMensuellesTableFilterComposer f) f,
  ) {
    final $$ObligationMensuellesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.obligationMensuelles,
      getReferencedColumn: (t) => t.sessionMoisId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ObligationMensuellesTableFilterComposer(
            $db: $db,
            $table: $db.obligationMensuelles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SessionMoisTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionMoisTable> {
  $$SessionMoisTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mois => $composableBuilder(
    column: $table.mois,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get debut => $composableBuilder(
    column: $table.debut,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get fin => $composableBuilder(
    column: $table.fin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get ouvertLe => $composableBuilder(
    column: $table.ouvertLe,
    builder: (column) => ColumnOrderings(column),
  );

  $$SessionsTableOrderingComposer get sessionId {
    final $$SessionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableOrderingComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SessionMoisTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionMoisTable> {
  $$SessionMoisTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get sequence =>
      $composableBuilder(column: $table.sequence, builder: (column) => column);

  GeneratedColumnWithTypeConverter<MoisCalendaire, String> get mois =>
      $composableBuilder(column: $table.mois, builder: (column) => column);

  GeneratedColumn<DateTime> get debut =>
      $composableBuilder(column: $table.debut, builder: (column) => column);

  GeneratedColumn<DateTime> get fin =>
      $composableBuilder(column: $table.fin, builder: (column) => column);

  GeneratedColumnWithTypeConverter<StatutSessionMois, String> get statut =>
      $composableBuilder(column: $table.statut, builder: (column) => column);

  GeneratedColumn<DateTime> get ouvertLe =>
      $composableBuilder(column: $table.ouvertLe, builder: (column) => column);

  $$SessionsTableAnnotationComposer get sessionId {
    final $$SessionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableAnnotationComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> obligationMensuellesRefs<T extends Object>(
    Expression<T> Function($$ObligationMensuellesTableAnnotationComposer a) f,
  ) {
    final $$ObligationMensuellesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.obligationMensuelles,
          getReferencedColumn: (t) => t.sessionMoisId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ObligationMensuellesTableAnnotationComposer(
                $db: $db,
                $table: $db.obligationMensuelles,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$SessionMoisTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SessionMoisTable,
          SessionMoisRow,
          $$SessionMoisTableFilterComposer,
          $$SessionMoisTableOrderingComposer,
          $$SessionMoisTableAnnotationComposer,
          $$SessionMoisTableCreateCompanionBuilder,
          $$SessionMoisTableUpdateCompanionBuilder,
          (SessionMoisRow, $$SessionMoisTableReferences),
          SessionMoisRow,
          PrefetchHooks Function({
            bool sessionId,
            bool obligationMensuellesRefs,
          })
        > {
  $$SessionMoisTableTableManager(_$AppDatabase db, $SessionMoisTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionMoisTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionMoisTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionMoisTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> sessionId = const Value.absent(),
                Value<int> sequence = const Value.absent(),
                Value<MoisCalendaire> mois = const Value.absent(),
                Value<DateTime> debut = const Value.absent(),
                Value<DateTime> fin = const Value.absent(),
                Value<StatutSessionMois> statut = const Value.absent(),
                Value<DateTime?> ouvertLe = const Value.absent(),
              }) => SessionMoisCompanion(
                id: id,
                sessionId: sessionId,
                sequence: sequence,
                mois: mois,
                debut: debut,
                fin: fin,
                statut: statut,
                ouvertLe: ouvertLe,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int sessionId,
                required int sequence,
                required MoisCalendaire mois,
                required DateTime debut,
                required DateTime fin,
                required StatutSessionMois statut,
                Value<DateTime?> ouvertLe = const Value.absent(),
              }) => SessionMoisCompanion.insert(
                id: id,
                sessionId: sessionId,
                sequence: sequence,
                mois: mois,
                debut: debut,
                fin: fin,
                statut: statut,
                ouvertLe: ouvertLe,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SessionMoisTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({sessionId = false, obligationMensuellesRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (obligationMensuellesRefs) db.obligationMensuelles,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (sessionId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.sessionId,
                                    referencedTable:
                                        $$SessionMoisTableReferences
                                            ._sessionIdTable(db),
                                    referencedColumn:
                                        $$SessionMoisTableReferences
                                            ._sessionIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (obligationMensuellesRefs)
                        await $_getPrefetchedData<
                          SessionMoisRow,
                          $SessionMoisTable,
                          ObligationMensuelleRow
                        >(
                          currentTable: table,
                          referencedTable: $$SessionMoisTableReferences
                              ._obligationMensuellesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SessionMoisTableReferences(
                                db,
                                table,
                                p0,
                              ).obligationMensuellesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.sessionMoisId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$SessionMoisTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SessionMoisTable,
      SessionMoisRow,
      $$SessionMoisTableFilterComposer,
      $$SessionMoisTableOrderingComposer,
      $$SessionMoisTableAnnotationComposer,
      $$SessionMoisTableCreateCompanionBuilder,
      $$SessionMoisTableUpdateCompanionBuilder,
      (SessionMoisRow, $$SessionMoisTableReferences),
      SessionMoisRow,
      PrefetchHooks Function({bool sessionId, bool obligationMensuellesRefs})
    >;
typedef $$PersonnesTableCreateCompanionBuilder =
    PersonnesCompanion Function({
      Value<int> id,
      required String nom,
      Value<String?> prenom,
      Value<String?> coordonnees,
    });
typedef $$PersonnesTableUpdateCompanionBuilder =
    PersonnesCompanion Function({
      Value<int> id,
      Value<String> nom,
      Value<String?> prenom,
      Value<String?> coordonnees,
    });

final class $$PersonnesTableReferences
    extends BaseReferences<_$AppDatabase, $PersonnesTable, PersonneRow> {
  $$PersonnesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$AdhesionFamillesTable, List<AdhesionFamilleRow>>
  _adhesionFamillesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.adhesionFamilles,
    aliasName: $_aliasNameGenerator(
      db.personnes.id,
      db.adhesionFamilles.personneId,
    ),
  );

  $$AdhesionFamillesTableProcessedTableManager get adhesionFamillesRefs {
    final manager = $$AdhesionFamillesTableTableManager(
      $_db,
      $_db.adhesionFamilles,
    ).filter((f) => f.personneId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _adhesionFamillesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ObligationLignesTable, List<ObligationLigneRow>>
  _obligationLignesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.obligationLignes,
    aliasName: $_aliasNameGenerator(
      db.personnes.id,
      db.obligationLignes.membreId,
    ),
  );

  $$ObligationLignesTableProcessedTableManager get obligationLignesRefs {
    final manager = $$ObligationLignesTableTableManager(
      $_db,
      $_db.obligationLignes,
    ).filter((f) => f.membreId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _obligationLignesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$VersementsTable, List<VersementRow>>
  _versementsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.versements,
    aliasName: $_aliasNameGenerator(
      db.personnes.id,
      db.versements.payeurPersonneId,
    ),
  );

  $$VersementsTableProcessedTableManager get versementsRefs {
    final manager = $$VersementsTableTableManager(
      $_db,
      $_db.versements,
    ).filter((f) => f.payeurPersonneId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_versementsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $DecaissementBeneficiairesTable,
    List<DecaissementBeneficiaireRow>
  >
  _decaissementBeneficiairesRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.decaissementBeneficiaires,
        aliasName: $_aliasNameGenerator(
          db.personnes.id,
          db.decaissementBeneficiaires.personneId,
        ),
      );

  $$DecaissementBeneficiairesTableProcessedTableManager
  get decaissementBeneficiairesRefs {
    final manager = $$DecaissementBeneficiairesTableTableManager(
      $_db,
      $_db.decaissementBeneficiaires,
    ).filter((f) => f.personneId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _decaissementBeneficiairesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$PersonnesTableFilterComposer
    extends Composer<_$AppDatabase, $PersonnesTable> {
  $$PersonnesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nom => $composableBuilder(
    column: $table.nom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get prenom => $composableBuilder(
    column: $table.prenom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coordonnees => $composableBuilder(
    column: $table.coordonnees,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> adhesionFamillesRefs(
    Expression<bool> Function($$AdhesionFamillesTableFilterComposer f) f,
  ) {
    final $$AdhesionFamillesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.adhesionFamilles,
      getReferencedColumn: (t) => t.personneId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AdhesionFamillesTableFilterComposer(
            $db: $db,
            $table: $db.adhesionFamilles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> obligationLignesRefs(
    Expression<bool> Function($$ObligationLignesTableFilterComposer f) f,
  ) {
    final $$ObligationLignesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.obligationLignes,
      getReferencedColumn: (t) => t.membreId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ObligationLignesTableFilterComposer(
            $db: $db,
            $table: $db.obligationLignes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> versementsRefs(
    Expression<bool> Function($$VersementsTableFilterComposer f) f,
  ) {
    final $$VersementsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.versements,
      getReferencedColumn: (t) => t.payeurPersonneId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VersementsTableFilterComposer(
            $db: $db,
            $table: $db.versements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> decaissementBeneficiairesRefs(
    Expression<bool> Function($$DecaissementBeneficiairesTableFilterComposer f)
    f,
  ) {
    final $$DecaissementBeneficiairesTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.decaissementBeneficiaires,
          getReferencedColumn: (t) => t.personneId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$DecaissementBeneficiairesTableFilterComposer(
                $db: $db,
                $table: $db.decaissementBeneficiaires,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$PersonnesTableOrderingComposer
    extends Composer<_$AppDatabase, $PersonnesTable> {
  $$PersonnesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nom => $composableBuilder(
    column: $table.nom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get prenom => $composableBuilder(
    column: $table.prenom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coordonnees => $composableBuilder(
    column: $table.coordonnees,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PersonnesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PersonnesTable> {
  $$PersonnesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nom =>
      $composableBuilder(column: $table.nom, builder: (column) => column);

  GeneratedColumn<String> get prenom =>
      $composableBuilder(column: $table.prenom, builder: (column) => column);

  GeneratedColumn<String> get coordonnees => $composableBuilder(
    column: $table.coordonnees,
    builder: (column) => column,
  );

  Expression<T> adhesionFamillesRefs<T extends Object>(
    Expression<T> Function($$AdhesionFamillesTableAnnotationComposer a) f,
  ) {
    final $$AdhesionFamillesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.adhesionFamilles,
      getReferencedColumn: (t) => t.personneId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AdhesionFamillesTableAnnotationComposer(
            $db: $db,
            $table: $db.adhesionFamilles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> obligationLignesRefs<T extends Object>(
    Expression<T> Function($$ObligationLignesTableAnnotationComposer a) f,
  ) {
    final $$ObligationLignesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.obligationLignes,
      getReferencedColumn: (t) => t.membreId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ObligationLignesTableAnnotationComposer(
            $db: $db,
            $table: $db.obligationLignes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> versementsRefs<T extends Object>(
    Expression<T> Function($$VersementsTableAnnotationComposer a) f,
  ) {
    final $$VersementsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.versements,
      getReferencedColumn: (t) => t.payeurPersonneId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VersementsTableAnnotationComposer(
            $db: $db,
            $table: $db.versements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> decaissementBeneficiairesRefs<T extends Object>(
    Expression<T> Function($$DecaissementBeneficiairesTableAnnotationComposer a)
    f,
  ) {
    final $$DecaissementBeneficiairesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.decaissementBeneficiaires,
          getReferencedColumn: (t) => t.personneId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$DecaissementBeneficiairesTableAnnotationComposer(
                $db: $db,
                $table: $db.decaissementBeneficiaires,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$PersonnesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PersonnesTable,
          PersonneRow,
          $$PersonnesTableFilterComposer,
          $$PersonnesTableOrderingComposer,
          $$PersonnesTableAnnotationComposer,
          $$PersonnesTableCreateCompanionBuilder,
          $$PersonnesTableUpdateCompanionBuilder,
          (PersonneRow, $$PersonnesTableReferences),
          PersonneRow,
          PrefetchHooks Function({
            bool adhesionFamillesRefs,
            bool obligationLignesRefs,
            bool versementsRefs,
            bool decaissementBeneficiairesRefs,
          })
        > {
  $$PersonnesTableTableManager(_$AppDatabase db, $PersonnesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PersonnesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PersonnesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PersonnesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> nom = const Value.absent(),
                Value<String?> prenom = const Value.absent(),
                Value<String?> coordonnees = const Value.absent(),
              }) => PersonnesCompanion(
                id: id,
                nom: nom,
                prenom: prenom,
                coordonnees: coordonnees,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String nom,
                Value<String?> prenom = const Value.absent(),
                Value<String?> coordonnees = const Value.absent(),
              }) => PersonnesCompanion.insert(
                id: id,
                nom: nom,
                prenom: prenom,
                coordonnees: coordonnees,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$PersonnesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                adhesionFamillesRefs = false,
                obligationLignesRefs = false,
                versementsRefs = false,
                decaissementBeneficiairesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (adhesionFamillesRefs) db.adhesionFamilles,
                    if (obligationLignesRefs) db.obligationLignes,
                    if (versementsRefs) db.versements,
                    if (decaissementBeneficiairesRefs)
                      db.decaissementBeneficiaires,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (adhesionFamillesRefs)
                        await $_getPrefetchedData<
                          PersonneRow,
                          $PersonnesTable,
                          AdhesionFamilleRow
                        >(
                          currentTable: table,
                          referencedTable: $$PersonnesTableReferences
                              ._adhesionFamillesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PersonnesTableReferences(
                                db,
                                table,
                                p0,
                              ).adhesionFamillesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.personneId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (obligationLignesRefs)
                        await $_getPrefetchedData<
                          PersonneRow,
                          $PersonnesTable,
                          ObligationLigneRow
                        >(
                          currentTable: table,
                          referencedTable: $$PersonnesTableReferences
                              ._obligationLignesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PersonnesTableReferences(
                                db,
                                table,
                                p0,
                              ).obligationLignesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.membreId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (versementsRefs)
                        await $_getPrefetchedData<
                          PersonneRow,
                          $PersonnesTable,
                          VersementRow
                        >(
                          currentTable: table,
                          referencedTable: $$PersonnesTableReferences
                              ._versementsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PersonnesTableReferences(
                                db,
                                table,
                                p0,
                              ).versementsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.payeurPersonneId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (decaissementBeneficiairesRefs)
                        await $_getPrefetchedData<
                          PersonneRow,
                          $PersonnesTable,
                          DecaissementBeneficiaireRow
                        >(
                          currentTable: table,
                          referencedTable: $$PersonnesTableReferences
                              ._decaissementBeneficiairesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PersonnesTableReferences(
                                db,
                                table,
                                p0,
                              ).decaissementBeneficiairesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.personneId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$PersonnesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PersonnesTable,
      PersonneRow,
      $$PersonnesTableFilterComposer,
      $$PersonnesTableOrderingComposer,
      $$PersonnesTableAnnotationComposer,
      $$PersonnesTableCreateCompanionBuilder,
      $$PersonnesTableUpdateCompanionBuilder,
      (PersonneRow, $$PersonnesTableReferences),
      PersonneRow,
      PrefetchHooks Function({
        bool adhesionFamillesRefs,
        bool obligationLignesRefs,
        bool versementsRefs,
        bool decaissementBeneficiairesRefs,
      })
    >;
typedef $$FamillesTableCreateCompanionBuilder =
    FamillesCompanion Function({
      Value<int> id,
      required String nom,
      required DateTime dateCreation,
      required StatutFamille statut,
    });
typedef $$FamillesTableUpdateCompanionBuilder =
    FamillesCompanion Function({
      Value<int> id,
      Value<String> nom,
      Value<DateTime> dateCreation,
      Value<StatutFamille> statut,
    });

final class $$FamillesTableReferences
    extends BaseReferences<_$AppDatabase, $FamillesTable, FamilleRow> {
  $$FamillesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$AdhesionFamillesTable, List<AdhesionFamilleRow>>
  _adhesionFamillesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.adhesionFamilles,
    aliasName: $_aliasNameGenerator(
      db.familles.id,
      db.adhesionFamilles.familleId,
    ),
  );

  $$AdhesionFamillesTableProcessedTableManager get adhesionFamillesRefs {
    final manager = $$AdhesionFamillesTableTableManager(
      $_db,
      $_db.adhesionFamilles,
    ).filter((f) => f.familleId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _adhesionFamillesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $AdhesionCotisationsTable,
    List<AdhesionCotisationRow>
  >
  _adhesionCotisationsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.adhesionCotisations,
        aliasName: $_aliasNameGenerator(
          db.familles.id,
          db.adhesionCotisations.familleId,
        ),
      );

  $$AdhesionCotisationsTableProcessedTableManager get adhesionCotisationsRefs {
    final manager = $$AdhesionCotisationsTableTableManager(
      $_db,
      $_db.adhesionCotisations,
    ).filter((f) => f.familleId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _adhesionCotisationsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$DecaissementsTable, List<DecaissementRow>>
  _decaissementsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.decaissements,
    aliasName: $_aliasNameGenerator(db.familles.id, db.decaissements.familleId),
  );

  $$DecaissementsTableProcessedTableManager get decaissementsRefs {
    final manager = $$DecaissementsTableTableManager(
      $_db,
      $_db.decaissements,
    ).filter((f) => f.familleId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_decaissementsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$VersementsTable, List<VersementRow>>
  _versementsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.versements,
    aliasName: $_aliasNameGenerator(db.familles.id, db.versements.familleId),
  );

  $$VersementsTableProcessedTableManager get versementsRefs {
    final manager = $$VersementsTableTableManager(
      $_db,
      $_db.versements,
    ).filter((f) => f.familleId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_versementsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$FamillesTableFilterComposer
    extends Composer<_$AppDatabase, $FamillesTable> {
  $$FamillesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nom => $composableBuilder(
    column: $table.nom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dateCreation => $composableBuilder(
    column: $table.dateCreation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<StatutFamille, StatutFamille, String>
  get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  Expression<bool> adhesionFamillesRefs(
    Expression<bool> Function($$AdhesionFamillesTableFilterComposer f) f,
  ) {
    final $$AdhesionFamillesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.adhesionFamilles,
      getReferencedColumn: (t) => t.familleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AdhesionFamillesTableFilterComposer(
            $db: $db,
            $table: $db.adhesionFamilles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> adhesionCotisationsRefs(
    Expression<bool> Function($$AdhesionCotisationsTableFilterComposer f) f,
  ) {
    final $$AdhesionCotisationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.adhesionCotisations,
      getReferencedColumn: (t) => t.familleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AdhesionCotisationsTableFilterComposer(
            $db: $db,
            $table: $db.adhesionCotisations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> decaissementsRefs(
    Expression<bool> Function($$DecaissementsTableFilterComposer f) f,
  ) {
    final $$DecaissementsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.decaissements,
      getReferencedColumn: (t) => t.familleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecaissementsTableFilterComposer(
            $db: $db,
            $table: $db.decaissements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> versementsRefs(
    Expression<bool> Function($$VersementsTableFilterComposer f) f,
  ) {
    final $$VersementsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.versements,
      getReferencedColumn: (t) => t.familleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VersementsTableFilterComposer(
            $db: $db,
            $table: $db.versements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$FamillesTableOrderingComposer
    extends Composer<_$AppDatabase, $FamillesTable> {
  $$FamillesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nom => $composableBuilder(
    column: $table.nom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dateCreation => $composableBuilder(
    column: $table.dateCreation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FamillesTableAnnotationComposer
    extends Composer<_$AppDatabase, $FamillesTable> {
  $$FamillesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nom =>
      $composableBuilder(column: $table.nom, builder: (column) => column);

  GeneratedColumn<DateTime> get dateCreation => $composableBuilder(
    column: $table.dateCreation,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<StatutFamille, String> get statut =>
      $composableBuilder(column: $table.statut, builder: (column) => column);

  Expression<T> adhesionFamillesRefs<T extends Object>(
    Expression<T> Function($$AdhesionFamillesTableAnnotationComposer a) f,
  ) {
    final $$AdhesionFamillesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.adhesionFamilles,
      getReferencedColumn: (t) => t.familleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AdhesionFamillesTableAnnotationComposer(
            $db: $db,
            $table: $db.adhesionFamilles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> adhesionCotisationsRefs<T extends Object>(
    Expression<T> Function($$AdhesionCotisationsTableAnnotationComposer a) f,
  ) {
    final $$AdhesionCotisationsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.adhesionCotisations,
          getReferencedColumn: (t) => t.familleId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$AdhesionCotisationsTableAnnotationComposer(
                $db: $db,
                $table: $db.adhesionCotisations,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> decaissementsRefs<T extends Object>(
    Expression<T> Function($$DecaissementsTableAnnotationComposer a) f,
  ) {
    final $$DecaissementsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.decaissements,
      getReferencedColumn: (t) => t.familleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecaissementsTableAnnotationComposer(
            $db: $db,
            $table: $db.decaissements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> versementsRefs<T extends Object>(
    Expression<T> Function($$VersementsTableAnnotationComposer a) f,
  ) {
    final $$VersementsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.versements,
      getReferencedColumn: (t) => t.familleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VersementsTableAnnotationComposer(
            $db: $db,
            $table: $db.versements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$FamillesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FamillesTable,
          FamilleRow,
          $$FamillesTableFilterComposer,
          $$FamillesTableOrderingComposer,
          $$FamillesTableAnnotationComposer,
          $$FamillesTableCreateCompanionBuilder,
          $$FamillesTableUpdateCompanionBuilder,
          (FamilleRow, $$FamillesTableReferences),
          FamilleRow,
          PrefetchHooks Function({
            bool adhesionFamillesRefs,
            bool adhesionCotisationsRefs,
            bool decaissementsRefs,
            bool versementsRefs,
          })
        > {
  $$FamillesTableTableManager(_$AppDatabase db, $FamillesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FamillesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FamillesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FamillesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> nom = const Value.absent(),
                Value<DateTime> dateCreation = const Value.absent(),
                Value<StatutFamille> statut = const Value.absent(),
              }) => FamillesCompanion(
                id: id,
                nom: nom,
                dateCreation: dateCreation,
                statut: statut,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String nom,
                required DateTime dateCreation,
                required StatutFamille statut,
              }) => FamillesCompanion.insert(
                id: id,
                nom: nom,
                dateCreation: dateCreation,
                statut: statut,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$FamillesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                adhesionFamillesRefs = false,
                adhesionCotisationsRefs = false,
                decaissementsRefs = false,
                versementsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (adhesionFamillesRefs) db.adhesionFamilles,
                    if (adhesionCotisationsRefs) db.adhesionCotisations,
                    if (decaissementsRefs) db.decaissements,
                    if (versementsRefs) db.versements,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (adhesionFamillesRefs)
                        await $_getPrefetchedData<
                          FamilleRow,
                          $FamillesTable,
                          AdhesionFamilleRow
                        >(
                          currentTable: table,
                          referencedTable: $$FamillesTableReferences
                              ._adhesionFamillesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$FamillesTableReferences(
                                db,
                                table,
                                p0,
                              ).adhesionFamillesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.familleId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (adhesionCotisationsRefs)
                        await $_getPrefetchedData<
                          FamilleRow,
                          $FamillesTable,
                          AdhesionCotisationRow
                        >(
                          currentTable: table,
                          referencedTable: $$FamillesTableReferences
                              ._adhesionCotisationsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$FamillesTableReferences(
                                db,
                                table,
                                p0,
                              ).adhesionCotisationsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.familleId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (decaissementsRefs)
                        await $_getPrefetchedData<
                          FamilleRow,
                          $FamillesTable,
                          DecaissementRow
                        >(
                          currentTable: table,
                          referencedTable: $$FamillesTableReferences
                              ._decaissementsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$FamillesTableReferences(
                                db,
                                table,
                                p0,
                              ).decaissementsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.familleId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (versementsRefs)
                        await $_getPrefetchedData<
                          FamilleRow,
                          $FamillesTable,
                          VersementRow
                        >(
                          currentTable: table,
                          referencedTable: $$FamillesTableReferences
                              ._versementsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$FamillesTableReferences(
                                db,
                                table,
                                p0,
                              ).versementsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.familleId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$FamillesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FamillesTable,
      FamilleRow,
      $$FamillesTableFilterComposer,
      $$FamillesTableOrderingComposer,
      $$FamillesTableAnnotationComposer,
      $$FamillesTableCreateCompanionBuilder,
      $$FamillesTableUpdateCompanionBuilder,
      (FamilleRow, $$FamillesTableReferences),
      FamilleRow,
      PrefetchHooks Function({
        bool adhesionFamillesRefs,
        bool adhesionCotisationsRefs,
        bool decaissementsRefs,
        bool versementsRefs,
      })
    >;
typedef $$AdhesionFamillesTableCreateCompanionBuilder =
    AdhesionFamillesCompanion Function({
      Value<int> id,
      required int personneId,
      required int familleId,
      required DateTime debut,
      required DateTime debutEffet,
      Value<DateTime?> fin,
      Value<DateTime?> finEffet,
      Value<MotifFinAdhesion?> motifFin,
    });
typedef $$AdhesionFamillesTableUpdateCompanionBuilder =
    AdhesionFamillesCompanion Function({
      Value<int> id,
      Value<int> personneId,
      Value<int> familleId,
      Value<DateTime> debut,
      Value<DateTime> debutEffet,
      Value<DateTime?> fin,
      Value<DateTime?> finEffet,
      Value<MotifFinAdhesion?> motifFin,
    });

final class $$AdhesionFamillesTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $AdhesionFamillesTable,
          AdhesionFamilleRow
        > {
  $$AdhesionFamillesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $PersonnesTable _personneIdTable(_$AppDatabase db) =>
      db.personnes.createAlias(
        $_aliasNameGenerator(db.adhesionFamilles.personneId, db.personnes.id),
      );

  $$PersonnesTableProcessedTableManager get personneId {
    final $_column = $_itemColumn<int>('personne_id')!;

    final manager = $$PersonnesTableTableManager(
      $_db,
      $_db.personnes,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_personneIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $FamillesTable _familleIdTable(_$AppDatabase db) =>
      db.familles.createAlias(
        $_aliasNameGenerator(db.adhesionFamilles.familleId, db.familles.id),
      );

  $$FamillesTableProcessedTableManager get familleId {
    final $_column = $_itemColumn<int>('famille_id')!;

    final manager = $$FamillesTableTableManager(
      $_db,
      $_db.familles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_familleIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$AdhesionFamillesTableFilterComposer
    extends Composer<_$AppDatabase, $AdhesionFamillesTable> {
  $$AdhesionFamillesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get debut => $composableBuilder(
    column: $table.debut,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get debutEffet => $composableBuilder(
    column: $table.debutEffet,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get fin => $composableBuilder(
    column: $table.fin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get finEffet => $composableBuilder(
    column: $table.finEffet,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<MotifFinAdhesion?, MotifFinAdhesion, String>
  get motifFin => $composableBuilder(
    column: $table.motifFin,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  $$PersonnesTableFilterComposer get personneId {
    final $$PersonnesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.personneId,
      referencedTable: $db.personnes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonnesTableFilterComposer(
            $db: $db,
            $table: $db.personnes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$FamillesTableFilterComposer get familleId {
    final $$FamillesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.familleId,
      referencedTable: $db.familles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FamillesTableFilterComposer(
            $db: $db,
            $table: $db.familles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AdhesionFamillesTableOrderingComposer
    extends Composer<_$AppDatabase, $AdhesionFamillesTable> {
  $$AdhesionFamillesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get debut => $composableBuilder(
    column: $table.debut,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get debutEffet => $composableBuilder(
    column: $table.debutEffet,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get fin => $composableBuilder(
    column: $table.fin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get finEffet => $composableBuilder(
    column: $table.finEffet,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get motifFin => $composableBuilder(
    column: $table.motifFin,
    builder: (column) => ColumnOrderings(column),
  );

  $$PersonnesTableOrderingComposer get personneId {
    final $$PersonnesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.personneId,
      referencedTable: $db.personnes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonnesTableOrderingComposer(
            $db: $db,
            $table: $db.personnes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$FamillesTableOrderingComposer get familleId {
    final $$FamillesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.familleId,
      referencedTable: $db.familles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FamillesTableOrderingComposer(
            $db: $db,
            $table: $db.familles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AdhesionFamillesTableAnnotationComposer
    extends Composer<_$AppDatabase, $AdhesionFamillesTable> {
  $$AdhesionFamillesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get debut =>
      $composableBuilder(column: $table.debut, builder: (column) => column);

  GeneratedColumn<DateTime> get debutEffet => $composableBuilder(
    column: $table.debutEffet,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get fin =>
      $composableBuilder(column: $table.fin, builder: (column) => column);

  GeneratedColumn<DateTime> get finEffet =>
      $composableBuilder(column: $table.finEffet, builder: (column) => column);

  GeneratedColumnWithTypeConverter<MotifFinAdhesion?, String> get motifFin =>
      $composableBuilder(column: $table.motifFin, builder: (column) => column);

  $$PersonnesTableAnnotationComposer get personneId {
    final $$PersonnesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.personneId,
      referencedTable: $db.personnes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonnesTableAnnotationComposer(
            $db: $db,
            $table: $db.personnes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$FamillesTableAnnotationComposer get familleId {
    final $$FamillesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.familleId,
      referencedTable: $db.familles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FamillesTableAnnotationComposer(
            $db: $db,
            $table: $db.familles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AdhesionFamillesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AdhesionFamillesTable,
          AdhesionFamilleRow,
          $$AdhesionFamillesTableFilterComposer,
          $$AdhesionFamillesTableOrderingComposer,
          $$AdhesionFamillesTableAnnotationComposer,
          $$AdhesionFamillesTableCreateCompanionBuilder,
          $$AdhesionFamillesTableUpdateCompanionBuilder,
          (AdhesionFamilleRow, $$AdhesionFamillesTableReferences),
          AdhesionFamilleRow,
          PrefetchHooks Function({bool personneId, bool familleId})
        > {
  $$AdhesionFamillesTableTableManager(
    _$AppDatabase db,
    $AdhesionFamillesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AdhesionFamillesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AdhesionFamillesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AdhesionFamillesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> personneId = const Value.absent(),
                Value<int> familleId = const Value.absent(),
                Value<DateTime> debut = const Value.absent(),
                Value<DateTime> debutEffet = const Value.absent(),
                Value<DateTime?> fin = const Value.absent(),
                Value<DateTime?> finEffet = const Value.absent(),
                Value<MotifFinAdhesion?> motifFin = const Value.absent(),
              }) => AdhesionFamillesCompanion(
                id: id,
                personneId: personneId,
                familleId: familleId,
                debut: debut,
                debutEffet: debutEffet,
                fin: fin,
                finEffet: finEffet,
                motifFin: motifFin,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int personneId,
                required int familleId,
                required DateTime debut,
                required DateTime debutEffet,
                Value<DateTime?> fin = const Value.absent(),
                Value<DateTime?> finEffet = const Value.absent(),
                Value<MotifFinAdhesion?> motifFin = const Value.absent(),
              }) => AdhesionFamillesCompanion.insert(
                id: id,
                personneId: personneId,
                familleId: familleId,
                debut: debut,
                debutEffet: debutEffet,
                fin: fin,
                finEffet: finEffet,
                motifFin: motifFin,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$AdhesionFamillesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({personneId = false, familleId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (personneId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.personneId,
                                referencedTable:
                                    $$AdhesionFamillesTableReferences
                                        ._personneIdTable(db),
                                referencedColumn:
                                    $$AdhesionFamillesTableReferences
                                        ._personneIdTable(db)
                                        .id,
                              )
                              as T;
                    }
                    if (familleId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.familleId,
                                referencedTable:
                                    $$AdhesionFamillesTableReferences
                                        ._familleIdTable(db),
                                referencedColumn:
                                    $$AdhesionFamillesTableReferences
                                        ._familleIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$AdhesionFamillesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AdhesionFamillesTable,
      AdhesionFamilleRow,
      $$AdhesionFamillesTableFilterComposer,
      $$AdhesionFamillesTableOrderingComposer,
      $$AdhesionFamillesTableAnnotationComposer,
      $$AdhesionFamillesTableCreateCompanionBuilder,
      $$AdhesionFamillesTableUpdateCompanionBuilder,
      (AdhesionFamilleRow, $$AdhesionFamillesTableReferences),
      AdhesionFamilleRow,
      PrefetchHooks Function({bool personneId, bool familleId})
    >;
typedef $$AdhesionCotisationsTableCreateCompanionBuilder =
    AdhesionCotisationsCompanion Function({
      Value<int> id,
      required int familleId,
      required int sessionId,
      required DateTime dateDebut,
      required DateTime debutEffet,
      Value<DateTime?> dateFin,
      Value<DateTime?> finEffet,
      required StatutAdhesionCotisation statut,
    });
typedef $$AdhesionCotisationsTableUpdateCompanionBuilder =
    AdhesionCotisationsCompanion Function({
      Value<int> id,
      Value<int> familleId,
      Value<int> sessionId,
      Value<DateTime> dateDebut,
      Value<DateTime> debutEffet,
      Value<DateTime?> dateFin,
      Value<DateTime?> finEffet,
      Value<StatutAdhesionCotisation> statut,
    });

final class $$AdhesionCotisationsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $AdhesionCotisationsTable,
          AdhesionCotisationRow
        > {
  $$AdhesionCotisationsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $FamillesTable _familleIdTable(_$AppDatabase db) =>
      db.familles.createAlias(
        $_aliasNameGenerator(db.adhesionCotisations.familleId, db.familles.id),
      );

  $$FamillesTableProcessedTableManager get familleId {
    final $_column = $_itemColumn<int>('famille_id')!;

    final manager = $$FamillesTableTableManager(
      $_db,
      $_db.familles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_familleIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $SessionsTable _sessionIdTable(_$AppDatabase db) =>
      db.sessions.createAlias(
        $_aliasNameGenerator(db.adhesionCotisations.sessionId, db.sessions.id),
      );

  $$SessionsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<int>('session_id')!;

    final manager = $$SessionsTableTableManager(
      $_db,
      $_db.sessions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<
    $ObligationMensuellesTable,
    List<ObligationMensuelleRow>
  >
  _obligationMensuellesRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.obligationMensuelles,
        aliasName: $_aliasNameGenerator(
          db.adhesionCotisations.id,
          db.obligationMensuelles.adhesionCotisationId,
        ),
      );

  $$ObligationMensuellesTableProcessedTableManager
  get obligationMensuellesRefs {
    final manager =
        $$ObligationMensuellesTableTableManager(
          $_db,
          $_db.obligationMensuelles,
        ).filter(
          (f) => f.adhesionCotisationId.id.sqlEquals($_itemColumn<int>('id')!),
        );

    final cache = $_typedResult.readTableOrNull(
      _obligationMensuellesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$AdhesionCotisationsTableFilterComposer
    extends Composer<_$AppDatabase, $AdhesionCotisationsTable> {
  $$AdhesionCotisationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dateDebut => $composableBuilder(
    column: $table.dateDebut,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get debutEffet => $composableBuilder(
    column: $table.debutEffet,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dateFin => $composableBuilder(
    column: $table.dateFin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get finEffet => $composableBuilder(
    column: $table.finEffet,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<
    StatutAdhesionCotisation,
    StatutAdhesionCotisation,
    String
  >
  get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  $$FamillesTableFilterComposer get familleId {
    final $$FamillesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.familleId,
      referencedTable: $db.familles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FamillesTableFilterComposer(
            $db: $db,
            $table: $db.familles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SessionsTableFilterComposer get sessionId {
    final $$SessionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableFilterComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> obligationMensuellesRefs(
    Expression<bool> Function($$ObligationMensuellesTableFilterComposer f) f,
  ) {
    final $$ObligationMensuellesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.obligationMensuelles,
      getReferencedColumn: (t) => t.adhesionCotisationId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ObligationMensuellesTableFilterComposer(
            $db: $db,
            $table: $db.obligationMensuelles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$AdhesionCotisationsTableOrderingComposer
    extends Composer<_$AppDatabase, $AdhesionCotisationsTable> {
  $$AdhesionCotisationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dateDebut => $composableBuilder(
    column: $table.dateDebut,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get debutEffet => $composableBuilder(
    column: $table.debutEffet,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dateFin => $composableBuilder(
    column: $table.dateFin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get finEffet => $composableBuilder(
    column: $table.finEffet,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnOrderings(column),
  );

  $$FamillesTableOrderingComposer get familleId {
    final $$FamillesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.familleId,
      referencedTable: $db.familles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FamillesTableOrderingComposer(
            $db: $db,
            $table: $db.familles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SessionsTableOrderingComposer get sessionId {
    final $$SessionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableOrderingComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AdhesionCotisationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AdhesionCotisationsTable> {
  $$AdhesionCotisationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get dateDebut =>
      $composableBuilder(column: $table.dateDebut, builder: (column) => column);

  GeneratedColumn<DateTime> get debutEffet => $composableBuilder(
    column: $table.debutEffet,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get dateFin =>
      $composableBuilder(column: $table.dateFin, builder: (column) => column);

  GeneratedColumn<DateTime> get finEffet =>
      $composableBuilder(column: $table.finEffet, builder: (column) => column);

  GeneratedColumnWithTypeConverter<StatutAdhesionCotisation, String>
  get statut =>
      $composableBuilder(column: $table.statut, builder: (column) => column);

  $$FamillesTableAnnotationComposer get familleId {
    final $$FamillesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.familleId,
      referencedTable: $db.familles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FamillesTableAnnotationComposer(
            $db: $db,
            $table: $db.familles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SessionsTableAnnotationComposer get sessionId {
    final $$SessionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableAnnotationComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> obligationMensuellesRefs<T extends Object>(
    Expression<T> Function($$ObligationMensuellesTableAnnotationComposer a) f,
  ) {
    final $$ObligationMensuellesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.obligationMensuelles,
          getReferencedColumn: (t) => t.adhesionCotisationId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ObligationMensuellesTableAnnotationComposer(
                $db: $db,
                $table: $db.obligationMensuelles,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$AdhesionCotisationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AdhesionCotisationsTable,
          AdhesionCotisationRow,
          $$AdhesionCotisationsTableFilterComposer,
          $$AdhesionCotisationsTableOrderingComposer,
          $$AdhesionCotisationsTableAnnotationComposer,
          $$AdhesionCotisationsTableCreateCompanionBuilder,
          $$AdhesionCotisationsTableUpdateCompanionBuilder,
          (AdhesionCotisationRow, $$AdhesionCotisationsTableReferences),
          AdhesionCotisationRow,
          PrefetchHooks Function({
            bool familleId,
            bool sessionId,
            bool obligationMensuellesRefs,
          })
        > {
  $$AdhesionCotisationsTableTableManager(
    _$AppDatabase db,
    $AdhesionCotisationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AdhesionCotisationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AdhesionCotisationsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$AdhesionCotisationsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> familleId = const Value.absent(),
                Value<int> sessionId = const Value.absent(),
                Value<DateTime> dateDebut = const Value.absent(),
                Value<DateTime> debutEffet = const Value.absent(),
                Value<DateTime?> dateFin = const Value.absent(),
                Value<DateTime?> finEffet = const Value.absent(),
                Value<StatutAdhesionCotisation> statut = const Value.absent(),
              }) => AdhesionCotisationsCompanion(
                id: id,
                familleId: familleId,
                sessionId: sessionId,
                dateDebut: dateDebut,
                debutEffet: debutEffet,
                dateFin: dateFin,
                finEffet: finEffet,
                statut: statut,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int familleId,
                required int sessionId,
                required DateTime dateDebut,
                required DateTime debutEffet,
                Value<DateTime?> dateFin = const Value.absent(),
                Value<DateTime?> finEffet = const Value.absent(),
                required StatutAdhesionCotisation statut,
              }) => AdhesionCotisationsCompanion.insert(
                id: id,
                familleId: familleId,
                sessionId: sessionId,
                dateDebut: dateDebut,
                debutEffet: debutEffet,
                dateFin: dateFin,
                finEffet: finEffet,
                statut: statut,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$AdhesionCotisationsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                familleId = false,
                sessionId = false,
                obligationMensuellesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (obligationMensuellesRefs) db.obligationMensuelles,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (familleId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.familleId,
                                    referencedTable:
                                        $$AdhesionCotisationsTableReferences
                                            ._familleIdTable(db),
                                    referencedColumn:
                                        $$AdhesionCotisationsTableReferences
                                            ._familleIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (sessionId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.sessionId,
                                    referencedTable:
                                        $$AdhesionCotisationsTableReferences
                                            ._sessionIdTable(db),
                                    referencedColumn:
                                        $$AdhesionCotisationsTableReferences
                                            ._sessionIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (obligationMensuellesRefs)
                        await $_getPrefetchedData<
                          AdhesionCotisationRow,
                          $AdhesionCotisationsTable,
                          ObligationMensuelleRow
                        >(
                          currentTable: table,
                          referencedTable: $$AdhesionCotisationsTableReferences
                              ._obligationMensuellesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$AdhesionCotisationsTableReferences(
                                db,
                                table,
                                p0,
                              ).obligationMensuellesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.adhesionCotisationId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$AdhesionCotisationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AdhesionCotisationsTable,
      AdhesionCotisationRow,
      $$AdhesionCotisationsTableFilterComposer,
      $$AdhesionCotisationsTableOrderingComposer,
      $$AdhesionCotisationsTableAnnotationComposer,
      $$AdhesionCotisationsTableCreateCompanionBuilder,
      $$AdhesionCotisationsTableUpdateCompanionBuilder,
      (AdhesionCotisationRow, $$AdhesionCotisationsTableReferences),
      AdhesionCotisationRow,
      PrefetchHooks Function({
        bool familleId,
        bool sessionId,
        bool obligationMensuellesRefs,
      })
    >;
typedef $$ObligationMensuellesTableCreateCompanionBuilder =
    ObligationMensuellesCompanion Function({
      Value<int> id,
      required int adhesionCotisationId,
      required int sessionMoisId,
      required int baremeId,
      required int effectif,
      required int montantDue,
      Value<int> montantPaye,
      required StatutObligation statut,
    });
typedef $$ObligationMensuellesTableUpdateCompanionBuilder =
    ObligationMensuellesCompanion Function({
      Value<int> id,
      Value<int> adhesionCotisationId,
      Value<int> sessionMoisId,
      Value<int> baremeId,
      Value<int> effectif,
      Value<int> montantDue,
      Value<int> montantPaye,
      Value<StatutObligation> statut,
    });

final class $$ObligationMensuellesTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $ObligationMensuellesTable,
          ObligationMensuelleRow
        > {
  $$ObligationMensuellesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $AdhesionCotisationsTable _adhesionCotisationIdTable(
    _$AppDatabase db,
  ) => db.adhesionCotisations.createAlias(
    $_aliasNameGenerator(
      db.obligationMensuelles.adhesionCotisationId,
      db.adhesionCotisations.id,
    ),
  );

  $$AdhesionCotisationsTableProcessedTableManager get adhesionCotisationId {
    final $_column = $_itemColumn<int>('adhesion_cotisation_id')!;

    final manager = $$AdhesionCotisationsTableTableManager(
      $_db,
      $_db.adhesionCotisations,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(
      _adhesionCotisationIdTable($_db),
    );
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $SessionMoisTable _sessionMoisIdTable(_$AppDatabase db) =>
      db.sessionMois.createAlias(
        $_aliasNameGenerator(
          db.obligationMensuelles.sessionMoisId,
          db.sessionMois.id,
        ),
      );

  $$SessionMoisTableProcessedTableManager get sessionMoisId {
    final $_column = $_itemColumn<int>('session_mois_id')!;

    final manager = $$SessionMoisTableTableManager(
      $_db,
      $_db.sessionMois,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionMoisIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $BaremesTable _baremeIdTable(_$AppDatabase db) =>
      db.baremes.createAlias(
        $_aliasNameGenerator(db.obligationMensuelles.baremeId, db.baremes.id),
      );

  $$BaremesTableProcessedTableManager get baremeId {
    final $_column = $_itemColumn<int>('bareme_id')!;

    final manager = $$BaremesTableTableManager(
      $_db,
      $_db.baremes,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_baremeIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$ObligationLignesTable, List<ObligationLigneRow>>
  _obligationLignesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.obligationLignes,
    aliasName: $_aliasNameGenerator(
      db.obligationMensuelles.id,
      db.obligationLignes.obligationId,
    ),
  );

  $$ObligationLignesTableProcessedTableManager get obligationLignesRefs {
    final manager = $$ObligationLignesTableTableManager(
      $_db,
      $_db.obligationLignes,
    ).filter((f) => f.obligationId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _obligationLignesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $AjustementsObligationsTable,
    List<AjustementObligationRow>
  >
  _ajustementsObligationsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.ajustementsObligations,
        aliasName: $_aliasNameGenerator(
          db.obligationMensuelles.id,
          db.ajustementsObligations.obligationId,
        ),
      );

  $$AjustementsObligationsTableProcessedTableManager
  get ajustementsObligationsRefs {
    final manager = $$AjustementsObligationsTableTableManager(
      $_db,
      $_db.ajustementsObligations,
    ).filter((f) => f.obligationId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _ajustementsObligationsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ImputationsTable, List<ImputationRow>>
  _imputationsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.imputations,
    aliasName: $_aliasNameGenerator(
      db.obligationMensuelles.id,
      db.imputations.obligationId,
    ),
  );

  $$ImputationsTableProcessedTableManager get imputationsRefs {
    final manager = $$ImputationsTableTableManager(
      $_db,
      $_db.imputations,
    ).filter((f) => f.obligationId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_imputationsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ObligationMensuellesTableFilterComposer
    extends Composer<_$AppDatabase, $ObligationMensuellesTable> {
  $$ObligationMensuellesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get effectif => $composableBuilder(
    column: $table.effectif,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get montantDue => $composableBuilder(
    column: $table.montantDue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get montantPaye => $composableBuilder(
    column: $table.montantPaye,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<StatutObligation, StatutObligation, String>
  get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  $$AdhesionCotisationsTableFilterComposer get adhesionCotisationId {
    final $$AdhesionCotisationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.adhesionCotisationId,
      referencedTable: $db.adhesionCotisations,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AdhesionCotisationsTableFilterComposer(
            $db: $db,
            $table: $db.adhesionCotisations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SessionMoisTableFilterComposer get sessionMoisId {
    final $$SessionMoisTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionMoisId,
      referencedTable: $db.sessionMois,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionMoisTableFilterComposer(
            $db: $db,
            $table: $db.sessionMois,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BaremesTableFilterComposer get baremeId {
    final $$BaremesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.baremeId,
      referencedTable: $db.baremes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BaremesTableFilterComposer(
            $db: $db,
            $table: $db.baremes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> obligationLignesRefs(
    Expression<bool> Function($$ObligationLignesTableFilterComposer f) f,
  ) {
    final $$ObligationLignesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.obligationLignes,
      getReferencedColumn: (t) => t.obligationId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ObligationLignesTableFilterComposer(
            $db: $db,
            $table: $db.obligationLignes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> ajustementsObligationsRefs(
    Expression<bool> Function($$AjustementsObligationsTableFilterComposer f) f,
  ) {
    final $$AjustementsObligationsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.ajustementsObligations,
          getReferencedColumn: (t) => t.obligationId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$AjustementsObligationsTableFilterComposer(
                $db: $db,
                $table: $db.ajustementsObligations,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> imputationsRefs(
    Expression<bool> Function($$ImputationsTableFilterComposer f) f,
  ) {
    final $$ImputationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.imputations,
      getReferencedColumn: (t) => t.obligationId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ImputationsTableFilterComposer(
            $db: $db,
            $table: $db.imputations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ObligationMensuellesTableOrderingComposer
    extends Composer<_$AppDatabase, $ObligationMensuellesTable> {
  $$ObligationMensuellesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get effectif => $composableBuilder(
    column: $table.effectif,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get montantDue => $composableBuilder(
    column: $table.montantDue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get montantPaye => $composableBuilder(
    column: $table.montantPaye,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnOrderings(column),
  );

  $$AdhesionCotisationsTableOrderingComposer get adhesionCotisationId {
    final $$AdhesionCotisationsTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.adhesionCotisationId,
          referencedTable: $db.adhesionCotisations,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$AdhesionCotisationsTableOrderingComposer(
                $db: $db,
                $table: $db.adhesionCotisations,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  $$SessionMoisTableOrderingComposer get sessionMoisId {
    final $$SessionMoisTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionMoisId,
      referencedTable: $db.sessionMois,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionMoisTableOrderingComposer(
            $db: $db,
            $table: $db.sessionMois,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BaremesTableOrderingComposer get baremeId {
    final $$BaremesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.baremeId,
      referencedTable: $db.baremes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BaremesTableOrderingComposer(
            $db: $db,
            $table: $db.baremes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ObligationMensuellesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ObligationMensuellesTable> {
  $$ObligationMensuellesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get effectif =>
      $composableBuilder(column: $table.effectif, builder: (column) => column);

  GeneratedColumn<int> get montantDue => $composableBuilder(
    column: $table.montantDue,
    builder: (column) => column,
  );

  GeneratedColumn<int> get montantPaye => $composableBuilder(
    column: $table.montantPaye,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<StatutObligation, String> get statut =>
      $composableBuilder(column: $table.statut, builder: (column) => column);

  $$AdhesionCotisationsTableAnnotationComposer get adhesionCotisationId {
    final $$AdhesionCotisationsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.adhesionCotisationId,
          referencedTable: $db.adhesionCotisations,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$AdhesionCotisationsTableAnnotationComposer(
                $db: $db,
                $table: $db.adhesionCotisations,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  $$SessionMoisTableAnnotationComposer get sessionMoisId {
    final $$SessionMoisTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionMoisId,
      referencedTable: $db.sessionMois,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionMoisTableAnnotationComposer(
            $db: $db,
            $table: $db.sessionMois,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BaremesTableAnnotationComposer get baremeId {
    final $$BaremesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.baremeId,
      referencedTable: $db.baremes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BaremesTableAnnotationComposer(
            $db: $db,
            $table: $db.baremes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> obligationLignesRefs<T extends Object>(
    Expression<T> Function($$ObligationLignesTableAnnotationComposer a) f,
  ) {
    final $$ObligationLignesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.obligationLignes,
      getReferencedColumn: (t) => t.obligationId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ObligationLignesTableAnnotationComposer(
            $db: $db,
            $table: $db.obligationLignes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> ajustementsObligationsRefs<T extends Object>(
    Expression<T> Function($$AjustementsObligationsTableAnnotationComposer a) f,
  ) {
    final $$AjustementsObligationsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.ajustementsObligations,
          getReferencedColumn: (t) => t.obligationId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$AjustementsObligationsTableAnnotationComposer(
                $db: $db,
                $table: $db.ajustementsObligations,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> imputationsRefs<T extends Object>(
    Expression<T> Function($$ImputationsTableAnnotationComposer a) f,
  ) {
    final $$ImputationsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.imputations,
      getReferencedColumn: (t) => t.obligationId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ImputationsTableAnnotationComposer(
            $db: $db,
            $table: $db.imputations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ObligationMensuellesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ObligationMensuellesTable,
          ObligationMensuelleRow,
          $$ObligationMensuellesTableFilterComposer,
          $$ObligationMensuellesTableOrderingComposer,
          $$ObligationMensuellesTableAnnotationComposer,
          $$ObligationMensuellesTableCreateCompanionBuilder,
          $$ObligationMensuellesTableUpdateCompanionBuilder,
          (ObligationMensuelleRow, $$ObligationMensuellesTableReferences),
          ObligationMensuelleRow,
          PrefetchHooks Function({
            bool adhesionCotisationId,
            bool sessionMoisId,
            bool baremeId,
            bool obligationLignesRefs,
            bool ajustementsObligationsRefs,
            bool imputationsRefs,
          })
        > {
  $$ObligationMensuellesTableTableManager(
    _$AppDatabase db,
    $ObligationMensuellesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ObligationMensuellesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ObligationMensuellesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ObligationMensuellesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> adhesionCotisationId = const Value.absent(),
                Value<int> sessionMoisId = const Value.absent(),
                Value<int> baremeId = const Value.absent(),
                Value<int> effectif = const Value.absent(),
                Value<int> montantDue = const Value.absent(),
                Value<int> montantPaye = const Value.absent(),
                Value<StatutObligation> statut = const Value.absent(),
              }) => ObligationMensuellesCompanion(
                id: id,
                adhesionCotisationId: adhesionCotisationId,
                sessionMoisId: sessionMoisId,
                baremeId: baremeId,
                effectif: effectif,
                montantDue: montantDue,
                montantPaye: montantPaye,
                statut: statut,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int adhesionCotisationId,
                required int sessionMoisId,
                required int baremeId,
                required int effectif,
                required int montantDue,
                Value<int> montantPaye = const Value.absent(),
                required StatutObligation statut,
              }) => ObligationMensuellesCompanion.insert(
                id: id,
                adhesionCotisationId: adhesionCotisationId,
                sessionMoisId: sessionMoisId,
                baremeId: baremeId,
                effectif: effectif,
                montantDue: montantDue,
                montantPaye: montantPaye,
                statut: statut,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ObligationMensuellesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                adhesionCotisationId = false,
                sessionMoisId = false,
                baremeId = false,
                obligationLignesRefs = false,
                ajustementsObligationsRefs = false,
                imputationsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (obligationLignesRefs) db.obligationLignes,
                    if (ajustementsObligationsRefs) db.ajustementsObligations,
                    if (imputationsRefs) db.imputations,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (adhesionCotisationId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.adhesionCotisationId,
                                    referencedTable:
                                        $$ObligationMensuellesTableReferences
                                            ._adhesionCotisationIdTable(db),
                                    referencedColumn:
                                        $$ObligationMensuellesTableReferences
                                            ._adhesionCotisationIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (sessionMoisId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.sessionMoisId,
                                    referencedTable:
                                        $$ObligationMensuellesTableReferences
                                            ._sessionMoisIdTable(db),
                                    referencedColumn:
                                        $$ObligationMensuellesTableReferences
                                            ._sessionMoisIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (baremeId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.baremeId,
                                    referencedTable:
                                        $$ObligationMensuellesTableReferences
                                            ._baremeIdTable(db),
                                    referencedColumn:
                                        $$ObligationMensuellesTableReferences
                                            ._baremeIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (obligationLignesRefs)
                        await $_getPrefetchedData<
                          ObligationMensuelleRow,
                          $ObligationMensuellesTable,
                          ObligationLigneRow
                        >(
                          currentTable: table,
                          referencedTable: $$ObligationMensuellesTableReferences
                              ._obligationLignesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ObligationMensuellesTableReferences(
                                db,
                                table,
                                p0,
                              ).obligationLignesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.obligationId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (ajustementsObligationsRefs)
                        await $_getPrefetchedData<
                          ObligationMensuelleRow,
                          $ObligationMensuellesTable,
                          AjustementObligationRow
                        >(
                          currentTable: table,
                          referencedTable: $$ObligationMensuellesTableReferences
                              ._ajustementsObligationsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ObligationMensuellesTableReferences(
                                db,
                                table,
                                p0,
                              ).ajustementsObligationsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.obligationId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (imputationsRefs)
                        await $_getPrefetchedData<
                          ObligationMensuelleRow,
                          $ObligationMensuellesTable,
                          ImputationRow
                        >(
                          currentTable: table,
                          referencedTable: $$ObligationMensuellesTableReferences
                              ._imputationsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ObligationMensuellesTableReferences(
                                db,
                                table,
                                p0,
                              ).imputationsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.obligationId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ObligationMensuellesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ObligationMensuellesTable,
      ObligationMensuelleRow,
      $$ObligationMensuellesTableFilterComposer,
      $$ObligationMensuellesTableOrderingComposer,
      $$ObligationMensuellesTableAnnotationComposer,
      $$ObligationMensuellesTableCreateCompanionBuilder,
      $$ObligationMensuellesTableUpdateCompanionBuilder,
      (ObligationMensuelleRow, $$ObligationMensuellesTableReferences),
      ObligationMensuelleRow,
      PrefetchHooks Function({
        bool adhesionCotisationId,
        bool sessionMoisId,
        bool baremeId,
        bool obligationLignesRefs,
        bool ajustementsObligationsRefs,
        bool imputationsRefs,
      })
    >;
typedef $$ObligationLignesTableCreateCompanionBuilder =
    ObligationLignesCompanion Function({
      Value<int> id,
      required int obligationId,
      Value<int?> membreId,
      required int montant,
      required StatutLigneObligation statut,
      required DateTime cree,
    });
typedef $$ObligationLignesTableUpdateCompanionBuilder =
    ObligationLignesCompanion Function({
      Value<int> id,
      Value<int> obligationId,
      Value<int?> membreId,
      Value<int> montant,
      Value<StatutLigneObligation> statut,
      Value<DateTime> cree,
    });

final class $$ObligationLignesTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $ObligationLignesTable,
          ObligationLigneRow
        > {
  $$ObligationLignesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ObligationMensuellesTable _obligationIdTable(_$AppDatabase db) =>
      db.obligationMensuelles.createAlias(
        $_aliasNameGenerator(
          db.obligationLignes.obligationId,
          db.obligationMensuelles.id,
        ),
      );

  $$ObligationMensuellesTableProcessedTableManager get obligationId {
    final $_column = $_itemColumn<int>('obligation_id')!;

    final manager = $$ObligationMensuellesTableTableManager(
      $_db,
      $_db.obligationMensuelles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_obligationIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $PersonnesTable _membreIdTable(_$AppDatabase db) =>
      db.personnes.createAlias(
        $_aliasNameGenerator(db.obligationLignes.membreId, db.personnes.id),
      );

  $$PersonnesTableProcessedTableManager? get membreId {
    final $_column = $_itemColumn<int>('membre_id');
    if ($_column == null) return null;
    final manager = $$PersonnesTableTableManager(
      $_db,
      $_db.personnes,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_membreIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ObligationLignesTableFilterComposer
    extends Composer<_$AppDatabase, $ObligationLignesTable> {
  $$ObligationLignesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get montant => $composableBuilder(
    column: $table.montant,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<
    StatutLigneObligation,
    StatutLigneObligation,
    String
  >
  get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<DateTime> get cree => $composableBuilder(
    column: $table.cree,
    builder: (column) => ColumnFilters(column),
  );

  $$ObligationMensuellesTableFilterComposer get obligationId {
    final $$ObligationMensuellesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.obligationId,
      referencedTable: $db.obligationMensuelles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ObligationMensuellesTableFilterComposer(
            $db: $db,
            $table: $db.obligationMensuelles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PersonnesTableFilterComposer get membreId {
    final $$PersonnesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.membreId,
      referencedTable: $db.personnes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonnesTableFilterComposer(
            $db: $db,
            $table: $db.personnes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ObligationLignesTableOrderingComposer
    extends Composer<_$AppDatabase, $ObligationLignesTable> {
  $$ObligationLignesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get montant => $composableBuilder(
    column: $table.montant,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get cree => $composableBuilder(
    column: $table.cree,
    builder: (column) => ColumnOrderings(column),
  );

  $$ObligationMensuellesTableOrderingComposer get obligationId {
    final $$ObligationMensuellesTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.obligationId,
          referencedTable: $db.obligationMensuelles,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ObligationMensuellesTableOrderingComposer(
                $db: $db,
                $table: $db.obligationMensuelles,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  $$PersonnesTableOrderingComposer get membreId {
    final $$PersonnesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.membreId,
      referencedTable: $db.personnes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonnesTableOrderingComposer(
            $db: $db,
            $table: $db.personnes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ObligationLignesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ObligationLignesTable> {
  $$ObligationLignesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get montant =>
      $composableBuilder(column: $table.montant, builder: (column) => column);

  GeneratedColumnWithTypeConverter<StatutLigneObligation, String> get statut =>
      $composableBuilder(column: $table.statut, builder: (column) => column);

  GeneratedColumn<DateTime> get cree =>
      $composableBuilder(column: $table.cree, builder: (column) => column);

  $$ObligationMensuellesTableAnnotationComposer get obligationId {
    final $$ObligationMensuellesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.obligationId,
          referencedTable: $db.obligationMensuelles,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ObligationMensuellesTableAnnotationComposer(
                $db: $db,
                $table: $db.obligationMensuelles,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  $$PersonnesTableAnnotationComposer get membreId {
    final $$PersonnesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.membreId,
      referencedTable: $db.personnes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonnesTableAnnotationComposer(
            $db: $db,
            $table: $db.personnes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ObligationLignesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ObligationLignesTable,
          ObligationLigneRow,
          $$ObligationLignesTableFilterComposer,
          $$ObligationLignesTableOrderingComposer,
          $$ObligationLignesTableAnnotationComposer,
          $$ObligationLignesTableCreateCompanionBuilder,
          $$ObligationLignesTableUpdateCompanionBuilder,
          (ObligationLigneRow, $$ObligationLignesTableReferences),
          ObligationLigneRow,
          PrefetchHooks Function({bool obligationId, bool membreId})
        > {
  $$ObligationLignesTableTableManager(
    _$AppDatabase db,
    $ObligationLignesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ObligationLignesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ObligationLignesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ObligationLignesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> obligationId = const Value.absent(),
                Value<int?> membreId = const Value.absent(),
                Value<int> montant = const Value.absent(),
                Value<StatutLigneObligation> statut = const Value.absent(),
                Value<DateTime> cree = const Value.absent(),
              }) => ObligationLignesCompanion(
                id: id,
                obligationId: obligationId,
                membreId: membreId,
                montant: montant,
                statut: statut,
                cree: cree,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int obligationId,
                Value<int?> membreId = const Value.absent(),
                required int montant,
                required StatutLigneObligation statut,
                required DateTime cree,
              }) => ObligationLignesCompanion.insert(
                id: id,
                obligationId: obligationId,
                membreId: membreId,
                montant: montant,
                statut: statut,
                cree: cree,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ObligationLignesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({obligationId = false, membreId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (obligationId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.obligationId,
                                referencedTable:
                                    $$ObligationLignesTableReferences
                                        ._obligationIdTable(db),
                                referencedColumn:
                                    $$ObligationLignesTableReferences
                                        ._obligationIdTable(db)
                                        .id,
                              )
                              as T;
                    }
                    if (membreId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.membreId,
                                referencedTable:
                                    $$ObligationLignesTableReferences
                                        ._membreIdTable(db),
                                referencedColumn:
                                    $$ObligationLignesTableReferences
                                        ._membreIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ObligationLignesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ObligationLignesTable,
      ObligationLigneRow,
      $$ObligationLignesTableFilterComposer,
      $$ObligationLignesTableOrderingComposer,
      $$ObligationLignesTableAnnotationComposer,
      $$ObligationLignesTableCreateCompanionBuilder,
      $$ObligationLignesTableUpdateCompanionBuilder,
      (ObligationLigneRow, $$ObligationLignesTableReferences),
      ObligationLigneRow,
      PrefetchHooks Function({bool obligationId, bool membreId})
    >;
typedef $$UtilisateursTableCreateCompanionBuilder =
    UtilisateursCompanion Function({
      Value<int> id,
      required String nom,
      required RoleUtilisateur role,
      Value<String?> pinStock,
      required DateTime dateCreation,
    });
typedef $$UtilisateursTableUpdateCompanionBuilder =
    UtilisateursCompanion Function({
      Value<int> id,
      Value<String> nom,
      Value<RoleUtilisateur> role,
      Value<String?> pinStock,
      Value<DateTime> dateCreation,
    });

final class $$UtilisateursTableReferences
    extends BaseReferences<_$AppDatabase, $UtilisateursTable, UtilisateurRow> {
  $$UtilisateursTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$DecaissementsTable, List<DecaissementRow>>
  _decaissementsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.decaissements,
    aliasName: $_aliasNameGenerator(
      db.utilisateurs.id,
      db.decaissements.traitePar,
    ),
  );

  $$DecaissementsTableProcessedTableManager get decaissementsRefs {
    final manager = $$DecaissementsTableTableManager(
      $_db,
      $_db.decaissements,
    ).filter((f) => f.traitePar.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_decaissementsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$VersementsTable, List<VersementRow>>
  _versementsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.versements,
    aliasName: $_aliasNameGenerator(
      db.utilisateurs.id,
      db.versements.encaissePar,
    ),
  );

  $$VersementsTableProcessedTableManager get versementsRefs {
    final manager = $$VersementsTableTableManager(
      $_db,
      $_db.versements,
    ).filter((f) => f.encaissePar.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_versementsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$UtilisateursTableFilterComposer
    extends Composer<_$AppDatabase, $UtilisateursTable> {
  $$UtilisateursTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nom => $composableBuilder(
    column: $table.nom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<RoleUtilisateur, RoleUtilisateur, String>
  get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get pinStock => $composableBuilder(
    column: $table.pinStock,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dateCreation => $composableBuilder(
    column: $table.dateCreation,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> decaissementsRefs(
    Expression<bool> Function($$DecaissementsTableFilterComposer f) f,
  ) {
    final $$DecaissementsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.decaissements,
      getReferencedColumn: (t) => t.traitePar,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecaissementsTableFilterComposer(
            $db: $db,
            $table: $db.decaissements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> versementsRefs(
    Expression<bool> Function($$VersementsTableFilterComposer f) f,
  ) {
    final $$VersementsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.versements,
      getReferencedColumn: (t) => t.encaissePar,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VersementsTableFilterComposer(
            $db: $db,
            $table: $db.versements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$UtilisateursTableOrderingComposer
    extends Composer<_$AppDatabase, $UtilisateursTable> {
  $$UtilisateursTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nom => $composableBuilder(
    column: $table.nom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pinStock => $composableBuilder(
    column: $table.pinStock,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dateCreation => $composableBuilder(
    column: $table.dateCreation,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UtilisateursTableAnnotationComposer
    extends Composer<_$AppDatabase, $UtilisateursTable> {
  $$UtilisateursTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nom =>
      $composableBuilder(column: $table.nom, builder: (column) => column);

  GeneratedColumnWithTypeConverter<RoleUtilisateur, String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<String> get pinStock =>
      $composableBuilder(column: $table.pinStock, builder: (column) => column);

  GeneratedColumn<DateTime> get dateCreation => $composableBuilder(
    column: $table.dateCreation,
    builder: (column) => column,
  );

  Expression<T> decaissementsRefs<T extends Object>(
    Expression<T> Function($$DecaissementsTableAnnotationComposer a) f,
  ) {
    final $$DecaissementsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.decaissements,
      getReferencedColumn: (t) => t.traitePar,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecaissementsTableAnnotationComposer(
            $db: $db,
            $table: $db.decaissements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> versementsRefs<T extends Object>(
    Expression<T> Function($$VersementsTableAnnotationComposer a) f,
  ) {
    final $$VersementsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.versements,
      getReferencedColumn: (t) => t.encaissePar,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VersementsTableAnnotationComposer(
            $db: $db,
            $table: $db.versements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$UtilisateursTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $UtilisateursTable,
          UtilisateurRow,
          $$UtilisateursTableFilterComposer,
          $$UtilisateursTableOrderingComposer,
          $$UtilisateursTableAnnotationComposer,
          $$UtilisateursTableCreateCompanionBuilder,
          $$UtilisateursTableUpdateCompanionBuilder,
          (UtilisateurRow, $$UtilisateursTableReferences),
          UtilisateurRow,
          PrefetchHooks Function({bool decaissementsRefs, bool versementsRefs})
        > {
  $$UtilisateursTableTableManager(_$AppDatabase db, $UtilisateursTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UtilisateursTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UtilisateursTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UtilisateursTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> nom = const Value.absent(),
                Value<RoleUtilisateur> role = const Value.absent(),
                Value<String?> pinStock = const Value.absent(),
                Value<DateTime> dateCreation = const Value.absent(),
              }) => UtilisateursCompanion(
                id: id,
                nom: nom,
                role: role,
                pinStock: pinStock,
                dateCreation: dateCreation,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String nom,
                required RoleUtilisateur role,
                Value<String?> pinStock = const Value.absent(),
                required DateTime dateCreation,
              }) => UtilisateursCompanion.insert(
                id: id,
                nom: nom,
                role: role,
                pinStock: pinStock,
                dateCreation: dateCreation,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$UtilisateursTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({decaissementsRefs = false, versementsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (decaissementsRefs) db.decaissements,
                    if (versementsRefs) db.versements,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (decaissementsRefs)
                        await $_getPrefetchedData<
                          UtilisateurRow,
                          $UtilisateursTable,
                          DecaissementRow
                        >(
                          currentTable: table,
                          referencedTable: $$UtilisateursTableReferences
                              ._decaissementsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$UtilisateursTableReferences(
                                db,
                                table,
                                p0,
                              ).decaissementsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.traitePar == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (versementsRefs)
                        await $_getPrefetchedData<
                          UtilisateurRow,
                          $UtilisateursTable,
                          VersementRow
                        >(
                          currentTable: table,
                          referencedTable: $$UtilisateursTableReferences
                              ._versementsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$UtilisateursTableReferences(
                                db,
                                table,
                                p0,
                              ).versementsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.encaissePar == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$UtilisateursTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $UtilisateursTable,
      UtilisateurRow,
      $$UtilisateursTableFilterComposer,
      $$UtilisateursTableOrderingComposer,
      $$UtilisateursTableAnnotationComposer,
      $$UtilisateursTableCreateCompanionBuilder,
      $$UtilisateursTableUpdateCompanionBuilder,
      (UtilisateurRow, $$UtilisateursTableReferences),
      UtilisateurRow,
      PrefetchHooks Function({bool decaissementsRefs, bool versementsRefs})
    >;
typedef $$DecaissementsTableCreateCompanionBuilder =
    DecaissementsCompanion Function({
      Value<int> id,
      required int sessionId,
      required int familleId,
      required int montant,
      required MotifDecaissement motif,
      required DateTime date,
      required int traitePar,
      required StatutEcriture statut,
      Value<String?> note,
      Value<int?> remplaceId,
    });
typedef $$DecaissementsTableUpdateCompanionBuilder =
    DecaissementsCompanion Function({
      Value<int> id,
      Value<int> sessionId,
      Value<int> familleId,
      Value<int> montant,
      Value<MotifDecaissement> motif,
      Value<DateTime> date,
      Value<int> traitePar,
      Value<StatutEcriture> statut,
      Value<String?> note,
      Value<int?> remplaceId,
    });

final class $$DecaissementsTableReferences
    extends
        BaseReferences<_$AppDatabase, $DecaissementsTable, DecaissementRow> {
  $$DecaissementsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $SessionsTable _sessionIdTable(_$AppDatabase db) =>
      db.sessions.createAlias(
        $_aliasNameGenerator(db.decaissements.sessionId, db.sessions.id),
      );

  $$SessionsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<int>('session_id')!;

    final manager = $$SessionsTableTableManager(
      $_db,
      $_db.sessions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $FamillesTable _familleIdTable(_$AppDatabase db) =>
      db.familles.createAlias(
        $_aliasNameGenerator(db.decaissements.familleId, db.familles.id),
      );

  $$FamillesTableProcessedTableManager get familleId {
    final $_column = $_itemColumn<int>('famille_id')!;

    final manager = $$FamillesTableTableManager(
      $_db,
      $_db.familles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_familleIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $UtilisateursTable _traiteParTable(_$AppDatabase db) =>
      db.utilisateurs.createAlias(
        $_aliasNameGenerator(db.decaissements.traitePar, db.utilisateurs.id),
      );

  $$UtilisateursTableProcessedTableManager get traitePar {
    final $_column = $_itemColumn<int>('traite_par')!;

    final manager = $$UtilisateursTableTableManager(
      $_db,
      $_db.utilisateurs,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_traiteParTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $DecaissementsTable _remplaceIdTable(_$AppDatabase db) =>
      db.decaissements.createAlias(
        $_aliasNameGenerator(db.decaissements.remplaceId, db.decaissements.id),
      );

  $$DecaissementsTableProcessedTableManager? get remplaceId {
    final $_column = $_itemColumn<int>('remplace_id');
    if ($_column == null) return null;
    final manager = $$DecaissementsTableTableManager(
      $_db,
      $_db.decaissements,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_remplaceIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<
    $AjustementsObligationsTable,
    List<AjustementObligationRow>
  >
  _ajustementsObligationsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.ajustementsObligations,
        aliasName: $_aliasNameGenerator(
          db.decaissements.id,
          db.ajustementsObligations.decaissementId,
        ),
      );

  $$AjustementsObligationsTableProcessedTableManager
  get ajustementsObligationsRefs {
    final manager = $$AjustementsObligationsTableTableManager(
      $_db,
      $_db.ajustementsObligations,
    ).filter((f) => f.decaissementId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _ajustementsObligationsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $DecaissementBeneficiairesTable,
    List<DecaissementBeneficiaireRow>
  >
  _decaissementBeneficiairesRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.decaissementBeneficiaires,
        aliasName: $_aliasNameGenerator(
          db.decaissements.id,
          db.decaissementBeneficiaires.decaissementId,
        ),
      );

  $$DecaissementBeneficiairesTableProcessedTableManager
  get decaissementBeneficiairesRefs {
    final manager = $$DecaissementBeneficiairesTableTableManager(
      $_db,
      $_db.decaissementBeneficiaires,
    ).filter((f) => f.decaissementId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _decaissementBeneficiairesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$DecaissementsTableFilterComposer
    extends Composer<_$AppDatabase, $DecaissementsTable> {
  $$DecaissementsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get montant => $composableBuilder(
    column: $table.montant,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<MotifDecaissement, MotifDecaissement, String>
  get motif => $composableBuilder(
    column: $table.motif,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<StatutEcriture, StatutEcriture, String>
  get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  $$SessionsTableFilterComposer get sessionId {
    final $$SessionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableFilterComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$FamillesTableFilterComposer get familleId {
    final $$FamillesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.familleId,
      referencedTable: $db.familles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FamillesTableFilterComposer(
            $db: $db,
            $table: $db.familles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$UtilisateursTableFilterComposer get traitePar {
    final $$UtilisateursTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.traitePar,
      referencedTable: $db.utilisateurs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$UtilisateursTableFilterComposer(
            $db: $db,
            $table: $db.utilisateurs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$DecaissementsTableFilterComposer get remplaceId {
    final $$DecaissementsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.remplaceId,
      referencedTable: $db.decaissements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecaissementsTableFilterComposer(
            $db: $db,
            $table: $db.decaissements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> ajustementsObligationsRefs(
    Expression<bool> Function($$AjustementsObligationsTableFilterComposer f) f,
  ) {
    final $$AjustementsObligationsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.ajustementsObligations,
          getReferencedColumn: (t) => t.decaissementId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$AjustementsObligationsTableFilterComposer(
                $db: $db,
                $table: $db.ajustementsObligations,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> decaissementBeneficiairesRefs(
    Expression<bool> Function($$DecaissementBeneficiairesTableFilterComposer f)
    f,
  ) {
    final $$DecaissementBeneficiairesTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.decaissementBeneficiaires,
          getReferencedColumn: (t) => t.decaissementId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$DecaissementBeneficiairesTableFilterComposer(
                $db: $db,
                $table: $db.decaissementBeneficiaires,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$DecaissementsTableOrderingComposer
    extends Composer<_$AppDatabase, $DecaissementsTable> {
  $$DecaissementsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get montant => $composableBuilder(
    column: $table.montant,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get motif => $composableBuilder(
    column: $table.motif,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  $$SessionsTableOrderingComposer get sessionId {
    final $$SessionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableOrderingComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$FamillesTableOrderingComposer get familleId {
    final $$FamillesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.familleId,
      referencedTable: $db.familles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FamillesTableOrderingComposer(
            $db: $db,
            $table: $db.familles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$UtilisateursTableOrderingComposer get traitePar {
    final $$UtilisateursTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.traitePar,
      referencedTable: $db.utilisateurs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$UtilisateursTableOrderingComposer(
            $db: $db,
            $table: $db.utilisateurs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$DecaissementsTableOrderingComposer get remplaceId {
    final $$DecaissementsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.remplaceId,
      referencedTable: $db.decaissements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecaissementsTableOrderingComposer(
            $db: $db,
            $table: $db.decaissements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DecaissementsTableAnnotationComposer
    extends Composer<_$AppDatabase, $DecaissementsTable> {
  $$DecaissementsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get montant =>
      $composableBuilder(column: $table.montant, builder: (column) => column);

  GeneratedColumnWithTypeConverter<MotifDecaissement, String> get motif =>
      $composableBuilder(column: $table.motif, builder: (column) => column);

  GeneratedColumn<DateTime> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumnWithTypeConverter<StatutEcriture, String> get statut =>
      $composableBuilder(column: $table.statut, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  $$SessionsTableAnnotationComposer get sessionId {
    final $$SessionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableAnnotationComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$FamillesTableAnnotationComposer get familleId {
    final $$FamillesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.familleId,
      referencedTable: $db.familles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FamillesTableAnnotationComposer(
            $db: $db,
            $table: $db.familles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$UtilisateursTableAnnotationComposer get traitePar {
    final $$UtilisateursTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.traitePar,
      referencedTable: $db.utilisateurs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$UtilisateursTableAnnotationComposer(
            $db: $db,
            $table: $db.utilisateurs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$DecaissementsTableAnnotationComposer get remplaceId {
    final $$DecaissementsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.remplaceId,
      referencedTable: $db.decaissements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecaissementsTableAnnotationComposer(
            $db: $db,
            $table: $db.decaissements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> ajustementsObligationsRefs<T extends Object>(
    Expression<T> Function($$AjustementsObligationsTableAnnotationComposer a) f,
  ) {
    final $$AjustementsObligationsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.ajustementsObligations,
          getReferencedColumn: (t) => t.decaissementId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$AjustementsObligationsTableAnnotationComposer(
                $db: $db,
                $table: $db.ajustementsObligations,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> decaissementBeneficiairesRefs<T extends Object>(
    Expression<T> Function($$DecaissementBeneficiairesTableAnnotationComposer a)
    f,
  ) {
    final $$DecaissementBeneficiairesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.decaissementBeneficiaires,
          getReferencedColumn: (t) => t.decaissementId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$DecaissementBeneficiairesTableAnnotationComposer(
                $db: $db,
                $table: $db.decaissementBeneficiaires,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$DecaissementsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DecaissementsTable,
          DecaissementRow,
          $$DecaissementsTableFilterComposer,
          $$DecaissementsTableOrderingComposer,
          $$DecaissementsTableAnnotationComposer,
          $$DecaissementsTableCreateCompanionBuilder,
          $$DecaissementsTableUpdateCompanionBuilder,
          (DecaissementRow, $$DecaissementsTableReferences),
          DecaissementRow,
          PrefetchHooks Function({
            bool sessionId,
            bool familleId,
            bool traitePar,
            bool remplaceId,
            bool ajustementsObligationsRefs,
            bool decaissementBeneficiairesRefs,
          })
        > {
  $$DecaissementsTableTableManager(_$AppDatabase db, $DecaissementsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DecaissementsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DecaissementsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DecaissementsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> sessionId = const Value.absent(),
                Value<int> familleId = const Value.absent(),
                Value<int> montant = const Value.absent(),
                Value<MotifDecaissement> motif = const Value.absent(),
                Value<DateTime> date = const Value.absent(),
                Value<int> traitePar = const Value.absent(),
                Value<StatutEcriture> statut = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int?> remplaceId = const Value.absent(),
              }) => DecaissementsCompanion(
                id: id,
                sessionId: sessionId,
                familleId: familleId,
                montant: montant,
                motif: motif,
                date: date,
                traitePar: traitePar,
                statut: statut,
                note: note,
                remplaceId: remplaceId,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int sessionId,
                required int familleId,
                required int montant,
                required MotifDecaissement motif,
                required DateTime date,
                required int traitePar,
                required StatutEcriture statut,
                Value<String?> note = const Value.absent(),
                Value<int?> remplaceId = const Value.absent(),
              }) => DecaissementsCompanion.insert(
                id: id,
                sessionId: sessionId,
                familleId: familleId,
                montant: montant,
                motif: motif,
                date: date,
                traitePar: traitePar,
                statut: statut,
                note: note,
                remplaceId: remplaceId,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$DecaissementsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                sessionId = false,
                familleId = false,
                traitePar = false,
                remplaceId = false,
                ajustementsObligationsRefs = false,
                decaissementBeneficiairesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (ajustementsObligationsRefs) db.ajustementsObligations,
                    if (decaissementBeneficiairesRefs)
                      db.decaissementBeneficiaires,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (sessionId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.sessionId,
                                    referencedTable:
                                        $$DecaissementsTableReferences
                                            ._sessionIdTable(db),
                                    referencedColumn:
                                        $$DecaissementsTableReferences
                                            ._sessionIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (familleId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.familleId,
                                    referencedTable:
                                        $$DecaissementsTableReferences
                                            ._familleIdTable(db),
                                    referencedColumn:
                                        $$DecaissementsTableReferences
                                            ._familleIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (traitePar) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.traitePar,
                                    referencedTable:
                                        $$DecaissementsTableReferences
                                            ._traiteParTable(db),
                                    referencedColumn:
                                        $$DecaissementsTableReferences
                                            ._traiteParTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (remplaceId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.remplaceId,
                                    referencedTable:
                                        $$DecaissementsTableReferences
                                            ._remplaceIdTable(db),
                                    referencedColumn:
                                        $$DecaissementsTableReferences
                                            ._remplaceIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (ajustementsObligationsRefs)
                        await $_getPrefetchedData<
                          DecaissementRow,
                          $DecaissementsTable,
                          AjustementObligationRow
                        >(
                          currentTable: table,
                          referencedTable: $$DecaissementsTableReferences
                              ._ajustementsObligationsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$DecaissementsTableReferences(
                                db,
                                table,
                                p0,
                              ).ajustementsObligationsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.decaissementId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (decaissementBeneficiairesRefs)
                        await $_getPrefetchedData<
                          DecaissementRow,
                          $DecaissementsTable,
                          DecaissementBeneficiaireRow
                        >(
                          currentTable: table,
                          referencedTable: $$DecaissementsTableReferences
                              ._decaissementBeneficiairesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$DecaissementsTableReferences(
                                db,
                                table,
                                p0,
                              ).decaissementBeneficiairesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.decaissementId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$DecaissementsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DecaissementsTable,
      DecaissementRow,
      $$DecaissementsTableFilterComposer,
      $$DecaissementsTableOrderingComposer,
      $$DecaissementsTableAnnotationComposer,
      $$DecaissementsTableCreateCompanionBuilder,
      $$DecaissementsTableUpdateCompanionBuilder,
      (DecaissementRow, $$DecaissementsTableReferences),
      DecaissementRow,
      PrefetchHooks Function({
        bool sessionId,
        bool familleId,
        bool traitePar,
        bool remplaceId,
        bool ajustementsObligationsRefs,
        bool decaissementBeneficiairesRefs,
      })
    >;
typedef $$AjustementsObligationsTableCreateCompanionBuilder =
    AjustementsObligationsCompanion Function({
      Value<int> id,
      required int obligationId,
      required int montant,
      required String motif,
      required DateTime date,
      required int auteur,
      Value<int?> decaissementId,
      required StatutEcriture statut,
    });
typedef $$AjustementsObligationsTableUpdateCompanionBuilder =
    AjustementsObligationsCompanion Function({
      Value<int> id,
      Value<int> obligationId,
      Value<int> montant,
      Value<String> motif,
      Value<DateTime> date,
      Value<int> auteur,
      Value<int?> decaissementId,
      Value<StatutEcriture> statut,
    });

final class $$AjustementsObligationsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $AjustementsObligationsTable,
          AjustementObligationRow
        > {
  $$AjustementsObligationsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ObligationMensuellesTable _obligationIdTable(_$AppDatabase db) =>
      db.obligationMensuelles.createAlias(
        $_aliasNameGenerator(
          db.ajustementsObligations.obligationId,
          db.obligationMensuelles.id,
        ),
      );

  $$ObligationMensuellesTableProcessedTableManager get obligationId {
    final $_column = $_itemColumn<int>('obligation_id')!;

    final manager = $$ObligationMensuellesTableTableManager(
      $_db,
      $_db.obligationMensuelles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_obligationIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $DecaissementsTable _decaissementIdTable(_$AppDatabase db) =>
      db.decaissements.createAlias(
        $_aliasNameGenerator(
          db.ajustementsObligations.decaissementId,
          db.decaissements.id,
        ),
      );

  $$DecaissementsTableProcessedTableManager? get decaissementId {
    final $_column = $_itemColumn<int>('decaissement_id');
    if ($_column == null) return null;
    final manager = $$DecaissementsTableTableManager(
      $_db,
      $_db.decaissements,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_decaissementIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$AjustementsObligationsTableFilterComposer
    extends Composer<_$AppDatabase, $AjustementsObligationsTable> {
  $$AjustementsObligationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get montant => $composableBuilder(
    column: $table.montant,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get motif => $composableBuilder(
    column: $table.motif,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get auteur => $composableBuilder(
    column: $table.auteur,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<StatutEcriture, StatutEcriture, String>
  get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  $$ObligationMensuellesTableFilterComposer get obligationId {
    final $$ObligationMensuellesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.obligationId,
      referencedTable: $db.obligationMensuelles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ObligationMensuellesTableFilterComposer(
            $db: $db,
            $table: $db.obligationMensuelles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$DecaissementsTableFilterComposer get decaissementId {
    final $$DecaissementsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.decaissementId,
      referencedTable: $db.decaissements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecaissementsTableFilterComposer(
            $db: $db,
            $table: $db.decaissements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AjustementsObligationsTableOrderingComposer
    extends Composer<_$AppDatabase, $AjustementsObligationsTable> {
  $$AjustementsObligationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get montant => $composableBuilder(
    column: $table.montant,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get motif => $composableBuilder(
    column: $table.motif,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get auteur => $composableBuilder(
    column: $table.auteur,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnOrderings(column),
  );

  $$ObligationMensuellesTableOrderingComposer get obligationId {
    final $$ObligationMensuellesTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.obligationId,
          referencedTable: $db.obligationMensuelles,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ObligationMensuellesTableOrderingComposer(
                $db: $db,
                $table: $db.obligationMensuelles,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  $$DecaissementsTableOrderingComposer get decaissementId {
    final $$DecaissementsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.decaissementId,
      referencedTable: $db.decaissements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecaissementsTableOrderingComposer(
            $db: $db,
            $table: $db.decaissements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AjustementsObligationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AjustementsObligationsTable> {
  $$AjustementsObligationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get montant =>
      $composableBuilder(column: $table.montant, builder: (column) => column);

  GeneratedColumn<String> get motif =>
      $composableBuilder(column: $table.motif, builder: (column) => column);

  GeneratedColumn<DateTime> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<int> get auteur =>
      $composableBuilder(column: $table.auteur, builder: (column) => column);

  GeneratedColumnWithTypeConverter<StatutEcriture, String> get statut =>
      $composableBuilder(column: $table.statut, builder: (column) => column);

  $$ObligationMensuellesTableAnnotationComposer get obligationId {
    final $$ObligationMensuellesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.obligationId,
          referencedTable: $db.obligationMensuelles,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ObligationMensuellesTableAnnotationComposer(
                $db: $db,
                $table: $db.obligationMensuelles,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }

  $$DecaissementsTableAnnotationComposer get decaissementId {
    final $$DecaissementsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.decaissementId,
      referencedTable: $db.decaissements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecaissementsTableAnnotationComposer(
            $db: $db,
            $table: $db.decaissements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AjustementsObligationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AjustementsObligationsTable,
          AjustementObligationRow,
          $$AjustementsObligationsTableFilterComposer,
          $$AjustementsObligationsTableOrderingComposer,
          $$AjustementsObligationsTableAnnotationComposer,
          $$AjustementsObligationsTableCreateCompanionBuilder,
          $$AjustementsObligationsTableUpdateCompanionBuilder,
          (AjustementObligationRow, $$AjustementsObligationsTableReferences),
          AjustementObligationRow,
          PrefetchHooks Function({bool obligationId, bool decaissementId})
        > {
  $$AjustementsObligationsTableTableManager(
    _$AppDatabase db,
    $AjustementsObligationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AjustementsObligationsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$AjustementsObligationsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$AjustementsObligationsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> obligationId = const Value.absent(),
                Value<int> montant = const Value.absent(),
                Value<String> motif = const Value.absent(),
                Value<DateTime> date = const Value.absent(),
                Value<int> auteur = const Value.absent(),
                Value<int?> decaissementId = const Value.absent(),
                Value<StatutEcriture> statut = const Value.absent(),
              }) => AjustementsObligationsCompanion(
                id: id,
                obligationId: obligationId,
                montant: montant,
                motif: motif,
                date: date,
                auteur: auteur,
                decaissementId: decaissementId,
                statut: statut,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int obligationId,
                required int montant,
                required String motif,
                required DateTime date,
                required int auteur,
                Value<int?> decaissementId = const Value.absent(),
                required StatutEcriture statut,
              }) => AjustementsObligationsCompanion.insert(
                id: id,
                obligationId: obligationId,
                montant: montant,
                motif: motif,
                date: date,
                auteur: auteur,
                decaissementId: decaissementId,
                statut: statut,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$AjustementsObligationsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({obligationId = false, decaissementId = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (obligationId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.obligationId,
                                    referencedTable:
                                        $$AjustementsObligationsTableReferences
                                            ._obligationIdTable(db),
                                    referencedColumn:
                                        $$AjustementsObligationsTableReferences
                                            ._obligationIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (decaissementId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.decaissementId,
                                    referencedTable:
                                        $$AjustementsObligationsTableReferences
                                            ._decaissementIdTable(db),
                                    referencedColumn:
                                        $$AjustementsObligationsTableReferences
                                            ._decaissementIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [];
                  },
                );
              },
        ),
      );
}

typedef $$AjustementsObligationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AjustementsObligationsTable,
      AjustementObligationRow,
      $$AjustementsObligationsTableFilterComposer,
      $$AjustementsObligationsTableOrderingComposer,
      $$AjustementsObligationsTableAnnotationComposer,
      $$AjustementsObligationsTableCreateCompanionBuilder,
      $$AjustementsObligationsTableUpdateCompanionBuilder,
      (AjustementObligationRow, $$AjustementsObligationsTableReferences),
      AjustementObligationRow,
      PrefetchHooks Function({bool obligationId, bool decaissementId})
    >;
typedef $$VersementsTableCreateCompanionBuilder =
    VersementsCompanion Function({
      Value<int> id,
      required int familleId,
      required int payeurPersonneId,
      required int montant,
      required DateTime date,
      Value<String?> transactionRef,
      required int encaissePar,
      required StatutEcriture statut,
      Value<int?> remplaceId,
    });
typedef $$VersementsTableUpdateCompanionBuilder =
    VersementsCompanion Function({
      Value<int> id,
      Value<int> familleId,
      Value<int> payeurPersonneId,
      Value<int> montant,
      Value<DateTime> date,
      Value<String?> transactionRef,
      Value<int> encaissePar,
      Value<StatutEcriture> statut,
      Value<int?> remplaceId,
    });

final class $$VersementsTableReferences
    extends BaseReferences<_$AppDatabase, $VersementsTable, VersementRow> {
  $$VersementsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $FamillesTable _familleIdTable(_$AppDatabase db) =>
      db.familles.createAlias(
        $_aliasNameGenerator(db.versements.familleId, db.familles.id),
      );

  $$FamillesTableProcessedTableManager get familleId {
    final $_column = $_itemColumn<int>('famille_id')!;

    final manager = $$FamillesTableTableManager(
      $_db,
      $_db.familles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_familleIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $PersonnesTable _payeurPersonneIdTable(_$AppDatabase db) =>
      db.personnes.createAlias(
        $_aliasNameGenerator(db.versements.payeurPersonneId, db.personnes.id),
      );

  $$PersonnesTableProcessedTableManager get payeurPersonneId {
    final $_column = $_itemColumn<int>('payeur_personne_id')!;

    final manager = $$PersonnesTableTableManager(
      $_db,
      $_db.personnes,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_payeurPersonneIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $UtilisateursTable _encaisseParTable(_$AppDatabase db) =>
      db.utilisateurs.createAlias(
        $_aliasNameGenerator(db.versements.encaissePar, db.utilisateurs.id),
      );

  $$UtilisateursTableProcessedTableManager get encaissePar {
    final $_column = $_itemColumn<int>('encaisse_par')!;

    final manager = $$UtilisateursTableTableManager(
      $_db,
      $_db.utilisateurs,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_encaisseParTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $VersementsTable _remplaceIdTable(_$AppDatabase db) =>
      db.versements.createAlias(
        $_aliasNameGenerator(db.versements.remplaceId, db.versements.id),
      );

  $$VersementsTableProcessedTableManager? get remplaceId {
    final $_column = $_itemColumn<int>('remplace_id');
    if ($_column == null) return null;
    final manager = $$VersementsTableTableManager(
      $_db,
      $_db.versements,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_remplaceIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$ImputationsTable, List<ImputationRow>>
  _imputationsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.imputations,
    aliasName: $_aliasNameGenerator(
      db.versements.id,
      db.imputations.versementId,
    ),
  );

  $$ImputationsTableProcessedTableManager get imputationsRefs {
    final manager = $$ImputationsTableTableManager(
      $_db,
      $_db.imputations,
    ).filter((f) => f.versementId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_imputationsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$VersementsTableFilterComposer
    extends Composer<_$AppDatabase, $VersementsTable> {
  $$VersementsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get montant => $composableBuilder(
    column: $table.montant,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get transactionRef => $composableBuilder(
    column: $table.transactionRef,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<StatutEcriture, StatutEcriture, String>
  get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  $$FamillesTableFilterComposer get familleId {
    final $$FamillesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.familleId,
      referencedTable: $db.familles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FamillesTableFilterComposer(
            $db: $db,
            $table: $db.familles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PersonnesTableFilterComposer get payeurPersonneId {
    final $$PersonnesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.payeurPersonneId,
      referencedTable: $db.personnes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonnesTableFilterComposer(
            $db: $db,
            $table: $db.personnes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$UtilisateursTableFilterComposer get encaissePar {
    final $$UtilisateursTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.encaissePar,
      referencedTable: $db.utilisateurs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$UtilisateursTableFilterComposer(
            $db: $db,
            $table: $db.utilisateurs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$VersementsTableFilterComposer get remplaceId {
    final $$VersementsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.remplaceId,
      referencedTable: $db.versements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VersementsTableFilterComposer(
            $db: $db,
            $table: $db.versements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> imputationsRefs(
    Expression<bool> Function($$ImputationsTableFilterComposer f) f,
  ) {
    final $$ImputationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.imputations,
      getReferencedColumn: (t) => t.versementId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ImputationsTableFilterComposer(
            $db: $db,
            $table: $db.imputations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$VersementsTableOrderingComposer
    extends Composer<_$AppDatabase, $VersementsTable> {
  $$VersementsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get montant => $composableBuilder(
    column: $table.montant,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get transactionRef => $composableBuilder(
    column: $table.transactionRef,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnOrderings(column),
  );

  $$FamillesTableOrderingComposer get familleId {
    final $$FamillesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.familleId,
      referencedTable: $db.familles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FamillesTableOrderingComposer(
            $db: $db,
            $table: $db.familles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PersonnesTableOrderingComposer get payeurPersonneId {
    final $$PersonnesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.payeurPersonneId,
      referencedTable: $db.personnes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonnesTableOrderingComposer(
            $db: $db,
            $table: $db.personnes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$UtilisateursTableOrderingComposer get encaissePar {
    final $$UtilisateursTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.encaissePar,
      referencedTable: $db.utilisateurs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$UtilisateursTableOrderingComposer(
            $db: $db,
            $table: $db.utilisateurs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$VersementsTableOrderingComposer get remplaceId {
    final $$VersementsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.remplaceId,
      referencedTable: $db.versements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VersementsTableOrderingComposer(
            $db: $db,
            $table: $db.versements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$VersementsTableAnnotationComposer
    extends Composer<_$AppDatabase, $VersementsTable> {
  $$VersementsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get montant =>
      $composableBuilder(column: $table.montant, builder: (column) => column);

  GeneratedColumn<DateTime> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get transactionRef => $composableBuilder(
    column: $table.transactionRef,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<StatutEcriture, String> get statut =>
      $composableBuilder(column: $table.statut, builder: (column) => column);

  $$FamillesTableAnnotationComposer get familleId {
    final $$FamillesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.familleId,
      referencedTable: $db.familles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FamillesTableAnnotationComposer(
            $db: $db,
            $table: $db.familles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PersonnesTableAnnotationComposer get payeurPersonneId {
    final $$PersonnesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.payeurPersonneId,
      referencedTable: $db.personnes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonnesTableAnnotationComposer(
            $db: $db,
            $table: $db.personnes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$UtilisateursTableAnnotationComposer get encaissePar {
    final $$UtilisateursTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.encaissePar,
      referencedTable: $db.utilisateurs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$UtilisateursTableAnnotationComposer(
            $db: $db,
            $table: $db.utilisateurs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$VersementsTableAnnotationComposer get remplaceId {
    final $$VersementsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.remplaceId,
      referencedTable: $db.versements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VersementsTableAnnotationComposer(
            $db: $db,
            $table: $db.versements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> imputationsRefs<T extends Object>(
    Expression<T> Function($$ImputationsTableAnnotationComposer a) f,
  ) {
    final $$ImputationsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.imputations,
      getReferencedColumn: (t) => t.versementId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ImputationsTableAnnotationComposer(
            $db: $db,
            $table: $db.imputations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$VersementsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $VersementsTable,
          VersementRow,
          $$VersementsTableFilterComposer,
          $$VersementsTableOrderingComposer,
          $$VersementsTableAnnotationComposer,
          $$VersementsTableCreateCompanionBuilder,
          $$VersementsTableUpdateCompanionBuilder,
          (VersementRow, $$VersementsTableReferences),
          VersementRow,
          PrefetchHooks Function({
            bool familleId,
            bool payeurPersonneId,
            bool encaissePar,
            bool remplaceId,
            bool imputationsRefs,
          })
        > {
  $$VersementsTableTableManager(_$AppDatabase db, $VersementsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VersementsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VersementsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VersementsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> familleId = const Value.absent(),
                Value<int> payeurPersonneId = const Value.absent(),
                Value<int> montant = const Value.absent(),
                Value<DateTime> date = const Value.absent(),
                Value<String?> transactionRef = const Value.absent(),
                Value<int> encaissePar = const Value.absent(),
                Value<StatutEcriture> statut = const Value.absent(),
                Value<int?> remplaceId = const Value.absent(),
              }) => VersementsCompanion(
                id: id,
                familleId: familleId,
                payeurPersonneId: payeurPersonneId,
                montant: montant,
                date: date,
                transactionRef: transactionRef,
                encaissePar: encaissePar,
                statut: statut,
                remplaceId: remplaceId,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int familleId,
                required int payeurPersonneId,
                required int montant,
                required DateTime date,
                Value<String?> transactionRef = const Value.absent(),
                required int encaissePar,
                required StatutEcriture statut,
                Value<int?> remplaceId = const Value.absent(),
              }) => VersementsCompanion.insert(
                id: id,
                familleId: familleId,
                payeurPersonneId: payeurPersonneId,
                montant: montant,
                date: date,
                transactionRef: transactionRef,
                encaissePar: encaissePar,
                statut: statut,
                remplaceId: remplaceId,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$VersementsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                familleId = false,
                payeurPersonneId = false,
                encaissePar = false,
                remplaceId = false,
                imputationsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (imputationsRefs) db.imputations,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (familleId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.familleId,
                                    referencedTable: $$VersementsTableReferences
                                        ._familleIdTable(db),
                                    referencedColumn:
                                        $$VersementsTableReferences
                                            ._familleIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (payeurPersonneId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.payeurPersonneId,
                                    referencedTable: $$VersementsTableReferences
                                        ._payeurPersonneIdTable(db),
                                    referencedColumn:
                                        $$VersementsTableReferences
                                            ._payeurPersonneIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (encaissePar) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.encaissePar,
                                    referencedTable: $$VersementsTableReferences
                                        ._encaisseParTable(db),
                                    referencedColumn:
                                        $$VersementsTableReferences
                                            ._encaisseParTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (remplaceId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.remplaceId,
                                    referencedTable: $$VersementsTableReferences
                                        ._remplaceIdTable(db),
                                    referencedColumn:
                                        $$VersementsTableReferences
                                            ._remplaceIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (imputationsRefs)
                        await $_getPrefetchedData<
                          VersementRow,
                          $VersementsTable,
                          ImputationRow
                        >(
                          currentTable: table,
                          referencedTable: $$VersementsTableReferences
                              ._imputationsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$VersementsTableReferences(
                                db,
                                table,
                                p0,
                              ).imputationsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.versementId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$VersementsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $VersementsTable,
      VersementRow,
      $$VersementsTableFilterComposer,
      $$VersementsTableOrderingComposer,
      $$VersementsTableAnnotationComposer,
      $$VersementsTableCreateCompanionBuilder,
      $$VersementsTableUpdateCompanionBuilder,
      (VersementRow, $$VersementsTableReferences),
      VersementRow,
      PrefetchHooks Function({
        bool familleId,
        bool payeurPersonneId,
        bool encaissePar,
        bool remplaceId,
        bool imputationsRefs,
      })
    >;
typedef $$DecaissementBeneficiairesTableCreateCompanionBuilder =
    DecaissementBeneficiairesCompanion Function({
      required int decaissementId,
      required int personneId,
      Value<int> rowid,
    });
typedef $$DecaissementBeneficiairesTableUpdateCompanionBuilder =
    DecaissementBeneficiairesCompanion Function({
      Value<int> decaissementId,
      Value<int> personneId,
      Value<int> rowid,
    });

final class $$DecaissementBeneficiairesTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $DecaissementBeneficiairesTable,
          DecaissementBeneficiaireRow
        > {
  $$DecaissementBeneficiairesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $DecaissementsTable _decaissementIdTable(_$AppDatabase db) =>
      db.decaissements.createAlias(
        $_aliasNameGenerator(
          db.decaissementBeneficiaires.decaissementId,
          db.decaissements.id,
        ),
      );

  $$DecaissementsTableProcessedTableManager get decaissementId {
    final $_column = $_itemColumn<int>('decaissement_id')!;

    final manager = $$DecaissementsTableTableManager(
      $_db,
      $_db.decaissements,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_decaissementIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $PersonnesTable _personneIdTable(_$AppDatabase db) =>
      db.personnes.createAlias(
        $_aliasNameGenerator(
          db.decaissementBeneficiaires.personneId,
          db.personnes.id,
        ),
      );

  $$PersonnesTableProcessedTableManager get personneId {
    final $_column = $_itemColumn<int>('personne_id')!;

    final manager = $$PersonnesTableTableManager(
      $_db,
      $_db.personnes,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_personneIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$DecaissementBeneficiairesTableFilterComposer
    extends Composer<_$AppDatabase, $DecaissementBeneficiairesTable> {
  $$DecaissementBeneficiairesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$DecaissementsTableFilterComposer get decaissementId {
    final $$DecaissementsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.decaissementId,
      referencedTable: $db.decaissements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecaissementsTableFilterComposer(
            $db: $db,
            $table: $db.decaissements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PersonnesTableFilterComposer get personneId {
    final $$PersonnesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.personneId,
      referencedTable: $db.personnes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonnesTableFilterComposer(
            $db: $db,
            $table: $db.personnes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DecaissementBeneficiairesTableOrderingComposer
    extends Composer<_$AppDatabase, $DecaissementBeneficiairesTable> {
  $$DecaissementBeneficiairesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$DecaissementsTableOrderingComposer get decaissementId {
    final $$DecaissementsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.decaissementId,
      referencedTable: $db.decaissements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecaissementsTableOrderingComposer(
            $db: $db,
            $table: $db.decaissements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PersonnesTableOrderingComposer get personneId {
    final $$PersonnesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.personneId,
      referencedTable: $db.personnes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonnesTableOrderingComposer(
            $db: $db,
            $table: $db.personnes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DecaissementBeneficiairesTableAnnotationComposer
    extends Composer<_$AppDatabase, $DecaissementBeneficiairesTable> {
  $$DecaissementBeneficiairesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$DecaissementsTableAnnotationComposer get decaissementId {
    final $$DecaissementsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.decaissementId,
      referencedTable: $db.decaissements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DecaissementsTableAnnotationComposer(
            $db: $db,
            $table: $db.decaissements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PersonnesTableAnnotationComposer get personneId {
    final $$PersonnesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.personneId,
      referencedTable: $db.personnes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonnesTableAnnotationComposer(
            $db: $db,
            $table: $db.personnes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DecaissementBeneficiairesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DecaissementBeneficiairesTable,
          DecaissementBeneficiaireRow,
          $$DecaissementBeneficiairesTableFilterComposer,
          $$DecaissementBeneficiairesTableOrderingComposer,
          $$DecaissementBeneficiairesTableAnnotationComposer,
          $$DecaissementBeneficiairesTableCreateCompanionBuilder,
          $$DecaissementBeneficiairesTableUpdateCompanionBuilder,
          (
            DecaissementBeneficiaireRow,
            $$DecaissementBeneficiairesTableReferences,
          ),
          DecaissementBeneficiaireRow,
          PrefetchHooks Function({bool decaissementId, bool personneId})
        > {
  $$DecaissementBeneficiairesTableTableManager(
    _$AppDatabase db,
    $DecaissementBeneficiairesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DecaissementBeneficiairesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$DecaissementBeneficiairesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$DecaissementBeneficiairesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> decaissementId = const Value.absent(),
                Value<int> personneId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DecaissementBeneficiairesCompanion(
                decaissementId: decaissementId,
                personneId: personneId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int decaissementId,
                required int personneId,
                Value<int> rowid = const Value.absent(),
              }) => DecaissementBeneficiairesCompanion.insert(
                decaissementId: decaissementId,
                personneId: personneId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$DecaissementBeneficiairesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({decaissementId = false, personneId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (decaissementId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.decaissementId,
                                referencedTable:
                                    $$DecaissementBeneficiairesTableReferences
                                        ._decaissementIdTable(db),
                                referencedColumn:
                                    $$DecaissementBeneficiairesTableReferences
                                        ._decaissementIdTable(db)
                                        .id,
                              )
                              as T;
                    }
                    if (personneId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.personneId,
                                referencedTable:
                                    $$DecaissementBeneficiairesTableReferences
                                        ._personneIdTable(db),
                                referencedColumn:
                                    $$DecaissementBeneficiairesTableReferences
                                        ._personneIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$DecaissementBeneficiairesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DecaissementBeneficiairesTable,
      DecaissementBeneficiaireRow,
      $$DecaissementBeneficiairesTableFilterComposer,
      $$DecaissementBeneficiairesTableOrderingComposer,
      $$DecaissementBeneficiairesTableAnnotationComposer,
      $$DecaissementBeneficiairesTableCreateCompanionBuilder,
      $$DecaissementBeneficiairesTableUpdateCompanionBuilder,
      (DecaissementBeneficiaireRow, $$DecaissementBeneficiairesTableReferences),
      DecaissementBeneficiaireRow,
      PrefetchHooks Function({bool decaissementId, bool personneId})
    >;
typedef $$ImputationsTableCreateCompanionBuilder =
    ImputationsCompanion Function({
      Value<int> id,
      required int versementId,
      required int obligationId,
      required int montant,
      required int seqFifo,
      required DateTime date,
      required StatutImputation statut,
    });
typedef $$ImputationsTableUpdateCompanionBuilder =
    ImputationsCompanion Function({
      Value<int> id,
      Value<int> versementId,
      Value<int> obligationId,
      Value<int> montant,
      Value<int> seqFifo,
      Value<DateTime> date,
      Value<StatutImputation> statut,
    });

final class $$ImputationsTableReferences
    extends BaseReferences<_$AppDatabase, $ImputationsTable, ImputationRow> {
  $$ImputationsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $VersementsTable _versementIdTable(_$AppDatabase db) =>
      db.versements.createAlias(
        $_aliasNameGenerator(db.imputations.versementId, db.versements.id),
      );

  $$VersementsTableProcessedTableManager get versementId {
    final $_column = $_itemColumn<int>('versement_id')!;

    final manager = $$VersementsTableTableManager(
      $_db,
      $_db.versements,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_versementIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $ObligationMensuellesTable _obligationIdTable(_$AppDatabase db) =>
      db.obligationMensuelles.createAlias(
        $_aliasNameGenerator(
          db.imputations.obligationId,
          db.obligationMensuelles.id,
        ),
      );

  $$ObligationMensuellesTableProcessedTableManager get obligationId {
    final $_column = $_itemColumn<int>('obligation_id')!;

    final manager = $$ObligationMensuellesTableTableManager(
      $_db,
      $_db.obligationMensuelles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_obligationIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ImputationsTableFilterComposer
    extends Composer<_$AppDatabase, $ImputationsTable> {
  $$ImputationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get montant => $composableBuilder(
    column: $table.montant,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seqFifo => $composableBuilder(
    column: $table.seqFifo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<StatutImputation, StatutImputation, String>
  get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  $$VersementsTableFilterComposer get versementId {
    final $$VersementsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.versementId,
      referencedTable: $db.versements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VersementsTableFilterComposer(
            $db: $db,
            $table: $db.versements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ObligationMensuellesTableFilterComposer get obligationId {
    final $$ObligationMensuellesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.obligationId,
      referencedTable: $db.obligationMensuelles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ObligationMensuellesTableFilterComposer(
            $db: $db,
            $table: $db.obligationMensuelles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ImputationsTableOrderingComposer
    extends Composer<_$AppDatabase, $ImputationsTable> {
  $$ImputationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get montant => $composableBuilder(
    column: $table.montant,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seqFifo => $composableBuilder(
    column: $table.seqFifo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get statut => $composableBuilder(
    column: $table.statut,
    builder: (column) => ColumnOrderings(column),
  );

  $$VersementsTableOrderingComposer get versementId {
    final $$VersementsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.versementId,
      referencedTable: $db.versements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VersementsTableOrderingComposer(
            $db: $db,
            $table: $db.versements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ObligationMensuellesTableOrderingComposer get obligationId {
    final $$ObligationMensuellesTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.obligationId,
          referencedTable: $db.obligationMensuelles,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ObligationMensuellesTableOrderingComposer(
                $db: $db,
                $table: $db.obligationMensuelles,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$ImputationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ImputationsTable> {
  $$ImputationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get montant =>
      $composableBuilder(column: $table.montant, builder: (column) => column);

  GeneratedColumn<int> get seqFifo =>
      $composableBuilder(column: $table.seqFifo, builder: (column) => column);

  GeneratedColumn<DateTime> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumnWithTypeConverter<StatutImputation, String> get statut =>
      $composableBuilder(column: $table.statut, builder: (column) => column);

  $$VersementsTableAnnotationComposer get versementId {
    final $$VersementsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.versementId,
      referencedTable: $db.versements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$VersementsTableAnnotationComposer(
            $db: $db,
            $table: $db.versements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ObligationMensuellesTableAnnotationComposer get obligationId {
    final $$ObligationMensuellesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.obligationId,
          referencedTable: $db.obligationMensuelles,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ObligationMensuellesTableAnnotationComposer(
                $db: $db,
                $table: $db.obligationMensuelles,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$ImputationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ImputationsTable,
          ImputationRow,
          $$ImputationsTableFilterComposer,
          $$ImputationsTableOrderingComposer,
          $$ImputationsTableAnnotationComposer,
          $$ImputationsTableCreateCompanionBuilder,
          $$ImputationsTableUpdateCompanionBuilder,
          (ImputationRow, $$ImputationsTableReferences),
          ImputationRow,
          PrefetchHooks Function({bool versementId, bool obligationId})
        > {
  $$ImputationsTableTableManager(_$AppDatabase db, $ImputationsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ImputationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ImputationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ImputationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> versementId = const Value.absent(),
                Value<int> obligationId = const Value.absent(),
                Value<int> montant = const Value.absent(),
                Value<int> seqFifo = const Value.absent(),
                Value<DateTime> date = const Value.absent(),
                Value<StatutImputation> statut = const Value.absent(),
              }) => ImputationsCompanion(
                id: id,
                versementId: versementId,
                obligationId: obligationId,
                montant: montant,
                seqFifo: seqFifo,
                date: date,
                statut: statut,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int versementId,
                required int obligationId,
                required int montant,
                required int seqFifo,
                required DateTime date,
                required StatutImputation statut,
              }) => ImputationsCompanion.insert(
                id: id,
                versementId: versementId,
                obligationId: obligationId,
                montant: montant,
                seqFifo: seqFifo,
                date: date,
                statut: statut,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ImputationsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({versementId = false, obligationId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (versementId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.versementId,
                                referencedTable: $$ImputationsTableReferences
                                    ._versementIdTable(db),
                                referencedColumn: $$ImputationsTableReferences
                                    ._versementIdTable(db)
                                    .id,
                              )
                              as T;
                    }
                    if (obligationId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.obligationId,
                                referencedTable: $$ImputationsTableReferences
                                    ._obligationIdTable(db),
                                referencedColumn: $$ImputationsTableReferences
                                    ._obligationIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ImputationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ImputationsTable,
      ImputationRow,
      $$ImputationsTableFilterComposer,
      $$ImputationsTableOrderingComposer,
      $$ImputationsTableAnnotationComposer,
      $$ImputationsTableCreateCompanionBuilder,
      $$ImputationsTableUpdateCompanionBuilder,
      (ImputationRow, $$ImputationsTableReferences),
      ImputationRow,
      PrefetchHooks Function({bool versementId, bool obligationId})
    >;
typedef $$JournalAuditsTableCreateCompanionBuilder =
    JournalAuditsCompanion Function({
      Value<int> id,
      required String objet,
      required int objetId,
      required String operation,
      Value<String?> champ,
      Value<String?> valeurAvant,
      Value<String?> valeurApres,
      required int auteur,
      required DateTime date,
      Value<String?> motif,
    });
typedef $$JournalAuditsTableUpdateCompanionBuilder =
    JournalAuditsCompanion Function({
      Value<int> id,
      Value<String> objet,
      Value<int> objetId,
      Value<String> operation,
      Value<String?> champ,
      Value<String?> valeurAvant,
      Value<String?> valeurApres,
      Value<int> auteur,
      Value<DateTime> date,
      Value<String?> motif,
    });

class $$JournalAuditsTableFilterComposer
    extends Composer<_$AppDatabase, $JournalAuditsTable> {
  $$JournalAuditsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get objet => $composableBuilder(
    column: $table.objet,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get objetId => $composableBuilder(
    column: $table.objetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get champ => $composableBuilder(
    column: $table.champ,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get valeurAvant => $composableBuilder(
    column: $table.valeurAvant,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get valeurApres => $composableBuilder(
    column: $table.valeurApres,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get auteur => $composableBuilder(
    column: $table.auteur,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get motif => $composableBuilder(
    column: $table.motif,
    builder: (column) => ColumnFilters(column),
  );
}

class $$JournalAuditsTableOrderingComposer
    extends Composer<_$AppDatabase, $JournalAuditsTable> {
  $$JournalAuditsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get objet => $composableBuilder(
    column: $table.objet,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get objetId => $composableBuilder(
    column: $table.objetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operation => $composableBuilder(
    column: $table.operation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get champ => $composableBuilder(
    column: $table.champ,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get valeurAvant => $composableBuilder(
    column: $table.valeurAvant,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get valeurApres => $composableBuilder(
    column: $table.valeurApres,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get auteur => $composableBuilder(
    column: $table.auteur,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get motif => $composableBuilder(
    column: $table.motif,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$JournalAuditsTableAnnotationComposer
    extends Composer<_$AppDatabase, $JournalAuditsTable> {
  $$JournalAuditsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get objet =>
      $composableBuilder(column: $table.objet, builder: (column) => column);

  GeneratedColumn<int> get objetId =>
      $composableBuilder(column: $table.objetId, builder: (column) => column);

  GeneratedColumn<String> get operation =>
      $composableBuilder(column: $table.operation, builder: (column) => column);

  GeneratedColumn<String> get champ =>
      $composableBuilder(column: $table.champ, builder: (column) => column);

  GeneratedColumn<String> get valeurAvant => $composableBuilder(
    column: $table.valeurAvant,
    builder: (column) => column,
  );

  GeneratedColumn<String> get valeurApres => $composableBuilder(
    column: $table.valeurApres,
    builder: (column) => column,
  );

  GeneratedColumn<int> get auteur =>
      $composableBuilder(column: $table.auteur, builder: (column) => column);

  GeneratedColumn<DateTime> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get motif =>
      $composableBuilder(column: $table.motif, builder: (column) => column);
}

class $$JournalAuditsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $JournalAuditsTable,
          JournalAuditRow,
          $$JournalAuditsTableFilterComposer,
          $$JournalAuditsTableOrderingComposer,
          $$JournalAuditsTableAnnotationComposer,
          $$JournalAuditsTableCreateCompanionBuilder,
          $$JournalAuditsTableUpdateCompanionBuilder,
          (
            JournalAuditRow,
            BaseReferences<_$AppDatabase, $JournalAuditsTable, JournalAuditRow>,
          ),
          JournalAuditRow,
          PrefetchHooks Function()
        > {
  $$JournalAuditsTableTableManager(_$AppDatabase db, $JournalAuditsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$JournalAuditsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$JournalAuditsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$JournalAuditsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> objet = const Value.absent(),
                Value<int> objetId = const Value.absent(),
                Value<String> operation = const Value.absent(),
                Value<String?> champ = const Value.absent(),
                Value<String?> valeurAvant = const Value.absent(),
                Value<String?> valeurApres = const Value.absent(),
                Value<int> auteur = const Value.absent(),
                Value<DateTime> date = const Value.absent(),
                Value<String?> motif = const Value.absent(),
              }) => JournalAuditsCompanion(
                id: id,
                objet: objet,
                objetId: objetId,
                operation: operation,
                champ: champ,
                valeurAvant: valeurAvant,
                valeurApres: valeurApres,
                auteur: auteur,
                date: date,
                motif: motif,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String objet,
                required int objetId,
                required String operation,
                Value<String?> champ = const Value.absent(),
                Value<String?> valeurAvant = const Value.absent(),
                Value<String?> valeurApres = const Value.absent(),
                required int auteur,
                required DateTime date,
                Value<String?> motif = const Value.absent(),
              }) => JournalAuditsCompanion.insert(
                id: id,
                objet: objet,
                objetId: objetId,
                operation: operation,
                champ: champ,
                valeurAvant: valeurAvant,
                valeurApres: valeurApres,
                auteur: auteur,
                date: date,
                motif: motif,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$JournalAuditsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $JournalAuditsTable,
      JournalAuditRow,
      $$JournalAuditsTableFilterComposer,
      $$JournalAuditsTableOrderingComposer,
      $$JournalAuditsTableAnnotationComposer,
      $$JournalAuditsTableCreateCompanionBuilder,
      $$JournalAuditsTableUpdateCompanionBuilder,
      (
        JournalAuditRow,
        BaseReferences<_$AppDatabase, $JournalAuditsTable, JournalAuditRow>,
      ),
      JournalAuditRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$SessionsTableTableManager get sessions =>
      $$SessionsTableTableManager(_db, _db.sessions);
  $$BaremesTableTableManager get baremes =>
      $$BaremesTableTableManager(_db, _db.baremes);
  $$SessionMoisTableTableManager get sessionMois =>
      $$SessionMoisTableTableManager(_db, _db.sessionMois);
  $$PersonnesTableTableManager get personnes =>
      $$PersonnesTableTableManager(_db, _db.personnes);
  $$FamillesTableTableManager get familles =>
      $$FamillesTableTableManager(_db, _db.familles);
  $$AdhesionFamillesTableTableManager get adhesionFamilles =>
      $$AdhesionFamillesTableTableManager(_db, _db.adhesionFamilles);
  $$AdhesionCotisationsTableTableManager get adhesionCotisations =>
      $$AdhesionCotisationsTableTableManager(_db, _db.adhesionCotisations);
  $$ObligationMensuellesTableTableManager get obligationMensuelles =>
      $$ObligationMensuellesTableTableManager(_db, _db.obligationMensuelles);
  $$ObligationLignesTableTableManager get obligationLignes =>
      $$ObligationLignesTableTableManager(_db, _db.obligationLignes);
  $$UtilisateursTableTableManager get utilisateurs =>
      $$UtilisateursTableTableManager(_db, _db.utilisateurs);
  $$DecaissementsTableTableManager get decaissements =>
      $$DecaissementsTableTableManager(_db, _db.decaissements);
  $$AjustementsObligationsTableTableManager get ajustementsObligations =>
      $$AjustementsObligationsTableTableManager(
        _db,
        _db.ajustementsObligations,
      );
  $$VersementsTableTableManager get versements =>
      $$VersementsTableTableManager(_db, _db.versements);
  $$DecaissementBeneficiairesTableTableManager get decaissementBeneficiaires =>
      $$DecaissementBeneficiairesTableTableManager(
        _db,
        _db.decaissementBeneficiaires,
      );
  $$ImputationsTableTableManager get imputations =>
      $$ImputationsTableTableManager(_db, _db.imputations);
  $$JournalAuditsTableTableManager get journalAudits =>
      $$JournalAuditsTableTableManager(_db, _db.journalAudits);
}
