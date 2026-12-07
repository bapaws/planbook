import 'dart:collection';
import 'dart:convert';

import 'package:database_planbook_api/sync/outbox_api.dart';
import 'package:database_planbook_api/tag/database_tag_api.dart';
import 'package:drift/drift.dart';
import 'package:jiffy/jiffy.dart';
import 'package:planbook_api/planbook_api.dart';
import 'package:uuid/uuid.dart';

class DatabaseNoteApi {
  DatabaseNoteApi({
    required this.db,
    required this.tagApi,
    required OutboxApi outboxApi,
  }) : _outboxApi = outboxApi;

  final AppDatabase db;
  final DatabaseTagApi tagApi;
  final OutboxApi _outboxApi;

  Future<bool> hasPendingChanges(String noteId) =>
      _outboxApi.hasPending(noteId);

  Future<int> getTotalCount({required String? userId}) async {
    final query = db.selectOnly(db.notes, distinct: true)
      ..addColumns([db.notes.id.count()])
      ..where(
        db.notes.deletedAt.isNull() &
            (userId == null
                ? db.notes.userId.isNull()
                : db.notes.userId.equals(userId)),
      );
    final result = await query.getSingleOrNull();
    return result?.read(db.notes.id.count()) ?? 0;
  }

  List<NoteTag> generateNoteTags({
    required String noteId,
    String? userId,
    List<TagEntity>? tags,
  }) {
    if (tags == null || tags.isEmpty) return [];

    final noteTags = <NoteTag>[];
    const uuid = Uuid();
    final now = Jiffy.now();
    for (final tag in tags) {
      noteTags.add(
        NoteTag(
          id: uuid.v4(),
          noteId: noteId,
          tagId: tag.id,
          userId: userId,
          createdAt: now,
        ),
      );
      var parent = tag.parent;
      while (parent != null) {
        noteTags.add(
          NoteTag(
            id: uuid.v4(),
            linkedTagId: tag.id,
            noteId: noteId,
            tagId: parent.id,
            userId: userId,
            createdAt: now,
          ),
        );
        parent = parent.parent;
      }
    }
    return noteTags;
  }

  Future<void> create({
    required Note note,
    List<NoteTag> noteTags = const [],
  }) async {
    await db.transaction(() async {
      await db.into(db.notes).insert(note);
      await saveAttachmentOrder(note);
      for (final noteTag in noteTags) {
        await db.into(db.noteTags).insert(noteTag);
      }
      await _outboxApi.enqueue(
        tableName: 'notes',
        recordId: note.id,
        operation: 'insert',
        payload: jsonEncode(note.toJson()),
      );
      await _outboxApi.enqueue(
        tableName: 'note_tags',
        recordId: note.id,
        operation: 'replace_associations',
        payload: jsonEncode({
          'parent_id': note.id,
          'associations': noteTags.map((e) => e.toJson()).toList(),
        }),
      );
    });
  }

  Future<void> update({
    required Note note,
    List<NoteTag> noteTags = const [],
  }) async {
    await db.transaction(() async {
      await (db.update(
        db.notes,
      )..where((n) => n.id.equals(note.id))).write(note.toCompanion(false));
      await saveAttachmentOrder(note);

      await (db.delete(
        db.noteTags,
      )..where((nt) => nt.noteId.equals(note.id))).go();
      for (final noteTag in noteTags) {
        await db.into(db.noteTags).insert(noteTag.toCompanion(false));
      }
      await _outboxApi.enqueue(
        tableName: 'notes',
        recordId: note.id,
        operation: 'update',
        payload: jsonEncode(note.toJson()),
      );
      await _outboxApi.enqueue(
        tableName: 'note_tags',
        recordId: note.id,
        operation: 'replace_associations',
        payload: jsonEncode({
          'parent_id': note.id,
          'associations': noteTags.map((e) => e.toJson()).toList(),
        }),
      );
    });
  }

  /// 在日记写事务内更新图片顺序。同步来的新格式链接也建立本地附件记录。
  Future<void> saveAttachmentOrder(Note note, {bool fromSync = false}) async {
    final account = note.userId;
    if (account == null) return;
    final images = note.deletedAt == null ? note.images : const <String>[];
    final attachments = db.noteAttachments;
    await (db.update(attachments)..where(
          (a) =>
              a.noteId.equals(note.id) &
              a.position.isNotNull() &
              a.url.isNotIn(images),
        ))
        .write(const NoteAttachmentsCompanion(position: Value(null)));
    for (final (position, url) in images.indexed) {
      if (NoteAttachmentReference.fileNameFor(url, account) == null) continue;
      if (fromSync) {
        await db
            .into(attachments)
            .insert(
              NoteAttachmentsCompanion.insert(
                url: url,
                userId: account,
                noteId: Value(note.id),
                position: Value(position),
                uploaded: const Value(true),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
      await (db.update(attachments)..where(
            (a) =>
                a.url.equals(url) &
                a.userId.equals(account) &
                (a.noteId.isNull() | a.noteId.equals(note.id)),
          ))
          .write(
            NoteAttachmentsCompanion(
              noteId: Value(note.id),
              position: Value(position),
            ),
          );
    }
  }

  /// 周期笔记的读改写共用短事务，避免并发创建和使用过期页面快照。
  Future<Note> mutatePeriodNote({
    required String? userId,
    required NoteType type,
    required Jiffy rangeStart,
    required Jiffy rangeEnd,
    required Jiffy focusAt,
    required String title,
    required String Function(String? content) content,
    required void Function() validateAccount,
    bool preserveExistingTitle = false,
  }) => db.transaction(() async {
    validateAccount();
    final current =
        await (db.select(db.notes)
              ..where(
                (n) =>
                    n.type.equals(type.name) &
                    n.deletedAt.isNull() &
                    n.focusAt.isBiggerOrEqualValue(rangeStart.dateTime) &
                    n.focusAt.isSmallerOrEqualValue(rangeEnd.dateTime) &
                    (userId == null
                        ? n.userId.isNull()
                        : n.userId.equals(userId)),
              )
              ..orderBy(_periodNoteOrder(focusAt))
              ..limit(1))
            .getSingleOrNull();
    validateAccount();
    final now = Jiffy.now();
    final nextContent = content(current?.content);
    if (current == null) {
      final note = Note(
        id: const Uuid().v4(),
        userId: userId,
        title: title,
        content: nextContent,
        images: const [],
        type: type,
        focusAt: focusAt,
        createdAt: now,
      );
      await create(note: note);
      validateAccount();
      return note;
    }
    // 拖入只追加内容；标题以事务内最新值为准，编辑器显式保存仍可更新标题。
    final note = current.copyWith(
      title: preserveExistingTitle ? current.title : title,
      content: Value(nextContent),
      updatedAt: Value(now),
    );
    // 保留原有标签、图片和任务关联，不删除或重建关联行。
    await (db.update(
      db.notes,
    )..where((n) => n.id.equals(note.id))).write(note.toCompanion(false));
    await _outboxApi.enqueue(
      tableName: 'notes',
      recordId: note.id,
      operation: 'update',
      payload: jsonEncode(note.toJson()),
    );
    validateAccount();
    return note;
  });

  Future<NoteEntity?> getNoteEntityById(String noteId) async {
    final rows =
        await (db.select(db.notes).join([
              leftOuterJoin(
                db.tasks,
                db.tasks.id.equalsExp(db.notes.taskId) &
                    db.tasks.deletedAt.isNull(),
              ),
              leftOuterJoin(
                db.noteTags,
                db.noteTags.noteId.equalsExp(db.notes.id) &
                    db.noteTags.linkedTagId.isNull() &
                    db.noteTags.deletedAt.isNull(),
              ),
            ])..where(
              db.notes.id.equals(noteId) & db.notes.deletedAt.isNull(),
            ))
            .get();
    final entities = await buildNoteEntities(rows);
    return entities.firstOrNull;
  }

  Stream<List<NoteEntity>> getNoteEntitiesByTaskId(String taskId) {
    return (db.select(db.notes).join([
            leftOuterJoin(
              db.tasks,
              db.tasks.id.equalsExp(db.notes.taskId) &
                  db.tasks.deletedAt.isNull(),
            ),
            leftOuterJoin(
              db.noteTags,
              db.noteTags.noteId.equalsExp(db.notes.id) &
                  db.noteTags.linkedTagId.isNull() &
                  db.noteTags.deletedAt.isNull(),
            ),
          ])
          ..where(
            db.notes.taskId.equals(taskId) & db.notes.deletedAt.isNull(),
          )
          ..orderBy([OrderingTerm.desc(db.notes.createdAt.datetime)]))
        .watch()
        .asyncMap(buildNoteEntities);
  }

  Stream<List<NoteEntity>> getNoteEntitiesByTagId(String tagId) {
    // 子查询：找出所有与该 tagId 关联的 noteId（包括直接关联和通过父级关联的）
    final noteIdsSubquery = db.selectOnly(db.noteTags)
      ..addColumns([db.noteTags.noteId])
      ..where(
        (db.noteTags.tagId.equals(tagId) |
                db.noteTags.linkedTagId.equals(tagId)) &
            db.noteTags.deletedAt.isNull(),
      );

    return (db.select(db.notes).join([
            leftOuterJoin(
              db.tasks,
              db.tasks.id.equalsExp(db.notes.taskId) &
                  db.tasks.deletedAt.isNull(),
            ),
            leftOuterJoin(
              db.noteTags,
              // 只获取直接关联的 tag（linkedTagId.isNull()），这样可以获取笔记的所有直接 tag
              db.noteTags.noteId.equalsExp(db.notes.id) &
                  db.noteTags.linkedTagId.isNull() &
                  db.noteTags.deletedAt.isNull(),
            ),
          ])
          // 使用子查询过滤符合条件的笔记
          ..where(
            db.notes.id.isInQuery(noteIdsSubquery) &
                db.notes.deletedAt.isNull(),
          )
          ..orderBy([OrderingTerm.desc(db.notes.createdAt.datetime)]))
        .watch()
        .asyncMap(buildNoteEntities);
  }

  Future<List<NoteEntity>> buildNoteEntities(List<TypedResult> rows) async {
    final notesMap = <String, Note>{};
    final tagsByNoteId = <String, List<TagEntity>>{};
    final taskMap = <String, Task>{};
    for (final row in rows) {
      final note = row.readTable(db.notes);
      notesMap[note.id] = note;

      // 获取 Tag
      final noteTag = row.readTableOrNull(db.noteTags);
      if (noteTag != null) {
        final tag = await tagApi.getTagEntityById(noteTag.tagId);
        if (tag != null) {
          tagsByNoteId.putIfAbsent(note.id, () => []).add(tag);
        }
      }

      final task = row.readTableOrNull(db.tasks);
      if (task != null) {
        taskMap[note.id] = task;
      }
    }
    return notesMap.values
        .map(
          (note) => NoteEntity(
            note: note,
            tags: tagsByNoteId[note.id] ?? [],
            task: taskMap[note.id],
          ),
        )
        .toList();
  }

  /// 日记本仅收录当前用户主动写下的日记，不包含任务记录和周期笔记。
  Stream<List<NoteEntity>> watchDiaryNotes({required String? userId}) {
    return (db.select(db.notes)
          ..where(
            (note) =>
                note.deletedAt.isNull() &
                note.taskId.isNull() &
                (note.type.isNull() | note.type.equals(NoteType.journal.name)) &
                (userId == null
                    ? note.userId.isNull()
                    : note.userId.equals(userId)),
          )
          ..orderBy([
            (note) => OrderingTerm.asc(note.createdAt.datetime),
            (note) => OrderingTerm.asc(note.id),
          ]))
        .watch()
        .map((notes) => notes.map((note) => NoteEntity(note: note)).toList());
  }

  Stream<List<NoteEntity>> getNoteEntitiesByDate(
    Jiffy date, {
    NoteListMode mode = NoteListMode.all,
    List<String>? tagIds,
    String? userId,
    OrderingMode orderingMode = OrderingMode.desc,
  }) {
    final startOfDay = date.startOf(Unit.day);
    final endOfDay = date.endOf(Unit.day);
    final startOfDayDateTime = startOfDay.dateTime;
    final endOfDayDateTime = endOfDay.dateTime;

    var exp =
        db.notes.deletedAt.isNull() &
        db.notes.createdAt.isBiggerOrEqualValue(
          startOfDayDateTime,
        ) &
        db.notes.createdAt.isSmallerOrEqualValue(
          endOfDayDateTime,
        ) &
        (userId == null
            ? db.notes.userId.isNull()
            : db.notes.userId.equals(userId));
    if (tagIds != null && tagIds.isNotEmpty) {
      exp &= db.noteTags.tagId.isIn(tagIds);
    }

    switch (mode) {
      case NoteListMode.all:
        break;
      case NoteListMode.written:
        exp &= db.tasks.id.isNull();
      case NoteListMode.task:
        exp &= db.tasks.id.isNotNull();
      case NoteListMode.journal:
        exp &=
            db.notes.type.isNull() |
            db.notes.type.equals(NoteType.journal.name);
    }

    return (db.select(db.notes).join(
            [
              leftOuterJoin(
                db.tasks,
                db.tasks.id.equalsExp(db.notes.taskId) &
                    db.tasks.deletedAt.isNull(),
              ),
              leftOuterJoin(
                db.noteTags,
                db.noteTags.noteId.equalsExp(db.notes.id) &
                    db.noteTags.linkedTagId.isNull() &
                    db.noteTags.deletedAt.isNull(),
              ),
            ],
          )
          ..where(exp)
          ..orderBy([
            OrderingTerm(
              expression: db.notes.createdAt.datetime,
              mode: orderingMode,
            ),
          ]))
        .watch()
        .asyncMap(buildNoteEntities);
  }

  Stream<List<NoteImageEntity>> getNoteImageEntities(int year, String? userId) {
    return (db.select(
          db.notes,
        )..where(
          (n) =>
              n.deletedAt.isNull() &
              n.createdAt.year.equals(year) &
              (userId == null ? n.userId.isNull() : n.userId.equals(userId)),
        ))
        .watch()
        .asyncMap((notes) {
          final images = <NoteImageEntity>[];
          for (final note in notes) {
            for (final image in note.images) {
              images.add(
                NoteImageEntity(
                  id: image,
                  image: image,
                  createdAt: note.createdAt,
                ),
              );
            }
          }
          return images;
        });
  }

  Stream<List<NoteEntity>> getWrittenNoteEntities(
    Jiffy date, {
    List<String>? tagIds,
    String? userId,
  }) {
    final startOfDay = date.startOf(Unit.day);
    final endOfDay = date.endOf(Unit.day);
    final startOfDayDateTime = startOfDay.dateTime;
    final endOfDayDateTime = endOfDay.dateTime;

    var exp =
        db.notes.deletedAt.isNull() &
        db.notes.createdAt.isBiggerOrEqualValue(
          startOfDayDateTime,
        ) &
        db.notes.createdAt.isSmallerOrEqualValue(
          endOfDayDateTime,
        ) &
        (db.tasks.id.isNull() |
            db.tasks.deletedAt.isNotNull() |
            (db.notes.images.isNotNull() & db.notes.images.equals('[]').not()) |
            (db.notes.content.isNotNull() & db.notes.content.equals('').not()) &
                (userId == null
                    ? db.notes.userId.isNull()
                    : db.notes.userId.equals(userId)));
    if (tagIds != null && tagIds.isNotEmpty) {
      exp &= db.noteTags.tagId.isIn(tagIds);
    }
    return (db.select(db.notes).join([
            leftOuterJoin(
              db.tasks,
              db.tasks.id.equalsExp(db.notes.taskId) &
                  db.tasks.deletedAt.isNull(),
            ),
            leftOuterJoin(
              db.noteTags,
              db.noteTags.noteId.equalsExp(db.notes.id) &
                  db.noteTags.linkedTagId.isNull() &
                  db.noteTags.deletedAt.isNull(),
            ),
          ])
          ..where(exp)
          ..orderBy([OrderingTerm.asc(db.notes.createdAt.datetime)]))
        .watch()
        .asyncMap(buildNoteEntities);
  }

  /// 同一周期有多条笔记时，优先精确日期，再取最近更新的一条。
  List<OrderingTerm Function($NotesTable)> _periodNoteOrder(Jiffy focusAt) => [
    (n) => OrderingTerm(
      expression: n.focusAt.equals(focusAt.dateTime),
      mode: OrderingMode.desc,
    ),
    (n) => OrderingTerm.desc(n.updatedAt.datetime),
    (n) => OrderingTerm.desc(n.createdAt.datetime),
    (n) => OrderingTerm.asc(n.id),
  ];

  Stream<Note?> getNoteByFocusAt(
    Jiffy focusAt, {
    NoteType type = NoteType.dailyFocus,
    String? userId,
  }) {
    final unit = switch (type) {
      NoteType.dailyFocus => Unit.day,
      NoteType.dailySummary => Unit.day,
      NoteType.weeklyFocus => Unit.week,
      NoteType.weeklySummary => Unit.week,
      NoteType.monthlyFocus => Unit.month,
      NoteType.monthlySummary => Unit.month,
      NoteType.yearlyFocus => Unit.year,
      NoteType.yearlySummary => Unit.year,
      _ => throw UnimplementedError(),
    };
    final start = focusAt.startOf(unit);
    final end = focusAt.endOf(unit);
    return (db.select(db.notes)
          ..where(
            (n) =>
                n.focusAt.isBiggerOrEqualValue(start.dateTime) &
                n.focusAt.isSmallerOrEqualValue(end.dateTime) &
                n.type.equals(type.name) &
                n.deletedAt.isNull() &
                (userId == null ? n.userId.isNull() : n.userId.equals(userId)),
          )
          ..orderBy(_periodNoteOrder(focusAt))
          ..limit(1))
        .watchSingleOrNull();
  }

  Stream<List<Note>> getYearlyNotes(
    int year,
    List<NoteType> types, {
    String? userId,
  }) {
    return (db.select(db.notes)..where((n) {
          final startAt = Jiffy.parseFromList([year]);
          final endAt = Jiffy.parseFromList([year + 1]);
          return n.type.isIn(NoteType.focusTypes.map((e) => e.name)) &
              (userId == null ? n.userId.isNull() : n.userId.equals(userId)) &
              n.focusAt.isBiggerOrEqualValue(startAt.dateTime) &
              n.focusAt.isSmallerOrEqualValue(endAt.dateTime) &
              n.deletedAt.isNull();
        }))
        .watch();
  }

  Stream<List<NoteEntity>> getNoteEntitiesByDateRange(
    Jiffy from,
    Jiffy to, {
    NoteListMode mode = NoteListMode.all,
    List<String>? tagIds,
    String? userId,
    OrderingMode orderingMode = OrderingMode.desc,
  }) {
    final start = from.startOf(Unit.day).dateTime;
    final end = to.endOf(Unit.day).dateTime;

    var exp =
        db.notes.deletedAt.isNull() &
        db.notes.createdAt.isBiggerOrEqualValue(start) &
        db.notes.createdAt.isSmallerOrEqualValue(end) &
        (userId == null
            ? db.notes.userId.isNull()
            : db.notes.userId.equals(userId));

    if (tagIds != null && tagIds.isNotEmpty) {
      exp &= db.noteTags.tagId.isIn(tagIds);
    }

    switch (mode) {
      case NoteListMode.all:
        break;
      case NoteListMode.written:
        exp &= db.tasks.id.isNull();
      case NoteListMode.task:
        exp &= db.tasks.id.isNotNull();
      case NoteListMode.journal:
        exp &=
            db.notes.type.isNull() |
            db.notes.type.equals(NoteType.journal.name);
    }

    return (db.select(db.notes).join(
            [
              leftOuterJoin(
                db.tasks,
                db.tasks.id.equalsExp(db.notes.taskId) &
                    db.tasks.deletedAt.isNull(),
              ),
              leftOuterJoin(
                db.noteTags,
                db.noteTags.noteId.equalsExp(db.notes.id) &
                    db.noteTags.linkedTagId.isNull() &
                    db.noteTags.deletedAt.isNull(),
              ),
            ],
          )
          ..where(exp)
          ..orderBy([
            OrderingTerm(
              expression: db.notes.createdAt.datetime,
              mode: orderingMode,
            ),
          ]))
        .watch()
        .asyncMap(buildNoteEntities);
  }

  Stream<List<NoteImageEntity>> getNoteImageEntitiesByDateRange(
    Jiffy from,
    Jiffy to,
    String? userId,
  ) {
    final start = from.startOf(Unit.day).dateTime;
    final end = to.endOf(Unit.day).dateTime;

    return (db.select(db.notes)..where(
          (n) =>
              n.deletedAt.isNull() &
              n.createdAt.isBiggerOrEqualValue(start) &
              n.createdAt.isSmallerOrEqualValue(end) &
              (userId == null ? n.userId.isNull() : n.userId.equals(userId)),
        ))
        .watch()
        .asyncMap((notes) {
          final images = <NoteImageEntity>[];
          for (final note in notes) {
            for (final image in note.images) {
              images.add(
                NoteImageEntity(
                  id: image,
                  image: image,
                  createdAt: note.createdAt,
                ),
              );
            }
          }
          return images;
        });
  }

  Future<Jiffy?> getStartDate({String? userId}) async {
    final row =
        await (db.select(
                db.notes,
              )
              ..orderBy([(t) => OrderingTerm.asc(t.createdAt.datetime)])
              ..where(
                (t) => userId == null
                    ? t.userId.isNull()
                    : t.userId.equals(userId),
              )
              ..limit(1))
            .getSingleOrNull();
    return row?.createdAt;
  }

  Future<void> deleteNoteById(String noteId) async {
    final now = Jiffy.now();
    await db.transaction(() async {
      await (db.update(db.notes)..where(
            (n) => n.id.equals(noteId) & n.deletedAt.isNull(),
          ))
          .write(NotesCompanion(deletedAt: Value(now)));
      await (db.update(db.noteTags)..where(
            (nt) => nt.noteId.equals(noteId) & nt.deletedAt.isNull(),
          ))
          .write(NoteTagsCompanion(deletedAt: Value(now)));
      await (db.update(db.noteAttachments)..where(
            (a) => a.noteId.equals(noteId) & a.position.isNotNull(),
          ))
          .write(const NoteAttachmentsCompanion(position: Value(null)));
      // 删除会覆盖相同笔记此前的关联更新，避免重试恢复已删标签。
      await _outboxApi.discardNoteTagChanges(noteId);
      await _outboxApi.enqueue(
        tableName: 'notes',
        recordId: noteId,
        operation: 'delete',
        payload: jsonEncode({'id': noteId}),
      );
    });
  }

  /// 按关键词搜索笔记（标题 / 内容）
  Future<List<NoteEntity>> searchNoteEntities({
    required String query,
    required String? userId,
    int limit = 50,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    final pattern = '%${_escapeLikePattern(trimmed)}%';
    final userExp = userId == null
        ? db.notes.userId.isNull()
        : db.notes.userId.equals(userId);
    final matchExp =
        db.notes.title.like(pattern, escapeChar: r'\') |
        db.notes.content.like(pattern, escapeChar: r'\');

    final idQuery = db.selectOnly(db.notes)
      ..addColumns([
        db.notes.id,
        db.notes.updatedAt,
        db.notes.createdAt,
      ])
      ..where(db.notes.deletedAt.isNull() & userExp & matchExp)
      ..orderBy([
        OrderingTerm.desc(db.notes.updatedAt),
        OrderingTerm.desc(db.notes.createdAt),
      ])
      ..limit(limit);

    final ids = await idQuery.map((row) => row.read(db.notes.id)!).get();
    if (ids.isEmpty) return [];

    final results = <NoteEntity>[];
    for (final id in ids) {
      final entity = await getNoteEntityById(id);
      if (entity != null) results.add(entity);
    }
    return results;
  }
}

String _escapeLikePattern(String input) {
  return input
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');
}
