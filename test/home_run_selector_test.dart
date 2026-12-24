import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reep/models/home_wheel_config.dart';
import 'package:reep/models/run_goal.dart';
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
    final windowRect = tester.getRect(find.byType(PlanWindow));
    final selectorRect = tester.getRect(find.byType(RunModeSelector));
    expect(
      windowRect.bottom,
      lessThanOrEqualTo(selectorRect.top),
      reason: '计划浮窗应位于轮盘上方',
    );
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
  testWidgets('横向滑动可在计划与自由跑之间切换', (tester) async {
    await WorkoutPlanRepository().add(_intervalPlan);
    await _pumpHome(tester);

    expect(_modeOf(tester), HomeRunMode.free);
    final size = tester.getSize(find.byType(RunModeSelector));
    expect(size.height, inInclusiveRange(54, 72), reason: '转盘高度应在 54-72 之间');

    // 自由跑在中间时，向右拖动转到左侧的「计划」。
    await tester.drag(find.byType(RunModeSelector), const Offset(150, 0));
    await tester.pumpAndSettle();

    expect(_modeOf(tester), HomeRunMode.plan);
    expect(find.byType(PlanWindow), findsOneWidget);

    // 计划在中间时，向左拖动回到「自由跑」。
    await tester.drag(find.byType(RunModeSelector), const Offset(-150, 0));
    await tester.pumpAndSettle();

    expect(_modeOf(tester), HomeRunMode.free);
    expect(find.byType(PlanWindow), findsNothing);
  });

  testWidgets('计划居中时点按侧边的自由跑可切回', (tester) async {
    await WorkoutPlanRepository().add(_intervalPlan);
    await _pumpHome(tester);

    await tester.tap(find.text('计划'));
    await tester.pumpAndSettle();
    expect(_modeOf(tester), HomeRunMode.plan);

    await tester.tap(find.text('自由跑'));
    await tester.pumpAndSettle();

    expect(_modeOf(tester), HomeRunMode.free);
    expect(find.byType(PlanWindow), findsNothing);
    expect(find.text('开始跑步'), findsOneWidget);
  });

  testWidgets('距离模式展示目标窗口，默认 3 公里且窗口在轮盘上方', (tester) async {
    await _pumpHome(tester);

    await tester.tap(find.text('距离'));
    await tester.pumpAndSettle();

    expect(_modeOf(tester), HomeRunMode.distance);
    expect(find.byType(GoalWindow), findsOneWidget);
    expect(find.byType(PlanWindow), findsNothing);
    expect(find.text('目标距离'), findsOneWidget);
    expect(find.text('开始 3 公里'), findsOneWidget);

    // 目标窗口与计划窗口同占一块固定区域：在轮盘上方，不推动轮盘和按钮。
    final windowRect = tester.getRect(find.byType(GoalWindow));
    final selectorRect = tester.getRect(find.byType(RunModeSelector));
    final buttonRect = tester.getRect(find.text('开始 3 公里'));
    expect(windowRect.bottom, lessThanOrEqualTo(selectorRect.top));
    expect(selectorRect.height, 64);
    expect(selectorRect.bottom, lessThan(buttonRect.top));
  });

  testWidgets('距离预设与手动输入都会更新开始按钮', (tester) async {
    await _pumpHome(tester);
    await tester.tap(find.text('距离'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('5 公里'));
    await tester.pumpAndSettle();
    expect(find.text('开始 5 公里'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '5',
    );

    await tester.enterText(find.byType(TextField), '7.5');
    await tester.pump();
    expect(find.text('开始 7.5 公里'), findsOneWidget);
  });

  testWidgets('时间模式默认 30 分钟，预设 60 生效', (tester) async {
    await _pumpHome(tester);
    // 「时间」在自由跑右侧两格，先转到相邻的「距离」再点「时间」。
    await tester.tap(find.text('距离'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('时间'));
    await tester.pumpAndSettle();

    expect(_modeOf(tester), HomeRunMode.time);
    expect(find.byType(GoalWindow), findsOneWidget);
    expect(find.byType(PlanWindow), findsNothing);
    expect(find.text('目标时长'), findsOneWidget);
    expect(find.text('开始 30 分钟'), findsOneWidget);

    await tester.tap(find.text('60 分钟'));
    await tester.pumpAndSettle();
    expect(find.text('开始 60 分钟'), findsOneWidget);
  });

  testWidgets('目标跑把 RunGoal 带进跑步页且不带训练计划', (tester) async {
    await WorkoutPlanRepository().add(_intervalPlan);
    await _pumpHome(tester);
    await tester.tap(find.text('距离'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10 公里'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('开始 10 公里'));
    await tester.pumpAndSettle();

    final page = tester.widget<RunningPage>(find.byType(RunningPage));
    expect(page.workoutPlan, isNull);
    expect(page.goal, isA<DistanceGoal>());
    expect((page.goal! as DistanceGoal).kilometers, 10);
  });

  testWidgets('右上角编辑按钮打开轮盘设置，取消不改动配置', (tester) async {
    await _pumpHome(tester);

    expect(find.text('编辑'), findsOneWidget);
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();

    expect(find.text('轮盘设置'), findsOneWidget);
    expect(find.text('已启用'), findsOneWidget);
    expect(find.text('可添加'), findsNothing, reason: '默认四个模块都已启用');
    expect(find.text('取消'), findsOneWidget);
    expect(find.text('完成'), findsOneWidget);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect(find.text('轮盘设置'), findsNothing);
    expect(
      tester.widget<RunModeSelector>(find.byType(RunModeSelector)).modes,
      kDefaultHomeWheelModes,
    );
  });

  testWidgets('可下移模块，完成后写入本地并更新轮盘', (tester) async {
    await _pumpHome(tester);

    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();

    final planRow = find.byKey(const ValueKey('wheel-row-plan'));
    await tester.tap(
      find.descendant(
        of: planRow,
        matching: find.byIcon(Icons.keyboard_arrow_down_rounded),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    await tester.pump();

    const expected = [
      HomeRunMode.free,
      HomeRunMode.plan,
      HomeRunMode.distance,
      HomeRunMode.time,
    ];
    expect(
      tester.widget<RunModeSelector>(find.byType(RunModeSelector)).modes,
      expected,
    );

    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(kHomeWheelModesKey),
      '["free","plan","distance","time"]',
    );
  });

  testWidgets('移除最后一个模块时给出提示且不移除', (tester) async {
    SharedPreferences.setMockInitialValues({kHomeWheelModesKey: '["free"]'});
    await _pumpHome(tester);

    expect(tester.widget<RunModeSelector>(find.byType(RunModeSelector)).modes, [
      HomeRunMode.free,
    ]);

    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();

    final row = find.byKey(const ValueKey('wheel-row-free'));
    await tester.tap(
      find.descendant(
        of: row,
        matching: find.byIcon(Icons.remove_circle_outline_rounded),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('至少保留一个模块'), findsWidgets);
    expect(find.byKey(const ValueKey('wheel-row-free')), findsOneWidget);

    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();

    expect(tester.widget<RunModeSelector>(find.byType(RunModeSelector)).modes, [
      HomeRunMode.free,
    ]);

    // 关掉 SnackBar 自带的计时器，避免测试收尾时报未结束的 Timer。
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('移除计划后选中项回退并清掉已选计划', (tester) async {
    await WorkoutPlanRepository().add(_intervalPlan);
    await _pumpHome(tester);

    await tester.tap(find.text('计划'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('间歇跑'));
    await tester.pumpAndSettle();
    expect(find.text('开始训练'), findsOneWidget);

    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('wheel-row-plan')),
        matching: find.byIcon(Icons.remove_circle_outline_rounded),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    await tester.pump();

    expect(find.byType(PlanWindow), findsNothing);
    expect(find.text('开始训练'), findsNothing);
    expect(_modeOf(tester), HomeRunMode.free);
    expect(find.text('开始跑步'), findsOneWidget);
    expect(find.text('间歇跑'), findsNothing);
  });

  testWidgets('当前模块被移除时选中第一个剩余模块', (tester) async {
    await _pumpHome(tester);

    await tester.tap(find.text('距离'));
    await tester.pumpAndSettle();
    expect(_modeOf(tester), HomeRunMode.distance);

    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('wheel-row-distance')),
        matching: find.byIcon(Icons.remove_circle_outline_rounded),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    await tester.pump();

    expect(_modeOf(tester), HomeRunMode.plan);
    expect(find.byType(GoalWindow), findsNothing);
    expect(find.byType(PlanWindow), findsOneWidget);
    expect(find.text('请选择计划'), findsOneWidget);
  });

  testWidgets('轮盘按配置顺序排列且选中项停在中间', (tester) async {
    SharedPreferences.setMockInitialValues({
      kHomeWheelModesKey: '["time","plan","free"]',
    });
    await _pumpHome(tester);
    await tester.pumpAndSettle();

    final selector = tester.widget<RunModeSelector>(
      find.byType(RunModeSelector),
    );
    expect(selector.modes, [
      HomeRunMode.time,
      HomeRunMode.plan,
      HomeRunMode.free,
    ]);
    expect(_modeOf(tester), HomeRunMode.free);
    expect(find.text('距离'), findsNothing, reason: '被移除的模块不应出现');

    // 「自由跑」是第 3 页（index 2），应停在轮盘中间而不是按枚举下标。
    final textCenter = tester.getCenter(find.text('自由跑'));
    final wheelCenter = tester.getCenter(find.byType(RunModeSelector));
    expect(
      (textCenter.dx - wheelCenter.dx).abs(),
      lessThan(4),
      reason: '选中项应居中',
    );
  });
}
