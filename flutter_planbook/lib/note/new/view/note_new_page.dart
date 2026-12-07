import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/core/view/app_scaffold.dart';
import 'package:flutter_planbook/note/new/cubit/note_draft_storage.dart';
import 'package:flutter_planbook/note/new/cubit/note_new_cubit.dart';
import 'package:flutter_planbook/note/new/view/note_new_view.dart';
import 'package:planbook_repository/planbook_repository.dart';

@RoutePage()
class NoteNewPage extends StatelessWidget {
  const NoteNewPage({this.initialNote, this.initialTask, super.key});

  final NoteEntity? initialNote;
  final TaskEntity? initialTask;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      lazy: false,
      create: (context) => NoteNewCubit(
        notesRepository: context.read(),
        assetsRepository: context.read(),
        initialNote: initialNote,
        initialTask: initialTask,
        draftStorage: context.read<NoteDraftStorage?>(),
        onSaved: context.read<SyncEngine?>()?.syncSavedNote,
      ),
      child: AppPageScaffold(
        constraints: BoxConstraints(
          maxHeight:
              MediaQuery.of(context).size.height -
              MediaQuery.of(context).padding.vertical -
              64,
        ),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.hardEdge,
        child: const NoteNewView(),
      ),
    );
  }
}
