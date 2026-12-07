import 'package:app_hub_duo/app_hub_duo.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_planbook/app/bloc/app_bloc.dart';
import 'package:flutter_planbook/app/model/app_seed_colors.dart';
import 'package:flutter_planbook/app/view/app_color_picker.dart';
import 'package:flutter_planbook/core/view/app_bottom_sheet_media.dart';
import 'package:flutter_planbook/core/view/app_scaffold.dart';
import 'package:flutter_planbook/core/view/sign_button.dart';
import 'package:flutter_planbook/discover/play/view/discover_journal_play_page.dart';
import 'package:flutter_planbook/l10n/l10n.dart';
import 'package:flutter_planbook/mine/email/view/mine_email_page.dart';
import 'package:flutter_planbook/mine/phone/view/mine_phone_page.dart';
import 'package:flutter_planbook/note/gallery/bloc/note_gallery_bloc.dart';
import 'package:flutter_planbook/note/gallery/view/note_gallery_page.dart';
import 'package:flutter_planbook/note/new/view/note_new_bottom_bar.dart';
import 'package:flutter_planbook/note/new/view/note_new_fullscreen_page.dart';
import 'package:flutter_planbook/note/new/view/note_new_page.dart';
import 'package:flutter_planbook/settings/language/view/settings_language_page.dart';
import 'package:flutter_planbook/task/detail/view/task_detail_bottom_bar.dart';
import 'package:flutter_planbook/task/detail/view/task_detail_page.dart';
import 'package:flutter_planbook/task/done/view/task_done_page.dart';
import 'package:flutter_planbook/task/new/view/task_new_bottom_bar.dart';
import 'package:flutter_planbook/task/new/view/task_new_page.dart';
import 'package:flutter_planbook/task/picker/view/task_date_picker_page.dart';
import 'package:flutter_planbook/task/picker/view/task_priority_picker_page.dart';
import 'package:flutter_planbook/task/service/task_action_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:mocktail/mocktail.dart';
import 'package:planbook_repository/planbook_repository.dart';

class _App extends MockBloc<AppEvent, AppState> implements AppBloc {}

class _Users extends Mock implements UsersRepository {}

class _Notes extends Mock implements NotesRepository {}

class _Assets extends Mock implements AssetsRepository {}

class _Tasks extends Mock implements TasksRepository {}

class _Actions extends Mock implements TaskActionService {}

class _Tags extends Mock implements TagsRepository {}

class _Storage extends Mock implements Storage {}

void main() {
  Future<void> open(
    WidgetTester tester,
    Widget page, {
    bool sheet = false,
    bool duo = false,
    List<TaskEntity> detailChildren = const [],
    Locale locale = const Locale('zh'),
  }) async {
    final app = _App();
    when(() => app.state).thenReturn(
      const AppState(darkMode: null, seedColor: AppSeedColors.green),
    );
    final tags = _Tags();
    when(
      () => tags.getAllTags(notIncludeTagIds: any(named: 'notIncludeTagIds')),
    ).thenAnswer((_) => Stream.value([]));
    final tasks = _Tasks();
    final notes = _Notes();
    when(() => tasks.getTaskEntityById('task')).thenAnswer(
      (_) async => TaskEntity(
        task: Task(
          id: 'task',
          title: '外屏上的任务',
          layer: 0,
          childCount: detailChildren.length,
          order: 0,
          isAllDay: true,
          alarms: const [],
          createdAt: Jiffy.now(),
        ),
        children: detailChildren,
      ),
    );
    when(() => notes.getNoteEntitiesByTaskId('task'))
        .thenAnswer((_) => Stream.value([]));
    final storage = _Storage();
    when(() => storage.write(any(), any<dynamic>())).thenAnswer((_) async {});
    HydratedBloc.storage = storage;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(466, 678)
      ..padding = const FakeViewPadding(right: 84, bottom: 34)
      ..viewPadding = const FakeViewPadding(right: 84, bottom: 34);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<UsersRepository>.value(value: _Users()),
          RepositoryProvider<NotesRepository>.value(value: notes),
          RepositoryProvider<AssetsRepository>.value(value: _Assets()),
          RepositoryProvider<TasksRepository>.value(value: tasks),
          RepositoryProvider<TaskActionService>.value(value: _Actions()),
          RepositoryProvider<TagsRepository>.value(value: tags),
        ],
        child: BlocProvider<AppBloc>.value(
          value: app,
          child: MaterialApp(
            builder: (context, child) {
              final app = EasyLoading.init()(context, child);
              return duo ? DuoNavigationScope(child: app) : app;
            },
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => sheet
                      ? showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => AppBottomSheetMedia(child: page),
                        )
                      : Navigator.of(
                          context,
                        ).push(MaterialPageRoute<void>(builder: (_) => page)),
                  child: const Text('打开'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
  }

  Future<void> landscapeKeyboard(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(678, 466)
      ..padding = const FakeViewPadding(left: 84)
      ..viewPadding = const FakeViewPadding(left: 84, bottom: 34)
      ..viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
  }

  testWidgets('笔记相册展开年份后，横屏可滚动查看空状态', (tester) async {
    final gallery = NoteGalleryBloc(notesRepository: _Notes())
      ..add(const NoteGalleryCalendarToggled());
    addTearDown(gallery.close);
    await open(
      tester,
      BlocProvider.value(
        value: gallery,
        child: const AppScaffold(
          appBar: DuoPageBar(title: Text('相册')),
          body: NoteGalleryPage(),
        ),
      ),
    );
    tester.view.physicalSize = const Size(678, 466);
    await tester.pumpAndSettle();
    final scroll = find.byType(SingleChildScrollView);
    await tester.drag(scroll, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoPicker), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('设置语言列表与任务详情操作避开外屏状态区', (tester) async {
    await open(tester, const SettingsLanguagePage());
    final list = find.byType(ListView);
    expect(tester.getRect(list).right, 382);
    await tester.drag(list, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Русский').hitTestable(), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await open(tester, const TaskDetailPage(taskId: 'task'));
    expect(find.text('外屏上的任务'), findsWidgets);
    final bar = tester.getRect(find.byType(TaskDetailBottomBar));
    expect(bar.right, lessThanOrEqualTo(382));
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('任务详情底部显示完成和子任务数，仅羽毛笔随 Duo 侧栏换边', (tester) async {
    const channel = MethodChannel('app_hub_duo/navigation_bar_edge');
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await open(
      tester,
      const TaskDetailPage(taskId: 'task'),
      duo: true,
      detailChildren: [
        for (var index = 1; index <= 2; index++)
          TaskEntity(
            task: Task(
              id: 'child-$index',
              parentId: 'task',
              title: '待完成 $index',
              layer: 1,
              childCount: 0,
              order: index,
              isAllDay: true,
              alarms: const [],
              createdAt: Jiffy.now(),
            ),
          ),
      ],
    );
    final note = find.byType(TaskDetailNoteButton);
    final done = find.widgetWithText(CupertinoButton, '完成');
    final count = find.text(
      tester.element(done).l10n.incompleteSubtasksCount(2),
    );
    expect(count.hitTestable(), findsOneWidget);
    expect(note.hitTestable(), findsOneWidget);
    expect(tester.getRect(note).right, lessThan(382));
    expect(tester.getCenter(note).dy, tester.getCenter(done).dy);

    Future<void> pose(String edge, Size size, FakeViewPadding padding) async {
      tester.view
        ..physicalSize = size
        ..padding = padding
        ..viewPadding = padding;
      await messenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeSuccessEnvelope({
          'edge': edge,
          'statusBottom': 174,
        }),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    await pose(
      'right',
      const Size(466, 678),
      const FakeViewPadding(right: 84, bottom: 34),
    );
    expect(tester.getSize(note), const Size(48, 48));
    expect(tester.getRect(note).left, 400);
    expect(tester.getRect(done).right, lessThan(382));
    expect(tester.getRect(done).bottom, tester.getRect(note).bottom);
    expect(count.hitTestable(), findsOneWidget);
    expect(tester.getRect(note).bottom, 656);

    await tester.enterText(find.byType(TextField).first, '尚未提交的标题');
    await pose(
      'left',
      const Size(951, 669),
      const FakeViewPadding(left: 84, bottom: 34),
    );
    expect(tester.getRect(note).left, 18);
    expect(tester.getRect(done).left, greaterThan(84));
    expect(count.hitTestable(), findsOneWidget);

    tester.view.viewInsets = const FakeViewPadding(bottom: 270);
    await tester.pumpAndSettle();
    expect(note.hitTestable(), findsOneWidget);
    expect(tester.getRect(note).left, greaterThan(84));
    expect(tester.getRect(note).bottom, lessThan(669 - 270));
    expect(tester.getCenter(note).dy, tester.getCenter(done).dy);
    expect(done.hitTestable(), findsOneWidget);
    expect(count.hitTestable(), findsOneWidget);
    tester.view.resetViewInsets();

    await pose(
      'left',
      const Size(466, 270),
      const FakeViewPadding(left: 84),
    );
    expect(note.hitTestable(), findsOneWidget);
    expect(tester.getRect(note).left, greaterThan(84));
    expect(find.text('尚未提交的标题'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('完成任务弹层子任务可滚动，确认按钮在外屏和内屏始终可点', (tester) async {
    TaskEntity item(String id, String title) => TaskEntity(
      task: Task(
        id: id,
        title: title,
        layer: 0,
        childCount: 0,
        order: 0,
        isAllDay: true,
        alarms: const [],
        createdAt: Jiffy.now(),
      ),
    );
    final task = item('task', '准备展览').copyWith(
      children: [
        for (var index = 1; index <= 12; index++)
          item('child-$index', '子任务 $index'),
      ],
    );
    await open(tester, TaskDonePage(task: task), sheet: true);
    final scroll = find.byType(SingleChildScrollView);
    final confirm = find.widgetWithText(CupertinoButton, '完成');
    expect(confirm.hitTestable(), findsOneWidget);
    final outer = tester.getRect(confirm);
    expect(outer.right, lessThanOrEqualTo(382));
    expect(find.text('子任务 12').hitTestable(), findsNothing);
    await tester.drag(scroll, const Offset(0, -550));
    await tester.pumpAndSettle();
    expect(find.text('子任务 12').hitTestable(), findsOneWidget);
    expect(tester.getRect(confirm), outer);
    tester.view
      ..physicalSize = const Size(951, 669)
      ..padding = const FakeViewPadding(left: 84, bottom: 34)
      ..viewPadding = const FakeViewPadding(left: 84, bottom: 34);
    await tester.pumpAndSettle();
    expect(confirm.hitTestable(), findsOneWidget);
    expect(tester.getRect(find.byType(AppBottomSheetMedia)).width, 640);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('横屏日期和优先级弹层可滚动到最后一项', (tester) async {
    for (final page in [
      TaskDatePickerPage(date: Jiffy.parse('2026-08-15')),
      const TaskPriorityPickerPage(selectedPriority: TaskPriority.none),
    ]) {
      await open(tester, page, sheet: true);
      tester.view.physicalSize = const Size(678, 360);
      await tester.pumpAndSettle();
      final scroll = find.byType(SingleChildScrollView);
      await tester.drag(scroll, const Offset(0, -300));
      await tester.pumpAndSettle();
      if (page is TaskDatePickerPage) {
        expect(find.text('31').hitTestable(), findsWidgets);
      } else {
        expect(find.byType(CupertinoButton).last.hitTestable(), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
      Navigator.pop(tester.element(scroll));
      await tester.pumpAndSettle();
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('同一笔记弹层展开后利用整个弹层宽度，折回后保留草稿并避开状态区', (tester) async {
    await open(tester, const NoteNewPage(), sheet: true);
    final input = find.byType(TextField).first;
    await tester.enterText(input, '带到内屏的草稿');
    final toolbar = find.byType(NoteNewBottomBar);
    expect(tester.getRect(toolbar).right, 382);
    tester.view.physicalSize = const Size(951, 669);
    await tester.pumpAndSettle();
    final sheet = tester.getRect(find.byType(AppBottomSheetMedia));
    expect(sheet.width, 640);
    expect(tester.getRect(toolbar).right, sheet.right);
    expect(tester.getRect(toolbar).left, sheet.left);
    tester.view.physicalSize = const Size(466, 678);
    await tester.pumpAndSettle();
    expect(tester.getRect(toolbar).right, 382);
    expect(tester.widget<TextField>(input).controller!.text, '带到内屏的草稿');
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('自动播放在外屏使用大字号时仍可点到快捷日期和开始按钮', (tester) async {
    final dispatcher = tester.platformDispatcher..textScaleFactorTestValue = 2;
    addTearDown(dispatcher.clearTextScaleFactorTestValue);
    await open(
      tester,
      const DiscoverJournalPlayPage(),
      sheet: true,
      locale: const Locale('ru'),
    );
    final page = find.byType(DiscoverJournalPlayPage);
    final l10n = tester.element(page).l10n;
    final thisYear = find.text(l10n.thisYear);
    expect(thisYear.hitTestable(), findsOneWidget);
    await tester.tap(thisYear);
    await tester.pumpAndSettle();
    final start = find.text(l10n.startPlaying);
    await tester.ensureVisible(start);
    expect(start.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('手帐封面选色器保存按钮在外屏安全区内并返回保存结果', (tester) async {
    bool? saved;
    await open(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              saved = await showColorPicker(context, onColorChanged: (_) {});
            },
            child: const Text('选色'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('选色'));
    await tester.pumpAndSettle();
    final save = find.widgetWithText(CupertinoButton, '保存');
    expect(tester.getRect(save).right, lessThanOrEqualTo(382));
    tester.view.physicalSize = const Size(678, 466);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(saved, isTrue);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  for (final page in [const MineEmailPage(), const MinePhonePage()]) {
    testWidgets('${page.runtimeType} 横屏输入后可滚动到保存按钮', (tester) async {
      await open(tester, page);
      final input = find.byType(TextFormField).first;
      await tester.enterText(input, '123');
      await landscapeKeyboard(tester);
      final save = find.widgetWithText(
        SignButton,
        tester.element(input).l10n.save,
      );
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      expect(save.hitTestable(), findsOneWidget);
      expect(tester.getRect(save).bottom, lessThanOrEqualTo(186));
      expect(find.text('123'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  for (final page in [
    const TaskNewPage(),
    const NoteNewPage(),
    const NoteNewFullscreenPage(),
  ]) {
    testWidgets('${page.runtimeType} 横屏键盘展开后保留多行草稿和提交操作', (tester) async {
      await open(tester, page, sheet: page is! NoteNewFullscreenPage);
      if (page is NoteNewFullscreenPage) {
        expect(find.byType(CupertinoNavigationBarBackButton), findsOneWidget);
      }
      final input = find.byType(TextField).first;
      final draft = List.filled(12, '草稿').join('\n');
      await tester.enterText(input, draft);
      await landscapeKeyboard(tester);
      final toolbar = page is TaskNewPage
          ? find.byType(TaskNewBottomBar)
          : find.byType(NoteNewBottomBar);
      expect(
        find
            .descendant(of: toolbar, matching: find.byType(CupertinoButton))
            .last
            .hitTestable(),
        findsOneWidget,
      );
      expect(tester.getRect(toolbar).bottom, lessThanOrEqualTo(186));
      final l10n = tester.element(toolbar).l10n;
      for (final label in [
        l10n.save,
        if (page is TaskNewPage) l10n.priority else l10n.camera,
      ]) {
        expect(find.bySemanticsLabel(label), findsOneWidget);
      }
      expect(tester.widget<TextField>(input).controller!.text, draft);
      if (page is! TaskNewPage) {
        final body = find.byType(TextField).last;
        await tester.ensureVisible(body);
        await tester.pumpAndSettle();
        expect(body.hitTestable(), findsOneWidget);
        await tester.enterText(body, '正文');
        expect(tester.widget<TextField>(body).controller!.text, '正文');
      }
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }
}
