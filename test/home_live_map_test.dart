import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:reep/models/run_record.dart';
import 'package:reep/pages/home_page.dart';
import 'package:reep/pages/running_page.dart';
import 'package:reep/services/home_location_controller.dart';
import 'package:reep/widgets/live_location_map.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 首页地图的实际占位：宽 50%、高 36%，约 18% 屏幕面积。
const _phoneSize = Size(1080, 2400);
const _dpr = 3.0;

class _FakeLocationSource implements HomeLocationSource {
  _FakeLocationSource({
    this.permission = LocationPermission.whileInUse,
    this.requestResult = LocationPermission.whileInUse,
  });

  LocationPermission permission;
  LocationPermission requestResult;
  final StreamController<Position> positions =
      StreamController<Position>.broadcast();
  int requestPermissionCalls = 0;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    requestPermissionCalls++;
    permission = requestResult;
    return permission;
  }

  @override
  Future<Position?> lastKnownPosition() async => null;

  @override
  Stream<Position> positionStream() => positions.stream;

  @override
  Future<bool> openAppSettings() async => true;
}

Future<void> _pumpMap(WidgetTester tester, _FakeLocationSource source) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: _phoneSize.width * 0.5,
            height: _phoneSize.height * 0.36,
            child: LiveLocationMap(source: source),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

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

  testWidgets('首页地图贴右上角、低于头部且不挡内容点击', (tester) async {
    tester.view.physicalSize = _phoneSize;
    tester.view.devicePixelRatio = _dpr;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(home: HomePage(repository: RunRepository())),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final screen = tester.getSize(find.byType(Scaffold));
    final map = tester.getRect(find.byType(LiveLocationMap));
    final header = tester.getRect(find.text('REEP'));

    expect(map.right, screen.width, reason: '地图应贴右边缘');
    expect(map.top, greaterThanOrEqualTo(header.bottom), reason: '地图应低于头部');
    final areaRatio = (map.width * map.height) / (screen.width * screen.height);
    expect(areaRatio, inInclusiveRange(0.15, 0.30), reason: '地图应占 15%–25%');

    // 起跑按钮位于地图下方，点击仍要正常工作。
    final startLabel = find.text('开始跑步');
    final labelRect = tester.getRect(startLabel);
    expect(
      labelRect.top,
      greaterThanOrEqualTo(map.bottom),
      reason: '起跑按钮应位于地图下方',
    );
    final bottomRatio = (screen.height - labelRect.bottom) / screen.height;
    expect(
      bottomRatio,
      inInclusiveRange(0.05, 0.12),
      reason: '起跑按钮应位于屏幕底部约 10% 区域',
    );

    await tester.tap(startLabel);
    await tester.pumpAndSettle();
    expect(find.byType(RunningPage), findsOneWidget);
  });

  testWidgets('定位提示在小地图内完整显示并可点击', (tester) async {
    final source = _FakeLocationSource(
      permission: LocationPermission.denied,
      requestResult: LocationPermission.denied,
    );
    addTearDown(() => source.positions.close());

    await _pumpMap(tester, source);

    expect(find.text('定位未开启'), findsOneWidget);
    expect(find.text('开启定位'), findsOneWidget);
    expect(find.text('去设置'), findsOneWidget);

    final mapRect = tester.getRect(find.byType(LiveLocationMap));
    for (final text in ['定位未开启', '开启定位', '去设置']) {
      final rect = tester.getRect(find.text(text));
      expect(mapRect.contains(rect.topLeft), isTrue, reason: '$text 左上角越界');
      expect(mapRect.contains(rect.bottomRight), isTrue, reason: '$text 右下角越界');
    }

    final before = source.requestPermissionCalls;
    await tester.tap(find.text('开启定位'));
    await tester.pump();
    expect(source.requestPermissionCalls, greaterThan(before));
  });

  testWidgets('定位服务异常的长文案不会撑破小地图', (tester) async {
    final source = _FakeLocationSource();
    addTearDown(() => source.positions.close());

    await _pumpMap(tester, source);
    source.positions.addError(const LocationServiceDisabledException());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('请先打开手机定位服务'), findsOneWidget);
    expect(find.text('去设置'), findsOneWidget);

    final mapRect = tester.getRect(find.byType(LiveLocationMap));
    final message = tester.getRect(find.text('请先打开手机定位服务'));
    final action = tester.getRect(find.text('去设置'));
    expect(mapRect.contains(message.topLeft), isTrue);
    expect(mapRect.contains(message.bottomRight), isTrue);
    expect(mapRect.contains(action.topLeft), isTrue);
    expect(mapRect.contains(action.bottomRight), isTrue);
  });
}
