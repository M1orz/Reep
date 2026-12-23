import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reep/models/workout_plan.dart';
import 'package:reep/pages/workout_select_page.dart';
import 'package:reep/services/workout_plan_file_codec.dart';
import 'package:reep/services/workout_plan_transfer.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeTransfer implements WorkoutPlanTransfer {
  _FakeTransfer({this.pickResult});

  WorkoutPlanImportResult? pickResult;
  WorkoutPlan? sharedPlan;

  @override
  Future<WorkoutPlanImportResult?> pickPlan() async => pickResult;

  @override
  Future<void> sharePlan(WorkoutPlan plan) async {
    sharedPlan = plan;
  }
}

const _plan = WorkoutPlan(
  name: 'verify-plan',
  modules: [
    WorkoutModule(
      type: WorkoutModuleType.run,
      unit: WorkoutModuleUnit.meters,
      value: 800,
    ),
  ],
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('empty plan list can import a validated plan', (tester) async {
    final transfer = _FakeTransfer(
      pickResult: const WorkoutPlanImportSuccess(_plan),
    );
    await tester.pumpWidget(
      MaterialApp(home: WorkoutSelectPage(transfer: transfer)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('导入训练计划'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('导入'), findsOneWidget);

    await tester.tap(find.text('导入'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('自定义训练'));
    await tester.pumpAndSettle();
    expect(find.text('verify-plan'), findsOneWidget);

    final saved = await WorkoutPlanRepository().load();
    expect(saved, hasLength(1));
    expect(saved.single.name, 'verify-plan');
    expect(saved.single.id, isNotNull);
  });

  testWidgets('invalid import does not write local plans', (tester) async {
    final transfer = _FakeTransfer(
      pickResult: const WorkoutPlanImportFailure('文件格式错误'),
    );
    await tester.pumpWidget(
      MaterialApp(home: WorkoutSelectPage(transfer: transfer)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('导入训练计划'));
    await tester.pumpAndSettle();
    expect(find.text('文件格式错误'), findsOneWidget);
    expect(await WorkoutPlanRepository().load(), isEmpty);
  });

  testWidgets('export menu shares the selected plan', (tester) async {
    final repository = WorkoutPlanRepository();
    final saved = await repository.add(_plan);
    final transfer = _FakeTransfer();
    await tester.pumpWidget(
      MaterialApp(
        home: WorkoutSelectPage(transfer: transfer, repository: repository),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('自定义训练'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pumpAndSettle();
    await tester.tap(find.text('导出分享'));
    await tester.pumpAndSettle();

    expect(transfer.sharedPlan, isNotNull);
    expect(transfer.sharedPlan!.id, saved.id);
    expect(transfer.sharedPlan!.contentEquals(saved), isTrue);
  });

  testWidgets('manage plans mode hides the free-run entry', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: WorkoutSelectPage(managePlans: true)),
    );
    await tester.pumpAndSettle();

    expect(find.text('管理训练计划'), findsOneWidget);
    expect(find.text('选择跑步模式'), findsNothing);
    expect(find.text('自由跑'), findsNothing);
    expect(find.text('无结构跑步，随意记录'), findsNothing);
    // 自定义训练与导入入口在计划管理页保持可用。
    expect(find.text('自定义训练'), findsOneWidget);
    expect(find.text('导入训练计划'), findsOneWidget);
  });

  testWidgets('default mode still offers the free-run entry', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WorkoutSelectPage()));
    await tester.pumpAndSettle();

    expect(find.text('选择跑步模式'), findsOneWidget);
    expect(find.text('自由跑'), findsOneWidget);
    expect(find.text('管理训练计划'), findsNothing);
  });
}
