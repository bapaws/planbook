import 'package:drift/drift.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_planbook/note/new/cubit/note_attachment_image.dart';
import 'package:flutter_planbook/note/new/cubit/note_draft_storage.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:planbook_core/planbook_core.dart';
import 'package:planbook_repository/planbook_repository.dart';

part 'note_new_state.dart';

/// 一篇笔记最多附 9 张图。相册单次选择和拍照都算进这个总数。
const kNoteMaxImages = 9;

class NoteNewCubit extends HydratedCubit<NoteNewState> {
  NoteNewCubit({
    required NotesRepository notesRepository,
    required AssetsRepository assetsRepository,
    NoteEntity? initialNote,
    TaskEntity? initialTask,
    NoteDraftStorage? draftStorage,
    VoidCallback? onSaved,
  }) : _notesRepository = notesRepository,
       _assetsRepository = assetsRepository,
       _initialTask = initialTask,
       _initialNote = initialNote,
       _account = assetsRepository.userId,
       _draftStorage = draftStorage,
       _onSaved = onSaved,
       super(
         NoteNewState.fromData(note: initialNote, task: initialTask),
         draftStorage,
       );

  final NotesRepository _notesRepository;
  final AssetsRepository _assetsRepository;
  final TaskEntity? _initialTask;
  final NoteEntity? _initialNote;
  final String? _account;
  final NoteDraftStorage? _draftStorage;
  final VoidCallback? _onSaved;
  bool get _keepsDraft => _initialNote == null && _initialTask == null;

  @override
  String get storagePrefix => NoteDraftStorage.keyFor(_account);

  @override
  String get id => _initialTask?.id ?? _initialNote?.id ?? '';

  @override
  NoteNewState? fromJson(Map<String, dynamic> json) {
    if (!_keepsDraft) return null;
    if (json.containsKey('account') && json['account'] != _account) return null;
    return NoteNewState.fromJson(json);
  }

  @override
  Map<String, dynamic>? toJson(NoteNewState state) {
    if (!_keepsDraft || state.status == PageStatus.success) return null;
    return {...state.toJson(), 'account': _account};
  }

  void onCreatedAtChanged(Jiffy createdAt) {
    emit(state.copyWith(createdAt: createdAt));
  }

  void onTitleChanged(String title) {
    emit(state.copyWith(title: title.trim()));
  }

  void onContentChanged(String content) {
    emit(state.copyWith(content: content.trim()));
  }

  Future<void> addImages(List<String> imagePaths) async {
    if (isClosed || state.status == PageStatus.loading) return;
    final remaining = kNoteMaxImages - state.images.length;
    if (remaining <= 0 || imagePaths.isEmpty) return;
    emit(state.copyWith(status: PageStatus.loading));
    final staged = <String>[];
    try {
      for (final path in imagePaths.take(remaining)) {
        staged.add(await _stageImage(path));
      }
      if (isClosed) {
        await _discardDraftImages(staged);
        return;
      }
      emit(
        state.copyWith(
          status: PageStatus.initial,
          images: [...state.images, ...staged],
        ),
      );
    } on Object catch (error, stackTrace) {
      await _discardDraftImages(staged);
      _reportFailure(error, stackTrace);
    }
  }

  void removeImage(int index) {
    if (state.status == PageStatus.loading) return;
    final currentImages = List<String>.from(state.images);
    if (index >= 0 && index < currentImages.length) {
      final removed = currentImages.removeAt(index);
      emit(state.copyWith(images: currentImages));
      _discardRemovedImage(removed).ignore();
    }
  }

  void onTagsChanged(List<TagEntity> tags) {
    emit(state.copyWith(tags: tags));
  }

  void removeTag(int index) {
    final currentTags = List<TagEntity>.from(state.tags);
    if (index >= 0 && index < currentTags.length) {
      currentTags.removeAt(index);
      emit(state.copyWith(tags: currentTags));
    }
  }

  void onTaskSelected(TaskEntity task) {
    emit(state.copyWith(task: () => task.task));
  }

  void removeTask() {
    emit(state.copyWith(task: () => null));
  }

  Future<void> onSave() async {
    if (isClosed || state.status == PageStatus.loading) return;
    if (state.title.isEmpty && state.content.isEmpty && state.images.isEmpty) {
      emit(state.copyWith(status: PageStatus.failure));
      return;
    }

    final draft = state;
    emit(state.copyWith(status: PageStatus.loading));
    final migrated = <String>[];
    try {
      final initial = draft.initialNote;
      final entity = initial == null
          ? null
          : await _notesRepository.getNoteEntityById(initial.id);
      if (initial != null && (entity == null || entity.deletedAt != null)) {
        throw StateError('日记已删除');
      }
      final images = <String>[];
      for (final path in draft.images) {
        if (path.startsWith('http://') ||
            path.startsWith('https://') ||
            path.startsWith('assets/') ||
            (initial?.images.contains(path) ?? false)) {
          images.add(path);
        } else {
          // 升级前的草稿曾直接保存选图器的临时路径。
          final url = await _stageImage(path);
          migrated.add(url);
          images.add(url);
        }
      }
      if (_assetsRepository.userId != _account ||
          (entity != null && entity.note.userId != _account)) {
        throw StateError('日记账号已变化');
      }
      final content = draft.content.isEmpty ? null : draft.content;
      if (entity == null) {
        await _notesRepository.create(
          title: draft.title,
          content: content,
          images: images,
          tags: draft.tags,
          taskId: draft.task?.id,
          createdAt: draft.createdAt,
        );
      } else {
        await _notesRepository.update(
          note: entity.note.copyWith(
            title: draft.title,
            content: Value(content),
            images: images,
            taskId: Value(draft.task?.id),
            createdAt: draft.createdAt ?? entity.createdAt,
            updatedAt: Value(Jiffy.now()),
          ),
          tags: draft.tags,
        );
      }
    } on Object catch (error, stackTrace) {
      await _discardDraftImages(
        isClosed && !_keepsDraft ? [...draft.images, ...migrated] : migrated,
      );
      _reportFailure(error, stackTrace);
      return;
    }
    if (!isClosed) {
      if (_keepsDraft) {
        try {
          await clear();
          _draftStorage?.removeMigratedImages(_account).ignore();
        } on Object catch (error, stackTrace) {
          if (!isClosed) addError(error, stackTrace);
        }
      }
      if (!isClosed) emit(const NoteNewState(status: PageStatus.success));
    }
    _onSaved?.call();
  }

  Future<void> onDelete() async {
    if (isClosed || state.status == PageStatus.loading) return;
    emit(state.copyWith(status: PageStatus.loading));
    try {
      final note = state.initialNote!;
      if (_assetsRepository.userId != _account ||
          note.note.userId != _account) {
        throw StateError('日记账号已变化');
      }
      await _notesRepository.deleteNoteById(note.id);
      await _discardDraftImages(state.images);
      if (!isClosed) emit(const NoteNewState(status: PageStatus.dispose));
      _onSaved?.call();
    } on Object catch (error, stackTrace) {
      _reportFailure(error, stackTrace);
    }
  }

  Future<String> _stageImage(String path) async {
    final account = _account;
    if (account == null) throw StateError('日记附件需要登录账号');
    final prepared = await prepareNoteAttachmentImage(path);
    return _assetsRepository.stageNoteImage(
      account: account,
      bytes: prepared.bytes,
      width: prepared.width,
      height: prepared.height,
    );
  }

  Future<void> _discardDraftImages(List<String> urls) async {
    final account = _account;
    if (account == null) return;
    for (final url in urls) {
      try {
        await _assetsRepository.discardDraftNoteImage(url, account);
      } on Object catch (error, stackTrace) {
        if (!isClosed) addError(error, stackTrace);
      }
    }
  }

  Future<void> _discardRemovedImage(String url) async {
    // 草稿快照写入后再删文件，避免中断时恢复一个悬空的图片引用。
    if (_keepsDraft) await _draftStorage?.flush();
    await _discardDraftImages([url]);
  }

  void _reportFailure(Object error, StackTrace stackTrace) {
    if (isClosed) return;
    addError(error, stackTrace);
    emit(state.copyWith(status: PageStatus.failure));
  }

  @override
  Future<void> close() async {
    final discarded = !_keepsDraft && state.status != PageStatus.loading
        ? state.images
        : const <String>[];
    await super.close();
    if (_keepsDraft) await _draftStorage?.flush();
    await _discardDraftImages(discarded);
  }
}
