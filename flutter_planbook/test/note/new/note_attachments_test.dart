import 'dart:io';
import 'dart:ui' as ui;

import 'package:database_planbook_api/database_planbook_api.dart';
import 'package:drift/native.dart';
// 用应用已有的缓存实例接口注入测试替身，避免调用平台插件。
// ignore: depend_on_referenced_packages
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_planbook/note/new/cubit/note_draft_storage.dart';
import 'package:flutter_planbook/note/new/cubit/note_new_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:mocktail/mocktail.dart';
import 'package:planbook_repository/planbook_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _account = 'test-account';

class _Supabase extends Mock implements SupabaseClient {}

class _Auth extends Mock implements GoTrueClient {}

class _Storage extends Mock implements SupabaseStorageClient {}

class _Bucket extends Mock implements StorageFileApi {}

class _Cache extends Mock implements CacheManager {}

class _NotesRepository extends NotesRepository {
  _NotesRepository({
    required super.sp,
    required super.db,
    required super.tagApi,
    required super.outboxApi,
  });

  @override
  String get userId => _account;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('迁移已有草稿和旧选图文件，清除缓存后依然能读取', () async {
    final root = Directory.systemTemp.createTempSync('note_draft_migration_');
    addTearDown(() => root.deleteSync(recursive: true));
    final cache = Directory('${root.path}/cache')..createSync();
    final support = Directory('${root.path}/support');
    final legacy = await HydratedStorage.build(
      storageDirectory: HydratedStorageDirectory(cache.path),
    );
    final image = await File('${cache.path}/picker.jpg')
        .writeAsBytes([1, 2, 3]);
    const remote = 'https://example.com/already-saved.jpg';
    await legacy.write(NoteDraftStorage.key, {
      'account': _account,
      'title': '旧草稿',
      'content': '旧草稿正文',
      'images': [image.path, remote],
      'tags': <Object?>[],
    });
    await legacy.write('TaskNewCubit', {'title': '任务草稿'});

    final drafts = await NoteDraftStorage.open(
      supportDirectory: support,
      legacyStorage: legacy,
    );
    expect(legacy.read(NoteDraftStorage.key), isNull);
    expect(legacy.read('TaskNewCubit'), {'title': '任务草稿'});
    await drafts.close();
    await legacy.close();
    await cache.delete(recursive: true);

    final reopenedCache = await HydratedStorage.build(
      storageDirectory: HydratedStorageDirectory(cache.path),
    );
    addTearDown(reopenedCache.close);
    final reopenedDrafts = await NoteDraftStorage.open(
      supportDirectory: support,
      legacyStorage: reopenedCache,
    );
    addTearDown(reopenedDrafts.close);
    final draft =
        reopenedDrafts.read(NoteDraftStorage.keyFor(_account))! as Map;
    final images = List<String>.from(draft['images'] as List);
    expect(draft['account'], _account);
    expect(draft['title'], '旧草稿');
    expect(draft['content'], '旧草稿正文');
    expect(images[1], remote);
    expect(await File(images.first).readAsBytes(), [1, 2, 3]);
  });

  test('迁移两个旧存储中的草稿时保留账号和各自的图片', () async {
    const otherAccount = 'other-account';
    final root = await Directory.systemTemp.createTemp('note_draft_accounts_');
    addTearDown(() => root.delete(recursive: true));
    final support = Directory('${root.path}/support');
    final previous = await HydratedStorage.build(
      storageDirectory: HydratedStorageDirectory('${support.path}/note_drafts'),
    );
    final legacy = await HydratedStorage.build(
      storageDirectory: HydratedStorageDirectory('${root.path}/cache'),
    );
    addTearDown(legacy.close);
    final firstImage = await File('${root.path}/first.jpg').writeAsBytes([1]);
    final secondImage = await File('${root.path}/second.jpg').writeAsBytes([2]);
    await previous.write(NoteDraftStorage.key, {
      'account': _account,
      'content': '持久目录里的草稿',
      'images': [firstImage.path],
    });
    await previous.close();
    await legacy.write(NoteDraftStorage.key, {
      'content': '尚未记录账号的草稿',
      'images': [secondImage.path],
    });

    final drafts = await NoteDraftStorage.open(
      supportDirectory: support,
      legacyStorage: legacy,
      currentAccount: otherAccount,
    );
    addTearDown(drafts.close);
    expect(drafts.read(NoteDraftStorage.key), isNull);
    expect(legacy.read(NoteDraftStorage.key), isNull);
    final first = drafts.read(NoteDraftStorage.keyFor(_account))! as Map;
    final second = drafts.read(NoteDraftStorage.keyFor(otherAccount))! as Map;
    expect(first['account'], _account);
    expect(second['account'], otherAccount);
    expect(first['content'], '持久目录里的草稿');
    expect(second['content'], '尚未记录账号的草稿');
    final firstCopy = File((first['images'] as List).single as String);
    final secondCopy = File((second['images'] as List).single as String);
    expect(await firstCopy.readAsBytes(), [1]);
    expect(await secondCopy.readAsBytes(), [2]);

    await drafts.removeMigratedImages(_account);
    expect(firstCopy.existsSync(), isFalse);
    expect(await secondCopy.readAsBytes(), [2]);
  });

  test('本地数据库从 v3 升级时保留已有的图片链接', () async {
    final directory = Directory.systemTemp.createTempSync('note_migration_');
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File('${directory.path}/notes.sqlite');
    final old = AppDatabase.forTesting(NativeDatabase(file));
    final original = Note(
      id: 'old-note',
      userId: _account,
      title: '已有日记',
      images: ['https://example.com/legacy.jpg'],
      createdAt: Jiffy.now(),
    );
    await old.into(old.notes).insert(original);
    await old.customStatement('DROP TABLE note_attachments');
    await old.customStatement('DROP INDEX sync_outbox_record_table_idx');
    await old.customStatement('PRAGMA user_version = 3');
    await old.close();

    final upgraded = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(upgraded.close);
    expect(
      (await upgraded.select(upgraded.notes).getSingle()).images,
      original.images,
    );
    expect(await upgraded.select(upgraded.noteAttachments).get(), isEmpty);

    final remoteUrl = NoteAttachmentReference.urlFor(
      _account,
      '00000000-0000-0000-0000-000000000002.jpg',
    );
    final syncedNote = original.copyWith(
      images: [...original.images, remoteUrl],
    );
    final outbox = OutboxApi(db: upgraded);
    final notes = DatabaseNoteApi(
      db: upgraded,
      tagApi: DatabaseTagApi(db: upgraded, outboxApi: outbox),
      outboxApi: outbox,
    );
    await upgraded.transaction(() async {
      await upgraded.into(upgraded.notes).insertOnConflictUpdate(syncedNote);
      await notes.saveAttachmentOrder(syncedNote, fromSync: true);
    });
    final attachment = await upgraded
        .select(upgraded.noteAttachments)
        .getSingle();
    expect(attachment.url, remoteUrl);
    expect(attachment.position, 1);
    expect(attachment.uploaded, isTrue);
  });

  test('清除缓存和切换账号后恢复带图草稿，离线保存并重试上传', () async {
    const otherAccount = 'other-account';
    final directory = Directory.systemTemp.createTempSync('note_attachments_');
    addTearDown(() => directory.deleteSync(recursive: true));
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final cacheDirectory = Directory('${directory.path}/cache');
    final supportDirectory = Directory('${directory.path}/support');
    final temporaryStorage = await HydratedStorage.build(
      storageDirectory: HydratedStorageDirectory(cacheDirectory.path),
    );
    final draftStorage = await NoteDraftStorage.open(
      supportDirectory: supportDirectory,
      legacyStorage: temporaryStorage,
    );
    SharedPreferences.setMockInitialValues({});
    final outbox = OutboxApi(db: db);
    final notes = _NotesRepository(
      sp: await SharedPreferences.getInstance(),
      db: db,
      tagApi: DatabaseTagApi(db: db, outboxApi: outbox),
      outboxApi: outbox,
    );
    final auth = _Auth();
    final client = _Supabase();
    when(() => client.auth).thenReturn(auth);
    void signInAs(String id) {
      when(() => auth.currentUser).thenReturn(
        User(
          id: id,
          appMetadata: const {},
          userMetadata: const {},
          aud: 'authenticated',
          createdAt: '',
        ),
      );
    }

    signInAs(_account);
    final cache = _Cache();
    when(() => cache.getFileFromCache(any())).thenAnswer((_) async => null);
    final assets = AssetsRepository(
      supabase: client,
      db: db,
      cacheManager: cache,
      noteAttachmentDirectory: () async => directory,
    );
    final source = await createTestImage(width: 2000, height: 1000);
    final png = await source.toByteData(format: ui.ImageByteFormat.png);
    source.dispose();
    final photo = await File('${directory.path}/photo.png').writeAsBytes(
      png!.buffer.asUint8List(),
    );
    final editor = NoteNewCubit(
      notesRepository: notes,
      assetsRepository: assets,
      draftStorage: draftStorage,
    );

    await editor.addImages([photo.path]);
    final url = editor.state.images.single;
    editor
      ..onTitleChanged('离线日记草稿')
      ..onContentChanged('清缓存后保留的正文');
    await photo.delete();
    await editor.close();
    await draftStorage.close();
    await temporaryStorage.close();
    await cacheDirectory.delete(recursive: true);

    final emptyCache = await HydratedStorage.build(
      storageDirectory: HydratedStorageDirectory(cacheDirectory.path),
    );
    addTearDown(emptyCache.close);
    final restoredStorage = await NoteDraftStorage.open(
      supportDirectory: supportDirectory,
      legacyStorage: emptyCache,
    );
    addTearDown(restoredStorage.close);
    NoteNewCubit openEditor() => NoteNewCubit(
      notesRepository: notes,
      assetsRepository: assets,
      draftStorage: restoredStorage,
    );

    signInAs(otherAccount);
    final otherEditor = openEditor();
    expect(otherEditor.state.title, isEmpty);
    expect(otherEditor.state.content, isEmpty);
    expect(otherEditor.state.images, isEmpty);
    otherEditor.onContentChanged('另一个账号的草稿');
    await otherEditor.close();

    signInAs(_account);
    final cubit = openEditor();
    addTearDown(cubit.close);
    expect(cubit.state.title, '离线日记草稿');
    expect(cubit.state.content, '清缓存后保留的正文');
    expect(cubit.state.images, [url]);
    expect((await assets.downloadImage(url))?.take(2), [0xff, 0xd8]);
    await cubit.onSave();
    expect(restoredStorage.read(NoteDraftStorage.keyFor(_account)), isNull);
    verifyNever(() => client.storage);

    final note = await db.select(db.notes).getSingle();
    final attachment = await db.select(db.noteAttachments).getSingle();
    expect(note.images, [url]);
    expect(attachment.noteId, note.id);
    expect(attachment.position, 0);
    expect((attachment.width, attachment.height), (1600, 800));
    expect(attachment.uploaded, isFalse);

    final bucket = _Bucket();
    final storage = _Storage();
    when(() => client.storage).thenReturn(storage);
    when(() => storage.from(ResBucket.noteImages.name)).thenReturn(bucket);
    final remoteKeys = <String>[];
    registerFallbackValue(File('unused'));
    registerFallbackValue(const FileOptions());
    when(
      () => bucket.upload(any(), any(), fileOptions: any(named: 'fileOptions')),
    ).thenAnswer((invocation) async {
      final key = invocation.positionalArguments.first as String;
      remoteKeys.add(key);
      if (remoteKeys.length == 1) throw const StorageException('offline');
      return key;
    });

    await expectLater(
      assets.uploadPendingNoteImages(_account, note.images),
      throwsA(isA<StorageException>()),
    );
    expect((await db.select(db.noteAttachments).getSingle()).uploaded, isFalse);
    await assets.uploadPendingNoteImages(_account, note.images);
    await assets.uploadPendingNoteImages(_account, note.images);
    expect(
      remoteKeys,
      List.filled(2, assets.getFileName(ResBucket.noteImages, url)),
    );
    expect((await db.select(db.noteAttachments).getSingle()).uploaded, isTrue);

    final remote = NoteAttachmentReference.urlFor(
      _account,
      '00000000-0000-0000-0000-000000000001.jpg',
    );
    final bytes = (await assets.downloadImage(url))!;
    final key = assets.getFileName(ResBucket.noteImages, remote);
    when(() => bucket.download(key)).thenAnswer((_) async => bytes);
    expect(await assets.downloadImage(remote), bytes);
    expect(await assets.downloadImage(remote), bytes);
    verify(() => bucket.download(key)).called(1);

    signInAs(otherAccount);
    final reopenedOther = openEditor();
    addTearDown(reopenedOther.close);
    expect(reopenedOther.state.content, '另一个账号的草稿');
  });

  test('编辑或删除优先同步最新快照，既有链接和账号隔离仍有效', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final outbox = OutboxApi(db: db);
    final api = DatabaseNoteApi(
      db: db,
      tagApi: DatabaseTagApi(db: db, outboxApi: outbox),
      outboxApi: outbox,
    );
    const legacy =
        'https://supa.res.bapaws.top/planbook-note-images/test-account/old.jpg';
    final original = Note(
      id: 'diary',
      userId: _account,
      title: '离线创建',
      images: [legacy],
      createdAt: Jiffy.now(),
    );
    await api.create(note: original);
    final first = (await outbox.getPending(noteAccount: _account)).single;
    await outbox.markFailed(
      outboxId: first.id,
      error: 'offline',
      retryCount: 5,
    );
    await api.update(note: original.copyWith(title: '再次编辑'));
    final latest = (await outbox.getPending(noteAccount: _account)).single;
    expect(latest.operation, 'update');
    expect(await outbox.isCurrentNoteChange(first.id), isFalse);
    expect(await outbox.getPending(noteAccount: 'different-account'), isEmpty);
    expect((await api.getNoteEntityById(original.id))!.images, [legacy]);

    await api.deleteNoteById(original.id);
    final deleted = (await outbox.getPending(noteAccount: _account)).single;
    expect(deleted.operation, 'delete');
    expect(await outbox.isCurrentNoteChange(latest.id), isFalse);
    await outbox.markNoteSynced(deleted);
    expect(await outbox.hasPending(original.id), isFalse);
  });
}
