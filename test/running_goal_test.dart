import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reep/models/run_goal.dart';
import 'package:reep/models/run_record.dart';
import 'package:reep/pages/running_page.dart';
import 'package:reep/pages/summary_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _geolocatorChannel = MethodChannel('flutter.baseflow.com/geolocator');
const _geolocatorEvents = MethodChannel(
  'flutter.baseflow.com/geolocator_updates',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    // 定位权限直接给 whileInUse，避免依赖真实插件。
    messenger.setMockMethodCallHandler(_geolocatorChannel, (call) async {
      switch (call.method) {
        case 'checkPermission':
        case 'requestPermission':
          return 2; // LocationPermission.whileInUse
        default:
          return null;
      }
    });
    // 不推真实 GPS：只让事件通道的 listen / cancel 正常返回。
    messenger.setMockMethodCallHandler(_geolocatorEvents, (call) async => null);

    // flutter_map 的瓦片缓存要走 path_provider；测试里没有原生实现。
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async =>
          call.method.contains('Cache') ||
              call.method.contains('Documents') ||
              call.method.contains('Support')
          ? Directory.systemTemp.path
          : null,
    );
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_geolocatorChannel, null);
    messenger.setMockMethodCallHandler(_geolocatorEvents, null);
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
  });

  testWidgets('时间目标达成后自动结束、保存记录并进入总结页', (tester) async {
    final repository = RunRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: RunningPage(
          repository: repository,
          goal: const RunGoal.duration(Duration(seconds: 1)),
        ),
      ),
    );
    // 等定位权限检查完成、计时器启动。
    await tester.pump();
    await tester.pump();

    expect(find.byType(RunningPage), findsOneWidget);
    expect(find.text('目标 1 秒'), findsOneWidget);
    expect(find.text('剩余 00:01'), findsOneWidget);

    // 计时器走满 1 秒即达成目标。
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.byType(SummaryPage), findsOneWidget);
    final records = await repository.load();
    expect(records, hasLength(1), reason: '目标达成只应保存一次记录');
    expect(records.single.distanceMeters, 0, reason: '目标达成时即使距离不足 10 米也要保存');
  });

  testWidgets('目标未达成时不自动结束，剩余量实时更新', (tester) async {
    final repository = RunRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: RunningPage(
          repository: repository,
          goal: const RunGoal.duration(Duration(seconds: 30)),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    await tester.pump(const Duration(seconds: 5));
    await tester.pump();

    expect(find.byType(RunningPage), findsOneWidget);
    expect(find.byType(SummaryPage), findsNothing);
    expect(find.text('剩余 00:25'), findsOneWidget);
    expect(await repository.load(), isEmpty);
  });

  testWidgets('目标未达成时手动结束，距离不足 10 米仍不保存', (tester) async {
    final repository = RunRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => RunningPage(
                      repository: repository,
                      goal: const RunGoal.duration(Duration(minutes: 30)),
                    ),
                  ),
                ),
                child: const Text('进入跑步页'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('进入跑步页'));
    await tester.pumpAndSettle();
    expect(find.byType(RunningPage), findsOneWidget);

    await tester.tap(find.text('暂停'));
    await tester.pump();
    await tester.tap(find.text('结束'));
    await tester.pumpAndSettle();

    expect(find.byType(RunningPage), findsNothing);
    expect(find.byType(SummaryPage), findsNothing);
    expect(await repository.load(), isEmpty);
  });
}
