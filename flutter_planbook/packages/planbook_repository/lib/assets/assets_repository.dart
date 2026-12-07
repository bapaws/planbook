import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:collection/collection.dart';
import 'package:drift/drift.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:path/path.dart' as p;
import 'package:planbook_api/planbook_api.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

enum ResBucket {
  noteImages,
  userAvatars;

  String get name => switch (this) {
    ResBucket.noteImages => NoteAttachmentReference.bucket,
    ResBucket.userAvatars => 'user-avatars',
  };
}

/// {@template planbook_repository}
/// A repository that handles planbook related requests.
/// {@endtemplate}
class AssetsRepository {
  /// {@macro planbook_repository}
  AssetsRepository({
    required SupabaseClient? supabase,
    required AppDatabase db,
    CacheManager? cacheManager,
    Future<Directory> Function()? noteAttachmentDirectory,
  }) : _supabase = supabase,
       _cacheManager = cacheManager ?? DefaultCacheManager(),
       _noteAttachmentDirectory =
           noteAttachmentDirectory ??
           AssetsRepository._defaultAttachmentDirectory,
       _db = db;

  /// The supabase client for this instance
  ///
  /// Throws an error if [Supabase.initialize] was not called.
  final SupabaseClient? _supabase;

  /// The cache manager for this instance
  final CacheManager _cacheManager;

  final AppDatabase _db;
  final Future<Directory> Function() _noteAttachmentDirectory;
  late final Future<Directory> _attachmentDirectory =
      _noteAttachmentDirectory();

  static const String host = NoteAttachmentReference.host;
  static const folder = 'planbook';

  String? get userId => _supabase?.auth.currentUser?.id;

  static Future<Directory> _defaultAttachmentDirectory() async {
    final database = await AppDatabase.getDatabaseFile();
    return Directory(p.join(database.parent.path, 'note_attachments'));
  }

  /// 本地文件与云端对象共用 UUID。此处只落盘，发布和网络无关。
  Future<String> stageNoteImage({
    required String account,
    required Uint8List bytes,
    required int width,
    required int height,
  }) async {
    if (userId != account) throw StateError('日记附件账号已变化');
    final name = '${const Uuid().v4()}.jpg';
    final url = NoteAttachmentReference.urlFor(account, name);
    final file = (await _localNoteFile(url, account))!;
    try {
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes, flush: true);
      if (userId != account) throw StateError('日记附件账号已变化');
      await _db
          .into(_db.noteAttachments)
          .insert(
            NoteAttachmentsCompanion.insert(
              url: url,
              userId: account,
              width: Value(width),
              height: Value(height),
            ),
          );
    } on Object {
      await _deleteLocalFile(file);
      rethrow;
    }
    return url;
  }

  /// 只丢弃未关联到日记的草稿附件，防止编辑器关闭时删掉已保存的照片。
  Future<void> discardDraftNoteImage(String url, String account) async {
    final file = await _localNoteFile(url, account);
    if (file == null) return;
    final table = _db.noteAttachments;
    final deleted =
        await (_db.delete(table)..where(
              (a) =>
                  a.url.equals(url) &
                  a.userId.equals(account) &
                  a.noteId.isNull(),
            ))
            .go();
    if (deleted != 0) await _deleteLocalFile(file);
  }

  /// 同步笔记前补齐该版本引用的本地附件。稳定对象键支持重试。
  Future<void> uploadPendingNoteImages(
    String account,
    List<String> urls,
  ) async {
    if (urls.isEmpty) return;
    final table = _db.noteAttachments;
    final pending =
        await (_db.select(table)..where(
              (a) =>
                  a.userId.equals(account) &
                  a.url.isIn(urls) &
                  a.uploaded.not(),
            ))
            .get();
    for (final attachment in pending) {
      final file = (await _localNoteFile(attachment.url, account))!;
      final client = _supabase;
      if (client == null || userId != account) {
        throw StateError('日记附件账号已变化');
      }
      await client.storage
          .from(ResBucket.noteImages.name)
          .upload(
            getFileName(ResBucket.noteImages, attachment.url),
            file,
            fileOptions: const FileOptions(
              upsert: true,
              contentType: 'image/jpeg',
            ),
          )
          .timeout(const Duration(minutes: 2));
      await (_db.update(table)..where((a) => a.url.equals(attachment.url)))
          .write(const NoteAttachmentsCompanion(uploaded: Value(true)));
    }
  }

  Future<File?> _localNoteFile(String url, String? account) async {
    if (account == null) return null;
    final name = NoteAttachmentReference.fileNameFor(url, account);
    if (name == null) return null;
    final directory = await _attachmentDirectory;
    return File(p.join(directory.path, account, name));
  }

  Future<void> _deleteLocalFile(File file) async {
    try {
      await file.delete();
    } on PathNotFoundException {
      // 文件已经不存在，无需再次删除。
    } on FileSystemException catch (e) {
      log(e.toString());
    }
  }

  Future<Uint8List?> downloadImage(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    final bucketName = uri.pathSegments.firstOrNull;
    if (bucketName == null) return null;

    final bucket = ResBucket.values.firstWhereOrNull(
      (e) => e.name == bucketName,
    );
    if (bucket == null) return null;

    final account = userId;
    final local = bucket == ResBucket.noteImages
        ? await _localNoteFile(url, account)
        : null;
    if (local != null) {
      try {
        return await local.readAsBytes();
      } on PathNotFoundException {
        // 其它设备同步来的附件尚未下载。
      }
    }
    final fileInfo = await _cacheManager.getFileFromCache(url);
    if (fileInfo != null) {
      return fileInfo.file.readAsBytes();
    }
    try {
      final res = await _supabase?.storage
          .from(bucketName)
          .download(getFileName(bucket, url));
      if (res == null) return null;

      if (local != null && account == userId) {
        // 跨设备首次下载也落入附件目录。原子替换避免并发预览读到半张图。
        final temporary = File('${local.path}.${const Uuid().v4()}.tmp');
        try {
          await local.parent.create(recursive: true);
          await temporary.writeAsBytes(res, flush: true);
          await temporary.rename(local.path);
        } on FileSystemException catch (e) {
          await _deleteLocalFile(temporary);
          log(e.toString());
        }
      } else {
        await _cacheManager.putFile(url, res);
      }
      return res;
    } on StorageException catch (e) {
      log(e.toString());
      return null;
    }
  }

  String getFileName(ResBucket bucket, String url) {
    final bucketName = bucket.name;
    if (url.contains(bucketName)) {
      return url.substring(
        url.lastIndexOf(bucketName) + bucketName.length + 1,
      );
    }
    return p.join(userId ?? folder, url);
  }

  Future<void> removeImages(List<String> urls, ResBucket bucket) async {
    if (urls.isEmpty) return;

    await Future.wait(
      urls.map(
        _cacheManager.removeFile,
      ),
    );
    await _supabase?.storage
        .from(bucket.name)
        .remove(urls.map((e) => getFileName(bucket, e)).toList());
  }

  Future<String> uploadImage(String path, ResBucket bucket) async {
    if (path.startsWith('http')) {
      return path;
    }
    final fileName = getFileName(
      bucket,
      '${const Uuid().v4()}.${path.split('.').last}',
    );
    final url = '$host/${bucket.name}/$fileName';

    final file = File(path);

    () async {
      final fileBytes = await file.readAsBytes();
      await _cacheManager.putFile(url, fileBytes);
    }().ignore();

    await _supabase?.storage.from(bucket.name).upload(fileName, file);

    return url;
  }
}
