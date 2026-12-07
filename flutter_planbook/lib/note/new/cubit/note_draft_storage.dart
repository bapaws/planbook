import 'dart:io';

import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:path/path.dart' as p;

/// 日记草稿按账号存放，并迁移旧版共用的草稿键。
final class NoteDraftStorage implements Storage {
  NoteDraftStorage._(this._storage, this._migratedImages);

  static const key = 'NoteNewCubit';

  static String keyFor(String? account) => account == null
      ? '${key}_guest'
      : '${key}_account_${Uri.encodeComponent(account)}';

  final Storage _storage;
  final Directory _migratedImages;
  Future<void>? _lastWrite;

  static Future<NoteDraftStorage> open({
    required Directory supportDirectory,
    required Storage legacyStorage,
    String? currentAccount,
  }) async {
    final directory = p.join(supportDirectory.path, 'note_drafts');
    final storage = await HydratedStorage.build(
      storageDirectory: HydratedStorageDirectory(directory),
    );
    final migratedImages = Directory(p.join(directory, 'migrated_images'));
    try {
      // 持久目录中的草稿可能比旧缓存中的副本更新。
      for (final source in [storage, legacyStorage]) {
        final legacy = source.read(key);
        if (legacy is! Map) continue;
        // 已记录的归属优先，只有早期未记录账号的草稿使用当前会话。
        final owner = legacy.containsKey('account')
            ? legacy['account']
            : currentAccount;
        final account = owner is String ? owner : null;
        final accountKey = keyFor(account);
        if (storage.read(accountKey) == null) {
          final draft = <Object?, Object?>{...legacy, 'account': account};
          final images = draft['images'];
          if (images is List) {
            final imageDirectory = Directory(
              p.join(migratedImages.path, accountKey),
            );
            draft['images'] = <Object?>[
              for (final (index, path) in images.indexed)
                await _copyLegacyImage(imageDirectory, index, path),
            ];
          }
          await storage.write(accountKey, draft);
        }
        // 先确认持久化成功，再移除旧键，避免下次启动恢复已保存的草稿。
        await source.delete(key);
      }
      return NoteDraftStorage._(storage, migratedImages);
    } on Object {
      await storage.close();
      rethrow;
    }
  }

  static Future<Object?> _copyLegacyImage(
    Directory directory,
    int index,
    Object? path,
  ) async {
    // 新附件使用稳定的云端链接，图片本身已经存入持久目录。
    if (path is! String || !p.isAbsolute(path)) return path;
    final source = File(path);
    if (!source.existsSync()) return path;
    await directory.create(recursive: true);
    final destination = p.join(directory.path, '$index${p.extension(path)}');
    return (await source.copy(destination)).path;
  }

  Future<void> flush() async {
    await _lastWrite;
  }

  Future<void> removeMigratedImages(String? account) async {
    final directory = Directory(p.join(_migratedImages.path, keyFor(account)));
    if (directory.existsSync()) {
      await directory.delete(recursive: true);
    }
  }

  @override
  Object? read(String key) => _storage.read(key) as Object?;

  @override
  Future<void> write(String key, Object? value) =>
      _lastWrite = _storage.write(key, value);

  @override
  Future<void> delete(String key) => _lastWrite = _storage.delete(key);

  @override
  Future<void> clear() => _lastWrite = _storage.clear();

  @override
  Future<void> close() => _storage.close();
}
