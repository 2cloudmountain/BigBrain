// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $SubjectsTable extends Subjects
    with TableInfo<$SubjectsTable, SubjectRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SubjectsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _parentIdMeta = const VerificationMeta(
    'parentId',
  );
  @override
  late final GeneratedColumn<int> parentId = GeneratedColumn<int>(
    'parent_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES subjects (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<BandColor?, String> bandColor =
      GeneratedColumn<String>(
        'band_color',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<BandColor?>($SubjectsTable.$converterbandColorn);
  @override
  List<GeneratedColumn> get $columns => [id, name, parentId, bandColor];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'subjects';
  @override
  VerificationContext validateIntegrity(
    Insertable<SubjectRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('parent_id')) {
      context.handle(
        _parentIdMeta,
        parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SubjectRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SubjectRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      parentId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}parent_id'],
      ),
      bandColor: $SubjectsTable.$converterbandColorn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}band_color'],
        ),
      ),
    );
  }

  @override
  $SubjectsTable createAlias(String alias) {
    return $SubjectsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<BandColor, String, String> $converterbandColor =
      const EnumNameConverter<BandColor>(BandColor.values);
  static JsonTypeConverter2<BandColor?, String?, String?> $converterbandColorn =
      JsonTypeConverter2.asNullable($converterbandColor);
}

class SubjectRow extends DataClass implements Insertable<SubjectRow> {
  final int id;

  /// Two folders of the same parent cannot have the same name, but SQLite does
  /// not check it: SubjectRepository does, because capitals are ignored.
  final String name;

  /// The folder that contains this one; null at the root of the tree.
  /// Cascade: deleting a folder deletes everything inside, at any depth.
  final int? parentId;

  /// Color of the band of a main folder, null for the others. Chosen by
  /// fillBandColors, which must run after each change that adds a main folder.
  final BandColor? bandColor;
  const SubjectRow({
    required this.id,
    required this.name,
    this.parentId,
    this.bandColor,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<int>(parentId);
    }
    if (!nullToAbsent || bandColor != null) {
      map['band_color'] = Variable<String>(
        $SubjectsTable.$converterbandColorn.toSql(bandColor),
      );
    }
    return map;
  }

  SubjectsCompanion toCompanion(bool nullToAbsent) {
    return SubjectsCompanion(
      id: Value(id),
      name: Value(name),
      parentId: parentId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentId),
      bandColor: bandColor == null && nullToAbsent
          ? const Value.absent()
          : Value(bandColor),
    );
  }

  factory SubjectRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SubjectRow(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      parentId: serializer.fromJson<int?>(json['parentId']),
      bandColor: $SubjectsTable.$converterbandColorn.fromJson(
        serializer.fromJson<String?>(json['bandColor']),
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'parentId': serializer.toJson<int?>(parentId),
      'bandColor': serializer.toJson<String?>(
        $SubjectsTable.$converterbandColorn.toJson(bandColor),
      ),
    };
  }

  SubjectRow copyWith({
    int? id,
    String? name,
    Value<int?> parentId = const Value.absent(),
    Value<BandColor?> bandColor = const Value.absent(),
  }) => SubjectRow(
    id: id ?? this.id,
    name: name ?? this.name,
    parentId: parentId.present ? parentId.value : this.parentId,
    bandColor: bandColor.present ? bandColor.value : this.bandColor,
  );
  SubjectRow copyWithCompanion(SubjectsCompanion data) {
    return SubjectRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      parentId: data.parentId.present ? data.parentId.value : this.parentId,
      bandColor: data.bandColor.present ? data.bandColor.value : this.bandColor,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SubjectRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('parentId: $parentId, ')
          ..write('bandColor: $bandColor')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, parentId, bandColor);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SubjectRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.parentId == this.parentId &&
          other.bandColor == this.bandColor);
}

class SubjectsCompanion extends UpdateCompanion<SubjectRow> {
  final Value<int> id;
  final Value<String> name;
  final Value<int?> parentId;
  final Value<BandColor?> bandColor;
  const SubjectsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.parentId = const Value.absent(),
    this.bandColor = const Value.absent(),
  });
  SubjectsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.parentId = const Value.absent(),
    this.bandColor = const Value.absent(),
  }) : name = Value(name);
  static Insertable<SubjectRow> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? parentId,
    Expression<String>? bandColor,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (parentId != null) 'parent_id': parentId,
      if (bandColor != null) 'band_color': bandColor,
    });
  }

  SubjectsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<int?>? parentId,
    Value<BandColor?>? bandColor,
  }) {
    return SubjectsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      parentId: parentId ?? this.parentId,
      bandColor: bandColor ?? this.bandColor,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<int>(parentId.value);
    }
    if (bandColor.present) {
      map['band_color'] = Variable<String>(
        $SubjectsTable.$converterbandColorn.toSql(bandColor.value),
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SubjectsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('parentId: $parentId, ')
          ..write('bandColor: $bandColor')
          ..write(')'))
        .toString();
  }
}

class $CoursesTable extends Courses with TableInfo<$CoursesTable, CourseRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CoursesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _subjectIdMeta = const VerificationMeta(
    'subjectId',
  );
  @override
  late final GeneratedColumn<int> subjectId = GeneratedColumn<int>(
    'subject_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES subjects (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DocumentKind, String> kind =
      GeneratedColumn<String>(
        'kind',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: Constant(DocumentKind.course.name),
      ).withConverter<DocumentKind>($CoursesTable.$converterkind);
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    subjectId,
    title,
    content,
    kind,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'courses';
  @override
  VerificationContext validateIntegrity(
    Insertable<CourseRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('subject_id')) {
      context.handle(
        _subjectIdMeta,
        subjectId.isAcceptableOrUnknown(data['subject_id']!, _subjectIdMeta),
      );
    } else if (isInserting) {
      context.missing(_subjectIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CourseRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CourseRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      subjectId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}subject_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      kind: $CoursesTable.$converterkind.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}kind'],
        )!,
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $CoursesTable createAlias(String alias) {
    return $CoursesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<DocumentKind, String, String> $converterkind =
      const EnumNameConverter<DocumentKind>(DocumentKind.values);
}

class CourseRow extends DataClass implements Insertable<CourseRow> {
  /// Primary key: SQLite picks the next free number at each insertion.
  final int id;

  /// Foreign key to Subjects. onDelete cascade: deleting a subject also
  /// deletes its courses (and, through Cards, their cards).
  final int subjectId;
  final String title;

  /// Full course in Markdown with Obsidian callouts and LaTeX.
  final String content;

  /// What the document is: a course, or the correction of an exam or of
  /// exercises. The user can change it.
  final DocumentKind kind;

  /// Creation date, always given in UTC.
  final DateTime createdAt;
  const CourseRow({
    required this.id,
    required this.subjectId,
    required this.title,
    required this.content,
    required this.kind,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['subject_id'] = Variable<int>(subjectId);
    map['title'] = Variable<String>(title);
    map['content'] = Variable<String>(content);
    {
      map['kind'] = Variable<String>($CoursesTable.$converterkind.toSql(kind));
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  CoursesCompanion toCompanion(bool nullToAbsent) {
    return CoursesCompanion(
      id: Value(id),
      subjectId: Value(subjectId),
      title: Value(title),
      content: Value(content),
      kind: Value(kind),
      createdAt: Value(createdAt),
    );
  }

  factory CourseRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CourseRow(
      id: serializer.fromJson<int>(json['id']),
      subjectId: serializer.fromJson<int>(json['subjectId']),
      title: serializer.fromJson<String>(json['title']),
      content: serializer.fromJson<String>(json['content']),
      kind: $CoursesTable.$converterkind.fromJson(
        serializer.fromJson<String>(json['kind']),
      ),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'subjectId': serializer.toJson<int>(subjectId),
      'title': serializer.toJson<String>(title),
      'content': serializer.toJson<String>(content),
      'kind': serializer.toJson<String>(
        $CoursesTable.$converterkind.toJson(kind),
      ),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  CourseRow copyWith({
    int? id,
    int? subjectId,
    String? title,
    String? content,
    DocumentKind? kind,
    DateTime? createdAt,
  }) => CourseRow(
    id: id ?? this.id,
    subjectId: subjectId ?? this.subjectId,
    title: title ?? this.title,
    content: content ?? this.content,
    kind: kind ?? this.kind,
    createdAt: createdAt ?? this.createdAt,
  );
  CourseRow copyWithCompanion(CoursesCompanion data) {
    return CourseRow(
      id: data.id.present ? data.id.value : this.id,
      subjectId: data.subjectId.present ? data.subjectId.value : this.subjectId,
      title: data.title.present ? data.title.value : this.title,
      content: data.content.present ? data.content.value : this.content,
      kind: data.kind.present ? data.kind.value : this.kind,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CourseRow(')
          ..write('id: $id, ')
          ..write('subjectId: $subjectId, ')
          ..write('title: $title, ')
          ..write('content: $content, ')
          ..write('kind: $kind, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, subjectId, title, content, kind, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CourseRow &&
          other.id == this.id &&
          other.subjectId == this.subjectId &&
          other.title == this.title &&
          other.content == this.content &&
          other.kind == this.kind &&
          other.createdAt == this.createdAt);
}

class CoursesCompanion extends UpdateCompanion<CourseRow> {
  final Value<int> id;
  final Value<int> subjectId;
  final Value<String> title;
  final Value<String> content;
  final Value<DocumentKind> kind;
  final Value<DateTime> createdAt;
  const CoursesCompanion({
    this.id = const Value.absent(),
    this.subjectId = const Value.absent(),
    this.title = const Value.absent(),
    this.content = const Value.absent(),
    this.kind = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  CoursesCompanion.insert({
    this.id = const Value.absent(),
    required int subjectId,
    required String title,
    required String content,
    this.kind = const Value.absent(),
    required DateTime createdAt,
  }) : subjectId = Value(subjectId),
       title = Value(title),
       content = Value(content),
       createdAt = Value(createdAt);
  static Insertable<CourseRow> custom({
    Expression<int>? id,
    Expression<int>? subjectId,
    Expression<String>? title,
    Expression<String>? content,
    Expression<String>? kind,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (subjectId != null) 'subject_id': subjectId,
      if (title != null) 'title': title,
      if (content != null) 'content': content,
      if (kind != null) 'kind': kind,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  CoursesCompanion copyWith({
    Value<int>? id,
    Value<int>? subjectId,
    Value<String>? title,
    Value<String>? content,
    Value<DocumentKind>? kind,
    Value<DateTime>? createdAt,
  }) {
    return CoursesCompanion(
      id: id ?? this.id,
      subjectId: subjectId ?? this.subjectId,
      title: title ?? this.title,
      content: content ?? this.content,
      kind: kind ?? this.kind,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (subjectId.present) {
      map['subject_id'] = Variable<int>(subjectId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(
        $CoursesTable.$converterkind.toSql(kind.value),
      );
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CoursesCompanion(')
          ..write('id: $id, ')
          ..write('subjectId: $subjectId, ')
          ..write('title: $title, ')
          ..write('content: $content, ')
          ..write('kind: $kind, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $CardsTable extends Cards with TableInfo<$CardsTable, CardRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CardsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _courseIdMeta = const VerificationMeta(
    'courseId',
  );
  @override
  late final GeneratedColumn<int> courseId = GeneratedColumn<int>(
    'course_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES courses (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<CardType, String> type =
      GeneratedColumn<String>(
        'type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<CardType>($CardsTable.$convertertype);
  static const VerificationMeta _contextMeta = const VerificationMeta(
    'context',
  );
  @override
  late final GeneratedColumn<String> context = GeneratedColumn<String>(
    'context',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _frontMeta = const VerificationMeta('front');
  @override
  late final GeneratedColumn<String> front = GeneratedColumn<String>(
    'front',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _backMeta = const VerificationMeta('back');
  @override
  late final GeneratedColumn<String> back = GeneratedColumn<String>(
    'back',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<CardFlag, String> flag =
      GeneratedColumn<String>(
        'flag',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: Constant(CardFlag.none.name),
      ).withConverter<CardFlag>($CardsTable.$converterflag);
  static const VerificationMeta _suspendedMeta = const VerificationMeta(
    'suspended',
  );
  @override
  late final GeneratedColumn<bool> suspended = GeneratedColumn<bool>(
    'suspended',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("suspended" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _repetitionsMeta = const VerificationMeta(
    'repetitions',
  );
  @override
  late final GeneratedColumn<int> repetitions = GeneratedColumn<int>(
    'repetitions',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _intervalDaysMeta = const VerificationMeta(
    'intervalDays',
  );
  @override
  late final GeneratedColumn<int> intervalDays = GeneratedColumn<int>(
    'interval_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _easeFactorMeta = const VerificationMeta(
    'easeFactor',
  );
  @override
  late final GeneratedColumn<double> easeFactor = GeneratedColumn<double>(
    'ease_factor',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(2.5),
  );
  static const VerificationMeta _dueAtMeta = const VerificationMeta('dueAt');
  @override
  late final GeneratedColumn<DateTime> dueAt = GeneratedColumn<DateTime>(
    'due_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<CardPhase, String> phase =
      GeneratedColumn<String>(
        'phase',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: Constant(CardPhase.newCard.name),
      ).withConverter<CardPhase>($CardsTable.$converterphase);
  static const VerificationMeta _stepMeta = const VerificationMeta('step');
  @override
  late final GeneratedColumn<int> step = GeneratedColumn<int>(
    'step',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _scheduledDaysMeta = const VerificationMeta(
    'scheduledDays',
  );
  @override
  late final GeneratedColumn<int> scheduledDays = GeneratedColumn<int>(
    'scheduled_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _stabilityMeta = const VerificationMeta(
    'stability',
  );
  @override
  late final GeneratedColumn<double> stability = GeneratedColumn<double>(
    'stability',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _difficultyMeta = const VerificationMeta(
    'difficulty',
  );
  @override
  late final GeneratedColumn<double> difficulty = GeneratedColumn<double>(
    'difficulty',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastReviewedAtMeta = const VerificationMeta(
    'lastReviewedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastReviewedAt =
      GeneratedColumn<DateTime>(
        'last_reviewed_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    courseId,
    type,
    context,
    front,
    back,
    flag,
    suspended,
    repetitions,
    intervalDays,
    easeFactor,
    dueAt,
    phase,
    step,
    scheduledDays,
    stability,
    difficulty,
    lastReviewedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cards';
  @override
  VerificationContext validateIntegrity(
    Insertable<CardRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('course_id')) {
      context.handle(
        _courseIdMeta,
        courseId.isAcceptableOrUnknown(data['course_id']!, _courseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_courseIdMeta);
    }
    if (data.containsKey('context')) {
      context.handle(
        _contextMeta,
        this.context.isAcceptableOrUnknown(data['context']!, _contextMeta),
      );
    } else if (isInserting) {
      context.missing(_contextMeta);
    }
    if (data.containsKey('front')) {
      context.handle(
        _frontMeta,
        front.isAcceptableOrUnknown(data['front']!, _frontMeta),
      );
    } else if (isInserting) {
      context.missing(_frontMeta);
    }
    if (data.containsKey('back')) {
      context.handle(
        _backMeta,
        back.isAcceptableOrUnknown(data['back']!, _backMeta),
      );
    } else if (isInserting) {
      context.missing(_backMeta);
    }
    if (data.containsKey('suspended')) {
      context.handle(
        _suspendedMeta,
        suspended.isAcceptableOrUnknown(data['suspended']!, _suspendedMeta),
      );
    }
    if (data.containsKey('repetitions')) {
      context.handle(
        _repetitionsMeta,
        repetitions.isAcceptableOrUnknown(
          data['repetitions']!,
          _repetitionsMeta,
        ),
      );
    }
    if (data.containsKey('interval_days')) {
      context.handle(
        _intervalDaysMeta,
        intervalDays.isAcceptableOrUnknown(
          data['interval_days']!,
          _intervalDaysMeta,
        ),
      );
    }
    if (data.containsKey('ease_factor')) {
      context.handle(
        _easeFactorMeta,
        easeFactor.isAcceptableOrUnknown(data['ease_factor']!, _easeFactorMeta),
      );
    }
    if (data.containsKey('due_at')) {
      context.handle(
        _dueAtMeta,
        dueAt.isAcceptableOrUnknown(data['due_at']!, _dueAtMeta),
      );
    } else if (isInserting) {
      context.missing(_dueAtMeta);
    }
    if (data.containsKey('step')) {
      context.handle(
        _stepMeta,
        step.isAcceptableOrUnknown(data['step']!, _stepMeta),
      );
    }
    if (data.containsKey('scheduled_days')) {
      context.handle(
        _scheduledDaysMeta,
        scheduledDays.isAcceptableOrUnknown(
          data['scheduled_days']!,
          _scheduledDaysMeta,
        ),
      );
    }
    if (data.containsKey('stability')) {
      context.handle(
        _stabilityMeta,
        stability.isAcceptableOrUnknown(data['stability']!, _stabilityMeta),
      );
    }
    if (data.containsKey('difficulty')) {
      context.handle(
        _difficultyMeta,
        difficulty.isAcceptableOrUnknown(data['difficulty']!, _difficultyMeta),
      );
    }
    if (data.containsKey('last_reviewed_at')) {
      context.handle(
        _lastReviewedAtMeta,
        lastReviewedAt.isAcceptableOrUnknown(
          data['last_reviewed_at']!,
          _lastReviewedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CardRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CardRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      courseId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}course_id'],
      )!,
      type: $CardsTable.$convertertype.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}type'],
        )!,
      ),
      context: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}context'],
      )!,
      front: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}front'],
      )!,
      back: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}back'],
      )!,
      flag: $CardsTable.$converterflag.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}flag'],
        )!,
      ),
      suspended: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}suspended'],
      )!,
      repetitions: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}repetitions'],
      )!,
      intervalDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}interval_days'],
      )!,
      easeFactor: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}ease_factor'],
      )!,
      dueAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}due_at'],
      )!,
      phase: $CardsTable.$converterphase.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}phase'],
        )!,
      ),
      step: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}step'],
      )!,
      scheduledDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}scheduled_days'],
      )!,
      stability: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}stability'],
      ),
      difficulty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}difficulty'],
      ),
      lastReviewedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_reviewed_at'],
      ),
    );
  }

  @override
  $CardsTable createAlias(String alias) {
    return $CardsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<CardType, String, String> $convertertype =
      const EnumNameConverter<CardType>(CardType.values);
  static JsonTypeConverter2<CardFlag, String, String> $converterflag =
      const EnumNameConverter<CardFlag>(CardFlag.values);
  static JsonTypeConverter2<CardPhase, String, String> $converterphase =
      const EnumNameConverter<CardPhase>(CardPhase.values);
}

class CardRow extends DataClass implements Insertable<CardRow> {
  final int id;

  /// Foreign key to Courses, cascade: deleting a course deletes its cards.
  final int courseId;

  /// textEnum stores the enum name as text ("memorize", "understand"
  /// or "method").
  final CardType type;

  /// Short location in the course, e.g. "Suites – convergence".
  final String context;

  /// Question side, Markdown + LaTeX.
  final String front;

  /// Answer side, Markdown + LaTeX.
  final String back;
  final CardFlag flag;

  /// A suspended card stays in the database but is never reviewed.
  final bool suspended;

  /// SM-2, the algorithm used before version 5 of the database, had the three
  /// columns below. Nothing reads or changes them any more, except the backups:
  /// they only keep the old progress.
  final int repetitions;
  final int intervalDays;
  final double easeFactor;

  /// Date (UTC) from which the card must be reviewed again. Means nothing for
  /// a new card.
  final DateTime dueAt;
  final CardPhase phase;
  final int step;

  /// Days between the last review and the next one: ReviewState.intervalDays.
  final int scheduledDays;

  /// Both null for a new card, both filled afterwards.
  final double? stability;
  final double? difficulty;

  /// Date (UTC) of the last answer given with FSRS.
  final DateTime? lastReviewedAt;
  const CardRow({
    required this.id,
    required this.courseId,
    required this.type,
    required this.context,
    required this.front,
    required this.back,
    required this.flag,
    required this.suspended,
    required this.repetitions,
    required this.intervalDays,
    required this.easeFactor,
    required this.dueAt,
    required this.phase,
    required this.step,
    required this.scheduledDays,
    this.stability,
    this.difficulty,
    this.lastReviewedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['course_id'] = Variable<int>(courseId);
    {
      map['type'] = Variable<String>($CardsTable.$convertertype.toSql(type));
    }
    map['context'] = Variable<String>(context);
    map['front'] = Variable<String>(front);
    map['back'] = Variable<String>(back);
    {
      map['flag'] = Variable<String>($CardsTable.$converterflag.toSql(flag));
    }
    map['suspended'] = Variable<bool>(suspended);
    map['repetitions'] = Variable<int>(repetitions);
    map['interval_days'] = Variable<int>(intervalDays);
    map['ease_factor'] = Variable<double>(easeFactor);
    map['due_at'] = Variable<DateTime>(dueAt);
    {
      map['phase'] = Variable<String>($CardsTable.$converterphase.toSql(phase));
    }
    map['step'] = Variable<int>(step);
    map['scheduled_days'] = Variable<int>(scheduledDays);
    if (!nullToAbsent || stability != null) {
      map['stability'] = Variable<double>(stability);
    }
    if (!nullToAbsent || difficulty != null) {
      map['difficulty'] = Variable<double>(difficulty);
    }
    if (!nullToAbsent || lastReviewedAt != null) {
      map['last_reviewed_at'] = Variable<DateTime>(lastReviewedAt);
    }
    return map;
  }

  CardsCompanion toCompanion(bool nullToAbsent) {
    return CardsCompanion(
      id: Value(id),
      courseId: Value(courseId),
      type: Value(type),
      context: Value(context),
      front: Value(front),
      back: Value(back),
      flag: Value(flag),
      suspended: Value(suspended),
      repetitions: Value(repetitions),
      intervalDays: Value(intervalDays),
      easeFactor: Value(easeFactor),
      dueAt: Value(dueAt),
      phase: Value(phase),
      step: Value(step),
      scheduledDays: Value(scheduledDays),
      stability: stability == null && nullToAbsent
          ? const Value.absent()
          : Value(stability),
      difficulty: difficulty == null && nullToAbsent
          ? const Value.absent()
          : Value(difficulty),
      lastReviewedAt: lastReviewedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastReviewedAt),
    );
  }

  factory CardRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CardRow(
      id: serializer.fromJson<int>(json['id']),
      courseId: serializer.fromJson<int>(json['courseId']),
      type: $CardsTable.$convertertype.fromJson(
        serializer.fromJson<String>(json['type']),
      ),
      context: serializer.fromJson<String>(json['context']),
      front: serializer.fromJson<String>(json['front']),
      back: serializer.fromJson<String>(json['back']),
      flag: $CardsTable.$converterflag.fromJson(
        serializer.fromJson<String>(json['flag']),
      ),
      suspended: serializer.fromJson<bool>(json['suspended']),
      repetitions: serializer.fromJson<int>(json['repetitions']),
      intervalDays: serializer.fromJson<int>(json['intervalDays']),
      easeFactor: serializer.fromJson<double>(json['easeFactor']),
      dueAt: serializer.fromJson<DateTime>(json['dueAt']),
      phase: $CardsTable.$converterphase.fromJson(
        serializer.fromJson<String>(json['phase']),
      ),
      step: serializer.fromJson<int>(json['step']),
      scheduledDays: serializer.fromJson<int>(json['scheduledDays']),
      stability: serializer.fromJson<double?>(json['stability']),
      difficulty: serializer.fromJson<double?>(json['difficulty']),
      lastReviewedAt: serializer.fromJson<DateTime?>(json['lastReviewedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'courseId': serializer.toJson<int>(courseId),
      'type': serializer.toJson<String>(
        $CardsTable.$convertertype.toJson(type),
      ),
      'context': serializer.toJson<String>(context),
      'front': serializer.toJson<String>(front),
      'back': serializer.toJson<String>(back),
      'flag': serializer.toJson<String>(
        $CardsTable.$converterflag.toJson(flag),
      ),
      'suspended': serializer.toJson<bool>(suspended),
      'repetitions': serializer.toJson<int>(repetitions),
      'intervalDays': serializer.toJson<int>(intervalDays),
      'easeFactor': serializer.toJson<double>(easeFactor),
      'dueAt': serializer.toJson<DateTime>(dueAt),
      'phase': serializer.toJson<String>(
        $CardsTable.$converterphase.toJson(phase),
      ),
      'step': serializer.toJson<int>(step),
      'scheduledDays': serializer.toJson<int>(scheduledDays),
      'stability': serializer.toJson<double?>(stability),
      'difficulty': serializer.toJson<double?>(difficulty),
      'lastReviewedAt': serializer.toJson<DateTime?>(lastReviewedAt),
    };
  }

  CardRow copyWith({
    int? id,
    int? courseId,
    CardType? type,
    String? context,
    String? front,
    String? back,
    CardFlag? flag,
    bool? suspended,
    int? repetitions,
    int? intervalDays,
    double? easeFactor,
    DateTime? dueAt,
    CardPhase? phase,
    int? step,
    int? scheduledDays,
    Value<double?> stability = const Value.absent(),
    Value<double?> difficulty = const Value.absent(),
    Value<DateTime?> lastReviewedAt = const Value.absent(),
  }) => CardRow(
    id: id ?? this.id,
    courseId: courseId ?? this.courseId,
    type: type ?? this.type,
    context: context ?? this.context,
    front: front ?? this.front,
    back: back ?? this.back,
    flag: flag ?? this.flag,
    suspended: suspended ?? this.suspended,
    repetitions: repetitions ?? this.repetitions,
    intervalDays: intervalDays ?? this.intervalDays,
    easeFactor: easeFactor ?? this.easeFactor,
    dueAt: dueAt ?? this.dueAt,
    phase: phase ?? this.phase,
    step: step ?? this.step,
    scheduledDays: scheduledDays ?? this.scheduledDays,
    stability: stability.present ? stability.value : this.stability,
    difficulty: difficulty.present ? difficulty.value : this.difficulty,
    lastReviewedAt: lastReviewedAt.present
        ? lastReviewedAt.value
        : this.lastReviewedAt,
  );
  CardRow copyWithCompanion(CardsCompanion data) {
    return CardRow(
      id: data.id.present ? data.id.value : this.id,
      courseId: data.courseId.present ? data.courseId.value : this.courseId,
      type: data.type.present ? data.type.value : this.type,
      context: data.context.present ? data.context.value : this.context,
      front: data.front.present ? data.front.value : this.front,
      back: data.back.present ? data.back.value : this.back,
      flag: data.flag.present ? data.flag.value : this.flag,
      suspended: data.suspended.present ? data.suspended.value : this.suspended,
      repetitions: data.repetitions.present
          ? data.repetitions.value
          : this.repetitions,
      intervalDays: data.intervalDays.present
          ? data.intervalDays.value
          : this.intervalDays,
      easeFactor: data.easeFactor.present
          ? data.easeFactor.value
          : this.easeFactor,
      dueAt: data.dueAt.present ? data.dueAt.value : this.dueAt,
      phase: data.phase.present ? data.phase.value : this.phase,
      step: data.step.present ? data.step.value : this.step,
      scheduledDays: data.scheduledDays.present
          ? data.scheduledDays.value
          : this.scheduledDays,
      stability: data.stability.present ? data.stability.value : this.stability,
      difficulty: data.difficulty.present
          ? data.difficulty.value
          : this.difficulty,
      lastReviewedAt: data.lastReviewedAt.present
          ? data.lastReviewedAt.value
          : this.lastReviewedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CardRow(')
          ..write('id: $id, ')
          ..write('courseId: $courseId, ')
          ..write('type: $type, ')
          ..write('context: $context, ')
          ..write('front: $front, ')
          ..write('back: $back, ')
          ..write('flag: $flag, ')
          ..write('suspended: $suspended, ')
          ..write('repetitions: $repetitions, ')
          ..write('intervalDays: $intervalDays, ')
          ..write('easeFactor: $easeFactor, ')
          ..write('dueAt: $dueAt, ')
          ..write('phase: $phase, ')
          ..write('step: $step, ')
          ..write('scheduledDays: $scheduledDays, ')
          ..write('stability: $stability, ')
          ..write('difficulty: $difficulty, ')
          ..write('lastReviewedAt: $lastReviewedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    courseId,
    type,
    context,
    front,
    back,
    flag,
    suspended,
    repetitions,
    intervalDays,
    easeFactor,
    dueAt,
    phase,
    step,
    scheduledDays,
    stability,
    difficulty,
    lastReviewedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CardRow &&
          other.id == this.id &&
          other.courseId == this.courseId &&
          other.type == this.type &&
          other.context == this.context &&
          other.front == this.front &&
          other.back == this.back &&
          other.flag == this.flag &&
          other.suspended == this.suspended &&
          other.repetitions == this.repetitions &&
          other.intervalDays == this.intervalDays &&
          other.easeFactor == this.easeFactor &&
          other.dueAt == this.dueAt &&
          other.phase == this.phase &&
          other.step == this.step &&
          other.scheduledDays == this.scheduledDays &&
          other.stability == this.stability &&
          other.difficulty == this.difficulty &&
          other.lastReviewedAt == this.lastReviewedAt);
}

class CardsCompanion extends UpdateCompanion<CardRow> {
  final Value<int> id;
  final Value<int> courseId;
  final Value<CardType> type;
  final Value<String> context;
  final Value<String> front;
  final Value<String> back;
  final Value<CardFlag> flag;
  final Value<bool> suspended;
  final Value<int> repetitions;
  final Value<int> intervalDays;
  final Value<double> easeFactor;
  final Value<DateTime> dueAt;
  final Value<CardPhase> phase;
  final Value<int> step;
  final Value<int> scheduledDays;
  final Value<double?> stability;
  final Value<double?> difficulty;
  final Value<DateTime?> lastReviewedAt;
  const CardsCompanion({
    this.id = const Value.absent(),
    this.courseId = const Value.absent(),
    this.type = const Value.absent(),
    this.context = const Value.absent(),
    this.front = const Value.absent(),
    this.back = const Value.absent(),
    this.flag = const Value.absent(),
    this.suspended = const Value.absent(),
    this.repetitions = const Value.absent(),
    this.intervalDays = const Value.absent(),
    this.easeFactor = const Value.absent(),
    this.dueAt = const Value.absent(),
    this.phase = const Value.absent(),
    this.step = const Value.absent(),
    this.scheduledDays = const Value.absent(),
    this.stability = const Value.absent(),
    this.difficulty = const Value.absent(),
    this.lastReviewedAt = const Value.absent(),
  });
  CardsCompanion.insert({
    this.id = const Value.absent(),
    required int courseId,
    required CardType type,
    required String context,
    required String front,
    required String back,
    this.flag = const Value.absent(),
    this.suspended = const Value.absent(),
    this.repetitions = const Value.absent(),
    this.intervalDays = const Value.absent(),
    this.easeFactor = const Value.absent(),
    required DateTime dueAt,
    this.phase = const Value.absent(),
    this.step = const Value.absent(),
    this.scheduledDays = const Value.absent(),
    this.stability = const Value.absent(),
    this.difficulty = const Value.absent(),
    this.lastReviewedAt = const Value.absent(),
  }) : courseId = Value(courseId),
       type = Value(type),
       context = Value(context),
       front = Value(front),
       back = Value(back),
       dueAt = Value(dueAt);
  static Insertable<CardRow> custom({
    Expression<int>? id,
    Expression<int>? courseId,
    Expression<String>? type,
    Expression<String>? context,
    Expression<String>? front,
    Expression<String>? back,
    Expression<String>? flag,
    Expression<bool>? suspended,
    Expression<int>? repetitions,
    Expression<int>? intervalDays,
    Expression<double>? easeFactor,
    Expression<DateTime>? dueAt,
    Expression<String>? phase,
    Expression<int>? step,
    Expression<int>? scheduledDays,
    Expression<double>? stability,
    Expression<double>? difficulty,
    Expression<DateTime>? lastReviewedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (courseId != null) 'course_id': courseId,
      if (type != null) 'type': type,
      if (context != null) 'context': context,
      if (front != null) 'front': front,
      if (back != null) 'back': back,
      if (flag != null) 'flag': flag,
      if (suspended != null) 'suspended': suspended,
      if (repetitions != null) 'repetitions': repetitions,
      if (intervalDays != null) 'interval_days': intervalDays,
      if (easeFactor != null) 'ease_factor': easeFactor,
      if (dueAt != null) 'due_at': dueAt,
      if (phase != null) 'phase': phase,
      if (step != null) 'step': step,
      if (scheduledDays != null) 'scheduled_days': scheduledDays,
      if (stability != null) 'stability': stability,
      if (difficulty != null) 'difficulty': difficulty,
      if (lastReviewedAt != null) 'last_reviewed_at': lastReviewedAt,
    });
  }

  CardsCompanion copyWith({
    Value<int>? id,
    Value<int>? courseId,
    Value<CardType>? type,
    Value<String>? context,
    Value<String>? front,
    Value<String>? back,
    Value<CardFlag>? flag,
    Value<bool>? suspended,
    Value<int>? repetitions,
    Value<int>? intervalDays,
    Value<double>? easeFactor,
    Value<DateTime>? dueAt,
    Value<CardPhase>? phase,
    Value<int>? step,
    Value<int>? scheduledDays,
    Value<double?>? stability,
    Value<double?>? difficulty,
    Value<DateTime?>? lastReviewedAt,
  }) {
    return CardsCompanion(
      id: id ?? this.id,
      courseId: courseId ?? this.courseId,
      type: type ?? this.type,
      context: context ?? this.context,
      front: front ?? this.front,
      back: back ?? this.back,
      flag: flag ?? this.flag,
      suspended: suspended ?? this.suspended,
      repetitions: repetitions ?? this.repetitions,
      intervalDays: intervalDays ?? this.intervalDays,
      easeFactor: easeFactor ?? this.easeFactor,
      dueAt: dueAt ?? this.dueAt,
      phase: phase ?? this.phase,
      step: step ?? this.step,
      scheduledDays: scheduledDays ?? this.scheduledDays,
      stability: stability ?? this.stability,
      difficulty: difficulty ?? this.difficulty,
      lastReviewedAt: lastReviewedAt ?? this.lastReviewedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (courseId.present) {
      map['course_id'] = Variable<int>(courseId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(
        $CardsTable.$convertertype.toSql(type.value),
      );
    }
    if (context.present) {
      map['context'] = Variable<String>(context.value);
    }
    if (front.present) {
      map['front'] = Variable<String>(front.value);
    }
    if (back.present) {
      map['back'] = Variable<String>(back.value);
    }
    if (flag.present) {
      map['flag'] = Variable<String>(
        $CardsTable.$converterflag.toSql(flag.value),
      );
    }
    if (suspended.present) {
      map['suspended'] = Variable<bool>(suspended.value);
    }
    if (repetitions.present) {
      map['repetitions'] = Variable<int>(repetitions.value);
    }
    if (intervalDays.present) {
      map['interval_days'] = Variable<int>(intervalDays.value);
    }
    if (easeFactor.present) {
      map['ease_factor'] = Variable<double>(easeFactor.value);
    }
    if (dueAt.present) {
      map['due_at'] = Variable<DateTime>(dueAt.value);
    }
    if (phase.present) {
      map['phase'] = Variable<String>(
        $CardsTable.$converterphase.toSql(phase.value),
      );
    }
    if (step.present) {
      map['step'] = Variable<int>(step.value);
    }
    if (scheduledDays.present) {
      map['scheduled_days'] = Variable<int>(scheduledDays.value);
    }
    if (stability.present) {
      map['stability'] = Variable<double>(stability.value);
    }
    if (difficulty.present) {
      map['difficulty'] = Variable<double>(difficulty.value);
    }
    if (lastReviewedAt.present) {
      map['last_reviewed_at'] = Variable<DateTime>(lastReviewedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CardsCompanion(')
          ..write('id: $id, ')
          ..write('courseId: $courseId, ')
          ..write('type: $type, ')
          ..write('context: $context, ')
          ..write('front: $front, ')
          ..write('back: $back, ')
          ..write('flag: $flag, ')
          ..write('suspended: $suspended, ')
          ..write('repetitions: $repetitions, ')
          ..write('intervalDays: $intervalDays, ')
          ..write('easeFactor: $easeFactor, ')
          ..write('dueAt: $dueAt, ')
          ..write('phase: $phase, ')
          ..write('step: $step, ')
          ..write('scheduledDays: $scheduledDays, ')
          ..write('stability: $stability, ')
          ..write('difficulty: $difficulty, ')
          ..write('lastReviewedAt: $lastReviewedAt')
          ..write(')'))
        .toString();
  }
}

class $ReviewsTable extends Reviews with TableInfo<$ReviewsTable, ReviewRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReviewsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _cardIdMeta = const VerificationMeta('cardId');
  @override
  late final GeneratedColumn<int> cardId = GeneratedColumn<int>(
    'card_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES cards (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _reviewedAtMeta = const VerificationMeta(
    'reviewedAt',
  );
  @override
  late final GeneratedColumn<DateTime> reviewedAt = GeneratedColumn<DateTime>(
    'reviewed_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _gradeMeta = const VerificationMeta('grade');
  @override
  late final GeneratedColumn<int> grade = GeneratedColumn<int>(
    'grade',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _intervalBeforeDaysMeta =
      const VerificationMeta('intervalBeforeDays');
  @override
  late final GeneratedColumn<int> intervalBeforeDays = GeneratedColumn<int>(
    'interval_before_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _intervalAfterDaysMeta = const VerificationMeta(
    'intervalAfterDays',
  );
  @override
  late final GeneratedColumn<int> intervalAfterDays = GeneratedColumn<int>(
    'interval_after_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<CardPhase?, String> phaseBefore =
      GeneratedColumn<String>(
        'phase_before',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<CardPhase?>($ReviewsTable.$converterphaseBeforen);
  @override
  List<GeneratedColumn> get $columns => [
    id,
    cardId,
    reviewedAt,
    grade,
    intervalBeforeDays,
    intervalAfterDays,
    phaseBefore,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reviews';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReviewRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('card_id')) {
      context.handle(
        _cardIdMeta,
        cardId.isAcceptableOrUnknown(data['card_id']!, _cardIdMeta),
      );
    } else if (isInserting) {
      context.missing(_cardIdMeta);
    }
    if (data.containsKey('reviewed_at')) {
      context.handle(
        _reviewedAtMeta,
        reviewedAt.isAcceptableOrUnknown(data['reviewed_at']!, _reviewedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_reviewedAtMeta);
    }
    if (data.containsKey('grade')) {
      context.handle(
        _gradeMeta,
        grade.isAcceptableOrUnknown(data['grade']!, _gradeMeta),
      );
    } else if (isInserting) {
      context.missing(_gradeMeta);
    }
    if (data.containsKey('interval_before_days')) {
      context.handle(
        _intervalBeforeDaysMeta,
        intervalBeforeDays.isAcceptableOrUnknown(
          data['interval_before_days']!,
          _intervalBeforeDaysMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_intervalBeforeDaysMeta);
    }
    if (data.containsKey('interval_after_days')) {
      context.handle(
        _intervalAfterDaysMeta,
        intervalAfterDays.isAcceptableOrUnknown(
          data['interval_after_days']!,
          _intervalAfterDaysMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_intervalAfterDaysMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReviewRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReviewRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      cardId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}card_id'],
      )!,
      reviewedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}reviewed_at'],
      )!,
      grade: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}grade'],
      )!,
      intervalBeforeDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}interval_before_days'],
      )!,
      intervalAfterDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}interval_after_days'],
      )!,
      phaseBefore: $ReviewsTable.$converterphaseBeforen.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}phase_before'],
        ),
      ),
    );
  }

  @override
  $ReviewsTable createAlias(String alias) {
    return $ReviewsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<CardPhase, String, String> $converterphaseBefore =
      const EnumNameConverter<CardPhase>(CardPhase.values);
  static JsonTypeConverter2<CardPhase?, String?, String?>
  $converterphaseBeforen = JsonTypeConverter2.asNullable($converterphaseBefore);
}

class ReviewRow extends DataClass implements Insertable<ReviewRow> {
  final int id;

  /// Foreign key to Cards, cascade: deleting a card deletes its history.
  final int cardId;

  /// When the review happened (UTC).
  final DateTime reviewedAt;

  /// The grade chosen by the user (1, 3, 4 or 5; see ReviewGrade.quality).
  final int grade;
  final int intervalBeforeDays;
  final int intervalAfterDays;

  /// Phase of the card before the answer; null for the reviews made with SM-2,
  /// before version 5 of the database.
  final CardPhase? phaseBefore;
  const ReviewRow({
    required this.id,
    required this.cardId,
    required this.reviewedAt,
    required this.grade,
    required this.intervalBeforeDays,
    required this.intervalAfterDays,
    this.phaseBefore,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['card_id'] = Variable<int>(cardId);
    map['reviewed_at'] = Variable<DateTime>(reviewedAt);
    map['grade'] = Variable<int>(grade);
    map['interval_before_days'] = Variable<int>(intervalBeforeDays);
    map['interval_after_days'] = Variable<int>(intervalAfterDays);
    if (!nullToAbsent || phaseBefore != null) {
      map['phase_before'] = Variable<String>(
        $ReviewsTable.$converterphaseBeforen.toSql(phaseBefore),
      );
    }
    return map;
  }

  ReviewsCompanion toCompanion(bool nullToAbsent) {
    return ReviewsCompanion(
      id: Value(id),
      cardId: Value(cardId),
      reviewedAt: Value(reviewedAt),
      grade: Value(grade),
      intervalBeforeDays: Value(intervalBeforeDays),
      intervalAfterDays: Value(intervalAfterDays),
      phaseBefore: phaseBefore == null && nullToAbsent
          ? const Value.absent()
          : Value(phaseBefore),
    );
  }

  factory ReviewRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReviewRow(
      id: serializer.fromJson<int>(json['id']),
      cardId: serializer.fromJson<int>(json['cardId']),
      reviewedAt: serializer.fromJson<DateTime>(json['reviewedAt']),
      grade: serializer.fromJson<int>(json['grade']),
      intervalBeforeDays: serializer.fromJson<int>(json['intervalBeforeDays']),
      intervalAfterDays: serializer.fromJson<int>(json['intervalAfterDays']),
      phaseBefore: $ReviewsTable.$converterphaseBeforen.fromJson(
        serializer.fromJson<String?>(json['phaseBefore']),
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'cardId': serializer.toJson<int>(cardId),
      'reviewedAt': serializer.toJson<DateTime>(reviewedAt),
      'grade': serializer.toJson<int>(grade),
      'intervalBeforeDays': serializer.toJson<int>(intervalBeforeDays),
      'intervalAfterDays': serializer.toJson<int>(intervalAfterDays),
      'phaseBefore': serializer.toJson<String?>(
        $ReviewsTable.$converterphaseBeforen.toJson(phaseBefore),
      ),
    };
  }

  ReviewRow copyWith({
    int? id,
    int? cardId,
    DateTime? reviewedAt,
    int? grade,
    int? intervalBeforeDays,
    int? intervalAfterDays,
    Value<CardPhase?> phaseBefore = const Value.absent(),
  }) => ReviewRow(
    id: id ?? this.id,
    cardId: cardId ?? this.cardId,
    reviewedAt: reviewedAt ?? this.reviewedAt,
    grade: grade ?? this.grade,
    intervalBeforeDays: intervalBeforeDays ?? this.intervalBeforeDays,
    intervalAfterDays: intervalAfterDays ?? this.intervalAfterDays,
    phaseBefore: phaseBefore.present ? phaseBefore.value : this.phaseBefore,
  );
  ReviewRow copyWithCompanion(ReviewsCompanion data) {
    return ReviewRow(
      id: data.id.present ? data.id.value : this.id,
      cardId: data.cardId.present ? data.cardId.value : this.cardId,
      reviewedAt: data.reviewedAt.present
          ? data.reviewedAt.value
          : this.reviewedAt,
      grade: data.grade.present ? data.grade.value : this.grade,
      intervalBeforeDays: data.intervalBeforeDays.present
          ? data.intervalBeforeDays.value
          : this.intervalBeforeDays,
      intervalAfterDays: data.intervalAfterDays.present
          ? data.intervalAfterDays.value
          : this.intervalAfterDays,
      phaseBefore: data.phaseBefore.present
          ? data.phaseBefore.value
          : this.phaseBefore,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReviewRow(')
          ..write('id: $id, ')
          ..write('cardId: $cardId, ')
          ..write('reviewedAt: $reviewedAt, ')
          ..write('grade: $grade, ')
          ..write('intervalBeforeDays: $intervalBeforeDays, ')
          ..write('intervalAfterDays: $intervalAfterDays, ')
          ..write('phaseBefore: $phaseBefore')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    cardId,
    reviewedAt,
    grade,
    intervalBeforeDays,
    intervalAfterDays,
    phaseBefore,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReviewRow &&
          other.id == this.id &&
          other.cardId == this.cardId &&
          other.reviewedAt == this.reviewedAt &&
          other.grade == this.grade &&
          other.intervalBeforeDays == this.intervalBeforeDays &&
          other.intervalAfterDays == this.intervalAfterDays &&
          other.phaseBefore == this.phaseBefore);
}

class ReviewsCompanion extends UpdateCompanion<ReviewRow> {
  final Value<int> id;
  final Value<int> cardId;
  final Value<DateTime> reviewedAt;
  final Value<int> grade;
  final Value<int> intervalBeforeDays;
  final Value<int> intervalAfterDays;
  final Value<CardPhase?> phaseBefore;
  const ReviewsCompanion({
    this.id = const Value.absent(),
    this.cardId = const Value.absent(),
    this.reviewedAt = const Value.absent(),
    this.grade = const Value.absent(),
    this.intervalBeforeDays = const Value.absent(),
    this.intervalAfterDays = const Value.absent(),
    this.phaseBefore = const Value.absent(),
  });
  ReviewsCompanion.insert({
    this.id = const Value.absent(),
    required int cardId,
    required DateTime reviewedAt,
    required int grade,
    required int intervalBeforeDays,
    required int intervalAfterDays,
    this.phaseBefore = const Value.absent(),
  }) : cardId = Value(cardId),
       reviewedAt = Value(reviewedAt),
       grade = Value(grade),
       intervalBeforeDays = Value(intervalBeforeDays),
       intervalAfterDays = Value(intervalAfterDays);
  static Insertable<ReviewRow> custom({
    Expression<int>? id,
    Expression<int>? cardId,
    Expression<DateTime>? reviewedAt,
    Expression<int>? grade,
    Expression<int>? intervalBeforeDays,
    Expression<int>? intervalAfterDays,
    Expression<String>? phaseBefore,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (cardId != null) 'card_id': cardId,
      if (reviewedAt != null) 'reviewed_at': reviewedAt,
      if (grade != null) 'grade': grade,
      if (intervalBeforeDays != null)
        'interval_before_days': intervalBeforeDays,
      if (intervalAfterDays != null) 'interval_after_days': intervalAfterDays,
      if (phaseBefore != null) 'phase_before': phaseBefore,
    });
  }

  ReviewsCompanion copyWith({
    Value<int>? id,
    Value<int>? cardId,
    Value<DateTime>? reviewedAt,
    Value<int>? grade,
    Value<int>? intervalBeforeDays,
    Value<int>? intervalAfterDays,
    Value<CardPhase?>? phaseBefore,
  }) {
    return ReviewsCompanion(
      id: id ?? this.id,
      cardId: cardId ?? this.cardId,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      grade: grade ?? this.grade,
      intervalBeforeDays: intervalBeforeDays ?? this.intervalBeforeDays,
      intervalAfterDays: intervalAfterDays ?? this.intervalAfterDays,
      phaseBefore: phaseBefore ?? this.phaseBefore,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (cardId.present) {
      map['card_id'] = Variable<int>(cardId.value);
    }
    if (reviewedAt.present) {
      map['reviewed_at'] = Variable<DateTime>(reviewedAt.value);
    }
    if (grade.present) {
      map['grade'] = Variable<int>(grade.value);
    }
    if (intervalBeforeDays.present) {
      map['interval_before_days'] = Variable<int>(intervalBeforeDays.value);
    }
    if (intervalAfterDays.present) {
      map['interval_after_days'] = Variable<int>(intervalAfterDays.value);
    }
    if (phaseBefore.present) {
      map['phase_before'] = Variable<String>(
        $ReviewsTable.$converterphaseBeforen.toSql(phaseBefore.value),
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReviewsCompanion(')
          ..write('id: $id, ')
          ..write('cardId: $cardId, ')
          ..write('reviewedAt: $reviewedAt, ')
          ..write('grade: $grade, ')
          ..write('intervalBeforeDays: $intervalBeforeDays, ')
          ..write('intervalAfterDays: $intervalAfterDays, ')
          ..write('phaseBefore: $phaseBefore')
          ..write(')'))
        .toString();
  }
}

class $CardIntroductionsTable extends CardIntroductions
    with TableInfo<$CardIntroductionsTable, CardIntroductionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CardIntroductionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _reviewIdMeta = const VerificationMeta(
    'reviewId',
  );
  @override
  late final GeneratedColumn<int> reviewId = GeneratedColumn<int>(
    'review_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _introducedAtMeta = const VerificationMeta(
    'introducedAt',
  );
  @override
  late final GeneratedColumn<DateTime> introducedAt = GeneratedColumn<DateTime>(
    'introduced_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [reviewId, introducedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'card_introductions';
  @override
  VerificationContext validateIntegrity(
    Insertable<CardIntroductionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('review_id')) {
      context.handle(
        _reviewIdMeta,
        reviewId.isAcceptableOrUnknown(data['review_id']!, _reviewIdMeta),
      );
    }
    if (data.containsKey('introduced_at')) {
      context.handle(
        _introducedAtMeta,
        introducedAt.isAcceptableOrUnknown(
          data['introduced_at']!,
          _introducedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_introducedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {reviewId};
  @override
  CardIntroductionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CardIntroductionRow(
      reviewId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}review_id'],
      )!,
      introducedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}introduced_at'],
      )!,
    );
  }

  @override
  $CardIntroductionsTable createAlias(String alias) {
    return $CardIntroductionsTable(attachedDatabase, alias);
  }
}

class CardIntroductionRow extends DataClass
    implements Insertable<CardIntroductionRow> {
  /// The row of this answer in [Reviews]. Not a foreign key: it stays when the
  /// card is deleted. The ids of the reviews are never used twice.
  final int reviewId;

  /// When it happened (UTC): the date of the review.
  final DateTime introducedAt;
  const CardIntroductionRow({
    required this.reviewId,
    required this.introducedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['review_id'] = Variable<int>(reviewId);
    map['introduced_at'] = Variable<DateTime>(introducedAt);
    return map;
  }

  CardIntroductionsCompanion toCompanion(bool nullToAbsent) {
    return CardIntroductionsCompanion(
      reviewId: Value(reviewId),
      introducedAt: Value(introducedAt),
    );
  }

  factory CardIntroductionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CardIntroductionRow(
      reviewId: serializer.fromJson<int>(json['reviewId']),
      introducedAt: serializer.fromJson<DateTime>(json['introducedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'reviewId': serializer.toJson<int>(reviewId),
      'introducedAt': serializer.toJson<DateTime>(introducedAt),
    };
  }

  CardIntroductionRow copyWith({int? reviewId, DateTime? introducedAt}) =>
      CardIntroductionRow(
        reviewId: reviewId ?? this.reviewId,
        introducedAt: introducedAt ?? this.introducedAt,
      );
  CardIntroductionRow copyWithCompanion(CardIntroductionsCompanion data) {
    return CardIntroductionRow(
      reviewId: data.reviewId.present ? data.reviewId.value : this.reviewId,
      introducedAt: data.introducedAt.present
          ? data.introducedAt.value
          : this.introducedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CardIntroductionRow(')
          ..write('reviewId: $reviewId, ')
          ..write('introducedAt: $introducedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(reviewId, introducedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CardIntroductionRow &&
          other.reviewId == this.reviewId &&
          other.introducedAt == this.introducedAt);
}

class CardIntroductionsCompanion extends UpdateCompanion<CardIntroductionRow> {
  final Value<int> reviewId;
  final Value<DateTime> introducedAt;
  const CardIntroductionsCompanion({
    this.reviewId = const Value.absent(),
    this.introducedAt = const Value.absent(),
  });
  CardIntroductionsCompanion.insert({
    this.reviewId = const Value.absent(),
    required DateTime introducedAt,
  }) : introducedAt = Value(introducedAt);
  static Insertable<CardIntroductionRow> custom({
    Expression<int>? reviewId,
    Expression<DateTime>? introducedAt,
  }) {
    return RawValuesInsertable({
      if (reviewId != null) 'review_id': reviewId,
      if (introducedAt != null) 'introduced_at': introducedAt,
    });
  }

  CardIntroductionsCompanion copyWith({
    Value<int>? reviewId,
    Value<DateTime>? introducedAt,
  }) {
    return CardIntroductionsCompanion(
      reviewId: reviewId ?? this.reviewId,
      introducedAt: introducedAt ?? this.introducedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (reviewId.present) {
      map['review_id'] = Variable<int>(reviewId.value);
    }
    if (introducedAt.present) {
      map['introduced_at'] = Variable<DateTime>(introducedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CardIntroductionsCompanion(')
          ..write('reviewId: $reviewId, ')
          ..write('introducedAt: $introducedAt')
          ..write(')'))
        .toString();
  }
}

class $GenerationsTable extends Generations
    with TableInfo<$GenerationsTable, GenerationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GenerationsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _subjectIdMeta = const VerificationMeta(
    'subjectId',
  );
  @override
  late final GeneratedColumn<int> subjectId = GeneratedColumn<int>(
    'subject_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES subjects (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<List<String>, String> files =
      GeneratedColumn<String>(
        'files',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<List<String>>($GenerationsTable.$converterfiles);
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DocumentKind, String> kind =
      GeneratedColumn<String>(
        'kind',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: Constant(DocumentKind.course.name),
      ).withConverter<DocumentKind>($GenerationsTable.$converterkind);
  @override
  late final GeneratedColumnWithTypeConverter<GenerationOutput, String> output =
      GeneratedColumn<String>(
        'output',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: Constant(GenerationOutput.textAndCards.name),
      ).withConverter<GenerationOutput>($GenerationsTable.$converteroutput);
  static const VerificationMeta _isContentConfirmedMeta =
      const VerificationMeta('isContentConfirmed');
  @override
  late final GeneratedColumn<bool> isContentConfirmed = GeneratedColumn<bool>(
    'is_content_confirmed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_content_confirmed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _draftMeta = const VerificationMeta('draft');
  @override
  late final GeneratedColumn<String> draft = GeneratedColumn<String>(
    'draft',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reviewJsonMeta = const VerificationMeta(
    'reviewJson',
  );
  @override
  late final GeneratedColumn<String> reviewJson = GeneratedColumn<String>(
    'review_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cardsJsonMeta = const VerificationMeta(
    'cardsJson',
  );
  @override
  late final GeneratedColumn<String> cardsJson = GeneratedColumn<String>(
    'cards_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cardsForCourseIdMeta = const VerificationMeta(
    'cardsForCourseId',
  );
  @override
  late final GeneratedColumn<int> cardsForCourseId = GeneratedColumn<int>(
    'cards_for_course_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES courses (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _courseIdMeta = const VerificationMeta(
    'courseId',
  );
  @override
  late final GeneratedColumn<int> courseId = GeneratedColumn<int>(
    'course_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES courses (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<AiErrorKind?, String> errorKind =
      GeneratedColumn<String>(
        'error_kind',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<AiErrorKind?>($GenerationsTable.$convertererrorKindn);
  static const VerificationMeta _errorDetailMeta = const VerificationMeta(
    'errorDetail',
  );
  @override
  late final GeneratedColumn<String> errorDetail = GeneratedColumn<String>(
    'error_detail',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _inputTokensMeta = const VerificationMeta(
    'inputTokens',
  );
  @override
  late final GeneratedColumn<int> inputTokens = GeneratedColumn<int>(
    'input_tokens',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _outputTokensMeta = const VerificationMeta(
    'outputTokens',
  );
  @override
  late final GeneratedColumn<int> outputTokens = GeneratedColumn<int>(
    'output_tokens',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  late final GeneratedColumnWithTypeConverter<List<AiCall>, String> calls =
      GeneratedColumn<String>(
        'calls',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      ).withConverter<List<AiCall>>($GenerationsTable.$convertercalls);
  @override
  List<GeneratedColumn> get $columns => [
    id,
    subjectId,
    files,
    createdAt,
    kind,
    output,
    isContentConfirmed,
    draft,
    reviewJson,
    cardsJson,
    cardsForCourseId,
    courseId,
    errorKind,
    errorDetail,
    inputTokens,
    outputTokens,
    calls,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'generations';
  @override
  VerificationContext validateIntegrity(
    Insertable<GenerationRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('subject_id')) {
      context.handle(
        _subjectIdMeta,
        subjectId.isAcceptableOrUnknown(data['subject_id']!, _subjectIdMeta),
      );
    } else if (isInserting) {
      context.missing(_subjectIdMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('is_content_confirmed')) {
      context.handle(
        _isContentConfirmedMeta,
        isContentConfirmed.isAcceptableOrUnknown(
          data['is_content_confirmed']!,
          _isContentConfirmedMeta,
        ),
      );
    }
    if (data.containsKey('draft')) {
      context.handle(
        _draftMeta,
        draft.isAcceptableOrUnknown(data['draft']!, _draftMeta),
      );
    }
    if (data.containsKey('review_json')) {
      context.handle(
        _reviewJsonMeta,
        reviewJson.isAcceptableOrUnknown(data['review_json']!, _reviewJsonMeta),
      );
    }
    if (data.containsKey('cards_json')) {
      context.handle(
        _cardsJsonMeta,
        cardsJson.isAcceptableOrUnknown(data['cards_json']!, _cardsJsonMeta),
      );
    }
    if (data.containsKey('cards_for_course_id')) {
      context.handle(
        _cardsForCourseIdMeta,
        cardsForCourseId.isAcceptableOrUnknown(
          data['cards_for_course_id']!,
          _cardsForCourseIdMeta,
        ),
      );
    }
    if (data.containsKey('course_id')) {
      context.handle(
        _courseIdMeta,
        courseId.isAcceptableOrUnknown(data['course_id']!, _courseIdMeta),
      );
    }
    if (data.containsKey('error_detail')) {
      context.handle(
        _errorDetailMeta,
        errorDetail.isAcceptableOrUnknown(
          data['error_detail']!,
          _errorDetailMeta,
        ),
      );
    }
    if (data.containsKey('input_tokens')) {
      context.handle(
        _inputTokensMeta,
        inputTokens.isAcceptableOrUnknown(
          data['input_tokens']!,
          _inputTokensMeta,
        ),
      );
    }
    if (data.containsKey('output_tokens')) {
      context.handle(
        _outputTokensMeta,
        outputTokens.isAcceptableOrUnknown(
          data['output_tokens']!,
          _outputTokensMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  GenerationRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GenerationRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      subjectId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}subject_id'],
      )!,
      files: $GenerationsTable.$converterfiles.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}files'],
        )!,
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      kind: $GenerationsTable.$converterkind.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}kind'],
        )!,
      ),
      output: $GenerationsTable.$converteroutput.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}output'],
        )!,
      ),
      isContentConfirmed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_content_confirmed'],
      )!,
      draft: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}draft'],
      ),
      reviewJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}review_json'],
      ),
      cardsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cards_json'],
      ),
      cardsForCourseId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cards_for_course_id'],
      ),
      courseId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}course_id'],
      ),
      errorKind: $GenerationsTable.$convertererrorKindn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}error_kind'],
        ),
      ),
      errorDetail: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_detail'],
      ),
      inputTokens: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}input_tokens'],
      )!,
      outputTokens: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}output_tokens'],
      )!,
      calls: $GenerationsTable.$convertercalls.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}calls'],
        )!,
      ),
    );
  }

  @override
  $GenerationsTable createAlias(String alias) {
    return $GenerationsTable(attachedDatabase, alias);
  }

  static TypeConverter<List<String>, String> $converterfiles =
      const StringListConverter();
  static JsonTypeConverter2<DocumentKind, String, String> $converterkind =
      const EnumNameConverter<DocumentKind>(DocumentKind.values);
  static JsonTypeConverter2<GenerationOutput, String, String> $converteroutput =
      const EnumNameConverter<GenerationOutput>(GenerationOutput.values);
  static JsonTypeConverter2<AiErrorKind, String, String> $convertererrorKind =
      const EnumNameConverter<AiErrorKind>(AiErrorKind.values);
  static JsonTypeConverter2<AiErrorKind?, String?, String?>
  $convertererrorKindn = JsonTypeConverter2.asNullable($convertererrorKind);
  static TypeConverter<List<AiCall>, String> $convertercalls =
      const AiCallListConverter();
}

class GenerationRow extends DataClass implements Insertable<GenerationRow> {
  final int id;

  /// The subject that will receive the course.
  final int subjectId;

  /// The photos in order, or the PDF: paths inside the folder of
  /// GenerationFiles.
  final List<String> files;
  final DateTime createdAt;

  /// What the pages are: it decides what the AI is asked to write.
  final DocumentKind kind;

  /// What the user wants from the pages. Ignored if [cardsForCourseId] is set.
  final GenerationOutput output;

  /// The AI found nothing to study, and the user asked to go on.
  final bool isContentConfirmed;

  /// Answer of the first call: the course, before its corrections.
  final String? draft;

  /// Answer of the second call: the corrections (JSON).
  final String? reviewJson;

  /// Answer of the third call: the cards (JSON).
  final String? cardsJson;

  /// The course that receives the cards, when only cards are asked for (for an
  /// imported course, for example). null: the generation writes a course too.
  /// cascade: without its course, this work has no use any more.
  final int? cardsForCourseId;

  /// The course finished at the end; null until then.
  /// cascade: with "set null", deleting the course would make the generation
  /// look unfinished, and it would start again.
  final int? courseId;

  /// Why the last attempt failed; null if there was no failure.
  final AiErrorKind? errorKind;
  final String? errorDetail;

  /// Total of all the calls, failed answers included when they are known.
  final int inputTokens;
  final int outputTokens;

  /// The detail of these calls: model, tokens and duration of each one.
  final List<AiCall> calls;
  const GenerationRow({
    required this.id,
    required this.subjectId,
    required this.files,
    required this.createdAt,
    required this.kind,
    required this.output,
    required this.isContentConfirmed,
    this.draft,
    this.reviewJson,
    this.cardsJson,
    this.cardsForCourseId,
    this.courseId,
    this.errorKind,
    this.errorDetail,
    required this.inputTokens,
    required this.outputTokens,
    required this.calls,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['subject_id'] = Variable<int>(subjectId);
    {
      map['files'] = Variable<String>(
        $GenerationsTable.$converterfiles.toSql(files),
      );
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    {
      map['kind'] = Variable<String>(
        $GenerationsTable.$converterkind.toSql(kind),
      );
    }
    {
      map['output'] = Variable<String>(
        $GenerationsTable.$converteroutput.toSql(output),
      );
    }
    map['is_content_confirmed'] = Variable<bool>(isContentConfirmed);
    if (!nullToAbsent || draft != null) {
      map['draft'] = Variable<String>(draft);
    }
    if (!nullToAbsent || reviewJson != null) {
      map['review_json'] = Variable<String>(reviewJson);
    }
    if (!nullToAbsent || cardsJson != null) {
      map['cards_json'] = Variable<String>(cardsJson);
    }
    if (!nullToAbsent || cardsForCourseId != null) {
      map['cards_for_course_id'] = Variable<int>(cardsForCourseId);
    }
    if (!nullToAbsent || courseId != null) {
      map['course_id'] = Variable<int>(courseId);
    }
    if (!nullToAbsent || errorKind != null) {
      map['error_kind'] = Variable<String>(
        $GenerationsTable.$convertererrorKindn.toSql(errorKind),
      );
    }
    if (!nullToAbsent || errorDetail != null) {
      map['error_detail'] = Variable<String>(errorDetail);
    }
    map['input_tokens'] = Variable<int>(inputTokens);
    map['output_tokens'] = Variable<int>(outputTokens);
    {
      map['calls'] = Variable<String>(
        $GenerationsTable.$convertercalls.toSql(calls),
      );
    }
    return map;
  }

  GenerationsCompanion toCompanion(bool nullToAbsent) {
    return GenerationsCompanion(
      id: Value(id),
      subjectId: Value(subjectId),
      files: Value(files),
      createdAt: Value(createdAt),
      kind: Value(kind),
      output: Value(output),
      isContentConfirmed: Value(isContentConfirmed),
      draft: draft == null && nullToAbsent
          ? const Value.absent()
          : Value(draft),
      reviewJson: reviewJson == null && nullToAbsent
          ? const Value.absent()
          : Value(reviewJson),
      cardsJson: cardsJson == null && nullToAbsent
          ? const Value.absent()
          : Value(cardsJson),
      cardsForCourseId: cardsForCourseId == null && nullToAbsent
          ? const Value.absent()
          : Value(cardsForCourseId),
      courseId: courseId == null && nullToAbsent
          ? const Value.absent()
          : Value(courseId),
      errorKind: errorKind == null && nullToAbsent
          ? const Value.absent()
          : Value(errorKind),
      errorDetail: errorDetail == null && nullToAbsent
          ? const Value.absent()
          : Value(errorDetail),
      inputTokens: Value(inputTokens),
      outputTokens: Value(outputTokens),
      calls: Value(calls),
    );
  }

  factory GenerationRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GenerationRow(
      id: serializer.fromJson<int>(json['id']),
      subjectId: serializer.fromJson<int>(json['subjectId']),
      files: serializer.fromJson<List<String>>(json['files']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      kind: $GenerationsTable.$converterkind.fromJson(
        serializer.fromJson<String>(json['kind']),
      ),
      output: $GenerationsTable.$converteroutput.fromJson(
        serializer.fromJson<String>(json['output']),
      ),
      isContentConfirmed: serializer.fromJson<bool>(json['isContentConfirmed']),
      draft: serializer.fromJson<String?>(json['draft']),
      reviewJson: serializer.fromJson<String?>(json['reviewJson']),
      cardsJson: serializer.fromJson<String?>(json['cardsJson']),
      cardsForCourseId: serializer.fromJson<int?>(json['cardsForCourseId']),
      courseId: serializer.fromJson<int?>(json['courseId']),
      errorKind: $GenerationsTable.$convertererrorKindn.fromJson(
        serializer.fromJson<String?>(json['errorKind']),
      ),
      errorDetail: serializer.fromJson<String?>(json['errorDetail']),
      inputTokens: serializer.fromJson<int>(json['inputTokens']),
      outputTokens: serializer.fromJson<int>(json['outputTokens']),
      calls: serializer.fromJson<List<AiCall>>(json['calls']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'subjectId': serializer.toJson<int>(subjectId),
      'files': serializer.toJson<List<String>>(files),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'kind': serializer.toJson<String>(
        $GenerationsTable.$converterkind.toJson(kind),
      ),
      'output': serializer.toJson<String>(
        $GenerationsTable.$converteroutput.toJson(output),
      ),
      'isContentConfirmed': serializer.toJson<bool>(isContentConfirmed),
      'draft': serializer.toJson<String?>(draft),
      'reviewJson': serializer.toJson<String?>(reviewJson),
      'cardsJson': serializer.toJson<String?>(cardsJson),
      'cardsForCourseId': serializer.toJson<int?>(cardsForCourseId),
      'courseId': serializer.toJson<int?>(courseId),
      'errorKind': serializer.toJson<String?>(
        $GenerationsTable.$convertererrorKindn.toJson(errorKind),
      ),
      'errorDetail': serializer.toJson<String?>(errorDetail),
      'inputTokens': serializer.toJson<int>(inputTokens),
      'outputTokens': serializer.toJson<int>(outputTokens),
      'calls': serializer.toJson<List<AiCall>>(calls),
    };
  }

  GenerationRow copyWith({
    int? id,
    int? subjectId,
    List<String>? files,
    DateTime? createdAt,
    DocumentKind? kind,
    GenerationOutput? output,
    bool? isContentConfirmed,
    Value<String?> draft = const Value.absent(),
    Value<String?> reviewJson = const Value.absent(),
    Value<String?> cardsJson = const Value.absent(),
    Value<int?> cardsForCourseId = const Value.absent(),
    Value<int?> courseId = const Value.absent(),
    Value<AiErrorKind?> errorKind = const Value.absent(),
    Value<String?> errorDetail = const Value.absent(),
    int? inputTokens,
    int? outputTokens,
    List<AiCall>? calls,
  }) => GenerationRow(
    id: id ?? this.id,
    subjectId: subjectId ?? this.subjectId,
    files: files ?? this.files,
    createdAt: createdAt ?? this.createdAt,
    kind: kind ?? this.kind,
    output: output ?? this.output,
    isContentConfirmed: isContentConfirmed ?? this.isContentConfirmed,
    draft: draft.present ? draft.value : this.draft,
    reviewJson: reviewJson.present ? reviewJson.value : this.reviewJson,
    cardsJson: cardsJson.present ? cardsJson.value : this.cardsJson,
    cardsForCourseId: cardsForCourseId.present
        ? cardsForCourseId.value
        : this.cardsForCourseId,
    courseId: courseId.present ? courseId.value : this.courseId,
    errorKind: errorKind.present ? errorKind.value : this.errorKind,
    errorDetail: errorDetail.present ? errorDetail.value : this.errorDetail,
    inputTokens: inputTokens ?? this.inputTokens,
    outputTokens: outputTokens ?? this.outputTokens,
    calls: calls ?? this.calls,
  );
  GenerationRow copyWithCompanion(GenerationsCompanion data) {
    return GenerationRow(
      id: data.id.present ? data.id.value : this.id,
      subjectId: data.subjectId.present ? data.subjectId.value : this.subjectId,
      files: data.files.present ? data.files.value : this.files,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      kind: data.kind.present ? data.kind.value : this.kind,
      output: data.output.present ? data.output.value : this.output,
      isContentConfirmed: data.isContentConfirmed.present
          ? data.isContentConfirmed.value
          : this.isContentConfirmed,
      draft: data.draft.present ? data.draft.value : this.draft,
      reviewJson: data.reviewJson.present
          ? data.reviewJson.value
          : this.reviewJson,
      cardsJson: data.cardsJson.present ? data.cardsJson.value : this.cardsJson,
      cardsForCourseId: data.cardsForCourseId.present
          ? data.cardsForCourseId.value
          : this.cardsForCourseId,
      courseId: data.courseId.present ? data.courseId.value : this.courseId,
      errorKind: data.errorKind.present ? data.errorKind.value : this.errorKind,
      errorDetail: data.errorDetail.present
          ? data.errorDetail.value
          : this.errorDetail,
      inputTokens: data.inputTokens.present
          ? data.inputTokens.value
          : this.inputTokens,
      outputTokens: data.outputTokens.present
          ? data.outputTokens.value
          : this.outputTokens,
      calls: data.calls.present ? data.calls.value : this.calls,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GenerationRow(')
          ..write('id: $id, ')
          ..write('subjectId: $subjectId, ')
          ..write('files: $files, ')
          ..write('createdAt: $createdAt, ')
          ..write('kind: $kind, ')
          ..write('output: $output, ')
          ..write('isContentConfirmed: $isContentConfirmed, ')
          ..write('draft: $draft, ')
          ..write('reviewJson: $reviewJson, ')
          ..write('cardsJson: $cardsJson, ')
          ..write('cardsForCourseId: $cardsForCourseId, ')
          ..write('courseId: $courseId, ')
          ..write('errorKind: $errorKind, ')
          ..write('errorDetail: $errorDetail, ')
          ..write('inputTokens: $inputTokens, ')
          ..write('outputTokens: $outputTokens, ')
          ..write('calls: $calls')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    subjectId,
    files,
    createdAt,
    kind,
    output,
    isContentConfirmed,
    draft,
    reviewJson,
    cardsJson,
    cardsForCourseId,
    courseId,
    errorKind,
    errorDetail,
    inputTokens,
    outputTokens,
    calls,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GenerationRow &&
          other.id == this.id &&
          other.subjectId == this.subjectId &&
          other.files == this.files &&
          other.createdAt == this.createdAt &&
          other.kind == this.kind &&
          other.output == this.output &&
          other.isContentConfirmed == this.isContentConfirmed &&
          other.draft == this.draft &&
          other.reviewJson == this.reviewJson &&
          other.cardsJson == this.cardsJson &&
          other.cardsForCourseId == this.cardsForCourseId &&
          other.courseId == this.courseId &&
          other.errorKind == this.errorKind &&
          other.errorDetail == this.errorDetail &&
          other.inputTokens == this.inputTokens &&
          other.outputTokens == this.outputTokens &&
          other.calls == this.calls);
}

class GenerationsCompanion extends UpdateCompanion<GenerationRow> {
  final Value<int> id;
  final Value<int> subjectId;
  final Value<List<String>> files;
  final Value<DateTime> createdAt;
  final Value<DocumentKind> kind;
  final Value<GenerationOutput> output;
  final Value<bool> isContentConfirmed;
  final Value<String?> draft;
  final Value<String?> reviewJson;
  final Value<String?> cardsJson;
  final Value<int?> cardsForCourseId;
  final Value<int?> courseId;
  final Value<AiErrorKind?> errorKind;
  final Value<String?> errorDetail;
  final Value<int> inputTokens;
  final Value<int> outputTokens;
  final Value<List<AiCall>> calls;
  const GenerationsCompanion({
    this.id = const Value.absent(),
    this.subjectId = const Value.absent(),
    this.files = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.kind = const Value.absent(),
    this.output = const Value.absent(),
    this.isContentConfirmed = const Value.absent(),
    this.draft = const Value.absent(),
    this.reviewJson = const Value.absent(),
    this.cardsJson = const Value.absent(),
    this.cardsForCourseId = const Value.absent(),
    this.courseId = const Value.absent(),
    this.errorKind = const Value.absent(),
    this.errorDetail = const Value.absent(),
    this.inputTokens = const Value.absent(),
    this.outputTokens = const Value.absent(),
    this.calls = const Value.absent(),
  });
  GenerationsCompanion.insert({
    this.id = const Value.absent(),
    required int subjectId,
    required List<String> files,
    required DateTime createdAt,
    this.kind = const Value.absent(),
    this.output = const Value.absent(),
    this.isContentConfirmed = const Value.absent(),
    this.draft = const Value.absent(),
    this.reviewJson = const Value.absent(),
    this.cardsJson = const Value.absent(),
    this.cardsForCourseId = const Value.absent(),
    this.courseId = const Value.absent(),
    this.errorKind = const Value.absent(),
    this.errorDetail = const Value.absent(),
    this.inputTokens = const Value.absent(),
    this.outputTokens = const Value.absent(),
    this.calls = const Value.absent(),
  }) : subjectId = Value(subjectId),
       files = Value(files),
       createdAt = Value(createdAt);
  static Insertable<GenerationRow> custom({
    Expression<int>? id,
    Expression<int>? subjectId,
    Expression<String>? files,
    Expression<DateTime>? createdAt,
    Expression<String>? kind,
    Expression<String>? output,
    Expression<bool>? isContentConfirmed,
    Expression<String>? draft,
    Expression<String>? reviewJson,
    Expression<String>? cardsJson,
    Expression<int>? cardsForCourseId,
    Expression<int>? courseId,
    Expression<String>? errorKind,
    Expression<String>? errorDetail,
    Expression<int>? inputTokens,
    Expression<int>? outputTokens,
    Expression<String>? calls,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (subjectId != null) 'subject_id': subjectId,
      if (files != null) 'files': files,
      if (createdAt != null) 'created_at': createdAt,
      if (kind != null) 'kind': kind,
      if (output != null) 'output': output,
      if (isContentConfirmed != null)
        'is_content_confirmed': isContentConfirmed,
      if (draft != null) 'draft': draft,
      if (reviewJson != null) 'review_json': reviewJson,
      if (cardsJson != null) 'cards_json': cardsJson,
      if (cardsForCourseId != null) 'cards_for_course_id': cardsForCourseId,
      if (courseId != null) 'course_id': courseId,
      if (errorKind != null) 'error_kind': errorKind,
      if (errorDetail != null) 'error_detail': errorDetail,
      if (inputTokens != null) 'input_tokens': inputTokens,
      if (outputTokens != null) 'output_tokens': outputTokens,
      if (calls != null) 'calls': calls,
    });
  }

  GenerationsCompanion copyWith({
    Value<int>? id,
    Value<int>? subjectId,
    Value<List<String>>? files,
    Value<DateTime>? createdAt,
    Value<DocumentKind>? kind,
    Value<GenerationOutput>? output,
    Value<bool>? isContentConfirmed,
    Value<String?>? draft,
    Value<String?>? reviewJson,
    Value<String?>? cardsJson,
    Value<int?>? cardsForCourseId,
    Value<int?>? courseId,
    Value<AiErrorKind?>? errorKind,
    Value<String?>? errorDetail,
    Value<int>? inputTokens,
    Value<int>? outputTokens,
    Value<List<AiCall>>? calls,
  }) {
    return GenerationsCompanion(
      id: id ?? this.id,
      subjectId: subjectId ?? this.subjectId,
      files: files ?? this.files,
      createdAt: createdAt ?? this.createdAt,
      kind: kind ?? this.kind,
      output: output ?? this.output,
      isContentConfirmed: isContentConfirmed ?? this.isContentConfirmed,
      draft: draft ?? this.draft,
      reviewJson: reviewJson ?? this.reviewJson,
      cardsJson: cardsJson ?? this.cardsJson,
      cardsForCourseId: cardsForCourseId ?? this.cardsForCourseId,
      courseId: courseId ?? this.courseId,
      errorKind: errorKind ?? this.errorKind,
      errorDetail: errorDetail ?? this.errorDetail,
      inputTokens: inputTokens ?? this.inputTokens,
      outputTokens: outputTokens ?? this.outputTokens,
      calls: calls ?? this.calls,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (subjectId.present) {
      map['subject_id'] = Variable<int>(subjectId.value);
    }
    if (files.present) {
      map['files'] = Variable<String>(
        $GenerationsTable.$converterfiles.toSql(files.value),
      );
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(
        $GenerationsTable.$converterkind.toSql(kind.value),
      );
    }
    if (output.present) {
      map['output'] = Variable<String>(
        $GenerationsTable.$converteroutput.toSql(output.value),
      );
    }
    if (isContentConfirmed.present) {
      map['is_content_confirmed'] = Variable<bool>(isContentConfirmed.value);
    }
    if (draft.present) {
      map['draft'] = Variable<String>(draft.value);
    }
    if (reviewJson.present) {
      map['review_json'] = Variable<String>(reviewJson.value);
    }
    if (cardsJson.present) {
      map['cards_json'] = Variable<String>(cardsJson.value);
    }
    if (cardsForCourseId.present) {
      map['cards_for_course_id'] = Variable<int>(cardsForCourseId.value);
    }
    if (courseId.present) {
      map['course_id'] = Variable<int>(courseId.value);
    }
    if (errorKind.present) {
      map['error_kind'] = Variable<String>(
        $GenerationsTable.$convertererrorKindn.toSql(errorKind.value),
      );
    }
    if (errorDetail.present) {
      map['error_detail'] = Variable<String>(errorDetail.value);
    }
    if (inputTokens.present) {
      map['input_tokens'] = Variable<int>(inputTokens.value);
    }
    if (outputTokens.present) {
      map['output_tokens'] = Variable<int>(outputTokens.value);
    }
    if (calls.present) {
      map['calls'] = Variable<String>(
        $GenerationsTable.$convertercalls.toSql(calls.value),
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GenerationsCompanion(')
          ..write('id: $id, ')
          ..write('subjectId: $subjectId, ')
          ..write('files: $files, ')
          ..write('createdAt: $createdAt, ')
          ..write('kind: $kind, ')
          ..write('output: $output, ')
          ..write('isContentConfirmed: $isContentConfirmed, ')
          ..write('draft: $draft, ')
          ..write('reviewJson: $reviewJson, ')
          ..write('cardsJson: $cardsJson, ')
          ..write('cardsForCourseId: $cardsForCourseId, ')
          ..write('courseId: $courseId, ')
          ..write('errorKind: $errorKind, ')
          ..write('errorDetail: $errorDetail, ')
          ..write('inputTokens: $inputTokens, ')
          ..write('outputTokens: $outputTokens, ')
          ..write('calls: $calls')
          ..write(')'))
        .toString();
  }
}

class $AiExpensesTable extends AiExpenses
    with TableInfo<$AiExpensesTable, AiExpenseRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AiExpensesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _spentAtMeta = const VerificationMeta(
    'spentAt',
  );
  @override
  late final GeneratedColumn<DateTime> spentAt = GeneratedColumn<DateTime>(
    'spent_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<String> model = GeneratedColumn<String>(
    'model',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _inputTokensMeta = const VerificationMeta(
    'inputTokens',
  );
  @override
  late final GeneratedColumn<int> inputTokens = GeneratedColumn<int>(
    'input_tokens',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _outputTokensMeta = const VerificationMeta(
    'outputTokens',
  );
  @override
  late final GeneratedColumn<int> outputTokens = GeneratedColumn<int>(
    'output_tokens',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cacheWriteTokensMeta = const VerificationMeta(
    'cacheWriteTokens',
  );
  @override
  late final GeneratedColumn<int> cacheWriteTokens = GeneratedColumn<int>(
    'cache_write_tokens',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _cacheReadTokensMeta = const VerificationMeta(
    'cacheReadTokens',
  );
  @override
  late final GeneratedColumn<int> cacheReadTokens = GeneratedColumn<int>(
    'cache_read_tokens',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    spentAt,
    model,
    inputTokens,
    outputTokens,
    cacheWriteTokens,
    cacheReadTokens,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ai_expenses';
  @override
  VerificationContext validateIntegrity(
    Insertable<AiExpenseRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('spent_at')) {
      context.handle(
        _spentAtMeta,
        spentAt.isAcceptableOrUnknown(data['spent_at']!, _spentAtMeta),
      );
    } else if (isInserting) {
      context.missing(_spentAtMeta);
    }
    if (data.containsKey('model')) {
      context.handle(
        _modelMeta,
        model.isAcceptableOrUnknown(data['model']!, _modelMeta),
      );
    } else if (isInserting) {
      context.missing(_modelMeta);
    }
    if (data.containsKey('input_tokens')) {
      context.handle(
        _inputTokensMeta,
        inputTokens.isAcceptableOrUnknown(
          data['input_tokens']!,
          _inputTokensMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_inputTokensMeta);
    }
    if (data.containsKey('output_tokens')) {
      context.handle(
        _outputTokensMeta,
        outputTokens.isAcceptableOrUnknown(
          data['output_tokens']!,
          _outputTokensMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_outputTokensMeta);
    }
    if (data.containsKey('cache_write_tokens')) {
      context.handle(
        _cacheWriteTokensMeta,
        cacheWriteTokens.isAcceptableOrUnknown(
          data['cache_write_tokens']!,
          _cacheWriteTokensMeta,
        ),
      );
    }
    if (data.containsKey('cache_read_tokens')) {
      context.handle(
        _cacheReadTokensMeta,
        cacheReadTokens.isAcceptableOrUnknown(
          data['cache_read_tokens']!,
          _cacheReadTokensMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AiExpenseRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AiExpenseRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      spentAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}spent_at'],
      )!,
      model: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}model'],
      )!,
      inputTokens: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}input_tokens'],
      )!,
      outputTokens: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}output_tokens'],
      )!,
      cacheWriteTokens: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cache_write_tokens'],
      )!,
      cacheReadTokens: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cache_read_tokens'],
      )!,
    );
  }

  @override
  $AiExpensesTable createAlias(String alias) {
    return $AiExpensesTable(attachedDatabase, alias);
  }
}

class AiExpenseRow extends DataClass implements Insertable<AiExpenseRow> {
  final int id;

  /// When the answer arrived (UTC).
  final DateTime spentAt;

  /// The price is not saved: it is computed from the model and the tokens.
  final String model;

  /// Without the tokens of the cache, counted below: their prices differ.
  final int inputTokens;
  final int outputTokens;
  final int cacheWriteTokens;
  final int cacheReadTokens;
  const AiExpenseRow({
    required this.id,
    required this.spentAt,
    required this.model,
    required this.inputTokens,
    required this.outputTokens,
    required this.cacheWriteTokens,
    required this.cacheReadTokens,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['spent_at'] = Variable<DateTime>(spentAt);
    map['model'] = Variable<String>(model);
    map['input_tokens'] = Variable<int>(inputTokens);
    map['output_tokens'] = Variable<int>(outputTokens);
    map['cache_write_tokens'] = Variable<int>(cacheWriteTokens);
    map['cache_read_tokens'] = Variable<int>(cacheReadTokens);
    return map;
  }

  AiExpensesCompanion toCompanion(bool nullToAbsent) {
    return AiExpensesCompanion(
      id: Value(id),
      spentAt: Value(spentAt),
      model: Value(model),
      inputTokens: Value(inputTokens),
      outputTokens: Value(outputTokens),
      cacheWriteTokens: Value(cacheWriteTokens),
      cacheReadTokens: Value(cacheReadTokens),
    );
  }

  factory AiExpenseRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AiExpenseRow(
      id: serializer.fromJson<int>(json['id']),
      spentAt: serializer.fromJson<DateTime>(json['spentAt']),
      model: serializer.fromJson<String>(json['model']),
      inputTokens: serializer.fromJson<int>(json['inputTokens']),
      outputTokens: serializer.fromJson<int>(json['outputTokens']),
      cacheWriteTokens: serializer.fromJson<int>(json['cacheWriteTokens']),
      cacheReadTokens: serializer.fromJson<int>(json['cacheReadTokens']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'spentAt': serializer.toJson<DateTime>(spentAt),
      'model': serializer.toJson<String>(model),
      'inputTokens': serializer.toJson<int>(inputTokens),
      'outputTokens': serializer.toJson<int>(outputTokens),
      'cacheWriteTokens': serializer.toJson<int>(cacheWriteTokens),
      'cacheReadTokens': serializer.toJson<int>(cacheReadTokens),
    };
  }

  AiExpenseRow copyWith({
    int? id,
    DateTime? spentAt,
    String? model,
    int? inputTokens,
    int? outputTokens,
    int? cacheWriteTokens,
    int? cacheReadTokens,
  }) => AiExpenseRow(
    id: id ?? this.id,
    spentAt: spentAt ?? this.spentAt,
    model: model ?? this.model,
    inputTokens: inputTokens ?? this.inputTokens,
    outputTokens: outputTokens ?? this.outputTokens,
    cacheWriteTokens: cacheWriteTokens ?? this.cacheWriteTokens,
    cacheReadTokens: cacheReadTokens ?? this.cacheReadTokens,
  );
  AiExpenseRow copyWithCompanion(AiExpensesCompanion data) {
    return AiExpenseRow(
      id: data.id.present ? data.id.value : this.id,
      spentAt: data.spentAt.present ? data.spentAt.value : this.spentAt,
      model: data.model.present ? data.model.value : this.model,
      inputTokens: data.inputTokens.present
          ? data.inputTokens.value
          : this.inputTokens,
      outputTokens: data.outputTokens.present
          ? data.outputTokens.value
          : this.outputTokens,
      cacheWriteTokens: data.cacheWriteTokens.present
          ? data.cacheWriteTokens.value
          : this.cacheWriteTokens,
      cacheReadTokens: data.cacheReadTokens.present
          ? data.cacheReadTokens.value
          : this.cacheReadTokens,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AiExpenseRow(')
          ..write('id: $id, ')
          ..write('spentAt: $spentAt, ')
          ..write('model: $model, ')
          ..write('inputTokens: $inputTokens, ')
          ..write('outputTokens: $outputTokens, ')
          ..write('cacheWriteTokens: $cacheWriteTokens, ')
          ..write('cacheReadTokens: $cacheReadTokens')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    spentAt,
    model,
    inputTokens,
    outputTokens,
    cacheWriteTokens,
    cacheReadTokens,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AiExpenseRow &&
          other.id == this.id &&
          other.spentAt == this.spentAt &&
          other.model == this.model &&
          other.inputTokens == this.inputTokens &&
          other.outputTokens == this.outputTokens &&
          other.cacheWriteTokens == this.cacheWriteTokens &&
          other.cacheReadTokens == this.cacheReadTokens);
}

class AiExpensesCompanion extends UpdateCompanion<AiExpenseRow> {
  final Value<int> id;
  final Value<DateTime> spentAt;
  final Value<String> model;
  final Value<int> inputTokens;
  final Value<int> outputTokens;
  final Value<int> cacheWriteTokens;
  final Value<int> cacheReadTokens;
  const AiExpensesCompanion({
    this.id = const Value.absent(),
    this.spentAt = const Value.absent(),
    this.model = const Value.absent(),
    this.inputTokens = const Value.absent(),
    this.outputTokens = const Value.absent(),
    this.cacheWriteTokens = const Value.absent(),
    this.cacheReadTokens = const Value.absent(),
  });
  AiExpensesCompanion.insert({
    this.id = const Value.absent(),
    required DateTime spentAt,
    required String model,
    required int inputTokens,
    required int outputTokens,
    this.cacheWriteTokens = const Value.absent(),
    this.cacheReadTokens = const Value.absent(),
  }) : spentAt = Value(spentAt),
       model = Value(model),
       inputTokens = Value(inputTokens),
       outputTokens = Value(outputTokens);
  static Insertable<AiExpenseRow> custom({
    Expression<int>? id,
    Expression<DateTime>? spentAt,
    Expression<String>? model,
    Expression<int>? inputTokens,
    Expression<int>? outputTokens,
    Expression<int>? cacheWriteTokens,
    Expression<int>? cacheReadTokens,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (spentAt != null) 'spent_at': spentAt,
      if (model != null) 'model': model,
      if (inputTokens != null) 'input_tokens': inputTokens,
      if (outputTokens != null) 'output_tokens': outputTokens,
      if (cacheWriteTokens != null) 'cache_write_tokens': cacheWriteTokens,
      if (cacheReadTokens != null) 'cache_read_tokens': cacheReadTokens,
    });
  }

  AiExpensesCompanion copyWith({
    Value<int>? id,
    Value<DateTime>? spentAt,
    Value<String>? model,
    Value<int>? inputTokens,
    Value<int>? outputTokens,
    Value<int>? cacheWriteTokens,
    Value<int>? cacheReadTokens,
  }) {
    return AiExpensesCompanion(
      id: id ?? this.id,
      spentAt: spentAt ?? this.spentAt,
      model: model ?? this.model,
      inputTokens: inputTokens ?? this.inputTokens,
      outputTokens: outputTokens ?? this.outputTokens,
      cacheWriteTokens: cacheWriteTokens ?? this.cacheWriteTokens,
      cacheReadTokens: cacheReadTokens ?? this.cacheReadTokens,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (spentAt.present) {
      map['spent_at'] = Variable<DateTime>(spentAt.value);
    }
    if (model.present) {
      map['model'] = Variable<String>(model.value);
    }
    if (inputTokens.present) {
      map['input_tokens'] = Variable<int>(inputTokens.value);
    }
    if (outputTokens.present) {
      map['output_tokens'] = Variable<int>(outputTokens.value);
    }
    if (cacheWriteTokens.present) {
      map['cache_write_tokens'] = Variable<int>(cacheWriteTokens.value);
    }
    if (cacheReadTokens.present) {
      map['cache_read_tokens'] = Variable<int>(cacheReadTokens.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AiExpensesCompanion(')
          ..write('id: $id, ')
          ..write('spentAt: $spentAt, ')
          ..write('model: $model, ')
          ..write('inputTokens: $inputTokens, ')
          ..write('outputTokens: $outputTokens, ')
          ..write('cacheWriteTokens: $cacheWriteTokens, ')
          ..write('cacheReadTokens: $cacheReadTokens')
          ..write(')'))
        .toString();
  }
}

class $SettingsTable extends Settings
    with TableInfo<$SettingsTable, SettingsRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _newCardsPerDayMeta = const VerificationMeta(
    'newCardsPerDay',
  );
  @override
  late final GeneratedColumn<int> newCardsPerDay = GeneratedColumn<int>(
    'new_cards_per_day',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, newCardsPerDay];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<SettingsRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('new_cards_per_day')) {
      context.handle(
        _newCardsPerDayMeta,
        newCardsPerDay.isAcceptableOrUnknown(
          data['new_cards_per_day']!,
          _newCardsPerDayMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_newCardsPerDayMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SettingsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SettingsRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      newCardsPerDay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}new_cards_per_day'],
      )!,
    );
  }

  @override
  $SettingsTable createAlias(String alias) {
    return $SettingsTable(attachedDatabase, alias);
  }
}

class SettingsRow extends DataClass implements Insertable<SettingsRow> {
  final int id;

  /// Maximum number of new cards per day.
  final int newCardsPerDay;
  const SettingsRow({required this.id, required this.newCardsPerDay});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['new_cards_per_day'] = Variable<int>(newCardsPerDay);
    return map;
  }

  SettingsCompanion toCompanion(bool nullToAbsent) {
    return SettingsCompanion(
      id: Value(id),
      newCardsPerDay: Value(newCardsPerDay),
    );
  }

  factory SettingsRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SettingsRow(
      id: serializer.fromJson<int>(json['id']),
      newCardsPerDay: serializer.fromJson<int>(json['newCardsPerDay']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'newCardsPerDay': serializer.toJson<int>(newCardsPerDay),
    };
  }

  SettingsRow copyWith({int? id, int? newCardsPerDay}) => SettingsRow(
    id: id ?? this.id,
    newCardsPerDay: newCardsPerDay ?? this.newCardsPerDay,
  );
  SettingsRow copyWithCompanion(SettingsCompanion data) {
    return SettingsRow(
      id: data.id.present ? data.id.value : this.id,
      newCardsPerDay: data.newCardsPerDay.present
          ? data.newCardsPerDay.value
          : this.newCardsPerDay,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SettingsRow(')
          ..write('id: $id, ')
          ..write('newCardsPerDay: $newCardsPerDay')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, newCardsPerDay);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SettingsRow &&
          other.id == this.id &&
          other.newCardsPerDay == this.newCardsPerDay);
}

class SettingsCompanion extends UpdateCompanion<SettingsRow> {
  final Value<int> id;
  final Value<int> newCardsPerDay;
  const SettingsCompanion({
    this.id = const Value.absent(),
    this.newCardsPerDay = const Value.absent(),
  });
  SettingsCompanion.insert({
    this.id = const Value.absent(),
    required int newCardsPerDay,
  }) : newCardsPerDay = Value(newCardsPerDay);
  static Insertable<SettingsRow> custom({
    Expression<int>? id,
    Expression<int>? newCardsPerDay,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (newCardsPerDay != null) 'new_cards_per_day': newCardsPerDay,
    });
  }

  SettingsCompanion copyWith({Value<int>? id, Value<int>? newCardsPerDay}) {
    return SettingsCompanion(
      id: id ?? this.id,
      newCardsPerDay: newCardsPerDay ?? this.newCardsPerDay,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (newCardsPerDay.present) {
      map['new_cards_per_day'] = Variable<int>(newCardsPerDay.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettingsCompanion(')
          ..write('id: $id, ')
          ..write('newCardsPerDay: $newCardsPerDay')
          ..write(')'))
        .toString();
  }
}

class $ConversationsTable extends Conversations
    with TableInfo<$ConversationsTable, ConversationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ConversationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _titleAnswerIdMeta = const VerificationMeta(
    'titleAnswerId',
  );
  @override
  late final GeneratedColumn<String> titleAnswerId = GeneratedColumn<String>(
    'title_answer_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastMessageAtMeta = const VerificationMeta(
    'lastMessageAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastMessageAt =
      GeneratedColumn<DateTime>(
        'last_message_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _cardIdMeta = const VerificationMeta('cardId');
  @override
  late final GeneratedColumn<int> cardId = GeneratedColumn<int>(
    'card_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES cards (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _cardContextMeta = const VerificationMeta(
    'cardContext',
  );
  @override
  late final GeneratedColumn<String> cardContext = GeneratedColumn<String>(
    'card_context',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cardFrontMeta = const VerificationMeta(
    'cardFront',
  );
  @override
  late final GeneratedColumn<String> cardFront = GeneratedColumn<String>(
    'card_front',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cardBackMeta = const VerificationMeta(
    'cardBack',
  );
  @override
  late final GeneratedColumn<String> cardBack = GeneratedColumn<String>(
    'card_back',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _courseIdMeta = const VerificationMeta(
    'courseId',
  );
  @override
  late final GeneratedColumn<int> courseId = GeneratedColumn<int>(
    'course_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES courses (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _courseTitleMeta = const VerificationMeta(
    'courseTitle',
  );
  @override
  late final GeneratedColumn<String> courseTitle = GeneratedColumn<String>(
    'course_title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<List<AiUsage>, String> usage =
      GeneratedColumn<String>(
        'usage',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      ).withConverter<List<AiUsage>>($ConversationsTable.$converterusage);
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    titleAnswerId,
    createdAt,
    lastMessageAt,
    cardId,
    cardContext,
    cardFront,
    cardBack,
    courseId,
    courseTitle,
    usage,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'conversations';
  @override
  VerificationContext validateIntegrity(
    Insertable<ConversationRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('title_answer_id')) {
      context.handle(
        _titleAnswerIdMeta,
        titleAnswerId.isAcceptableOrUnknown(
          data['title_answer_id']!,
          _titleAnswerIdMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('last_message_at')) {
      context.handle(
        _lastMessageAtMeta,
        lastMessageAt.isAcceptableOrUnknown(
          data['last_message_at']!,
          _lastMessageAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastMessageAtMeta);
    }
    if (data.containsKey('card_id')) {
      context.handle(
        _cardIdMeta,
        cardId.isAcceptableOrUnknown(data['card_id']!, _cardIdMeta),
      );
    }
    if (data.containsKey('card_context')) {
      context.handle(
        _cardContextMeta,
        cardContext.isAcceptableOrUnknown(
          data['card_context']!,
          _cardContextMeta,
        ),
      );
    }
    if (data.containsKey('card_front')) {
      context.handle(
        _cardFrontMeta,
        cardFront.isAcceptableOrUnknown(data['card_front']!, _cardFrontMeta),
      );
    }
    if (data.containsKey('card_back')) {
      context.handle(
        _cardBackMeta,
        cardBack.isAcceptableOrUnknown(data['card_back']!, _cardBackMeta),
      );
    }
    if (data.containsKey('course_id')) {
      context.handle(
        _courseIdMeta,
        courseId.isAcceptableOrUnknown(data['course_id']!, _courseIdMeta),
      );
    }
    if (data.containsKey('course_title')) {
      context.handle(
        _courseTitleMeta,
        courseTitle.isAcceptableOrUnknown(
          data['course_title']!,
          _courseTitleMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ConversationRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ConversationRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
      titleAnswerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title_answer_id'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      lastMessageAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_message_at'],
      )!,
      cardId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}card_id'],
      ),
      cardContext: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}card_context'],
      ),
      cardFront: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}card_front'],
      ),
      cardBack: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}card_back'],
      ),
      courseId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}course_id'],
      ),
      courseTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}course_title'],
      ),
      usage: $ConversationsTable.$converterusage.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}usage'],
        )!,
      ),
    );
  }

  @override
  $ConversationsTable createAlias(String alias) {
    return $ConversationsTable(attachedDatabase, alias);
  }

  static TypeConverter<List<AiUsage>, String> $converterusage =
      const AiUsageListConverter();
}

class ConversationRow extends DataClass implements Insertable<ConversationRow> {
  final String id;

  /// null until the AI, or the user, gives one.
  final String? title;

  /// The answer from which the AI wrote the title, to replace this title if the
  /// answer is deleted. null if the user chose the title, or may have: nobody
  /// knows for those written before version 12 of the database.
  ///
  /// Not a foreign key: the answer also refers to its conversation.
  final String? titleAnswerId;
  final DateTime createdAt;

  /// Date (UTC) of the last question: the order of the list.
  final DateTime lastMessageAt;

  /// The card the conversation started from, with its course. The texts are
  /// copied: they stay when the card or the course is deleted, and only the
  /// link is lost. [cardFront] is null if there is no card.
  final int? cardId;
  final String? cardContext;
  final String? cardFront;
  final String? cardBack;
  final int? courseId;
  final String? courseTitle;

  /// What the AI used outside the answers: to write the title and the
  /// summaries, and for the answers deleted when a question was edited.
  final List<AiUsage> usage;
  const ConversationRow({
    required this.id,
    this.title,
    this.titleAnswerId,
    required this.createdAt,
    required this.lastMessageAt,
    this.cardId,
    this.cardContext,
    this.cardFront,
    this.cardBack,
    this.courseId,
    this.courseTitle,
    required this.usage,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    if (!nullToAbsent || titleAnswerId != null) {
      map['title_answer_id'] = Variable<String>(titleAnswerId);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['last_message_at'] = Variable<DateTime>(lastMessageAt);
    if (!nullToAbsent || cardId != null) {
      map['card_id'] = Variable<int>(cardId);
    }
    if (!nullToAbsent || cardContext != null) {
      map['card_context'] = Variable<String>(cardContext);
    }
    if (!nullToAbsent || cardFront != null) {
      map['card_front'] = Variable<String>(cardFront);
    }
    if (!nullToAbsent || cardBack != null) {
      map['card_back'] = Variable<String>(cardBack);
    }
    if (!nullToAbsent || courseId != null) {
      map['course_id'] = Variable<int>(courseId);
    }
    if (!nullToAbsent || courseTitle != null) {
      map['course_title'] = Variable<String>(courseTitle);
    }
    {
      map['usage'] = Variable<String>(
        $ConversationsTable.$converterusage.toSql(usage),
      );
    }
    return map;
  }

  ConversationsCompanion toCompanion(bool nullToAbsent) {
    return ConversationsCompanion(
      id: Value(id),
      title: title == null && nullToAbsent
          ? const Value.absent()
          : Value(title),
      titleAnswerId: titleAnswerId == null && nullToAbsent
          ? const Value.absent()
          : Value(titleAnswerId),
      createdAt: Value(createdAt),
      lastMessageAt: Value(lastMessageAt),
      cardId: cardId == null && nullToAbsent
          ? const Value.absent()
          : Value(cardId),
      cardContext: cardContext == null && nullToAbsent
          ? const Value.absent()
          : Value(cardContext),
      cardFront: cardFront == null && nullToAbsent
          ? const Value.absent()
          : Value(cardFront),
      cardBack: cardBack == null && nullToAbsent
          ? const Value.absent()
          : Value(cardBack),
      courseId: courseId == null && nullToAbsent
          ? const Value.absent()
          : Value(courseId),
      courseTitle: courseTitle == null && nullToAbsent
          ? const Value.absent()
          : Value(courseTitle),
      usage: Value(usage),
    );
  }

  factory ConversationRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ConversationRow(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String?>(json['title']),
      titleAnswerId: serializer.fromJson<String?>(json['titleAnswerId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      lastMessageAt: serializer.fromJson<DateTime>(json['lastMessageAt']),
      cardId: serializer.fromJson<int?>(json['cardId']),
      cardContext: serializer.fromJson<String?>(json['cardContext']),
      cardFront: serializer.fromJson<String?>(json['cardFront']),
      cardBack: serializer.fromJson<String?>(json['cardBack']),
      courseId: serializer.fromJson<int?>(json['courseId']),
      courseTitle: serializer.fromJson<String?>(json['courseTitle']),
      usage: serializer.fromJson<List<AiUsage>>(json['usage']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String?>(title),
      'titleAnswerId': serializer.toJson<String?>(titleAnswerId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'lastMessageAt': serializer.toJson<DateTime>(lastMessageAt),
      'cardId': serializer.toJson<int?>(cardId),
      'cardContext': serializer.toJson<String?>(cardContext),
      'cardFront': serializer.toJson<String?>(cardFront),
      'cardBack': serializer.toJson<String?>(cardBack),
      'courseId': serializer.toJson<int?>(courseId),
      'courseTitle': serializer.toJson<String?>(courseTitle),
      'usage': serializer.toJson<List<AiUsage>>(usage),
    };
  }

  ConversationRow copyWith({
    String? id,
    Value<String?> title = const Value.absent(),
    Value<String?> titleAnswerId = const Value.absent(),
    DateTime? createdAt,
    DateTime? lastMessageAt,
    Value<int?> cardId = const Value.absent(),
    Value<String?> cardContext = const Value.absent(),
    Value<String?> cardFront = const Value.absent(),
    Value<String?> cardBack = const Value.absent(),
    Value<int?> courseId = const Value.absent(),
    Value<String?> courseTitle = const Value.absent(),
    List<AiUsage>? usage,
  }) => ConversationRow(
    id: id ?? this.id,
    title: title.present ? title.value : this.title,
    titleAnswerId: titleAnswerId.present
        ? titleAnswerId.value
        : this.titleAnswerId,
    createdAt: createdAt ?? this.createdAt,
    lastMessageAt: lastMessageAt ?? this.lastMessageAt,
    cardId: cardId.present ? cardId.value : this.cardId,
    cardContext: cardContext.present ? cardContext.value : this.cardContext,
    cardFront: cardFront.present ? cardFront.value : this.cardFront,
    cardBack: cardBack.present ? cardBack.value : this.cardBack,
    courseId: courseId.present ? courseId.value : this.courseId,
    courseTitle: courseTitle.present ? courseTitle.value : this.courseTitle,
    usage: usage ?? this.usage,
  );
  ConversationRow copyWithCompanion(ConversationsCompanion data) {
    return ConversationRow(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      titleAnswerId: data.titleAnswerId.present
          ? data.titleAnswerId.value
          : this.titleAnswerId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      lastMessageAt: data.lastMessageAt.present
          ? data.lastMessageAt.value
          : this.lastMessageAt,
      cardId: data.cardId.present ? data.cardId.value : this.cardId,
      cardContext: data.cardContext.present
          ? data.cardContext.value
          : this.cardContext,
      cardFront: data.cardFront.present ? data.cardFront.value : this.cardFront,
      cardBack: data.cardBack.present ? data.cardBack.value : this.cardBack,
      courseId: data.courseId.present ? data.courseId.value : this.courseId,
      courseTitle: data.courseTitle.present
          ? data.courseTitle.value
          : this.courseTitle,
      usage: data.usage.present ? data.usage.value : this.usage,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ConversationRow(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('titleAnswerId: $titleAnswerId, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastMessageAt: $lastMessageAt, ')
          ..write('cardId: $cardId, ')
          ..write('cardContext: $cardContext, ')
          ..write('cardFront: $cardFront, ')
          ..write('cardBack: $cardBack, ')
          ..write('courseId: $courseId, ')
          ..write('courseTitle: $courseTitle, ')
          ..write('usage: $usage')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    titleAnswerId,
    createdAt,
    lastMessageAt,
    cardId,
    cardContext,
    cardFront,
    cardBack,
    courseId,
    courseTitle,
    usage,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ConversationRow &&
          other.id == this.id &&
          other.title == this.title &&
          other.titleAnswerId == this.titleAnswerId &&
          other.createdAt == this.createdAt &&
          other.lastMessageAt == this.lastMessageAt &&
          other.cardId == this.cardId &&
          other.cardContext == this.cardContext &&
          other.cardFront == this.cardFront &&
          other.cardBack == this.cardBack &&
          other.courseId == this.courseId &&
          other.courseTitle == this.courseTitle &&
          other.usage == this.usage);
}

class ConversationsCompanion extends UpdateCompanion<ConversationRow> {
  final Value<String> id;
  final Value<String?> title;
  final Value<String?> titleAnswerId;
  final Value<DateTime> createdAt;
  final Value<DateTime> lastMessageAt;
  final Value<int?> cardId;
  final Value<String?> cardContext;
  final Value<String?> cardFront;
  final Value<String?> cardBack;
  final Value<int?> courseId;
  final Value<String?> courseTitle;
  final Value<List<AiUsage>> usage;
  final Value<int> rowid;
  const ConversationsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.titleAnswerId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.lastMessageAt = const Value.absent(),
    this.cardId = const Value.absent(),
    this.cardContext = const Value.absent(),
    this.cardFront = const Value.absent(),
    this.cardBack = const Value.absent(),
    this.courseId = const Value.absent(),
    this.courseTitle = const Value.absent(),
    this.usage = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ConversationsCompanion.insert({
    required String id,
    this.title = const Value.absent(),
    this.titleAnswerId = const Value.absent(),
    required DateTime createdAt,
    required DateTime lastMessageAt,
    this.cardId = const Value.absent(),
    this.cardContext = const Value.absent(),
    this.cardFront = const Value.absent(),
    this.cardBack = const Value.absent(),
    this.courseId = const Value.absent(),
    this.courseTitle = const Value.absent(),
    this.usage = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       lastMessageAt = Value(lastMessageAt);
  static Insertable<ConversationRow> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? titleAnswerId,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? lastMessageAt,
    Expression<int>? cardId,
    Expression<String>? cardContext,
    Expression<String>? cardFront,
    Expression<String>? cardBack,
    Expression<int>? courseId,
    Expression<String>? courseTitle,
    Expression<String>? usage,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (titleAnswerId != null) 'title_answer_id': titleAnswerId,
      if (createdAt != null) 'created_at': createdAt,
      if (lastMessageAt != null) 'last_message_at': lastMessageAt,
      if (cardId != null) 'card_id': cardId,
      if (cardContext != null) 'card_context': cardContext,
      if (cardFront != null) 'card_front': cardFront,
      if (cardBack != null) 'card_back': cardBack,
      if (courseId != null) 'course_id': courseId,
      if (courseTitle != null) 'course_title': courseTitle,
      if (usage != null) 'usage': usage,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ConversationsCompanion copyWith({
    Value<String>? id,
    Value<String?>? title,
    Value<String?>? titleAnswerId,
    Value<DateTime>? createdAt,
    Value<DateTime>? lastMessageAt,
    Value<int?>? cardId,
    Value<String?>? cardContext,
    Value<String?>? cardFront,
    Value<String?>? cardBack,
    Value<int?>? courseId,
    Value<String?>? courseTitle,
    Value<List<AiUsage>>? usage,
    Value<int>? rowid,
  }) {
    return ConversationsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      titleAnswerId: titleAnswerId ?? this.titleAnswerId,
      createdAt: createdAt ?? this.createdAt,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      cardId: cardId ?? this.cardId,
      cardContext: cardContext ?? this.cardContext,
      cardFront: cardFront ?? this.cardFront,
      cardBack: cardBack ?? this.cardBack,
      courseId: courseId ?? this.courseId,
      courseTitle: courseTitle ?? this.courseTitle,
      usage: usage ?? this.usage,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (titleAnswerId.present) {
      map['title_answer_id'] = Variable<String>(titleAnswerId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (lastMessageAt.present) {
      map['last_message_at'] = Variable<DateTime>(lastMessageAt.value);
    }
    if (cardId.present) {
      map['card_id'] = Variable<int>(cardId.value);
    }
    if (cardContext.present) {
      map['card_context'] = Variable<String>(cardContext.value);
    }
    if (cardFront.present) {
      map['card_front'] = Variable<String>(cardFront.value);
    }
    if (cardBack.present) {
      map['card_back'] = Variable<String>(cardBack.value);
    }
    if (courseId.present) {
      map['course_id'] = Variable<int>(courseId.value);
    }
    if (courseTitle.present) {
      map['course_title'] = Variable<String>(courseTitle.value);
    }
    if (usage.present) {
      map['usage'] = Variable<String>(
        $ConversationsTable.$converterusage.toSql(usage.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ConversationsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('titleAnswerId: $titleAnswerId, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastMessageAt: $lastMessageAt, ')
          ..write('cardId: $cardId, ')
          ..write('cardContext: $cardContext, ')
          ..write('cardFront: $cardFront, ')
          ..write('cardBack: $cardBack, ')
          ..write('courseId: $courseId, ')
          ..write('courseTitle: $courseTitle, ')
          ..write('usage: $usage, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MessagesTable extends Messages
    with TableInfo<$MessagesTable, MessageRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MessagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _conversationIdMeta = const VerificationMeta(
    'conversationId',
  );
  @override
  late final GeneratedColumn<String> conversationId = GeneratedColumn<String>(
    'conversation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES conversations (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ChatRole, String> role =
      GeneratedColumn<String>(
        'role',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<ChatRole>($MessagesTable.$converterrole);
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<List<String>, String> photos =
      GeneratedColumn<String>(
        'photos',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      ).withConverter<List<String>>($MessagesTable.$converterphotos);
  static const VerificationMeta _photoCountMeta = const VerificationMeta(
    'photoCount',
  );
  @override
  late final GeneratedColumn<int> photoCount = GeneratedColumn<int>(
    'photo_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<AnswerState, String> state =
      GeneratedColumn<String>(
        'state',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<AnswerState>($MessagesTable.$converterstate);
  @override
  late final GeneratedColumnWithTypeConverter<AiErrorKind?, String> errorKind =
      GeneratedColumn<String>(
        'error_kind',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<AiErrorKind?>($MessagesTable.$convertererrorKindn);
  static const VerificationMeta _errorDetailMeta = const VerificationMeta(
    'errorDetail',
  );
  @override
  late final GeneratedColumn<String> errorDetail = GeneratedColumn<String>(
    'error_detail',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<List<AiUsage>, String> usage =
      GeneratedColumn<String>(
        'usage',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      ).withConverter<List<AiUsage>>($MessagesTable.$converterusage);
  static const VerificationMeta _summaryMeta = const VerificationMeta(
    'summary',
  );
  @override
  late final GeneratedColumn<String> summary = GeneratedColumn<String>(
    'summary',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    conversationId,
    position,
    role,
    content,
    photos,
    photoCount,
    createdAt,
    state,
    errorKind,
    errorDetail,
    usage,
    summary,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'messages';
  @override
  VerificationContext validateIntegrity(
    Insertable<MessageRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('conversation_id')) {
      context.handle(
        _conversationIdMeta,
        conversationId.isAcceptableOrUnknown(
          data['conversation_id']!,
          _conversationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_conversationIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('photo_count')) {
      context.handle(
        _photoCountMeta,
        photoCount.isAcceptableOrUnknown(data['photo_count']!, _photoCountMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('error_detail')) {
      context.handle(
        _errorDetailMeta,
        errorDetail.isAcceptableOrUnknown(
          data['error_detail']!,
          _errorDetailMeta,
        ),
      );
    }
    if (data.containsKey('summary')) {
      context.handle(
        _summaryMeta,
        summary.isAcceptableOrUnknown(data['summary']!, _summaryMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {conversationId, position},
  ];
  @override
  MessageRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MessageRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      conversationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conversation_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      role: $MessagesTable.$converterrole.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}role'],
        )!,
      ),
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      photos: $MessagesTable.$converterphotos.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}photos'],
        )!,
      ),
      photoCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}photo_count'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      state: $MessagesTable.$converterstate.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}state'],
        )!,
      ),
      errorKind: $MessagesTable.$convertererrorKindn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}error_kind'],
        ),
      ),
      errorDetail: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_detail'],
      ),
      usage: $MessagesTable.$converterusage.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}usage'],
        )!,
      ),
      summary: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary'],
      ),
    );
  }

  @override
  $MessagesTable createAlias(String alias) {
    return $MessagesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<ChatRole, String, String> $converterrole =
      const EnumNameConverter<ChatRole>(ChatRole.values);
  static TypeConverter<List<String>, String> $converterphotos =
      const StringListConverter();
  static JsonTypeConverter2<AnswerState, String, String> $converterstate =
      const EnumNameConverter<AnswerState>(AnswerState.values);
  static JsonTypeConverter2<AiErrorKind, String, String> $convertererrorKind =
      const EnumNameConverter<AiErrorKind>(AiErrorKind.values);
  static JsonTypeConverter2<AiErrorKind?, String?, String?>
  $convertererrorKindn = JsonTypeConverter2.asNullable($convertererrorKind);
  static TypeConverter<List<AiUsage>, String> $converterusage =
      const AiUsageListConverter();
}

class MessageRow extends DataClass implements Insertable<MessageRow> {
  final String id;
  final String conversationId;

  /// Order in the conversation, from 0. Not the date: the clock of the phone
  /// can go back.
  final int position;
  final ChatRole role;

  /// Markdown + LaTeX. For an answer that did not end: what was received.
  final String content;

  /// Paths inside the folder of the photos of the chat.
  final List<String> photos;

  /// How many photos were sent. More than [photos] after a backup is restored:
  /// it does not contain them, but the message must still say it had some.
  final int photoCount;
  final DateTime createdAt;

  /// Always complete for a question.
  final AnswerState state;

  /// Why the answer failed; null unless [state] is failed.
  final AiErrorKind? errorKind;
  final String? errorDetail;

  /// One element per call to the AI: an answer can need several, and they are
  /// not always answered by the same model.
  final List<AiUsage> usage;

  /// Summary, for the AI, of the conversation from its start to this message
  /// included. The last one of the conversation is the useful one.
  final String? summary;
  const MessageRow({
    required this.id,
    required this.conversationId,
    required this.position,
    required this.role,
    required this.content,
    required this.photos,
    required this.photoCount,
    required this.createdAt,
    required this.state,
    this.errorKind,
    this.errorDetail,
    required this.usage,
    this.summary,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['conversation_id'] = Variable<String>(conversationId);
    map['position'] = Variable<int>(position);
    {
      map['role'] = Variable<String>($MessagesTable.$converterrole.toSql(role));
    }
    map['content'] = Variable<String>(content);
    {
      map['photos'] = Variable<String>(
        $MessagesTable.$converterphotos.toSql(photos),
      );
    }
    map['photo_count'] = Variable<int>(photoCount);
    map['created_at'] = Variable<DateTime>(createdAt);
    {
      map['state'] = Variable<String>(
        $MessagesTable.$converterstate.toSql(state),
      );
    }
    if (!nullToAbsent || errorKind != null) {
      map['error_kind'] = Variable<String>(
        $MessagesTable.$convertererrorKindn.toSql(errorKind),
      );
    }
    if (!nullToAbsent || errorDetail != null) {
      map['error_detail'] = Variable<String>(errorDetail);
    }
    {
      map['usage'] = Variable<String>(
        $MessagesTable.$converterusage.toSql(usage),
      );
    }
    if (!nullToAbsent || summary != null) {
      map['summary'] = Variable<String>(summary);
    }
    return map;
  }

  MessagesCompanion toCompanion(bool nullToAbsent) {
    return MessagesCompanion(
      id: Value(id),
      conversationId: Value(conversationId),
      position: Value(position),
      role: Value(role),
      content: Value(content),
      photos: Value(photos),
      photoCount: Value(photoCount),
      createdAt: Value(createdAt),
      state: Value(state),
      errorKind: errorKind == null && nullToAbsent
          ? const Value.absent()
          : Value(errorKind),
      errorDetail: errorDetail == null && nullToAbsent
          ? const Value.absent()
          : Value(errorDetail),
      usage: Value(usage),
      summary: summary == null && nullToAbsent
          ? const Value.absent()
          : Value(summary),
    );
  }

  factory MessageRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MessageRow(
      id: serializer.fromJson<String>(json['id']),
      conversationId: serializer.fromJson<String>(json['conversationId']),
      position: serializer.fromJson<int>(json['position']),
      role: $MessagesTable.$converterrole.fromJson(
        serializer.fromJson<String>(json['role']),
      ),
      content: serializer.fromJson<String>(json['content']),
      photos: serializer.fromJson<List<String>>(json['photos']),
      photoCount: serializer.fromJson<int>(json['photoCount']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      state: $MessagesTable.$converterstate.fromJson(
        serializer.fromJson<String>(json['state']),
      ),
      errorKind: $MessagesTable.$convertererrorKindn.fromJson(
        serializer.fromJson<String?>(json['errorKind']),
      ),
      errorDetail: serializer.fromJson<String?>(json['errorDetail']),
      usage: serializer.fromJson<List<AiUsage>>(json['usage']),
      summary: serializer.fromJson<String?>(json['summary']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'conversationId': serializer.toJson<String>(conversationId),
      'position': serializer.toJson<int>(position),
      'role': serializer.toJson<String>(
        $MessagesTable.$converterrole.toJson(role),
      ),
      'content': serializer.toJson<String>(content),
      'photos': serializer.toJson<List<String>>(photos),
      'photoCount': serializer.toJson<int>(photoCount),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'state': serializer.toJson<String>(
        $MessagesTable.$converterstate.toJson(state),
      ),
      'errorKind': serializer.toJson<String?>(
        $MessagesTable.$convertererrorKindn.toJson(errorKind),
      ),
      'errorDetail': serializer.toJson<String?>(errorDetail),
      'usage': serializer.toJson<List<AiUsage>>(usage),
      'summary': serializer.toJson<String?>(summary),
    };
  }

  MessageRow copyWith({
    String? id,
    String? conversationId,
    int? position,
    ChatRole? role,
    String? content,
    List<String>? photos,
    int? photoCount,
    DateTime? createdAt,
    AnswerState? state,
    Value<AiErrorKind?> errorKind = const Value.absent(),
    Value<String?> errorDetail = const Value.absent(),
    List<AiUsage>? usage,
    Value<String?> summary = const Value.absent(),
  }) => MessageRow(
    id: id ?? this.id,
    conversationId: conversationId ?? this.conversationId,
    position: position ?? this.position,
    role: role ?? this.role,
    content: content ?? this.content,
    photos: photos ?? this.photos,
    photoCount: photoCount ?? this.photoCount,
    createdAt: createdAt ?? this.createdAt,
    state: state ?? this.state,
    errorKind: errorKind.present ? errorKind.value : this.errorKind,
    errorDetail: errorDetail.present ? errorDetail.value : this.errorDetail,
    usage: usage ?? this.usage,
    summary: summary.present ? summary.value : this.summary,
  );
  MessageRow copyWithCompanion(MessagesCompanion data) {
    return MessageRow(
      id: data.id.present ? data.id.value : this.id,
      conversationId: data.conversationId.present
          ? data.conversationId.value
          : this.conversationId,
      position: data.position.present ? data.position.value : this.position,
      role: data.role.present ? data.role.value : this.role,
      content: data.content.present ? data.content.value : this.content,
      photos: data.photos.present ? data.photos.value : this.photos,
      photoCount: data.photoCount.present
          ? data.photoCount.value
          : this.photoCount,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      state: data.state.present ? data.state.value : this.state,
      errorKind: data.errorKind.present ? data.errorKind.value : this.errorKind,
      errorDetail: data.errorDetail.present
          ? data.errorDetail.value
          : this.errorDetail,
      usage: data.usage.present ? data.usage.value : this.usage,
      summary: data.summary.present ? data.summary.value : this.summary,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MessageRow(')
          ..write('id: $id, ')
          ..write('conversationId: $conversationId, ')
          ..write('position: $position, ')
          ..write('role: $role, ')
          ..write('content: $content, ')
          ..write('photos: $photos, ')
          ..write('photoCount: $photoCount, ')
          ..write('createdAt: $createdAt, ')
          ..write('state: $state, ')
          ..write('errorKind: $errorKind, ')
          ..write('errorDetail: $errorDetail, ')
          ..write('usage: $usage, ')
          ..write('summary: $summary')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    conversationId,
    position,
    role,
    content,
    photos,
    photoCount,
    createdAt,
    state,
    errorKind,
    errorDetail,
    usage,
    summary,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MessageRow &&
          other.id == this.id &&
          other.conversationId == this.conversationId &&
          other.position == this.position &&
          other.role == this.role &&
          other.content == this.content &&
          other.photos == this.photos &&
          other.photoCount == this.photoCount &&
          other.createdAt == this.createdAt &&
          other.state == this.state &&
          other.errorKind == this.errorKind &&
          other.errorDetail == this.errorDetail &&
          other.usage == this.usage &&
          other.summary == this.summary);
}

class MessagesCompanion extends UpdateCompanion<MessageRow> {
  final Value<String> id;
  final Value<String> conversationId;
  final Value<int> position;
  final Value<ChatRole> role;
  final Value<String> content;
  final Value<List<String>> photos;
  final Value<int> photoCount;
  final Value<DateTime> createdAt;
  final Value<AnswerState> state;
  final Value<AiErrorKind?> errorKind;
  final Value<String?> errorDetail;
  final Value<List<AiUsage>> usage;
  final Value<String?> summary;
  final Value<int> rowid;
  const MessagesCompanion({
    this.id = const Value.absent(),
    this.conversationId = const Value.absent(),
    this.position = const Value.absent(),
    this.role = const Value.absent(),
    this.content = const Value.absent(),
    this.photos = const Value.absent(),
    this.photoCount = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.state = const Value.absent(),
    this.errorKind = const Value.absent(),
    this.errorDetail = const Value.absent(),
    this.usage = const Value.absent(),
    this.summary = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MessagesCompanion.insert({
    required String id,
    required String conversationId,
    required int position,
    required ChatRole role,
    required String content,
    this.photos = const Value.absent(),
    this.photoCount = const Value.absent(),
    required DateTime createdAt,
    required AnswerState state,
    this.errorKind = const Value.absent(),
    this.errorDetail = const Value.absent(),
    this.usage = const Value.absent(),
    this.summary = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       conversationId = Value(conversationId),
       position = Value(position),
       role = Value(role),
       content = Value(content),
       createdAt = Value(createdAt),
       state = Value(state);
  static Insertable<MessageRow> custom({
    Expression<String>? id,
    Expression<String>? conversationId,
    Expression<int>? position,
    Expression<String>? role,
    Expression<String>? content,
    Expression<String>? photos,
    Expression<int>? photoCount,
    Expression<DateTime>? createdAt,
    Expression<String>? state,
    Expression<String>? errorKind,
    Expression<String>? errorDetail,
    Expression<String>? usage,
    Expression<String>? summary,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (conversationId != null) 'conversation_id': conversationId,
      if (position != null) 'position': position,
      if (role != null) 'role': role,
      if (content != null) 'content': content,
      if (photos != null) 'photos': photos,
      if (photoCount != null) 'photo_count': photoCount,
      if (createdAt != null) 'created_at': createdAt,
      if (state != null) 'state': state,
      if (errorKind != null) 'error_kind': errorKind,
      if (errorDetail != null) 'error_detail': errorDetail,
      if (usage != null) 'usage': usage,
      if (summary != null) 'summary': summary,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MessagesCompanion copyWith({
    Value<String>? id,
    Value<String>? conversationId,
    Value<int>? position,
    Value<ChatRole>? role,
    Value<String>? content,
    Value<List<String>>? photos,
    Value<int>? photoCount,
    Value<DateTime>? createdAt,
    Value<AnswerState>? state,
    Value<AiErrorKind?>? errorKind,
    Value<String?>? errorDetail,
    Value<List<AiUsage>>? usage,
    Value<String?>? summary,
    Value<int>? rowid,
  }) {
    return MessagesCompanion(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      position: position ?? this.position,
      role: role ?? this.role,
      content: content ?? this.content,
      photos: photos ?? this.photos,
      photoCount: photoCount ?? this.photoCount,
      createdAt: createdAt ?? this.createdAt,
      state: state ?? this.state,
      errorKind: errorKind ?? this.errorKind,
      errorDetail: errorDetail ?? this.errorDetail,
      usage: usage ?? this.usage,
      summary: summary ?? this.summary,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (conversationId.present) {
      map['conversation_id'] = Variable<String>(conversationId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(
        $MessagesTable.$converterrole.toSql(role.value),
      );
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (photos.present) {
      map['photos'] = Variable<String>(
        $MessagesTable.$converterphotos.toSql(photos.value),
      );
    }
    if (photoCount.present) {
      map['photo_count'] = Variable<int>(photoCount.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(
        $MessagesTable.$converterstate.toSql(state.value),
      );
    }
    if (errorKind.present) {
      map['error_kind'] = Variable<String>(
        $MessagesTable.$convertererrorKindn.toSql(errorKind.value),
      );
    }
    if (errorDetail.present) {
      map['error_detail'] = Variable<String>(errorDetail.value);
    }
    if (usage.present) {
      map['usage'] = Variable<String>(
        $MessagesTable.$converterusage.toSql(usage.value),
      );
    }
    if (summary.present) {
      map['summary'] = Variable<String>(summary.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MessagesCompanion(')
          ..write('id: $id, ')
          ..write('conversationId: $conversationId, ')
          ..write('position: $position, ')
          ..write('role: $role, ')
          ..write('content: $content, ')
          ..write('photos: $photos, ')
          ..write('photoCount: $photoCount, ')
          ..write('createdAt: $createdAt, ')
          ..write('state: $state, ')
          ..write('errorKind: $errorKind, ')
          ..write('errorDetail: $errorDetail, ')
          ..write('usage: $usage, ')
          ..write('summary: $summary, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MessageDocumentsTable extends MessageDocuments
    with TableInfo<$MessageDocumentsTable, MessageDocumentRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MessageDocumentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _messageIdMeta = const VerificationMeta(
    'messageId',
  );
  @override
  late final GeneratedColumn<String> messageId = GeneratedColumn<String>(
    'message_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES messages (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _courseIdMeta = const VerificationMeta(
    'courseId',
  );
  @override
  late final GeneratedColumn<int> courseId = GeneratedColumn<int>(
    'course_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES courses (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [messageId, position, courseId, title];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'message_documents';
  @override
  VerificationContext validateIntegrity(
    Insertable<MessageDocumentRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('message_id')) {
      context.handle(
        _messageIdMeta,
        messageId.isAcceptableOrUnknown(data['message_id']!, _messageIdMeta),
      );
    } else if (isInserting) {
      context.missing(_messageIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('course_id')) {
      context.handle(
        _courseIdMeta,
        courseId.isAcceptableOrUnknown(data['course_id']!, _courseIdMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {messageId, position};
  @override
  MessageDocumentRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MessageDocumentRow(
      messageId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}message_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      courseId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}course_id'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
    );
  }

  @override
  $MessageDocumentsTable createAlias(String alias) {
    return $MessageDocumentsTable(attachedDatabase, alias);
  }
}

class MessageDocumentRow extends DataClass
    implements Insertable<MessageDocumentRow> {
  final String messageId;

  /// Order under the answer, from 0.
  final int position;

  /// null once the document is deleted.
  final int? courseId;

  /// Its title when it was used.
  final String title;
  const MessageDocumentRow({
    required this.messageId,
    required this.position,
    this.courseId,
    required this.title,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['message_id'] = Variable<String>(messageId);
    map['position'] = Variable<int>(position);
    if (!nullToAbsent || courseId != null) {
      map['course_id'] = Variable<int>(courseId);
    }
    map['title'] = Variable<String>(title);
    return map;
  }

  MessageDocumentsCompanion toCompanion(bool nullToAbsent) {
    return MessageDocumentsCompanion(
      messageId: Value(messageId),
      position: Value(position),
      courseId: courseId == null && nullToAbsent
          ? const Value.absent()
          : Value(courseId),
      title: Value(title),
    );
  }

  factory MessageDocumentRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MessageDocumentRow(
      messageId: serializer.fromJson<String>(json['messageId']),
      position: serializer.fromJson<int>(json['position']),
      courseId: serializer.fromJson<int?>(json['courseId']),
      title: serializer.fromJson<String>(json['title']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'messageId': serializer.toJson<String>(messageId),
      'position': serializer.toJson<int>(position),
      'courseId': serializer.toJson<int?>(courseId),
      'title': serializer.toJson<String>(title),
    };
  }

  MessageDocumentRow copyWith({
    String? messageId,
    int? position,
    Value<int?> courseId = const Value.absent(),
    String? title,
  }) => MessageDocumentRow(
    messageId: messageId ?? this.messageId,
    position: position ?? this.position,
    courseId: courseId.present ? courseId.value : this.courseId,
    title: title ?? this.title,
  );
  MessageDocumentRow copyWithCompanion(MessageDocumentsCompanion data) {
    return MessageDocumentRow(
      messageId: data.messageId.present ? data.messageId.value : this.messageId,
      position: data.position.present ? data.position.value : this.position,
      courseId: data.courseId.present ? data.courseId.value : this.courseId,
      title: data.title.present ? data.title.value : this.title,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MessageDocumentRow(')
          ..write('messageId: $messageId, ')
          ..write('position: $position, ')
          ..write('courseId: $courseId, ')
          ..write('title: $title')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(messageId, position, courseId, title);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MessageDocumentRow &&
          other.messageId == this.messageId &&
          other.position == this.position &&
          other.courseId == this.courseId &&
          other.title == this.title);
}

class MessageDocumentsCompanion extends UpdateCompanion<MessageDocumentRow> {
  final Value<String> messageId;
  final Value<int> position;
  final Value<int?> courseId;
  final Value<String> title;
  final Value<int> rowid;
  const MessageDocumentsCompanion({
    this.messageId = const Value.absent(),
    this.position = const Value.absent(),
    this.courseId = const Value.absent(),
    this.title = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MessageDocumentsCompanion.insert({
    required String messageId,
    required int position,
    this.courseId = const Value.absent(),
    required String title,
    this.rowid = const Value.absent(),
  }) : messageId = Value(messageId),
       position = Value(position),
       title = Value(title);
  static Insertable<MessageDocumentRow> custom({
    Expression<String>? messageId,
    Expression<int>? position,
    Expression<int>? courseId,
    Expression<String>? title,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (messageId != null) 'message_id': messageId,
      if (position != null) 'position': position,
      if (courseId != null) 'course_id': courseId,
      if (title != null) 'title': title,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MessageDocumentsCompanion copyWith({
    Value<String>? messageId,
    Value<int>? position,
    Value<int?>? courseId,
    Value<String>? title,
    Value<int>? rowid,
  }) {
    return MessageDocumentsCompanion(
      messageId: messageId ?? this.messageId,
      position: position ?? this.position,
      courseId: courseId ?? this.courseId,
      title: title ?? this.title,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (messageId.present) {
      map['message_id'] = Variable<String>(messageId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (courseId.present) {
      map['course_id'] = Variable<int>(courseId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MessageDocumentsCompanion(')
          ..write('messageId: $messageId, ')
          ..write('position: $position, ')
          ..write('courseId: $courseId, ')
          ..write('title: $title, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ChatHistoryTable extends ChatHistory
    with TableInfo<$ChatHistoryTable, ChatHistoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChatHistoryTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _conversationIdMeta = const VerificationMeta(
    'conversationId',
  );
  @override
  late final GeneratedColumn<String> conversationId = GeneratedColumn<String>(
    'conversation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES conversations (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _messageIdMeta = const VerificationMeta(
    'messageId',
  );
  @override
  late final GeneratedColumn<String> messageId = GeneratedColumn<String>(
    'message_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES messages (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<AiProvider, String> provider =
      GeneratedColumn<String>(
        'provider',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<AiProvider>($ChatHistoryTable.$converterprovider);
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<String> model = GeneratedColumn<String>(
    'model',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    conversationId,
    messageId,
    provider,
    model,
    content,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chat_history';
  @override
  VerificationContext validateIntegrity(
    Insertable<ChatHistoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('conversation_id')) {
      context.handle(
        _conversationIdMeta,
        conversationId.isAcceptableOrUnknown(
          data['conversation_id']!,
          _conversationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_conversationIdMeta);
    }
    if (data.containsKey('message_id')) {
      context.handle(
        _messageIdMeta,
        messageId.isAcceptableOrUnknown(data['message_id']!, _messageIdMeta),
      );
    }
    if (data.containsKey('model')) {
      context.handle(
        _modelMeta,
        model.isAcceptableOrUnknown(data['model']!, _modelMeta),
      );
    } else if (isInserting) {
      context.missing(_modelMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ChatHistoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChatHistoryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      conversationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conversation_id'],
      )!,
      messageId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}message_id'],
      ),
      provider: $ChatHistoryTable.$converterprovider.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}provider'],
        )!,
      ),
      model: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}model'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
    );
  }

  @override
  $ChatHistoryTable createAlias(String alias) {
    return $ChatHistoryTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<AiProvider, String, String> $converterprovider =
      const EnumNameConverter<AiProvider>(AiProvider.values);
}

class ChatHistoryRow extends DataClass implements Insertable<ChatHistoryRow> {
  /// Also the order.
  final int id;
  final String conversationId;

  /// The question or the answer it belongs to: asking for an answer again
  /// deletes the history of the first attempt. null for what comes from no
  /// message.
  final String? messageId;
  final AiProvider provider;
  final String model;

  /// Only the service of [provider] can read it.
  final String content;
  const ChatHistoryRow({
    required this.id,
    required this.conversationId,
    this.messageId,
    required this.provider,
    required this.model,
    required this.content,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['conversation_id'] = Variable<String>(conversationId);
    if (!nullToAbsent || messageId != null) {
      map['message_id'] = Variable<String>(messageId);
    }
    {
      map['provider'] = Variable<String>(
        $ChatHistoryTable.$converterprovider.toSql(provider),
      );
    }
    map['model'] = Variable<String>(model);
    map['content'] = Variable<String>(content);
    return map;
  }

  ChatHistoryCompanion toCompanion(bool nullToAbsent) {
    return ChatHistoryCompanion(
      id: Value(id),
      conversationId: Value(conversationId),
      messageId: messageId == null && nullToAbsent
          ? const Value.absent()
          : Value(messageId),
      provider: Value(provider),
      model: Value(model),
      content: Value(content),
    );
  }

  factory ChatHistoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChatHistoryRow(
      id: serializer.fromJson<int>(json['id']),
      conversationId: serializer.fromJson<String>(json['conversationId']),
      messageId: serializer.fromJson<String?>(json['messageId']),
      provider: $ChatHistoryTable.$converterprovider.fromJson(
        serializer.fromJson<String>(json['provider']),
      ),
      model: serializer.fromJson<String>(json['model']),
      content: serializer.fromJson<String>(json['content']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'conversationId': serializer.toJson<String>(conversationId),
      'messageId': serializer.toJson<String?>(messageId),
      'provider': serializer.toJson<String>(
        $ChatHistoryTable.$converterprovider.toJson(provider),
      ),
      'model': serializer.toJson<String>(model),
      'content': serializer.toJson<String>(content),
    };
  }

  ChatHistoryRow copyWith({
    int? id,
    String? conversationId,
    Value<String?> messageId = const Value.absent(),
    AiProvider? provider,
    String? model,
    String? content,
  }) => ChatHistoryRow(
    id: id ?? this.id,
    conversationId: conversationId ?? this.conversationId,
    messageId: messageId.present ? messageId.value : this.messageId,
    provider: provider ?? this.provider,
    model: model ?? this.model,
    content: content ?? this.content,
  );
  ChatHistoryRow copyWithCompanion(ChatHistoryCompanion data) {
    return ChatHistoryRow(
      id: data.id.present ? data.id.value : this.id,
      conversationId: data.conversationId.present
          ? data.conversationId.value
          : this.conversationId,
      messageId: data.messageId.present ? data.messageId.value : this.messageId,
      provider: data.provider.present ? data.provider.value : this.provider,
      model: data.model.present ? data.model.value : this.model,
      content: data.content.present ? data.content.value : this.content,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChatHistoryRow(')
          ..write('id: $id, ')
          ..write('conversationId: $conversationId, ')
          ..write('messageId: $messageId, ')
          ..write('provider: $provider, ')
          ..write('model: $model, ')
          ..write('content: $content')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, conversationId, messageId, provider, model, content);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChatHistoryRow &&
          other.id == this.id &&
          other.conversationId == this.conversationId &&
          other.messageId == this.messageId &&
          other.provider == this.provider &&
          other.model == this.model &&
          other.content == this.content);
}

class ChatHistoryCompanion extends UpdateCompanion<ChatHistoryRow> {
  final Value<int> id;
  final Value<String> conversationId;
  final Value<String?> messageId;
  final Value<AiProvider> provider;
  final Value<String> model;
  final Value<String> content;
  const ChatHistoryCompanion({
    this.id = const Value.absent(),
    this.conversationId = const Value.absent(),
    this.messageId = const Value.absent(),
    this.provider = const Value.absent(),
    this.model = const Value.absent(),
    this.content = const Value.absent(),
  });
  ChatHistoryCompanion.insert({
    this.id = const Value.absent(),
    required String conversationId,
    this.messageId = const Value.absent(),
    required AiProvider provider,
    required String model,
    required String content,
  }) : conversationId = Value(conversationId),
       provider = Value(provider),
       model = Value(model),
       content = Value(content);
  static Insertable<ChatHistoryRow> custom({
    Expression<int>? id,
    Expression<String>? conversationId,
    Expression<String>? messageId,
    Expression<String>? provider,
    Expression<String>? model,
    Expression<String>? content,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (conversationId != null) 'conversation_id': conversationId,
      if (messageId != null) 'message_id': messageId,
      if (provider != null) 'provider': provider,
      if (model != null) 'model': model,
      if (content != null) 'content': content,
    });
  }

  ChatHistoryCompanion copyWith({
    Value<int>? id,
    Value<String>? conversationId,
    Value<String?>? messageId,
    Value<AiProvider>? provider,
    Value<String>? model,
    Value<String>? content,
  }) {
    return ChatHistoryCompanion(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      messageId: messageId ?? this.messageId,
      provider: provider ?? this.provider,
      model: model ?? this.model,
      content: content ?? this.content,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (conversationId.present) {
      map['conversation_id'] = Variable<String>(conversationId.value);
    }
    if (messageId.present) {
      map['message_id'] = Variable<String>(messageId.value);
    }
    if (provider.present) {
      map['provider'] = Variable<String>(
        $ChatHistoryTable.$converterprovider.toSql(provider.value),
      );
    }
    if (model.present) {
      map['model'] = Variable<String>(model.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChatHistoryCompanion(')
          ..write('id: $id, ')
          ..write('conversationId: $conversationId, ')
          ..write('messageId: $messageId, ')
          ..write('provider: $provider, ')
          ..write('model: $model, ')
          ..write('content: $content')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $SubjectsTable subjects = $SubjectsTable(this);
  late final $CoursesTable courses = $CoursesTable(this);
  late final $CardsTable cards = $CardsTable(this);
  late final $ReviewsTable reviews = $ReviewsTable(this);
  late final $CardIntroductionsTable cardIntroductions =
      $CardIntroductionsTable(this);
  late final $GenerationsTable generations = $GenerationsTable(this);
  late final $AiExpensesTable aiExpenses = $AiExpensesTable(this);
  late final $SettingsTable settings = $SettingsTable(this);
  late final $ConversationsTable conversations = $ConversationsTable(this);
  late final $MessagesTable messages = $MessagesTable(this);
  late final $MessageDocumentsTable messageDocuments = $MessageDocumentsTable(
    this,
  );
  late final $ChatHistoryTable chatHistory = $ChatHistoryTable(this);
  late final Index subjectsParentId = Index(
    'subjects_parent_id',
    'CREATE INDEX subjects_parent_id ON subjects (parent_id)',
  );
  late final Index coursesSubjectId = Index(
    'courses_subject_id',
    'CREATE INDEX courses_subject_id ON courses (subject_id)',
  );
  late final Index cardsCourseId = Index(
    'cards_course_id',
    'CREATE INDEX cards_course_id ON cards (course_id)',
  );
  late final Index reviewsCardId = Index(
    'reviews_card_id',
    'CREATE INDEX reviews_card_id ON reviews (card_id)',
  );
  late final Index generationsSubjectId = Index(
    'generations_subject_id',
    'CREATE INDEX generations_subject_id ON generations (subject_id)',
  );
  late final Index generationsCourseId = Index(
    'generations_course_id',
    'CREATE INDEX generations_course_id ON generations (course_id)',
  );
  late final Index generationsCardsForCourseId = Index(
    'generations_cards_for_course_id',
    'CREATE INDEX generations_cards_for_course_id ON generations (cards_for_course_id)',
  );
  late final Index chatHistoryConversationId = Index(
    'chat_history_conversation_id',
    'CREATE INDEX chat_history_conversation_id ON chat_history (conversation_id)',
  );
  late final Index chatHistoryMessageId = Index(
    'chat_history_message_id',
    'CREATE INDEX chat_history_message_id ON chat_history (message_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    subjects,
    courses,
    cards,
    reviews,
    cardIntroductions,
    generations,
    aiExpenses,
    settings,
    conversations,
    messages,
    messageDocuments,
    chatHistory,
    subjectsParentId,
    coursesSubjectId,
    cardsCourseId,
    reviewsCardId,
    generationsSubjectId,
    generationsCourseId,
    generationsCardsForCourseId,
    chatHistoryConversationId,
    chatHistoryMessageId,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'subjects',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('subjects', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'subjects',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('courses', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'courses',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('cards', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'cards',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('reviews', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'subjects',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('generations', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'courses',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('generations', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'courses',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('generations', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'cards',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('conversations', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'courses',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('conversations', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'conversations',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('messages', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'messages',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('message_documents', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'courses',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('message_documents', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'conversations',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('chat_history', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'messages',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('chat_history', kind: UpdateKind.delete)],
    ),
  ]);
  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);
}

typedef $$SubjectsTableCreateCompanionBuilder = SubjectsCompanion Function({
  Value<int> id,
  required String name,
  Value<int?> parentId,
  Value<BandColor?> bandColor,
});
typedef $$SubjectsTableUpdateCompanionBuilder = SubjectsCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<int?> parentId,
  Value<BandColor?> bandColor,
});

final class $$SubjectsTableReferences
    extends BaseReferences<_$AppDatabase, $SubjectsTable, SubjectRow> {
  $$SubjectsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SubjectsTable _parentIdTable(_$AppDatabase db) =>
      db.subjects.createAlias('subjects__parent_id__subjects__id');

  $$SubjectsTableProcessedTableManager? get parentId {
    final $_column = $_itemColumn<int>('parent_id');
    if ($_column == null) return null;
    final manager = $$SubjectsTableTableManager(
      $_db,
      $_db.subjects,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_parentIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$CoursesTable, List<CourseRow>> _coursesRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.courses,
    aliasName: 'subjects__id__courses__subject_id',
  );

  $$CoursesTableProcessedTableManager get coursesRefs {
    final manager = $$CoursesTableTableManager(
      $_db,
      $_db.courses,
    ).filter((f) => f.subjectId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_coursesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$GenerationsTable, List<GenerationRow>>
  _generationsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.generations,
    aliasName: 'subjects__id__generations__subject_id',
  );

  $$GenerationsTableProcessedTableManager get generationsRefs {
    final manager = $$GenerationsTableTableManager(
      $_db,
      $_db.generations,
    ).filter((f) => f.subjectId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_generationsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SubjectsTableFilterComposer
    extends Composer<_$AppDatabase, $SubjectsTable> {
  $$SubjectsTableFilterComposer({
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

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<BandColor?, BandColor, String> get bandColor =>
      $composableBuilder(
        column: $table.bandColor,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  $$SubjectsTableFilterComposer get parentId {
    final $$SubjectsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.parentId,
      referencedTable: $db.subjects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SubjectsTableFilterComposer(
            $db: $db,
            $table: $db.subjects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> coursesRefs(
    Expression<bool> Function($$CoursesTableFilterComposer f) f,
  ) {
    final $$CoursesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.courses,
      getReferencedColumn: (t) => t.subjectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoursesTableFilterComposer(
            $db: $db,
            $table: $db.courses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> generationsRefs(
    Expression<bool> Function($$GenerationsTableFilterComposer f) f,
  ) {
    final $$GenerationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.generations,
      getReferencedColumn: (t) => t.subjectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$GenerationsTableFilterComposer(
            $db: $db,
            $table: $db.generations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SubjectsTableOrderingComposer
    extends Composer<_$AppDatabase, $SubjectsTable> {
  $$SubjectsTableOrderingComposer({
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

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bandColor => $composableBuilder(
    column: $table.bandColor,
    builder: (column) => ColumnOrderings(column),
  );

  $$SubjectsTableOrderingComposer get parentId {
    final $$SubjectsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.parentId,
      referencedTable: $db.subjects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SubjectsTableOrderingComposer(
            $db: $db,
            $table: $db.subjects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SubjectsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SubjectsTable> {
  $$SubjectsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumnWithTypeConverter<BandColor?, String> get bandColor =>
      $composableBuilder(column: $table.bandColor, builder: (column) => column);

  $$SubjectsTableAnnotationComposer get parentId {
    final $$SubjectsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.parentId,
      referencedTable: $db.subjects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SubjectsTableAnnotationComposer(
            $db: $db,
            $table: $db.subjects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> coursesRefs<T extends Object>(
    Expression<T> Function($$CoursesTableAnnotationComposer a) f,
  ) {
    final $$CoursesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.courses,
      getReferencedColumn: (t) => t.subjectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoursesTableAnnotationComposer(
            $db: $db,
            $table: $db.courses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> generationsRefs<T extends Object>(
    Expression<T> Function($$GenerationsTableAnnotationComposer a) f,
  ) {
    final $$GenerationsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.generations,
      getReferencedColumn: (t) => t.subjectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$GenerationsTableAnnotationComposer(
            $db: $db,
            $table: $db.generations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SubjectsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SubjectsTable,
          SubjectRow,
          $$SubjectsTableFilterComposer,
          $$SubjectsTableOrderingComposer,
          $$SubjectsTableAnnotationComposer,
          $$SubjectsTableCreateCompanionBuilder,
          $$SubjectsTableUpdateCompanionBuilder,
          (SubjectRow, $$SubjectsTableReferences),
          SubjectRow,
          PrefetchHooks Function({
            bool parentId,
            bool coursesRefs,
            bool generationsRefs,
          })
        > {
  $$SubjectsTableTableManager(_$AppDatabase db, $SubjectsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SubjectsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SubjectsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SubjectsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int?> parentId = const Value.absent(),
                Value<BandColor?> bandColor = const Value.absent(),
              }) => SubjectsCompanion(
                id: id,
                name: name,
                parentId: parentId,
                bandColor: bandColor,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<int?> parentId = const Value.absent(),
                Value<BandColor?> bandColor = const Value.absent(),
              }) => SubjectsCompanion.insert(
                id: id,
                name: name,
                parentId: parentId,
                bandColor: bandColor,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SubjectsTable, SubjectRow>(table),
                  $$SubjectsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                parentId = false,
                coursesRefs = false,
                generationsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (coursesRefs) db.courses,
                    if (generationsRefs) db.generations,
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
                        if (parentId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.parentId,
                            referencedTable: $$SubjectsTableReferences
                                ._parentIdTable(db),
                            referencedColumn: $$SubjectsTableReferences
                                ._parentIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (coursesRefs)
                        await $_getPrefetchedDataByColumns<
                          SubjectRow,
                          $SubjectsTable,
                          CourseRow,
                          $CoursesTable
                        >(
                          currentTable: table,
                          referencedTable: $$SubjectsTableReferences
                              ._coursesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SubjectsTableReferences(
                                db,
                                table,
                                p0,
                              ).coursesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'subject_id',
                          typedResults: items,
                        ),
                      if (generationsRefs)
                        await $_getPrefetchedDataByColumns<
                          SubjectRow,
                          $SubjectsTable,
                          GenerationRow,
                          $GenerationsTable
                        >(
                          currentTable: table,
                          referencedTable: $$SubjectsTableReferences
                              ._generationsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SubjectsTableReferences(
                                db,
                                table,
                                p0,
                              ).generationsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'subject_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$SubjectsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SubjectsTable,
      SubjectRow,
      $$SubjectsTableFilterComposer,
      $$SubjectsTableOrderingComposer,
      $$SubjectsTableAnnotationComposer,
      $$SubjectsTableCreateCompanionBuilder,
      $$SubjectsTableUpdateCompanionBuilder,
      (SubjectRow, $$SubjectsTableReferences),
      SubjectRow,
      PrefetchHooks Function({
        bool parentId,
        bool coursesRefs,
        bool generationsRefs,
      })
    >;
typedef $$CoursesTableCreateCompanionBuilder = CoursesCompanion Function({
  Value<int> id,
  required int subjectId,
  required String title,
  required String content,
  Value<DocumentKind> kind,
  required DateTime createdAt,
});
typedef $$CoursesTableUpdateCompanionBuilder = CoursesCompanion Function({
  Value<int> id,
  Value<int> subjectId,
  Value<String> title,
  Value<String> content,
  Value<DocumentKind> kind,
  Value<DateTime> createdAt,
});

final class $$CoursesTableReferences
    extends BaseReferences<_$AppDatabase, $CoursesTable, CourseRow> {
  $$CoursesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SubjectsTable _subjectIdTable(_$AppDatabase db) =>
      db.subjects.createAlias('courses__subject_id__subjects__id');

  $$SubjectsTableProcessedTableManager get subjectId {
    final $_column = $_itemColumn<int>('subject_id')!;

    final manager = $$SubjectsTableTableManager(
      $_db,
      $_db.subjects,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_subjectIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$CardsTable, List<CardRow>> _cardsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.cards,
    aliasName: 'courses__id__cards__course_id',
  );

  $$CardsTableProcessedTableManager get cardsRefs {
    final manager = $$CardsTableTableManager(
      $_db,
      $_db.cards,
    ).filter((f) => f.courseId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_cardsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ConversationsTable, List<ConversationRow>>
  _conversationsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.conversations,
    aliasName: 'courses__id__conversations__course_id',
  );

  $$ConversationsTableProcessedTableManager get conversationsRefs {
    final manager = $$ConversationsTableTableManager(
      $_db,
      $_db.conversations,
    ).filter((f) => f.courseId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_conversationsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$MessageDocumentsTable, List<MessageDocumentRow>>
  _messageDocumentsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.messageDocuments,
    aliasName: 'courses__id__message_documents__course_id',
  );

  $$MessageDocumentsTableProcessedTableManager get messageDocumentsRefs {
    final manager = $$MessageDocumentsTableTableManager(
      $_db,
      $_db.messageDocuments,
    ).filter((f) => f.courseId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _messageDocumentsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CoursesTableFilterComposer
    extends Composer<_$AppDatabase, $CoursesTable> {
  $$CoursesTableFilterComposer({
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

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DocumentKind, DocumentKind, String> get kind =>
      $composableBuilder(
        column: $table.kind,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$SubjectsTableFilterComposer get subjectId {
    final $$SubjectsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.subjectId,
      referencedTable: $db.subjects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SubjectsTableFilterComposer(
            $db: $db,
            $table: $db.subjects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> cardsRefs(
    Expression<bool> Function($$CardsTableFilterComposer f) f,
  ) {
    final $$CardsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.cards,
      getReferencedColumn: (t) => t.courseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardsTableFilterComposer(
            $db: $db,
            $table: $db.cards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> conversationsRefs(
    Expression<bool> Function($$ConversationsTableFilterComposer f) f,
  ) {
    final $$ConversationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.conversations,
      getReferencedColumn: (t) => t.courseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConversationsTableFilterComposer(
            $db: $db,
            $table: $db.conversations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> messageDocumentsRefs(
    Expression<bool> Function($$MessageDocumentsTableFilterComposer f) f,
  ) {
    final $$MessageDocumentsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.messageDocuments,
      getReferencedColumn: (t) => t.courseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MessageDocumentsTableFilterComposer(
            $db: $db,
            $table: $db.messageDocuments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CoursesTableOrderingComposer
    extends Composer<_$AppDatabase, $CoursesTable> {
  $$CoursesTableOrderingComposer({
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

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$SubjectsTableOrderingComposer get subjectId {
    final $$SubjectsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.subjectId,
      referencedTable: $db.subjects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SubjectsTableOrderingComposer(
            $db: $db,
            $table: $db.subjects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CoursesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CoursesTable> {
  $$CoursesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DocumentKind, String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$SubjectsTableAnnotationComposer get subjectId {
    final $$SubjectsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.subjectId,
      referencedTable: $db.subjects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SubjectsTableAnnotationComposer(
            $db: $db,
            $table: $db.subjects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> cardsRefs<T extends Object>(
    Expression<T> Function($$CardsTableAnnotationComposer a) f,
  ) {
    final $$CardsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.cards,
      getReferencedColumn: (t) => t.courseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardsTableAnnotationComposer(
            $db: $db,
            $table: $db.cards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> conversationsRefs<T extends Object>(
    Expression<T> Function($$ConversationsTableAnnotationComposer a) f,
  ) {
    final $$ConversationsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.conversations,
      getReferencedColumn: (t) => t.courseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConversationsTableAnnotationComposer(
            $db: $db,
            $table: $db.conversations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> messageDocumentsRefs<T extends Object>(
    Expression<T> Function($$MessageDocumentsTableAnnotationComposer a) f,
  ) {
    final $$MessageDocumentsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.messageDocuments,
      getReferencedColumn: (t) => t.courseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MessageDocumentsTableAnnotationComposer(
            $db: $db,
            $table: $db.messageDocuments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CoursesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CoursesTable,
          CourseRow,
          $$CoursesTableFilterComposer,
          $$CoursesTableOrderingComposer,
          $$CoursesTableAnnotationComposer,
          $$CoursesTableCreateCompanionBuilder,
          $$CoursesTableUpdateCompanionBuilder,
          (CourseRow, $$CoursesTableReferences),
          CourseRow,
          PrefetchHooks Function({
            bool subjectId,
            bool cardsRefs,
            bool conversationsRefs,
            bool messageDocumentsRefs,
          })
        > {
  $$CoursesTableTableManager(_$AppDatabase db, $CoursesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CoursesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CoursesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CoursesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> subjectId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<DocumentKind> kind = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => CoursesCompanion(
                id: id,
                subjectId: subjectId,
                title: title,
                content: content,
                kind: kind,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int subjectId,
                required String title,
                required String content,
                Value<DocumentKind> kind = const Value.absent(),
                required DateTime createdAt,
              }) => CoursesCompanion.insert(
                id: id,
                subjectId: subjectId,
                title: title,
                content: content,
                kind: kind,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CoursesTable, CourseRow>(table),
                  $$CoursesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                subjectId = false,
                cardsRefs = false,
                conversationsRefs = false,
                messageDocumentsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (cardsRefs) db.cards,
                    if (conversationsRefs) db.conversations,
                    if (messageDocumentsRefs) db.messageDocuments,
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
                        if (subjectId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.subjectId,
                            referencedTable: $$CoursesTableReferences
                                ._subjectIdTable(db),
                            referencedColumn: $$CoursesTableReferences
                                ._subjectIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (cardsRefs)
                        await $_getPrefetchedDataByColumns<
                          CourseRow,
                          $CoursesTable,
                          CardRow,
                          $CardsTable
                        >(
                          currentTable: table,
                          referencedTable: $$CoursesTableReferences
                              ._cardsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CoursesTableReferences(db, table, p0).cardsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'course_id',
                          typedResults: items,
                        ),
                      if (conversationsRefs)
                        await $_getPrefetchedDataByColumns<
                          CourseRow,
                          $CoursesTable,
                          ConversationRow,
                          $ConversationsTable
                        >(
                          currentTable: table,
                          referencedTable: $$CoursesTableReferences
                              ._conversationsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CoursesTableReferences(
                                db,
                                table,
                                p0,
                              ).conversationsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'course_id',
                          typedResults: items,
                        ),
                      if (messageDocumentsRefs)
                        await $_getPrefetchedDataByColumns<
                          CourseRow,
                          $CoursesTable,
                          MessageDocumentRow,
                          $MessageDocumentsTable
                        >(
                          currentTable: table,
                          referencedTable: $$CoursesTableReferences
                              ._messageDocumentsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CoursesTableReferences(
                                db,
                                table,
                                p0,
                              ).messageDocumentsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'course_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$CoursesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CoursesTable,
      CourseRow,
      $$CoursesTableFilterComposer,
      $$CoursesTableOrderingComposer,
      $$CoursesTableAnnotationComposer,
      $$CoursesTableCreateCompanionBuilder,
      $$CoursesTableUpdateCompanionBuilder,
      (CourseRow, $$CoursesTableReferences),
      CourseRow,
      PrefetchHooks Function({
        bool subjectId,
        bool cardsRefs,
        bool conversationsRefs,
        bool messageDocumentsRefs,
      })
    >;
typedef $$CardsTableCreateCompanionBuilder = CardsCompanion Function({
  Value<int> id,
  required int courseId,
  required CardType type,
  required String context,
  required String front,
  required String back,
  Value<CardFlag> flag,
  Value<bool> suspended,
  Value<int> repetitions,
  Value<int> intervalDays,
  Value<double> easeFactor,
  required DateTime dueAt,
  Value<CardPhase> phase,
  Value<int> step,
  Value<int> scheduledDays,
  Value<double?> stability,
  Value<double?> difficulty,
  Value<DateTime?> lastReviewedAt,
});
typedef $$CardsTableUpdateCompanionBuilder = CardsCompanion Function({
  Value<int> id,
  Value<int> courseId,
  Value<CardType> type,
  Value<String> context,
  Value<String> front,
  Value<String> back,
  Value<CardFlag> flag,
  Value<bool> suspended,
  Value<int> repetitions,
  Value<int> intervalDays,
  Value<double> easeFactor,
  Value<DateTime> dueAt,
  Value<CardPhase> phase,
  Value<int> step,
  Value<int> scheduledDays,
  Value<double?> stability,
  Value<double?> difficulty,
  Value<DateTime?> lastReviewedAt,
});

final class $$CardsTableReferences
    extends BaseReferences<_$AppDatabase, $CardsTable, CardRow> {
  $$CardsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $CoursesTable _courseIdTable(_$AppDatabase db) =>
      db.courses.createAlias('cards__course_id__courses__id');

  $$CoursesTableProcessedTableManager get courseId {
    final $_column = $_itemColumn<int>('course_id')!;

    final manager = $$CoursesTableTableManager(
      $_db,
      $_db.courses,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_courseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$ReviewsTable, List<ReviewRow>> _reviewsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.reviews,
    aliasName: 'cards__id__reviews__card_id',
  );

  $$ReviewsTableProcessedTableManager get reviewsRefs {
    final manager = $$ReviewsTableTableManager(
      $_db,
      $_db.reviews,
    ).filter((f) => f.cardId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_reviewsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ConversationsTable, List<ConversationRow>>
  _conversationsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.conversations,
    aliasName: 'cards__id__conversations__card_id',
  );

  $$ConversationsTableProcessedTableManager get conversationsRefs {
    final manager = $$ConversationsTableTableManager(
      $_db,
      $_db.conversations,
    ).filter((f) => f.cardId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_conversationsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CardsTableFilterComposer extends Composer<_$AppDatabase, $CardsTable> {
  $$CardsTableFilterComposer({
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

  ColumnWithTypeConverterFilters<CardType, CardType, String> get type =>
      $composableBuilder(
        column: $table.type,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get context => $composableBuilder(
    column: $table.context,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get front => $composableBuilder(
    column: $table.front,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get back => $composableBuilder(
    column: $table.back,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<CardFlag, CardFlag, String> get flag =>
      $composableBuilder(
        column: $table.flag,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<bool> get suspended => $composableBuilder(
    column: $table.suspended,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get repetitions => $composableBuilder(
    column: $table.repetitions,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get intervalDays => $composableBuilder(
    column: $table.intervalDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get easeFactor => $composableBuilder(
    column: $table.easeFactor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dueAt => $composableBuilder(
    column: $table.dueAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<CardPhase, CardPhase, String> get phase =>
      $composableBuilder(
        column: $table.phase,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get step => $composableBuilder(
    column: $table.step,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get scheduledDays => $composableBuilder(
    column: $table.scheduledDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get stability => $composableBuilder(
    column: $table.stability,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastReviewedAt => $composableBuilder(
    column: $table.lastReviewedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$CoursesTableFilterComposer get courseId {
    final $$CoursesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.courseId,
      referencedTable: $db.courses,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoursesTableFilterComposer(
            $db: $db,
            $table: $db.courses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> reviewsRefs(
    Expression<bool> Function($$ReviewsTableFilterComposer f) f,
  ) {
    final $$ReviewsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.reviews,
      getReferencedColumn: (t) => t.cardId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReviewsTableFilterComposer(
            $db: $db,
            $table: $db.reviews,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> conversationsRefs(
    Expression<bool> Function($$ConversationsTableFilterComposer f) f,
  ) {
    final $$ConversationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.conversations,
      getReferencedColumn: (t) => t.cardId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConversationsTableFilterComposer(
            $db: $db,
            $table: $db.conversations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CardsTableOrderingComposer
    extends Composer<_$AppDatabase, $CardsTable> {
  $$CardsTableOrderingComposer({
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

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get context => $composableBuilder(
    column: $table.context,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get front => $composableBuilder(
    column: $table.front,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get back => $composableBuilder(
    column: $table.back,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get flag => $composableBuilder(
    column: $table.flag,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get suspended => $composableBuilder(
    column: $table.suspended,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get repetitions => $composableBuilder(
    column: $table.repetitions,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get intervalDays => $composableBuilder(
    column: $table.intervalDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get easeFactor => $composableBuilder(
    column: $table.easeFactor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dueAt => $composableBuilder(
    column: $table.dueAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get phase => $composableBuilder(
    column: $table.phase,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get step => $composableBuilder(
    column: $table.step,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get scheduledDays => $composableBuilder(
    column: $table.scheduledDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get stability => $composableBuilder(
    column: $table.stability,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastReviewedAt => $composableBuilder(
    column: $table.lastReviewedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$CoursesTableOrderingComposer get courseId {
    final $$CoursesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.courseId,
      referencedTable: $db.courses,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoursesTableOrderingComposer(
            $db: $db,
            $table: $db.courses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CardsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CardsTable> {
  $$CardsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<CardType, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get context =>
      $composableBuilder(column: $table.context, builder: (column) => column);

  GeneratedColumn<String> get front =>
      $composableBuilder(column: $table.front, builder: (column) => column);

  GeneratedColumn<String> get back =>
      $composableBuilder(column: $table.back, builder: (column) => column);

  GeneratedColumnWithTypeConverter<CardFlag, String> get flag =>
      $composableBuilder(column: $table.flag, builder: (column) => column);

  GeneratedColumn<bool> get suspended =>
      $composableBuilder(column: $table.suspended, builder: (column) => column);

  GeneratedColumn<int> get repetitions => $composableBuilder(
    column: $table.repetitions,
    builder: (column) => column,
  );

  GeneratedColumn<int> get intervalDays => $composableBuilder(
    column: $table.intervalDays,
    builder: (column) => column,
  );

  GeneratedColumn<double> get easeFactor => $composableBuilder(
    column: $table.easeFactor,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get dueAt =>
      $composableBuilder(column: $table.dueAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<CardPhase, String> get phase =>
      $composableBuilder(column: $table.phase, builder: (column) => column);

  GeneratedColumn<int> get step =>
      $composableBuilder(column: $table.step, builder: (column) => column);

  GeneratedColumn<int> get scheduledDays => $composableBuilder(
    column: $table.scheduledDays,
    builder: (column) => column,
  );

  GeneratedColumn<double> get stability =>
      $composableBuilder(column: $table.stability, builder: (column) => column);

  GeneratedColumn<double> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get lastReviewedAt => $composableBuilder(
    column: $table.lastReviewedAt,
    builder: (column) => column,
  );

  $$CoursesTableAnnotationComposer get courseId {
    final $$CoursesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.courseId,
      referencedTable: $db.courses,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoursesTableAnnotationComposer(
            $db: $db,
            $table: $db.courses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> reviewsRefs<T extends Object>(
    Expression<T> Function($$ReviewsTableAnnotationComposer a) f,
  ) {
    final $$ReviewsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.reviews,
      getReferencedColumn: (t) => t.cardId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReviewsTableAnnotationComposer(
            $db: $db,
            $table: $db.reviews,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> conversationsRefs<T extends Object>(
    Expression<T> Function($$ConversationsTableAnnotationComposer a) f,
  ) {
    final $$ConversationsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.conversations,
      getReferencedColumn: (t) => t.cardId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConversationsTableAnnotationComposer(
            $db: $db,
            $table: $db.conversations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CardsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CardsTable,
          CardRow,
          $$CardsTableFilterComposer,
          $$CardsTableOrderingComposer,
          $$CardsTableAnnotationComposer,
          $$CardsTableCreateCompanionBuilder,
          $$CardsTableUpdateCompanionBuilder,
          (CardRow, $$CardsTableReferences),
          CardRow,
          PrefetchHooks Function({
            bool courseId,
            bool reviewsRefs,
            bool conversationsRefs,
          })
        > {
  $$CardsTableTableManager(_$AppDatabase db, $CardsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CardsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CardsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CardsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> courseId = const Value.absent(),
                Value<CardType> type = const Value.absent(),
                Value<String> context = const Value.absent(),
                Value<String> front = const Value.absent(),
                Value<String> back = const Value.absent(),
                Value<CardFlag> flag = const Value.absent(),
                Value<bool> suspended = const Value.absent(),
                Value<int> repetitions = const Value.absent(),
                Value<int> intervalDays = const Value.absent(),
                Value<double> easeFactor = const Value.absent(),
                Value<DateTime> dueAt = const Value.absent(),
                Value<CardPhase> phase = const Value.absent(),
                Value<int> step = const Value.absent(),
                Value<int> scheduledDays = const Value.absent(),
                Value<double?> stability = const Value.absent(),
                Value<double?> difficulty = const Value.absent(),
                Value<DateTime?> lastReviewedAt = const Value.absent(),
              }) => CardsCompanion(
                id: id,
                courseId: courseId,
                type: type,
                context: context,
                front: front,
                back: back,
                flag: flag,
                suspended: suspended,
                repetitions: repetitions,
                intervalDays: intervalDays,
                easeFactor: easeFactor,
                dueAt: dueAt,
                phase: phase,
                step: step,
                scheduledDays: scheduledDays,
                stability: stability,
                difficulty: difficulty,
                lastReviewedAt: lastReviewedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int courseId,
                required CardType type,
                required String context,
                required String front,
                required String back,
                Value<CardFlag> flag = const Value.absent(),
                Value<bool> suspended = const Value.absent(),
                Value<int> repetitions = const Value.absent(),
                Value<int> intervalDays = const Value.absent(),
                Value<double> easeFactor = const Value.absent(),
                required DateTime dueAt,
                Value<CardPhase> phase = const Value.absent(),
                Value<int> step = const Value.absent(),
                Value<int> scheduledDays = const Value.absent(),
                Value<double?> stability = const Value.absent(),
                Value<double?> difficulty = const Value.absent(),
                Value<DateTime?> lastReviewedAt = const Value.absent(),
              }) => CardsCompanion.insert(
                id: id,
                courseId: courseId,
                type: type,
                context: context,
                front: front,
                back: back,
                flag: flag,
                suspended: suspended,
                repetitions: repetitions,
                intervalDays: intervalDays,
                easeFactor: easeFactor,
                dueAt: dueAt,
                phase: phase,
                step: step,
                scheduledDays: scheduledDays,
                stability: stability,
                difficulty: difficulty,
                lastReviewedAt: lastReviewedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CardsTable, CardRow>(table),
                  $$CardsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                courseId = false,
                reviewsRefs = false,
                conversationsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (reviewsRefs) db.reviews,
                    if (conversationsRefs) db.conversations,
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
                        if (courseId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.courseId,
                            referencedTable: $$CardsTableReferences
                                ._courseIdTable(db),
                            referencedColumn: $$CardsTableReferences
                                ._courseIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (reviewsRefs)
                        await $_getPrefetchedDataByColumns<
                          CardRow,
                          $CardsTable,
                          ReviewRow,
                          $ReviewsTable
                        >(
                          currentTable: table,
                          referencedTable: $$CardsTableReferences
                              ._reviewsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CardsTableReferences(db, table, p0).reviewsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'card_id',
                          typedResults: items,
                        ),
                      if (conversationsRefs)
                        await $_getPrefetchedDataByColumns<
                          CardRow,
                          $CardsTable,
                          ConversationRow,
                          $ConversationsTable
                        >(
                          currentTable: table,
                          referencedTable: $$CardsTableReferences
                              ._conversationsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CardsTableReferences(
                                db,
                                table,
                                p0,
                              ).conversationsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'card_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$CardsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CardsTable,
      CardRow,
      $$CardsTableFilterComposer,
      $$CardsTableOrderingComposer,
      $$CardsTableAnnotationComposer,
      $$CardsTableCreateCompanionBuilder,
      $$CardsTableUpdateCompanionBuilder,
      (CardRow, $$CardsTableReferences),
      CardRow,
      PrefetchHooks Function({
        bool courseId,
        bool reviewsRefs,
        bool conversationsRefs,
      })
    >;
typedef $$ReviewsTableCreateCompanionBuilder = ReviewsCompanion Function({
  Value<int> id,
  required int cardId,
  required DateTime reviewedAt,
  required int grade,
  required int intervalBeforeDays,
  required int intervalAfterDays,
  Value<CardPhase?> phaseBefore,
});
typedef $$ReviewsTableUpdateCompanionBuilder = ReviewsCompanion Function({
  Value<int> id,
  Value<int> cardId,
  Value<DateTime> reviewedAt,
  Value<int> grade,
  Value<int> intervalBeforeDays,
  Value<int> intervalAfterDays,
  Value<CardPhase?> phaseBefore,
});

final class $$ReviewsTableReferences
    extends BaseReferences<_$AppDatabase, $ReviewsTable, ReviewRow> {
  $$ReviewsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $CardsTable _cardIdTable(_$AppDatabase db) =>
      db.cards.createAlias('reviews__card_id__cards__id');

  $$CardsTableProcessedTableManager get cardId {
    final $_column = $_itemColumn<int>('card_id')!;

    final manager = $$CardsTableTableManager(
      $_db,
      $_db.cards,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_cardIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ReviewsTableFilterComposer
    extends Composer<_$AppDatabase, $ReviewsTable> {
  $$ReviewsTableFilterComposer({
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

  ColumnFilters<DateTime> get reviewedAt => $composableBuilder(
    column: $table.reviewedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get grade => $composableBuilder(
    column: $table.grade,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get intervalBeforeDays => $composableBuilder(
    column: $table.intervalBeforeDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get intervalAfterDays => $composableBuilder(
    column: $table.intervalAfterDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<CardPhase?, CardPhase, String>
  get phaseBefore => $composableBuilder(
    column: $table.phaseBefore,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  $$CardsTableFilterComposer get cardId {
    final $$CardsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cardId,
      referencedTable: $db.cards,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardsTableFilterComposer(
            $db: $db,
            $table: $db.cards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReviewsTableOrderingComposer
    extends Composer<_$AppDatabase, $ReviewsTable> {
  $$ReviewsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get reviewedAt => $composableBuilder(
    column: $table.reviewedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get grade => $composableBuilder(
    column: $table.grade,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get intervalBeforeDays => $composableBuilder(
    column: $table.intervalBeforeDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get intervalAfterDays => $composableBuilder(
    column: $table.intervalAfterDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get phaseBefore => $composableBuilder(
    column: $table.phaseBefore,
    builder: (column) => ColumnOrderings(column),
  );

  $$CardsTableOrderingComposer get cardId {
    final $$CardsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cardId,
      referencedTable: $db.cards,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardsTableOrderingComposer(
            $db: $db,
            $table: $db.cards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReviewsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReviewsTable> {
  $$ReviewsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get reviewedAt => $composableBuilder(
    column: $table.reviewedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get grade =>
      $composableBuilder(column: $table.grade, builder: (column) => column);

  GeneratedColumn<int> get intervalBeforeDays => $composableBuilder(
    column: $table.intervalBeforeDays,
    builder: (column) => column,
  );

  GeneratedColumn<int> get intervalAfterDays => $composableBuilder(
    column: $table.intervalAfterDays,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<CardPhase?, String> get phaseBefore =>
      $composableBuilder(
        column: $table.phaseBefore,
        builder: (column) => column,
      );

  $$CardsTableAnnotationComposer get cardId {
    final $$CardsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cardId,
      referencedTable: $db.cards,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardsTableAnnotationComposer(
            $db: $db,
            $table: $db.cards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReviewsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReviewsTable,
          ReviewRow,
          $$ReviewsTableFilterComposer,
          $$ReviewsTableOrderingComposer,
          $$ReviewsTableAnnotationComposer,
          $$ReviewsTableCreateCompanionBuilder,
          $$ReviewsTableUpdateCompanionBuilder,
          (ReviewRow, $$ReviewsTableReferences),
          ReviewRow,
          PrefetchHooks Function({bool cardId})
        > {
  $$ReviewsTableTableManager(_$AppDatabase db, $ReviewsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReviewsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReviewsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReviewsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> cardId = const Value.absent(),
                Value<DateTime> reviewedAt = const Value.absent(),
                Value<int> grade = const Value.absent(),
                Value<int> intervalBeforeDays = const Value.absent(),
                Value<int> intervalAfterDays = const Value.absent(),
                Value<CardPhase?> phaseBefore = const Value.absent(),
              }) => ReviewsCompanion(
                id: id,
                cardId: cardId,
                reviewedAt: reviewedAt,
                grade: grade,
                intervalBeforeDays: intervalBeforeDays,
                intervalAfterDays: intervalAfterDays,
                phaseBefore: phaseBefore,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int cardId,
                required DateTime reviewedAt,
                required int grade,
                required int intervalBeforeDays,
                required int intervalAfterDays,
                Value<CardPhase?> phaseBefore = const Value.absent(),
              }) => ReviewsCompanion.insert(
                id: id,
                cardId: cardId,
                reviewedAt: reviewedAt,
                grade: grade,
                intervalBeforeDays: intervalBeforeDays,
                intervalAfterDays: intervalAfterDays,
                phaseBefore: phaseBefore,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReviewsTable, ReviewRow>(table),
                  $$ReviewsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({cardId = false}) {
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
                    if (cardId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.cardId,
                        referencedTable: $$ReviewsTableReferences._cardIdTable(
                          db,
                        ),
                        referencedColumn: $$ReviewsTableReferences
                            ._cardIdTable(db)
                            .id,
                      ) as T;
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

typedef $$ReviewsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReviewsTable,
      ReviewRow,
      $$ReviewsTableFilterComposer,
      $$ReviewsTableOrderingComposer,
      $$ReviewsTableAnnotationComposer,
      $$ReviewsTableCreateCompanionBuilder,
      $$ReviewsTableUpdateCompanionBuilder,
      (ReviewRow, $$ReviewsTableReferences),
      ReviewRow,
      PrefetchHooks Function({bool cardId})
    >;
typedef $$CardIntroductionsTableCreateCompanionBuilder =
    CardIntroductionsCompanion Function({
      Value<int> reviewId,
      required DateTime introducedAt,
    });
typedef $$CardIntroductionsTableUpdateCompanionBuilder =
    CardIntroductionsCompanion Function({
      Value<int> reviewId,
      Value<DateTime> introducedAt,
    });

class $$CardIntroductionsTableFilterComposer
    extends Composer<_$AppDatabase, $CardIntroductionsTable> {
  $$CardIntroductionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get reviewId => $composableBuilder(
    column: $table.reviewId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get introducedAt => $composableBuilder(
    column: $table.introducedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CardIntroductionsTableOrderingComposer
    extends Composer<_$AppDatabase, $CardIntroductionsTable> {
  $$CardIntroductionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get reviewId => $composableBuilder(
    column: $table.reviewId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get introducedAt => $composableBuilder(
    column: $table.introducedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CardIntroductionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CardIntroductionsTable> {
  $$CardIntroductionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get reviewId =>
      $composableBuilder(column: $table.reviewId, builder: (column) => column);

  GeneratedColumn<DateTime> get introducedAt => $composableBuilder(
    column: $table.introducedAt,
    builder: (column) => column,
  );
}

class $$CardIntroductionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CardIntroductionsTable,
          CardIntroductionRow,
          $$CardIntroductionsTableFilterComposer,
          $$CardIntroductionsTableOrderingComposer,
          $$CardIntroductionsTableAnnotationComposer,
          $$CardIntroductionsTableCreateCompanionBuilder,
          $$CardIntroductionsTableUpdateCompanionBuilder,
          (
            CardIntroductionRow,
            BaseReferences<
              _$AppDatabase,
              $CardIntroductionsTable,
              CardIntroductionRow
            >,
          ),
          CardIntroductionRow,
          PrefetchHooks Function()
        > {
  $$CardIntroductionsTableTableManager(
    _$AppDatabase db,
    $CardIntroductionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CardIntroductionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CardIntroductionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CardIntroductionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> reviewId = const Value.absent(),
                Value<DateTime> introducedAt = const Value.absent(),
              }) => CardIntroductionsCompanion(
                reviewId: reviewId,
                introducedAt: introducedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> reviewId = const Value.absent(),
                required DateTime introducedAt,
              }) => CardIntroductionsCompanion.insert(
                reviewId: reviewId,
                introducedAt: introducedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CardIntroductionsTable, CardIntroductionRow>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $CardIntroductionsTable,
                    CardIntroductionRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CardIntroductionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CardIntroductionsTable,
      CardIntroductionRow,
      $$CardIntroductionsTableFilterComposer,
      $$CardIntroductionsTableOrderingComposer,
      $$CardIntroductionsTableAnnotationComposer,
      $$CardIntroductionsTableCreateCompanionBuilder,
      $$CardIntroductionsTableUpdateCompanionBuilder,
      (
        CardIntroductionRow,
        BaseReferences<
          _$AppDatabase,
          $CardIntroductionsTable,
          CardIntroductionRow
        >,
      ),
      CardIntroductionRow,
      PrefetchHooks Function()
    >;
typedef $$GenerationsTableCreateCompanionBuilder =
    GenerationsCompanion Function({
      Value<int> id,
      required int subjectId,
      required List<String> files,
      required DateTime createdAt,
      Value<DocumentKind> kind,
      Value<GenerationOutput> output,
      Value<bool> isContentConfirmed,
      Value<String?> draft,
      Value<String?> reviewJson,
      Value<String?> cardsJson,
      Value<int?> cardsForCourseId,
      Value<int?> courseId,
      Value<AiErrorKind?> errorKind,
      Value<String?> errorDetail,
      Value<int> inputTokens,
      Value<int> outputTokens,
      Value<List<AiCall>> calls,
    });
typedef $$GenerationsTableUpdateCompanionBuilder =
    GenerationsCompanion Function({
      Value<int> id,
      Value<int> subjectId,
      Value<List<String>> files,
      Value<DateTime> createdAt,
      Value<DocumentKind> kind,
      Value<GenerationOutput> output,
      Value<bool> isContentConfirmed,
      Value<String?> draft,
      Value<String?> reviewJson,
      Value<String?> cardsJson,
      Value<int?> cardsForCourseId,
      Value<int?> courseId,
      Value<AiErrorKind?> errorKind,
      Value<String?> errorDetail,
      Value<int> inputTokens,
      Value<int> outputTokens,
      Value<List<AiCall>> calls,
    });

final class $$GenerationsTableReferences
    extends BaseReferences<_$AppDatabase, $GenerationsTable, GenerationRow> {
  $$GenerationsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SubjectsTable _subjectIdTable(_$AppDatabase db) =>
      db.subjects.createAlias('generations__subject_id__subjects__id');

  $$SubjectsTableProcessedTableManager get subjectId {
    final $_column = $_itemColumn<int>('subject_id')!;

    final manager = $$SubjectsTableTableManager(
      $_db,
      $_db.subjects,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_subjectIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CoursesTable _cardsForCourseIdTable(_$AppDatabase db) =>
      db.courses.createAlias('generations__cards_for_course_id__courses__id');

  $$CoursesTableProcessedTableManager? get cardsForCourseId {
    final $_column = $_itemColumn<int>('cards_for_course_id');
    if ($_column == null) return null;
    final manager = $$CoursesTableTableManager(
      $_db,
      $_db.courses,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_cardsForCourseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CoursesTable _courseIdTable(_$AppDatabase db) =>
      db.courses.createAlias('generations__course_id__courses__id');

  $$CoursesTableProcessedTableManager? get courseId {
    final $_column = $_itemColumn<int>('course_id');
    if ($_column == null) return null;
    final manager = $$CoursesTableTableManager(
      $_db,
      $_db.courses,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_courseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$GenerationsTableFilterComposer
    extends Composer<_$AppDatabase, $GenerationsTable> {
  $$GenerationsTableFilterComposer({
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

  ColumnWithTypeConverterFilters<List<String>, List<String>, String>
  get files => $composableBuilder(
    column: $table.files,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DocumentKind, DocumentKind, String> get kind =>
      $composableBuilder(
        column: $table.kind,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<GenerationOutput, GenerationOutput, String>
  get output => $composableBuilder(
    column: $table.output,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<bool> get isContentConfirmed => $composableBuilder(
    column: $table.isContentConfirmed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get draft => $composableBuilder(
    column: $table.draft,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reviewJson => $composableBuilder(
    column: $table.reviewJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cardsJson => $composableBuilder(
    column: $table.cardsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<AiErrorKind?, AiErrorKind, String>
  get errorKind => $composableBuilder(
    column: $table.errorKind,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get errorDetail => $composableBuilder(
    column: $table.errorDetail,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get inputTokens => $composableBuilder(
    column: $table.inputTokens,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get outputTokens => $composableBuilder(
    column: $table.outputTokens,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<List<AiCall>, List<AiCall>, String>
  get calls => $composableBuilder(
    column: $table.calls,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  $$SubjectsTableFilterComposer get subjectId {
    final $$SubjectsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.subjectId,
      referencedTable: $db.subjects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SubjectsTableFilterComposer(
            $db: $db,
            $table: $db.subjects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CoursesTableFilterComposer get cardsForCourseId {
    final $$CoursesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cardsForCourseId,
      referencedTable: $db.courses,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoursesTableFilterComposer(
            $db: $db,
            $table: $db.courses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CoursesTableFilterComposer get courseId {
    final $$CoursesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.courseId,
      referencedTable: $db.courses,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoursesTableFilterComposer(
            $db: $db,
            $table: $db.courses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$GenerationsTableOrderingComposer
    extends Composer<_$AppDatabase, $GenerationsTable> {
  $$GenerationsTableOrderingComposer({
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

  ColumnOrderings<String> get files => $composableBuilder(
    column: $table.files,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get output => $composableBuilder(
    column: $table.output,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isContentConfirmed => $composableBuilder(
    column: $table.isContentConfirmed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get draft => $composableBuilder(
    column: $table.draft,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reviewJson => $composableBuilder(
    column: $table.reviewJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cardsJson => $composableBuilder(
    column: $table.cardsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorKind => $composableBuilder(
    column: $table.errorKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorDetail => $composableBuilder(
    column: $table.errorDetail,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get inputTokens => $composableBuilder(
    column: $table.inputTokens,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get outputTokens => $composableBuilder(
    column: $table.outputTokens,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get calls => $composableBuilder(
    column: $table.calls,
    builder: (column) => ColumnOrderings(column),
  );

  $$SubjectsTableOrderingComposer get subjectId {
    final $$SubjectsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.subjectId,
      referencedTable: $db.subjects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SubjectsTableOrderingComposer(
            $db: $db,
            $table: $db.subjects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CoursesTableOrderingComposer get cardsForCourseId {
    final $$CoursesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cardsForCourseId,
      referencedTable: $db.courses,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoursesTableOrderingComposer(
            $db: $db,
            $table: $db.courses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CoursesTableOrderingComposer get courseId {
    final $$CoursesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.courseId,
      referencedTable: $db.courses,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoursesTableOrderingComposer(
            $db: $db,
            $table: $db.courses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$GenerationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $GenerationsTable> {
  $$GenerationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<List<String>, String> get files =>
      $composableBuilder(column: $table.files, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DocumentKind, String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumnWithTypeConverter<GenerationOutput, String> get output =>
      $composableBuilder(column: $table.output, builder: (column) => column);

  GeneratedColumn<bool> get isContentConfirmed => $composableBuilder(
    column: $table.isContentConfirmed,
    builder: (column) => column,
  );

  GeneratedColumn<String> get draft =>
      $composableBuilder(column: $table.draft, builder: (column) => column);

  GeneratedColumn<String> get reviewJson => $composableBuilder(
    column: $table.reviewJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cardsJson =>
      $composableBuilder(column: $table.cardsJson, builder: (column) => column);

  GeneratedColumnWithTypeConverter<AiErrorKind?, String> get errorKind =>
      $composableBuilder(column: $table.errorKind, builder: (column) => column);

  GeneratedColumn<String> get errorDetail => $composableBuilder(
    column: $table.errorDetail,
    builder: (column) => column,
  );

  GeneratedColumn<int> get inputTokens => $composableBuilder(
    column: $table.inputTokens,
    builder: (column) => column,
  );

  GeneratedColumn<int> get outputTokens => $composableBuilder(
    column: $table.outputTokens,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<List<AiCall>, String> get calls =>
      $composableBuilder(column: $table.calls, builder: (column) => column);

  $$SubjectsTableAnnotationComposer get subjectId {
    final $$SubjectsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.subjectId,
      referencedTable: $db.subjects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SubjectsTableAnnotationComposer(
            $db: $db,
            $table: $db.subjects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CoursesTableAnnotationComposer get cardsForCourseId {
    final $$CoursesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cardsForCourseId,
      referencedTable: $db.courses,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoursesTableAnnotationComposer(
            $db: $db,
            $table: $db.courses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CoursesTableAnnotationComposer get courseId {
    final $$CoursesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.courseId,
      referencedTable: $db.courses,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoursesTableAnnotationComposer(
            $db: $db,
            $table: $db.courses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$GenerationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $GenerationsTable,
          GenerationRow,
          $$GenerationsTableFilterComposer,
          $$GenerationsTableOrderingComposer,
          $$GenerationsTableAnnotationComposer,
          $$GenerationsTableCreateCompanionBuilder,
          $$GenerationsTableUpdateCompanionBuilder,
          (GenerationRow, $$GenerationsTableReferences),
          GenerationRow,
          PrefetchHooks Function({
            bool subjectId,
            bool cardsForCourseId,
            bool courseId,
          })
        > {
  $$GenerationsTableTableManager(_$AppDatabase db, $GenerationsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GenerationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GenerationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GenerationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> subjectId = const Value.absent(),
                Value<List<String>> files = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DocumentKind> kind = const Value.absent(),
                Value<GenerationOutput> output = const Value.absent(),
                Value<bool> isContentConfirmed = const Value.absent(),
                Value<String?> draft = const Value.absent(),
                Value<String?> reviewJson = const Value.absent(),
                Value<String?> cardsJson = const Value.absent(),
                Value<int?> cardsForCourseId = const Value.absent(),
                Value<int?> courseId = const Value.absent(),
                Value<AiErrorKind?> errorKind = const Value.absent(),
                Value<String?> errorDetail = const Value.absent(),
                Value<int> inputTokens = const Value.absent(),
                Value<int> outputTokens = const Value.absent(),
                Value<List<AiCall>> calls = const Value.absent(),
              }) => GenerationsCompanion(
                id: id,
                subjectId: subjectId,
                files: files,
                createdAt: createdAt,
                kind: kind,
                output: output,
                isContentConfirmed: isContentConfirmed,
                draft: draft,
                reviewJson: reviewJson,
                cardsJson: cardsJson,
                cardsForCourseId: cardsForCourseId,
                courseId: courseId,
                errorKind: errorKind,
                errorDetail: errorDetail,
                inputTokens: inputTokens,
                outputTokens: outputTokens,
                calls: calls,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int subjectId,
                required List<String> files,
                required DateTime createdAt,
                Value<DocumentKind> kind = const Value.absent(),
                Value<GenerationOutput> output = const Value.absent(),
                Value<bool> isContentConfirmed = const Value.absent(),
                Value<String?> draft = const Value.absent(),
                Value<String?> reviewJson = const Value.absent(),
                Value<String?> cardsJson = const Value.absent(),
                Value<int?> cardsForCourseId = const Value.absent(),
                Value<int?> courseId = const Value.absent(),
                Value<AiErrorKind?> errorKind = const Value.absent(),
                Value<String?> errorDetail = const Value.absent(),
                Value<int> inputTokens = const Value.absent(),
                Value<int> outputTokens = const Value.absent(),
                Value<List<AiCall>> calls = const Value.absent(),
              }) => GenerationsCompanion.insert(
                id: id,
                subjectId: subjectId,
                files: files,
                createdAt: createdAt,
                kind: kind,
                output: output,
                isContentConfirmed: isContentConfirmed,
                draft: draft,
                reviewJson: reviewJson,
                cardsJson: cardsJson,
                cardsForCourseId: cardsForCourseId,
                courseId: courseId,
                errorKind: errorKind,
                errorDetail: errorDetail,
                inputTokens: inputTokens,
                outputTokens: outputTokens,
                calls: calls,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$GenerationsTable, GenerationRow>(table),
                  $$GenerationsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                subjectId = false,
                cardsForCourseId = false,
                courseId = false,
              }) {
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
                        if (subjectId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.subjectId,
                            referencedTable: $$GenerationsTableReferences
                                ._subjectIdTable(db),
                            referencedColumn: $$GenerationsTableReferences
                                ._subjectIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (cardsForCourseId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.cardsForCourseId,
                            referencedTable: $$GenerationsTableReferences
                                ._cardsForCourseIdTable(db),
                            referencedColumn: $$GenerationsTableReferences
                                ._cardsForCourseIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (courseId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.courseId,
                            referencedTable: $$GenerationsTableReferences
                                ._courseIdTable(db),
                            referencedColumn: $$GenerationsTableReferences
                                ._courseIdTable(db)
                                .id,
                          ) as T;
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

typedef $$GenerationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $GenerationsTable,
      GenerationRow,
      $$GenerationsTableFilterComposer,
      $$GenerationsTableOrderingComposer,
      $$GenerationsTableAnnotationComposer,
      $$GenerationsTableCreateCompanionBuilder,
      $$GenerationsTableUpdateCompanionBuilder,
      (GenerationRow, $$GenerationsTableReferences),
      GenerationRow,
      PrefetchHooks Function({
        bool subjectId,
        bool cardsForCourseId,
        bool courseId,
      })
    >;
typedef $$AiExpensesTableCreateCompanionBuilder = AiExpensesCompanion Function({
  Value<int> id,
  required DateTime spentAt,
  required String model,
  required int inputTokens,
  required int outputTokens,
  Value<int> cacheWriteTokens,
  Value<int> cacheReadTokens,
});
typedef $$AiExpensesTableUpdateCompanionBuilder = AiExpensesCompanion Function({
  Value<int> id,
  Value<DateTime> spentAt,
  Value<String> model,
  Value<int> inputTokens,
  Value<int> outputTokens,
  Value<int> cacheWriteTokens,
  Value<int> cacheReadTokens,
});

class $$AiExpensesTableFilterComposer
    extends Composer<_$AppDatabase, $AiExpensesTable> {
  $$AiExpensesTableFilterComposer({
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

  ColumnFilters<DateTime> get spentAt => $composableBuilder(
    column: $table.spentAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get inputTokens => $composableBuilder(
    column: $table.inputTokens,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get outputTokens => $composableBuilder(
    column: $table.outputTokens,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cacheWriteTokens => $composableBuilder(
    column: $table.cacheWriteTokens,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cacheReadTokens => $composableBuilder(
    column: $table.cacheReadTokens,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AiExpensesTableOrderingComposer
    extends Composer<_$AppDatabase, $AiExpensesTable> {
  $$AiExpensesTableOrderingComposer({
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

  ColumnOrderings<DateTime> get spentAt => $composableBuilder(
    column: $table.spentAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get inputTokens => $composableBuilder(
    column: $table.inputTokens,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get outputTokens => $composableBuilder(
    column: $table.outputTokens,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cacheWriteTokens => $composableBuilder(
    column: $table.cacheWriteTokens,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cacheReadTokens => $composableBuilder(
    column: $table.cacheReadTokens,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AiExpensesTableAnnotationComposer
    extends Composer<_$AppDatabase, $AiExpensesTable> {
  $$AiExpensesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get spentAt =>
      $composableBuilder(column: $table.spentAt, builder: (column) => column);

  GeneratedColumn<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  GeneratedColumn<int> get inputTokens => $composableBuilder(
    column: $table.inputTokens,
    builder: (column) => column,
  );

  GeneratedColumn<int> get outputTokens => $composableBuilder(
    column: $table.outputTokens,
    builder: (column) => column,
  );

  GeneratedColumn<int> get cacheWriteTokens => $composableBuilder(
    column: $table.cacheWriteTokens,
    builder: (column) => column,
  );

  GeneratedColumn<int> get cacheReadTokens => $composableBuilder(
    column: $table.cacheReadTokens,
    builder: (column) => column,
  );
}

class $$AiExpensesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AiExpensesTable,
          AiExpenseRow,
          $$AiExpensesTableFilterComposer,
          $$AiExpensesTableOrderingComposer,
          $$AiExpensesTableAnnotationComposer,
          $$AiExpensesTableCreateCompanionBuilder,
          $$AiExpensesTableUpdateCompanionBuilder,
          (
            AiExpenseRow,
            BaseReferences<_$AppDatabase, $AiExpensesTable, AiExpenseRow>,
          ),
          AiExpenseRow,
          PrefetchHooks Function()
        > {
  $$AiExpensesTableTableManager(_$AppDatabase db, $AiExpensesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AiExpensesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AiExpensesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AiExpensesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<DateTime> spentAt = const Value.absent(),
                Value<String> model = const Value.absent(),
                Value<int> inputTokens = const Value.absent(),
                Value<int> outputTokens = const Value.absent(),
                Value<int> cacheWriteTokens = const Value.absent(),
                Value<int> cacheReadTokens = const Value.absent(),
              }) => AiExpensesCompanion(
                id: id,
                spentAt: spentAt,
                model: model,
                inputTokens: inputTokens,
                outputTokens: outputTokens,
                cacheWriteTokens: cacheWriteTokens,
                cacheReadTokens: cacheReadTokens,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required DateTime spentAt,
                required String model,
                required int inputTokens,
                required int outputTokens,
                Value<int> cacheWriteTokens = const Value.absent(),
                Value<int> cacheReadTokens = const Value.absent(),
              }) => AiExpensesCompanion.insert(
                id: id,
                spentAt: spentAt,
                model: model,
                inputTokens: inputTokens,
                outputTokens: outputTokens,
                cacheWriteTokens: cacheWriteTokens,
                cacheReadTokens: cacheReadTokens,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AiExpensesTable, AiExpenseRow>(table),
                  BaseReferences<_$AppDatabase, $AiExpensesTable, AiExpenseRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AiExpensesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AiExpensesTable,
      AiExpenseRow,
      $$AiExpensesTableFilterComposer,
      $$AiExpensesTableOrderingComposer,
      $$AiExpensesTableAnnotationComposer,
      $$AiExpensesTableCreateCompanionBuilder,
      $$AiExpensesTableUpdateCompanionBuilder,
      (
        AiExpenseRow,
        BaseReferences<_$AppDatabase, $AiExpensesTable, AiExpenseRow>,
      ),
      AiExpenseRow,
      PrefetchHooks Function()
    >;
typedef $$SettingsTableCreateCompanionBuilder = SettingsCompanion Function({
  Value<int> id,
  required int newCardsPerDay,
});
typedef $$SettingsTableUpdateCompanionBuilder = SettingsCompanion Function({
  Value<int> id,
  Value<int> newCardsPerDay,
});

class $$SettingsTableFilterComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableFilterComposer({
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

  ColumnFilters<int> get newCardsPerDay => $composableBuilder(
    column: $table.newCardsPerDay,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableOrderingComposer({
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

  ColumnOrderings<int> get newCardsPerDay => $composableBuilder(
    column: $table.newCardsPerDay,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get newCardsPerDay => $composableBuilder(
    column: $table.newCardsPerDay,
    builder: (column) => column,
  );
}

class $$SettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SettingsTable,
          SettingsRow,
          $$SettingsTableFilterComposer,
          $$SettingsTableOrderingComposer,
          $$SettingsTableAnnotationComposer,
          $$SettingsTableCreateCompanionBuilder,
          $$SettingsTableUpdateCompanionBuilder,
          (
            SettingsRow,
            BaseReferences<_$AppDatabase, $SettingsTable, SettingsRow>,
          ),
          SettingsRow,
          PrefetchHooks Function()
        > {
  $$SettingsTableTableManager(_$AppDatabase db, $SettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> newCardsPerDay = const Value.absent(),
          }) => SettingsCompanion(id: id, newCardsPerDay: newCardsPerDay),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int newCardsPerDay,
              }) => SettingsCompanion.insert(
                id: id,
                newCardsPerDay: newCardsPerDay,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SettingsTable, SettingsRow>(table),
                  BaseReferences<_$AppDatabase, $SettingsTable, SettingsRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SettingsTable,
      SettingsRow,
      $$SettingsTableFilterComposer,
      $$SettingsTableOrderingComposer,
      $$SettingsTableAnnotationComposer,
      $$SettingsTableCreateCompanionBuilder,
      $$SettingsTableUpdateCompanionBuilder,
      (SettingsRow, BaseReferences<_$AppDatabase, $SettingsTable, SettingsRow>),
      SettingsRow,
      PrefetchHooks Function()
    >;
typedef $$ConversationsTableCreateCompanionBuilder =
    ConversationsCompanion Function({
      required String id,
      Value<String?> title,
      Value<String?> titleAnswerId,
      required DateTime createdAt,
      required DateTime lastMessageAt,
      Value<int?> cardId,
      Value<String?> cardContext,
      Value<String?> cardFront,
      Value<String?> cardBack,
      Value<int?> courseId,
      Value<String?> courseTitle,
      Value<List<AiUsage>> usage,
      Value<int> rowid,
    });
typedef $$ConversationsTableUpdateCompanionBuilder =
    ConversationsCompanion Function({
      Value<String> id,
      Value<String?> title,
      Value<String?> titleAnswerId,
      Value<DateTime> createdAt,
      Value<DateTime> lastMessageAt,
      Value<int?> cardId,
      Value<String?> cardContext,
      Value<String?> cardFront,
      Value<String?> cardBack,
      Value<int?> courseId,
      Value<String?> courseTitle,
      Value<List<AiUsage>> usage,
      Value<int> rowid,
    });

final class $$ConversationsTableReferences
    extends
        BaseReferences<_$AppDatabase, $ConversationsTable, ConversationRow> {
  $$ConversationsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $CardsTable _cardIdTable(_$AppDatabase db) =>
      db.cards.createAlias('conversations__card_id__cards__id');

  $$CardsTableProcessedTableManager? get cardId {
    final $_column = $_itemColumn<int>('card_id');
    if ($_column == null) return null;
    final manager = $$CardsTableTableManager(
      $_db,
      $_db.cards,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_cardIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CoursesTable _courseIdTable(_$AppDatabase db) =>
      db.courses.createAlias('conversations__course_id__courses__id');

  $$CoursesTableProcessedTableManager? get courseId {
    final $_column = $_itemColumn<int>('course_id');
    if ($_column == null) return null;
    final manager = $$CoursesTableTableManager(
      $_db,
      $_db.courses,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_courseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$MessagesTable, List<MessageRow>>
  _messagesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.messages,
    aliasName: 'conversations__id__messages__conversation_id',
  );

  $$MessagesTableProcessedTableManager get messagesRefs {
    final manager = $$MessagesTableTableManager(
      $_db,
      $_db.messages,
    ).filter((f) => f.conversationId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_messagesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ChatHistoryTable, List<ChatHistoryRow>>
  _chatHistoryRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.chatHistory,
    aliasName: 'conversations__id__chat_history__conversation_id',
  );

  $$ChatHistoryTableProcessedTableManager get chatHistoryRefs {
    final manager = $$ChatHistoryTableTableManager(
      $_db,
      $_db.chatHistory,
    ).filter((f) => f.conversationId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_chatHistoryRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ConversationsTableFilterComposer
    extends Composer<_$AppDatabase, $ConversationsTable> {
  $$ConversationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get titleAnswerId => $composableBuilder(
    column: $table.titleAnswerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastMessageAt => $composableBuilder(
    column: $table.lastMessageAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cardContext => $composableBuilder(
    column: $table.cardContext,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cardFront => $composableBuilder(
    column: $table.cardFront,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cardBack => $composableBuilder(
    column: $table.cardBack,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get courseTitle => $composableBuilder(
    column: $table.courseTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<List<AiUsage>, List<AiUsage>, String>
  get usage => $composableBuilder(
    column: $table.usage,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  $$CardsTableFilterComposer get cardId {
    final $$CardsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cardId,
      referencedTable: $db.cards,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardsTableFilterComposer(
            $db: $db,
            $table: $db.cards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CoursesTableFilterComposer get courseId {
    final $$CoursesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.courseId,
      referencedTable: $db.courses,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoursesTableFilterComposer(
            $db: $db,
            $table: $db.courses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> messagesRefs(
    Expression<bool> Function($$MessagesTableFilterComposer f) f,
  ) {
    final $$MessagesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.messages,
      getReferencedColumn: (t) => t.conversationId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MessagesTableFilterComposer(
            $db: $db,
            $table: $db.messages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> chatHistoryRefs(
    Expression<bool> Function($$ChatHistoryTableFilterComposer f) f,
  ) {
    final $$ChatHistoryTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chatHistory,
      getReferencedColumn: (t) => t.conversationId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChatHistoryTableFilterComposer(
            $db: $db,
            $table: $db.chatHistory,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ConversationsTableOrderingComposer
    extends Composer<_$AppDatabase, $ConversationsTable> {
  $$ConversationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get titleAnswerId => $composableBuilder(
    column: $table.titleAnswerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastMessageAt => $composableBuilder(
    column: $table.lastMessageAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cardContext => $composableBuilder(
    column: $table.cardContext,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cardFront => $composableBuilder(
    column: $table.cardFront,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cardBack => $composableBuilder(
    column: $table.cardBack,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get courseTitle => $composableBuilder(
    column: $table.courseTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get usage => $composableBuilder(
    column: $table.usage,
    builder: (column) => ColumnOrderings(column),
  );

  $$CardsTableOrderingComposer get cardId {
    final $$CardsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cardId,
      referencedTable: $db.cards,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardsTableOrderingComposer(
            $db: $db,
            $table: $db.cards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CoursesTableOrderingComposer get courseId {
    final $$CoursesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.courseId,
      referencedTable: $db.courses,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoursesTableOrderingComposer(
            $db: $db,
            $table: $db.courses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ConversationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ConversationsTable> {
  $$ConversationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get titleAnswerId => $composableBuilder(
    column: $table.titleAnswerId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get lastMessageAt => $composableBuilder(
    column: $table.lastMessageAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cardContext => $composableBuilder(
    column: $table.cardContext,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cardFront =>
      $composableBuilder(column: $table.cardFront, builder: (column) => column);

  GeneratedColumn<String> get cardBack =>
      $composableBuilder(column: $table.cardBack, builder: (column) => column);

  GeneratedColumn<String> get courseTitle => $composableBuilder(
    column: $table.courseTitle,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<List<AiUsage>, String> get usage =>
      $composableBuilder(column: $table.usage, builder: (column) => column);

  $$CardsTableAnnotationComposer get cardId {
    final $$CardsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.cardId,
      referencedTable: $db.cards,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CardsTableAnnotationComposer(
            $db: $db,
            $table: $db.cards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CoursesTableAnnotationComposer get courseId {
    final $$CoursesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.courseId,
      referencedTable: $db.courses,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoursesTableAnnotationComposer(
            $db: $db,
            $table: $db.courses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> messagesRefs<T extends Object>(
    Expression<T> Function($$MessagesTableAnnotationComposer a) f,
  ) {
    final $$MessagesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.messages,
      getReferencedColumn: (t) => t.conversationId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MessagesTableAnnotationComposer(
            $db: $db,
            $table: $db.messages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> chatHistoryRefs<T extends Object>(
    Expression<T> Function($$ChatHistoryTableAnnotationComposer a) f,
  ) {
    final $$ChatHistoryTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chatHistory,
      getReferencedColumn: (t) => t.conversationId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChatHistoryTableAnnotationComposer(
            $db: $db,
            $table: $db.chatHistory,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ConversationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ConversationsTable,
          ConversationRow,
          $$ConversationsTableFilterComposer,
          $$ConversationsTableOrderingComposer,
          $$ConversationsTableAnnotationComposer,
          $$ConversationsTableCreateCompanionBuilder,
          $$ConversationsTableUpdateCompanionBuilder,
          (ConversationRow, $$ConversationsTableReferences),
          ConversationRow,
          PrefetchHooks Function({
            bool cardId,
            bool courseId,
            bool messagesRefs,
            bool chatHistoryRefs,
          })
        > {
  $$ConversationsTableTableManager(_$AppDatabase db, $ConversationsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ConversationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ConversationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ConversationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<String?> titleAnswerId = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> lastMessageAt = const Value.absent(),
                Value<int?> cardId = const Value.absent(),
                Value<String?> cardContext = const Value.absent(),
                Value<String?> cardFront = const Value.absent(),
                Value<String?> cardBack = const Value.absent(),
                Value<int?> courseId = const Value.absent(),
                Value<String?> courseTitle = const Value.absent(),
                Value<List<AiUsage>> usage = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ConversationsCompanion(
                id: id,
                title: title,
                titleAnswerId: titleAnswerId,
                createdAt: createdAt,
                lastMessageAt: lastMessageAt,
                cardId: cardId,
                cardContext: cardContext,
                cardFront: cardFront,
                cardBack: cardBack,
                courseId: courseId,
                courseTitle: courseTitle,
                usage: usage,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> title = const Value.absent(),
                Value<String?> titleAnswerId = const Value.absent(),
                required DateTime createdAt,
                required DateTime lastMessageAt,
                Value<int?> cardId = const Value.absent(),
                Value<String?> cardContext = const Value.absent(),
                Value<String?> cardFront = const Value.absent(),
                Value<String?> cardBack = const Value.absent(),
                Value<int?> courseId = const Value.absent(),
                Value<String?> courseTitle = const Value.absent(),
                Value<List<AiUsage>> usage = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ConversationsCompanion.insert(
                id: id,
                title: title,
                titleAnswerId: titleAnswerId,
                createdAt: createdAt,
                lastMessageAt: lastMessageAt,
                cardId: cardId,
                cardContext: cardContext,
                cardFront: cardFront,
                cardBack: cardBack,
                courseId: courseId,
                courseTitle: courseTitle,
                usage: usage,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ConversationsTable, ConversationRow>(table),
                  $$ConversationsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                cardId = false,
                courseId = false,
                messagesRefs = false,
                chatHistoryRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (messagesRefs) db.messages,
                    if (chatHistoryRefs) db.chatHistory,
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
                        if (cardId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.cardId,
                            referencedTable: $$ConversationsTableReferences
                                ._cardIdTable(db),
                            referencedColumn: $$ConversationsTableReferences
                                ._cardIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (courseId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.courseId,
                            referencedTable: $$ConversationsTableReferences
                                ._courseIdTable(db),
                            referencedColumn: $$ConversationsTableReferences
                                ._courseIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (messagesRefs)
                        await $_getPrefetchedDataByColumns<
                          ConversationRow,
                          $ConversationsTable,
                          MessageRow,
                          $MessagesTable
                        >(
                          currentTable: table,
                          referencedTable: $$ConversationsTableReferences
                              ._messagesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ConversationsTableReferences(
                                db,
                                table,
                                p0,
                              ).messagesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'conversation_id',
                          typedResults: items,
                        ),
                      if (chatHistoryRefs)
                        await $_getPrefetchedDataByColumns<
                          ConversationRow,
                          $ConversationsTable,
                          ChatHistoryRow,
                          $ChatHistoryTable
                        >(
                          currentTable: table,
                          referencedTable: $$ConversationsTableReferences
                              ._chatHistoryRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ConversationsTableReferences(
                                db,
                                table,
                                p0,
                              ).chatHistoryRefs,
                          currentColumn: 'id',
                          referencedColumn: 'conversation_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ConversationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ConversationsTable,
      ConversationRow,
      $$ConversationsTableFilterComposer,
      $$ConversationsTableOrderingComposer,
      $$ConversationsTableAnnotationComposer,
      $$ConversationsTableCreateCompanionBuilder,
      $$ConversationsTableUpdateCompanionBuilder,
      (ConversationRow, $$ConversationsTableReferences),
      ConversationRow,
      PrefetchHooks Function({
        bool cardId,
        bool courseId,
        bool messagesRefs,
        bool chatHistoryRefs,
      })
    >;
typedef $$MessagesTableCreateCompanionBuilder = MessagesCompanion Function({
  required String id,
  required String conversationId,
  required int position,
  required ChatRole role,
  required String content,
  Value<List<String>> photos,
  Value<int> photoCount,
  required DateTime createdAt,
  required AnswerState state,
  Value<AiErrorKind?> errorKind,
  Value<String?> errorDetail,
  Value<List<AiUsage>> usage,
  Value<String?> summary,
  Value<int> rowid,
});
typedef $$MessagesTableUpdateCompanionBuilder = MessagesCompanion Function({
  Value<String> id,
  Value<String> conversationId,
  Value<int> position,
  Value<ChatRole> role,
  Value<String> content,
  Value<List<String>> photos,
  Value<int> photoCount,
  Value<DateTime> createdAt,
  Value<AnswerState> state,
  Value<AiErrorKind?> errorKind,
  Value<String?> errorDetail,
  Value<List<AiUsage>> usage,
  Value<String?> summary,
  Value<int> rowid,
});

final class $$MessagesTableReferences
    extends BaseReferences<_$AppDatabase, $MessagesTable, MessageRow> {
  $$MessagesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ConversationsTable _conversationIdTable(_$AppDatabase db) => db
      .conversations
      .createAlias('messages__conversation_id__conversations__id');

  $$ConversationsTableProcessedTableManager get conversationId {
    final $_column = $_itemColumn<String>('conversation_id')!;

    final manager = $$ConversationsTableTableManager(
      $_db,
      $_db.conversations,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_conversationIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$MessageDocumentsTable, List<MessageDocumentRow>>
  _messageDocumentsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.messageDocuments,
    aliasName: 'messages__id__message_documents__message_id',
  );

  $$MessageDocumentsTableProcessedTableManager get messageDocumentsRefs {
    final manager = $$MessageDocumentsTableTableManager(
      $_db,
      $_db.messageDocuments,
    ).filter((f) => f.messageId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _messageDocumentsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ChatHistoryTable, List<ChatHistoryRow>>
  _chatHistoryRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.chatHistory,
    aliasName: 'messages__id__chat_history__message_id',
  );

  $$ChatHistoryTableProcessedTableManager get chatHistoryRefs {
    final manager = $$ChatHistoryTableTableManager(
      $_db,
      $_db.chatHistory,
    ).filter((f) => f.messageId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_chatHistoryRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$MessagesTableFilterComposer
    extends Composer<_$AppDatabase, $MessagesTable> {
  $$MessagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ChatRole, ChatRole, String> get role =>
      $composableBuilder(
        column: $table.role,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<List<String>, List<String>, String>
  get photos => $composableBuilder(
    column: $table.photos,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get photoCount => $composableBuilder(
    column: $table.photoCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<AnswerState, AnswerState, String> get state =>
      $composableBuilder(
        column: $table.state,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<AiErrorKind?, AiErrorKind, String>
  get errorKind => $composableBuilder(
    column: $table.errorKind,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get errorDetail => $composableBuilder(
    column: $table.errorDetail,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<List<AiUsage>, List<AiUsage>, String>
  get usage => $composableBuilder(
    column: $table.usage,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get summary => $composableBuilder(
    column: $table.summary,
    builder: (column) => ColumnFilters(column),
  );

  $$ConversationsTableFilterComposer get conversationId {
    final $$ConversationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.conversationId,
      referencedTable: $db.conversations,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConversationsTableFilterComposer(
            $db: $db,
            $table: $db.conversations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> messageDocumentsRefs(
    Expression<bool> Function($$MessageDocumentsTableFilterComposer f) f,
  ) {
    final $$MessageDocumentsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.messageDocuments,
      getReferencedColumn: (t) => t.messageId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MessageDocumentsTableFilterComposer(
            $db: $db,
            $table: $db.messageDocuments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> chatHistoryRefs(
    Expression<bool> Function($$ChatHistoryTableFilterComposer f) f,
  ) {
    final $$ChatHistoryTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chatHistory,
      getReferencedColumn: (t) => t.messageId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChatHistoryTableFilterComposer(
            $db: $db,
            $table: $db.chatHistory,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$MessagesTableOrderingComposer
    extends Composer<_$AppDatabase, $MessagesTable> {
  $$MessagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get photos => $composableBuilder(
    column: $table.photos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get photoCount => $composableBuilder(
    column: $table.photoCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorKind => $composableBuilder(
    column: $table.errorKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorDetail => $composableBuilder(
    column: $table.errorDetail,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get usage => $composableBuilder(
    column: $table.usage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get summary => $composableBuilder(
    column: $table.summary,
    builder: (column) => ColumnOrderings(column),
  );

  $$ConversationsTableOrderingComposer get conversationId {
    final $$ConversationsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.conversationId,
      referencedTable: $db.conversations,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConversationsTableOrderingComposer(
            $db: $db,
            $table: $db.conversations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MessagesTableAnnotationComposer
    extends Composer<_$AppDatabase, $MessagesTable> {
  $$MessagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ChatRole, String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumnWithTypeConverter<List<String>, String> get photos =>
      $composableBuilder(column: $table.photos, builder: (column) => column);

  GeneratedColumn<int> get photoCount => $composableBuilder(
    column: $table.photoCount,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<AnswerState, String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumnWithTypeConverter<AiErrorKind?, String> get errorKind =>
      $composableBuilder(column: $table.errorKind, builder: (column) => column);

  GeneratedColumn<String> get errorDetail => $composableBuilder(
    column: $table.errorDetail,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<List<AiUsage>, String> get usage =>
      $composableBuilder(column: $table.usage, builder: (column) => column);

  GeneratedColumn<String> get summary =>
      $composableBuilder(column: $table.summary, builder: (column) => column);

  $$ConversationsTableAnnotationComposer get conversationId {
    final $$ConversationsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.conversationId,
      referencedTable: $db.conversations,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConversationsTableAnnotationComposer(
            $db: $db,
            $table: $db.conversations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> messageDocumentsRefs<T extends Object>(
    Expression<T> Function($$MessageDocumentsTableAnnotationComposer a) f,
  ) {
    final $$MessageDocumentsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.messageDocuments,
      getReferencedColumn: (t) => t.messageId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MessageDocumentsTableAnnotationComposer(
            $db: $db,
            $table: $db.messageDocuments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> chatHistoryRefs<T extends Object>(
    Expression<T> Function($$ChatHistoryTableAnnotationComposer a) f,
  ) {
    final $$ChatHistoryTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chatHistory,
      getReferencedColumn: (t) => t.messageId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChatHistoryTableAnnotationComposer(
            $db: $db,
            $table: $db.chatHistory,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$MessagesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MessagesTable,
          MessageRow,
          $$MessagesTableFilterComposer,
          $$MessagesTableOrderingComposer,
          $$MessagesTableAnnotationComposer,
          $$MessagesTableCreateCompanionBuilder,
          $$MessagesTableUpdateCompanionBuilder,
          (MessageRow, $$MessagesTableReferences),
          MessageRow,
          PrefetchHooks Function({
            bool conversationId,
            bool messageDocumentsRefs,
            bool chatHistoryRefs,
          })
        > {
  $$MessagesTableTableManager(_$AppDatabase db, $MessagesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MessagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MessagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MessagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> conversationId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<ChatRole> role = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<List<String>> photos = const Value.absent(),
                Value<int> photoCount = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<AnswerState> state = const Value.absent(),
                Value<AiErrorKind?> errorKind = const Value.absent(),
                Value<String?> errorDetail = const Value.absent(),
                Value<List<AiUsage>> usage = const Value.absent(),
                Value<String?> summary = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MessagesCompanion(
                id: id,
                conversationId: conversationId,
                position: position,
                role: role,
                content: content,
                photos: photos,
                photoCount: photoCount,
                createdAt: createdAt,
                state: state,
                errorKind: errorKind,
                errorDetail: errorDetail,
                usage: usage,
                summary: summary,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String conversationId,
                required int position,
                required ChatRole role,
                required String content,
                Value<List<String>> photos = const Value.absent(),
                Value<int> photoCount = const Value.absent(),
                required DateTime createdAt,
                required AnswerState state,
                Value<AiErrorKind?> errorKind = const Value.absent(),
                Value<String?> errorDetail = const Value.absent(),
                Value<List<AiUsage>> usage = const Value.absent(),
                Value<String?> summary = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MessagesCompanion.insert(
                id: id,
                conversationId: conversationId,
                position: position,
                role: role,
                content: content,
                photos: photos,
                photoCount: photoCount,
                createdAt: createdAt,
                state: state,
                errorKind: errorKind,
                errorDetail: errorDetail,
                usage: usage,
                summary: summary,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MessagesTable, MessageRow>(table),
                  $$MessagesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                conversationId = false,
                messageDocumentsRefs = false,
                chatHistoryRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (messageDocumentsRefs) db.messageDocuments,
                    if (chatHistoryRefs) db.chatHistory,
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
                        if (conversationId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.conversationId,
                            referencedTable: $$MessagesTableReferences
                                ._conversationIdTable(db),
                            referencedColumn: $$MessagesTableReferences
                                ._conversationIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (messageDocumentsRefs)
                        await $_getPrefetchedDataByColumns<
                          MessageRow,
                          $MessagesTable,
                          MessageDocumentRow,
                          $MessageDocumentsTable
                        >(
                          currentTable: table,
                          referencedTable: $$MessagesTableReferences
                              ._messageDocumentsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$MessagesTableReferences(
                                db,
                                table,
                                p0,
                              ).messageDocumentsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'message_id',
                          typedResults: items,
                        ),
                      if (chatHistoryRefs)
                        await $_getPrefetchedDataByColumns<
                          MessageRow,
                          $MessagesTable,
                          ChatHistoryRow,
                          $ChatHistoryTable
                        >(
                          currentTable: table,
                          referencedTable: $$MessagesTableReferences
                              ._chatHistoryRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$MessagesTableReferences(
                                db,
                                table,
                                p0,
                              ).chatHistoryRefs,
                          currentColumn: 'id',
                          referencedColumn: 'message_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$MessagesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MessagesTable,
      MessageRow,
      $$MessagesTableFilterComposer,
      $$MessagesTableOrderingComposer,
      $$MessagesTableAnnotationComposer,
      $$MessagesTableCreateCompanionBuilder,
      $$MessagesTableUpdateCompanionBuilder,
      (MessageRow, $$MessagesTableReferences),
      MessageRow,
      PrefetchHooks Function({
        bool conversationId,
        bool messageDocumentsRefs,
        bool chatHistoryRefs,
      })
    >;
typedef $$MessageDocumentsTableCreateCompanionBuilder =
    MessageDocumentsCompanion Function({
      required String messageId,
      required int position,
      Value<int?> courseId,
      required String title,
      Value<int> rowid,
    });
typedef $$MessageDocumentsTableUpdateCompanionBuilder =
    MessageDocumentsCompanion Function({
      Value<String> messageId,
      Value<int> position,
      Value<int?> courseId,
      Value<String> title,
      Value<int> rowid,
    });

final class $$MessageDocumentsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $MessageDocumentsTable,
          MessageDocumentRow
        > {
  $$MessageDocumentsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $MessagesTable _messageIdTable(_$AppDatabase db) =>
      db.messages.createAlias('message_documents__message_id__messages__id');

  $$MessagesTableProcessedTableManager get messageId {
    final $_column = $_itemColumn<String>('message_id')!;

    final manager = $$MessagesTableTableManager(
      $_db,
      $_db.messages,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_messageIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CoursesTable _courseIdTable(_$AppDatabase db) =>
      db.courses.createAlias('message_documents__course_id__courses__id');

  $$CoursesTableProcessedTableManager? get courseId {
    final $_column = $_itemColumn<int>('course_id');
    if ($_column == null) return null;
    final manager = $$CoursesTableTableManager(
      $_db,
      $_db.courses,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_courseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$MessageDocumentsTableFilterComposer
    extends Composer<_$AppDatabase, $MessageDocumentsTable> {
  $$MessageDocumentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  $$MessagesTableFilterComposer get messageId {
    final $$MessagesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.messageId,
      referencedTable: $db.messages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MessagesTableFilterComposer(
            $db: $db,
            $table: $db.messages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CoursesTableFilterComposer get courseId {
    final $$CoursesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.courseId,
      referencedTable: $db.courses,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoursesTableFilterComposer(
            $db: $db,
            $table: $db.courses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MessageDocumentsTableOrderingComposer
    extends Composer<_$AppDatabase, $MessageDocumentsTable> {
  $$MessageDocumentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  $$MessagesTableOrderingComposer get messageId {
    final $$MessagesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.messageId,
      referencedTable: $db.messages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MessagesTableOrderingComposer(
            $db: $db,
            $table: $db.messages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CoursesTableOrderingComposer get courseId {
    final $$CoursesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.courseId,
      referencedTable: $db.courses,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoursesTableOrderingComposer(
            $db: $db,
            $table: $db.courses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MessageDocumentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MessageDocumentsTable> {
  $$MessageDocumentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  $$MessagesTableAnnotationComposer get messageId {
    final $$MessagesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.messageId,
      referencedTable: $db.messages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MessagesTableAnnotationComposer(
            $db: $db,
            $table: $db.messages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CoursesTableAnnotationComposer get courseId {
    final $$CoursesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.courseId,
      referencedTable: $db.courses,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CoursesTableAnnotationComposer(
            $db: $db,
            $table: $db.courses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MessageDocumentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MessageDocumentsTable,
          MessageDocumentRow,
          $$MessageDocumentsTableFilterComposer,
          $$MessageDocumentsTableOrderingComposer,
          $$MessageDocumentsTableAnnotationComposer,
          $$MessageDocumentsTableCreateCompanionBuilder,
          $$MessageDocumentsTableUpdateCompanionBuilder,
          (MessageDocumentRow, $$MessageDocumentsTableReferences),
          MessageDocumentRow,
          PrefetchHooks Function({bool messageId, bool courseId})
        > {
  $$MessageDocumentsTableTableManager(
    _$AppDatabase db,
    $MessageDocumentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MessageDocumentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MessageDocumentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MessageDocumentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> messageId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int?> courseId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MessageDocumentsCompanion(
                messageId: messageId,
                position: position,
                courseId: courseId,
                title: title,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String messageId,
                required int position,
                Value<int?> courseId = const Value.absent(),
                required String title,
                Value<int> rowid = const Value.absent(),
              }) => MessageDocumentsCompanion.insert(
                messageId: messageId,
                position: position,
                courseId: courseId,
                title: title,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MessageDocumentsTable, MessageDocumentRow>(
                    table,
                  ),
                  $$MessageDocumentsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({messageId = false, courseId = false}) {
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
                    if (messageId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.messageId,
                        referencedTable: $$MessageDocumentsTableReferences
                            ._messageIdTable(db),
                        referencedColumn: $$MessageDocumentsTableReferences
                            ._messageIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (courseId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.courseId,
                        referencedTable: $$MessageDocumentsTableReferences
                            ._courseIdTable(db),
                        referencedColumn: $$MessageDocumentsTableReferences
                            ._courseIdTable(db)
                            .id,
                      ) as T;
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

typedef $$MessageDocumentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MessageDocumentsTable,
      MessageDocumentRow,
      $$MessageDocumentsTableFilterComposer,
      $$MessageDocumentsTableOrderingComposer,
      $$MessageDocumentsTableAnnotationComposer,
      $$MessageDocumentsTableCreateCompanionBuilder,
      $$MessageDocumentsTableUpdateCompanionBuilder,
      (MessageDocumentRow, $$MessageDocumentsTableReferences),
      MessageDocumentRow,
      PrefetchHooks Function({bool messageId, bool courseId})
    >;
typedef $$ChatHistoryTableCreateCompanionBuilder =
    ChatHistoryCompanion Function({
      Value<int> id,
      required String conversationId,
      Value<String?> messageId,
      required AiProvider provider,
      required String model,
      required String content,
    });
typedef $$ChatHistoryTableUpdateCompanionBuilder =
    ChatHistoryCompanion Function({
      Value<int> id,
      Value<String> conversationId,
      Value<String?> messageId,
      Value<AiProvider> provider,
      Value<String> model,
      Value<String> content,
    });

final class $$ChatHistoryTableReferences
    extends BaseReferences<_$AppDatabase, $ChatHistoryTable, ChatHistoryRow> {
  $$ChatHistoryTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ConversationsTable _conversationIdTable(_$AppDatabase db) => db
      .conversations
      .createAlias('chat_history__conversation_id__conversations__id');

  $$ConversationsTableProcessedTableManager get conversationId {
    final $_column = $_itemColumn<String>('conversation_id')!;

    final manager = $$ConversationsTableTableManager(
      $_db,
      $_db.conversations,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_conversationIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $MessagesTable _messageIdTable(_$AppDatabase db) =>
      db.messages.createAlias('chat_history__message_id__messages__id');

  $$MessagesTableProcessedTableManager? get messageId {
    final $_column = $_itemColumn<String>('message_id');
    if ($_column == null) return null;
    final manager = $$MessagesTableTableManager(
      $_db,
      $_db.messages,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_messageIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ChatHistoryTableFilterComposer
    extends Composer<_$AppDatabase, $ChatHistoryTable> {
  $$ChatHistoryTableFilterComposer({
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

  ColumnWithTypeConverterFilters<AiProvider, AiProvider, String> get provider =>
      $composableBuilder(
        column: $table.provider,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  $$ConversationsTableFilterComposer get conversationId {
    final $$ConversationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.conversationId,
      referencedTable: $db.conversations,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConversationsTableFilterComposer(
            $db: $db,
            $table: $db.conversations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$MessagesTableFilterComposer get messageId {
    final $$MessagesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.messageId,
      referencedTable: $db.messages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MessagesTableFilterComposer(
            $db: $db,
            $table: $db.messages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChatHistoryTableOrderingComposer
    extends Composer<_$AppDatabase, $ChatHistoryTable> {
  $$ChatHistoryTableOrderingComposer({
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

  ColumnOrderings<String> get provider => $composableBuilder(
    column: $table.provider,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  $$ConversationsTableOrderingComposer get conversationId {
    final $$ConversationsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.conversationId,
      referencedTable: $db.conversations,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConversationsTableOrderingComposer(
            $db: $db,
            $table: $db.conversations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$MessagesTableOrderingComposer get messageId {
    final $$MessagesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.messageId,
      referencedTable: $db.messages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MessagesTableOrderingComposer(
            $db: $db,
            $table: $db.messages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChatHistoryTableAnnotationComposer
    extends Composer<_$AppDatabase, $ChatHistoryTable> {
  $$ChatHistoryTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<AiProvider, String> get provider =>
      $composableBuilder(column: $table.provider, builder: (column) => column);

  GeneratedColumn<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  $$ConversationsTableAnnotationComposer get conversationId {
    final $$ConversationsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.conversationId,
      referencedTable: $db.conversations,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConversationsTableAnnotationComposer(
            $db: $db,
            $table: $db.conversations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$MessagesTableAnnotationComposer get messageId {
    final $$MessagesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.messageId,
      referencedTable: $db.messages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MessagesTableAnnotationComposer(
            $db: $db,
            $table: $db.messages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChatHistoryTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ChatHistoryTable,
          ChatHistoryRow,
          $$ChatHistoryTableFilterComposer,
          $$ChatHistoryTableOrderingComposer,
          $$ChatHistoryTableAnnotationComposer,
          $$ChatHistoryTableCreateCompanionBuilder,
          $$ChatHistoryTableUpdateCompanionBuilder,
          (ChatHistoryRow, $$ChatHistoryTableReferences),
          ChatHistoryRow,
          PrefetchHooks Function({bool conversationId, bool messageId})
        > {
  $$ChatHistoryTableTableManager(_$AppDatabase db, $ChatHistoryTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChatHistoryTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChatHistoryTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChatHistoryTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> conversationId = const Value.absent(),
                Value<String?> messageId = const Value.absent(),
                Value<AiProvider> provider = const Value.absent(),
                Value<String> model = const Value.absent(),
                Value<String> content = const Value.absent(),
              }) => ChatHistoryCompanion(
                id: id,
                conversationId: conversationId,
                messageId: messageId,
                provider: provider,
                model: model,
                content: content,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String conversationId,
                Value<String?> messageId = const Value.absent(),
                required AiProvider provider,
                required String model,
                required String content,
              }) => ChatHistoryCompanion.insert(
                id: id,
                conversationId: conversationId,
                messageId: messageId,
                provider: provider,
                model: model,
                content: content,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChatHistoryTable, ChatHistoryRow>(table),
                  $$ChatHistoryTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({conversationId = false, messageId = false}) {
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
                    if (conversationId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.conversationId,
                        referencedTable: $$ChatHistoryTableReferences
                            ._conversationIdTable(db),
                        referencedColumn: $$ChatHistoryTableReferences
                            ._conversationIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (messageId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.messageId,
                        referencedTable: $$ChatHistoryTableReferences
                            ._messageIdTable(db),
                        referencedColumn: $$ChatHistoryTableReferences
                            ._messageIdTable(db)
                            .id,
                      ) as T;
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

typedef $$ChatHistoryTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ChatHistoryTable,
      ChatHistoryRow,
      $$ChatHistoryTableFilterComposer,
      $$ChatHistoryTableOrderingComposer,
      $$ChatHistoryTableAnnotationComposer,
      $$ChatHistoryTableCreateCompanionBuilder,
      $$ChatHistoryTableUpdateCompanionBuilder,
      (ChatHistoryRow, $$ChatHistoryTableReferences),
      ChatHistoryRow,
      PrefetchHooks Function({bool conversationId, bool messageId})
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$SubjectsTableTableManager get subjects =>
      $$SubjectsTableTableManager(_db, _db.subjects);
  $$CoursesTableTableManager get courses =>
      $$CoursesTableTableManager(_db, _db.courses);
  $$CardsTableTableManager get cards =>
      $$CardsTableTableManager(_db, _db.cards);
  $$ReviewsTableTableManager get reviews =>
      $$ReviewsTableTableManager(_db, _db.reviews);
  $$CardIntroductionsTableTableManager get cardIntroductions =>
      $$CardIntroductionsTableTableManager(_db, _db.cardIntroductions);
  $$GenerationsTableTableManager get generations =>
      $$GenerationsTableTableManager(_db, _db.generations);
  $$AiExpensesTableTableManager get aiExpenses =>
      $$AiExpensesTableTableManager(_db, _db.aiExpenses);
  $$SettingsTableTableManager get settings =>
      $$SettingsTableTableManager(_db, _db.settings);
  $$ConversationsTableTableManager get conversations =>
      $$ConversationsTableTableManager(_db, _db.conversations);
  $$MessagesTableTableManager get messages =>
      $$MessagesTableTableManager(_db, _db.messages);
  $$MessageDocumentsTableTableManager get messageDocuments =>
      $$MessageDocumentsTableTableManager(_db, _db.messageDocuments);
  $$ChatHistoryTableTableManager get chatHistory =>
      $$ChatHistoryTableTableManager(_db, _db.chatHistory);
}
