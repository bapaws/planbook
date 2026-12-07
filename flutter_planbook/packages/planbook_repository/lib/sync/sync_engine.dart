import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:database_planbook_api/sync/outbox_api.dart';
import 'package:flutter/foundation.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:planbook_api/planbook_api.dart';
import 'package:planbook_repository/assets/assets_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// 统一同步引擎，负责排空 Outbox。
///
/// 生命周期由 bootstrap 管理（应用启动时初始化并 start，应用销毁时 dispose）。
/// AppBloc 负责监听前后台切换并触发同步。
class SyncEngine {
  SyncEngine({
    required OutboxApi outboxApi,
    required SupabaseClient? supabase,
    AssetsRepository? assetsRepository,
    Connectivity? connectivity,
    InternetConnectionChecker? connectionChecker,
  }) : _outboxApi = outboxApi,
       _supabase = supabase,
       _assetsRepository = assetsRepository,
       _connectivity = connectivity ?? Connectivity(),
       _connectionChecker =
           connectionChecker ?? InternetConnectionChecker.instance;

  final OutboxApi _outboxApi;
  final SupabaseClient? _supabase;
  final AssetsRepository? _assetsRepository;
  final Connectivity _connectivity;
  final InternetConnectionChecker _connectionChecker;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  Timer? _periodicTimer;
  bool _isProcessing = false;
  bool _syncRequested = false;
  bool _disposed = false;

  String? get _userId => _supabase?.auth.currentUser?.id;

  /// 启动监听：网络变化 + 定时兜底
  void start() {
    _disposed = false;
    _connectivitySub = _connectivity.onConnectivityChanged.listen((results) {
      final hasConnection = results.any(
        (r) => r == ConnectivityResult.wifi || r == ConnectivityResult.mobile,
      );
      if (hasConnection) {
        _triggerSync();
      }
    });

    _periodicTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _triggerSync();
    });
  }

  /// 外部手动触发（如用户下拉刷新、登录成功、前后台切换）
  void triggerSync() => _triggerSync();

  /// 保存后若已有一轮同步，完成当前批次后再读一次队列。
  void syncSavedNote() {
    if (_isProcessing) {
      _syncRequested = true;
    } else {
      _triggerSync();
    }
  }

  void _triggerSync() {
    if (_disposed || _isProcessing) return;
    final account = _userId;
    if (account == null) return;
    unawaited(_processOutbox(account));
  }

  /// 核心：批量处理 Outbox
  Future<void> _processOutbox(String account) async {
    _isProcessing = true;
    try {
      final hasInternet = await _connectionChecker.hasConnection;
      if (!hasInternet || _userId != account) return;

      final assets = _assetsRepository;
      final pending = assets == null
          ? await _outboxApi.getPending()
          : await _outboxApi.getPending(noteAccount: account);
      if (pending.isEmpty) return;

      for (final item in pending) {
        if (_userId != account) return;
        final isNoteChange =
            assets != null &&
            (item.targetTable == 'notes' || item.targetTable == 'note_tags');
        try {
          if (isNoteChange) {
            if (item.targetTable == 'notes' && item.operation != 'delete') {
              final payload = jsonDecode(item.payload) as Map<String, dynamic>;
              final images = const ListConverter<String>().fromJson(
                payload['images'] as String?,
              );
              await assets.uploadPendingNoteImages(account, images);
            }
            // 上传期间可能又保存或删除了日记，旧快照交给最新一条提交时一起确认。
            if (!await _outboxApi.isCurrentNoteChange(item.id)) continue;
            if (_userId != account) return;
          }
          await syncSingle(item);
          if (isNoteChange) {
            await _outboxApi.markNoteSynced(item);
            if (item.targetTable == 'notes') _syncRequested = true;
          } else {
            await _outboxApi.markSynced(item.id);
          }
        } on PostgrestException catch (e) {
          final errorMsg = e.message;
          debugPrint(
            'SyncEngine: sync failed for ${item.targetTable}/${item.recordId}: $errorMsg',
          );
          final newRetryCount = item.retryCount + 1;
          await _outboxApi.markFailed(
            outboxId: item.id,
            error: errorMsg,
            retryCount: newRetryCount,
          );
          // 4xx 客户端错误标记为死信，不再重试
          if (!isNoteChange && e.code != null && e.code!.startsWith('4')) {
            await _outboxApi.markSynced(item.id);
            debugPrint('SyncEngine: dead letter ${item.recordId}');
          }
        } on Object catch (e) {
          debugPrint('SyncEngine: unexpected error: $e');
          await _outboxApi.markFailed(
            outboxId: item.id,
            error: e.toString(),
            retryCount: item.retryCount + 1,
          );
        }
      }
    } finally {
      _isProcessing = false;
      if (_syncRequested) {
        _syncRequested = false;
        _triggerSync();
      }
    }
  }

  /// 单条同步逻辑（@visibleForTesting）
  @visibleForTesting
  Future<void> syncSingle(SyncOutboxData item) async {
    if (_supabase == null) throw Exception('Supabase not initialized');

    final payload = jsonDecode(item.payload) as Map<String, dynamic>;
    payload['user_id'] = _userId;

    final table = _supabase.from(item.targetTable);

    switch (item.operation) {
      case 'insert':
      case 'update':
        await table.upsert([payload], onConflict: 'id');
      case 'delete':
        await table
            .update({
              'deleted_at': DateTime.now().toIso8601String(),
            })
            .eq('id', item.recordId);
      case 'replace_associations':
        final parentId = payload['parent_id'] as String?;
        final associations = payload['associations'] as List<dynamic>?;
        if (parentId == null) {
          throw Exception('replace_associations missing parent_id');
        }
        final parentColumn = '${item.targetTable.split('_').first}_id';
        await table
            .update({
              'deleted_at': DateTime.now().toIso8601String(),
            })
            .eq(parentColumn, parentId);
        if (associations != null && associations.isNotEmpty) {
          final rows = associations.cast<Map<String, dynamic>>();
          if (item.targetTable == 'note_tags' && _assetsRepository != null) {
            await table.upsert(rows, onConflict: 'id');
          } else {
            await table.insert(rows);
          }
        }
    }
  }

  /// 停止引擎
  void dispose() {
    _disposed = true;
    _connectivitySub?.cancel();
    _periodicTimer?.cancel();
  }
}
