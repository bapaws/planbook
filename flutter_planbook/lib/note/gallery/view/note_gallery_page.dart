import 'package:app_hub_duo/app_hub_duo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_planbook/app/app_router.dart';
import 'package:flutter_planbook/app/view/app_network_image.dart';
import 'package:flutter_planbook/app/view/gallery_photo_view_wrapper.dart';
import 'package:flutter_planbook/core/view/app_empty_note_view.dart';
import 'package:flutter_planbook/note/gallery/bloc/note_gallery_bloc.dart';
import 'package:flutter_planbook/note/gallery/view/note_gallery_calendar_view.dart';

@RoutePage()
class NoteGalleryPage extends StatelessWidget {
  const NoteGalleryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocBuilder<NoteGalleryBloc, NoteGalleryState>(
      builder: (context, state) => Column(
        children: [
          AnimatedSwitcher(
            duration: Durations.medium1,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SizeTransition(
                sizeFactor: animation,
                child: child,
              ),
            ),
            child: state.isCalendarExpanded
                ? NoteGalleryCalendarView(
                    date: state.date,
                    onDateSelected: (date) {
                      context.read<NoteGalleryBloc>().add(
                        NoteGalleryDateSelected(date: date),
                      );
                    },
                  )
                : null,
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: Durations.medium1,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: child,
              ),
              child: state.noteImages.isEmpty
                  ? const SingleChildScrollView(child: AppEmptyNoteView())
                  : CustomScrollView(
                      slivers: [
                        for (final key in state.noteImages.keys) ...[
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(
                              16,
                              24,
                              16,
                              8,
                            ),
                            sliver: SliverToBoxAdapter(
                              child: Text(
                                key.toLocal().yMMMd,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ),
                          ),
                          SliverGrid.builder(
                            gridDelegate:
                                const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 120,
                                  mainAxisSpacing: 2,
                                  crossAxisSpacing: 2,
                                ),
                            itemCount: state.noteImages[key]!.length,
                            itemBuilder: (context, index) => GestureDetector(
                              onTap: () {
                                showGalleryPhotoView(
                                  context,
                                  state.noteImages[key]!
                                      .map((e) => e.image)
                                      .toList(),
                                  initialIndex: index,
                                );
                              },
                              child: AppNetworkImage(
                                url: state.noteImages[key]![index].image,
                                width: 120,
                                height: 120,
                                thumbnail: true,
                              ),
                            ),
                          ),
                        ],
                        SliverToBoxAdapter(
                          child: SizedBox(
                            height:
                                16 +
                                duoBottomBarReserve(context) +
                                MediaQuery.of(context).padding.bottom,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
