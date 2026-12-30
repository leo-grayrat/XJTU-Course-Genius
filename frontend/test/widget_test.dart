import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xjtu_course_genius/models/course.dart';
import 'package:xjtu_course_genius/pages/home/selection_control_panel.dart';
import 'package:xjtu_course_genius/pages/home/settings_panel.dart';
import 'package:xjtu_course_genius/pages/home/timetable_panel.dart';
import 'package:xjtu_course_genius/theme/app_theme.dart';
import 'package:xjtu_course_genius/widgets/sidebar.dart';

void main() {
  testWidgets('Sidebar renders timetable, settings, and aligned campus button',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: Scaffold(
          body: Sidebar(
            selected: SidebarItem.selected,
            campus: '1',
            campusItems: const [
              DropdownMenuItem(value: '1', child: Text('兴庆校区')),
              DropdownMenuItem(value: '2', child: Text('雁塔校区')),
            ],
            campusNames: const ['兴庆校区', '雁塔校区'],
            onItemSelected: (_) {},
            onCampusChanged: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('我的课表'), findsOneWidget);
    expect(find.text('设置'), findsOneWidget);
    expect(find.text('校区'), findsOneWidget);
    expect(find.text('兴庆校区'), findsOneWidget);
  });

  testWidgets('TimetablePanel renders selected/wish blocks and conflict legend',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: Scaffold(
          body: TimetablePanel(
            selectedCourses: const [
              {
                'teachingClassId': 'S1',
                'courseName': '高等数学',
                'scheduleSlots': [
                  {
                    'dayOfWeek': 1,
                    'beginSection': 1,
                    'endSection': 2,
                    'weeks': [1, 2, 3],
                    'place': '中2-1201',
                  }
                ],
              },
            ],
            wishCourses: const [
              {
                'teachingClassId': 'W1',
                'courseName': '分析化学',
                'scheduleSlots': [
                  {
                    'dayOfWeek': 1,
                    'beginSection': 1,
                    'endSection': 2,
                    'weeks': [2, 3],
                    'place': '东2-337',
                  }
                ],
              },
            ],
            onTapCourse: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('我的课表'), findsOneWidget);
    expect(find.text('高等数学'), findsOneWidget);
    expect(find.text('[待抢] 分析化学'), findsOneWidget);
    expect(find.textContaining('冲突'), findsOneWidget);
  });

  testWidgets('SelectionControlPanel retains logs after stopping',
      (tester) async {
    final ctl = ScrollController();
    addTearDown(ctl.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: Scaffold(
          body: SelectionControlPanel(
            selecting: false,
            status: SelectionStatus(
              running: false,
              totalCourse: 1,
              flags: const [0],
              progress: 0,
              log: const ['[18:00:00] 选课提交失败: 时间冲突'],
            ),
            wishList: const [
              ['C1', '测试课程'],
            ],
            logScrollController: ctl,
            onToggleSelection: () {},
            onCopyLogs: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('已停止'), findsOneWidget);
    expect(find.text('运行日志'), findsOneWidget);
    expect(find.text('[18:00:00] 选课提交失败: 时间冲突'), findsOneWidget);
  });

  testWidgets('SettingsPanel renders controls and runtime metadata',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: Scaffold(
          body: SettingsPanel(
            settings: const AppSettings(pollIntervalMs: 300, autoImeSwitch: true),
            meta: const BackendMeta(
              version: '4.6.1',
              studentCode: '2254214805',
              batchCode: 'B2026',
              dataDir: r'C:\Users\demo\AppData\Roaming\xjtu-genius',
            ),
            onSaveSettings: (_) {},
            onSwitchRound: () {},
            onRefreshCache: () {},
            onRelogin: () {},
            onLogout: () {},
            onCopied: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('轮询间隔'), findsOneWidget);
    expect(find.text('300 ms'), findsOneWidget);
    expect(find.text('切换选课轮次'), findsOneWidget);
    expect(find.text('v4.6.1'), findsOneWidget);
    expect(find.text('2254214805'), findsOneWidget);
  });
}
