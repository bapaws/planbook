import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/app/purchases/bloc/app_purchases_bloc.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/note/new/cubit/note_new_cubit.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:planbook_api/entity/task_entity.dart';

class NoteNewBottomBar extends StatelessWidget {
  const NoteNewBottomBar({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final imageCount = context.select(
      (NoteNewCubit cubit) => cubit.state.images.length,
    );
    final remaining = kNoteMaxImages - imageCount;
    return Row(
      children: [
        CupertinoButton(
          padding: const EdgeInsets.all(16),
          onPressed: remaining <= 0
              ? null
              : () async {
                  if (!context.read<AppPurchasesBloc>().isPremium) {
                    await context.router.push(const AppPurchasesRoute());
                    return;
                  }

                  final picker = ImagePicker();
                  // 多选接口至少要求两张；只剩一个名额时改用相册单选。
                  final List<XFile> files;
                  if (remaining == 1) {
                    final file = await picker.pickImage(
                      source: ImageSource.gallery,
                    );
                    files = file == null ? const [] : [file];
                  } else {
                    files = await picker.pickMultiImage(limit: remaining);
                  }
                  if (!context.mounted || files.isEmpty) return;

                  final paths = files.map((file) => file.path).toList();
                  await context.read<NoteNewCubit>().addImages(paths);
                },
          child: FaIcon(
            FontAwesomeIcons.solidImage,
            semanticLabel: l10n.photos,
            color: colorScheme.onSurface,
          ),
        ),
        CupertinoButton(
          padding: const EdgeInsets.all(16),
          minimumSize: const Size.square(kMinInteractiveDimension),
          onPressed: remaining <= 0
              ? null
              : () async {
                  if (!context.read<AppPurchasesBloc>().isPremium) {
                    await context.router.push(const AppPurchasesRoute());
                    return;
                  }

                  final picker = ImagePicker();
                  final file = await picker.pickImage(
                    source: ImageSource.camera,
                  );

                  if (!context.mounted || file == null) return;
                  await context.read<NoteNewCubit>().addImages([file.path]);
                },
          child: FaIcon(
            FontAwesomeIcons.solidCamera,
            semanticLabel: l10n.camera,
            color: colorScheme.onSurface,
          ),
        ),
        CupertinoButton(
          padding: const EdgeInsets.all(16),
          minimumSize: const Size.square(kMinInteractiveDimension),
          onPressed: () {
            final tags = context.read<NoteNewCubit>().state.tags;
            context.router.push(
              TagPickerRoute(
                selectedTags: tags,
                onSelected: (selectedTags) {
                  context.read<NoteNewCubit>().onTagsChanged(selectedTags);
                },
              ),
            );
          },
          child: FaIcon(
            FontAwesomeIcons.tags,
            semanticLabel: l10n.tags,
            color: colorScheme.onSurface,
          ),
        ),
        CupertinoButton(
          padding: const EdgeInsets.all(16),
          minimumSize: const Size.square(kMinInteractiveDimension),
          onPressed: () async {
            final result = await context.router.push<TaskEntity>(
              const TaskPickerRoute(),
            );
            if (result != null && context.mounted) {
              context.read<NoteNewCubit>().onTaskSelected(
                result,
              );
            }
          },
          child: FaIcon(
            FontAwesomeIcons.paperclip,
            semanticLabel: l10n.task,
            color: colorScheme.onSurface,
          ),
        ),
        const Spacer(),
        CupertinoButton(
          padding: const EdgeInsets.all(16),
          minimumSize: const Size.square(kMinInteractiveDimension),
          onPressed: () {
            FocusScope.of(context).unfocus();
            context.read<NoteNewCubit>().onSave();
          },
          child: FaIcon(
            FontAwesomeIcons.solidPaperPlane,
            semanticLabel: l10n.save,
            color: colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}
