import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reep/models/run_record.dart';
import 'package:reep/models/workout_plan.dart';
import 'package:reep/pages/home_page.dart';
import 'package:reep/pages/running_page.dart';
import 'package:reep/pages/workout_select_page.dart';
import 'package:reep/widgets/home_run_selector.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 首页按真机尺寸渲染，避免小屏下的布局差异。
const _phoneSize = Size(1080, 2400);
const _dpr = 3.0;

const _intervalPlan = WorkoutPlan(
  id: 'plan-interval',
  name: '间歇跑',
  modules: [
    WorkoutModule(
      type: WorkoutModuleType.run,
      unit: WorkoutModuleUnit.meters,
      value: 800,
    ),
    WorkoutModule(
      type: WorkoutModuleType.rest,
      unit: WorkoutModuleUnit.minutes,
      value: 2,
    ),
  ],
);

const _easyPlan = WorkoutPlan(
  id: 'plan-easy',
  name: '轻松跑',
  modules: [
    WorkoutModule(
      type: WorkoutModuleType.warmUp,
      unit: WorkoutModuleUnit.minutes,
      value: 5,
    ),
    WorkoutModule(
      type: WorkoutModuleType.run,
      unit: WorkoutModuleUnit.minutes,
      value: 20,
    ),
  ],
);

Future<void> _pumpHome(WidgetTester tester) async {
  tester.view.physicalSize = _phoneSize;
  tester.view.devicePixelRatio = _dpr;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(home: HomePage(repository: RunRepository())),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

HomeRunMode _modeOf(WidgetTester tester) =>
    tester.widget<RunModeSelector>(find.byType(RunModeSelector)).value;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // flutter_map 的瓦片缓存要走 path_provider；测试里没有原生实现。
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall call) async =>
              call.method.contains('Cache') ||
                  call.method.contains('Documents') ||
                  call.method.contains('Support')
              ? Directory.systemTemp.path
              : null,
        );
  });

  testWidgets('默认自由跑：没有计划窗口，按钮为开始跑步', (tester) async {
    await WorkoutPlanRepository().add(_intervalPlan);
    await _pumpHome(tester);

    expect(_modeOf(tester), HomeRunMode.free);
    expect(find.byType(PlanWindow), findsNothing);
    expect(find.text('开始跑步'), findsOneWidget);
    expect(find.text('请选择计划'), findsNothing);
  });

  testWidgets('切到计划后展示已有计划列表', (tester) async {
    await WorkoutPlanRepository().add(_intervalPlan);
    await WorkoutPlanRepository().add(_easyPlan);
    await _pumpHome(tester);

    await tester.tap(find.text('计划'));
    await tester.pumpAndSettle();

    expect(_modeOf(tester), HomeRunMode.plan);
    expect(find.byType(PlanWindow), findsOneWidget);
    expect(find.text('间歇跑'), findsOneWidget);
    expect(find.text('轻松跑'), findsOneWidget);
    expect(find.text('2 分钟 · 0.8 公里'), findsOneWidget);
    expect(find.text('请选择计划'), findsOneWidget);
  });

  testWidgets('点选计划后按钮变为开始训练并显示勾选', (tester) async {
    await WorkoutPlanRepository().add(_intervalPlan);
    await _pumpHome(tester);

    await tester.tap(find.text('计划'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('间歇跑'));
    await tester.pumpAndSettle();

    expect(find.text('开始训练'), findsOneWidget);
    expect(find.text('请选择计划'), findsNothing);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets('无计划时空状态提供创建或导入入口', (tester) async {
    await _pumpHome(tester);

    await tester.tap(find.text('计划'));
    await tester.pumpAndSettle();

    expect(find.byType(PlanWindow), findsOneWidget);
    expect(find.text('暂无训练计划'), findsOneWidget);
    expect(find.text('间歇跑'), findsNothing);

    await tester.tap(find.text('创建或导入计划'));
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutSelectPage), findsOneWidget);
  });

  testWidgets('计划模式未选计划时按钮禁用且不导航', (tester) async {
    await WorkoutPlanRepository().add(_intervalPlan);
    await _pumpHome(tester);

    await tester.tap(find.text('计划'));
    await tester.pumpAndSettle();
    expect(find.text('请选择计划'), findsOneWidget);

    await tester.tap(find.text('请选择计划'));
    await tester.pumpAndSettle();

    expect(find.byType(RunningPage), findsNothing);
    expect(find.byType(WorkoutSelectPage), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
    expect(_modeOf(tester), HomeRunMode.plan);
  });

  testWidgets('自由跑直接进入跑步页，不经过模式选择页', (tester) async {
    await _pumpHome(tester);

    await tester.tap(find.text('开始跑步'));
    await tester.pumpAndSettle();

    expect(find.byType(RunningPage), findsOneWidget);
    expect(find.byType(WorkoutSelectPage), findsNothing);
  });

  testWidgets('计划多时窗口限高并滚动，不撑破布局', (tester) async {
    for (var i = 1; i <= 8; i++) {
      await WorkoutPlanRepository().add(
        WorkoutPlan(
          name: '计划 $i',
          modules: const [
            WorkoutModule(
              type: WorkoutModuleType.run,
              unit: WorkoutModuleUnit.minutes,
              value: 10,
            ),
          ],
        ),
      );
    }
    await _pumpHome(tester);

    await tester.tap(find.text('计划'));
    await tester.pumpAndSettle();

    final window = tester.getSize(find.byType(PlanWindow));
    expect(window.height, lessThanOrEqualTo(176), reason: '窗口应限高 176');
    expect(find.text('计划 1'), findsOneWidget);
    expect(find.text('计划 8'), findsNothing, reason: '超出部分应滚动隐藏');

    await tester.drag(find.text('计划 1'), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('计划 8'), findsOneWidget);
  });
  testWidgets('管理入口打开模式选择页，返回后保留计划选择', (tester) async {
    await WorkoutPlanRepository().add(_intervalPlan);
    await _pumpHome(tester);

    await tester.tap(find.text('计划'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('间歇跑'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('管理'));
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutSelectPage), findsOneWidget);

    Navigator.of(tester.element(find.byType(WorkoutSelectPage))).pop();
    await tester.pumpAndSettle();

    expect(find.byType(PlanWindow), findsOneWidget);
    expect(find.text('开始训练'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });
}
