import 'package:flutter_test/flutter_test.dart';
import 'package:reep/models/home_wheel_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HomeWheelConfig 解析与校验', () {
    test('默认顺序与既有轮盘一致', () {
      expect(kDefaultHomeWheelModes, [
        HomeRunMode.plan,
        HomeRunMode.free,
        HomeRunMode.distance,
        HomeRunMode.time,
      ]);
      expect(HomeWheelConfig.fromJson(null).modes, kDefaultHomeWheelModes);
      expect(
        HomeWheelConfig(kDefaultHomeWheelModes).modes,
        kDefaultHomeWheelModes,
      );
    });

    test('忽略未知与重复条目', () {
      expect(HomeWheelConfig.fromJson('["free","free","nope","plan"]').modes, [
        HomeRunMode.free,
        HomeRunMode.plan,
      ]);
      expect(
        HomeWheelConfig([
          HomeRunMode.plan,
          HomeRunMode.plan,
          HomeRunMode.time,
        ]).modes,
        [HomeRunMode.plan, HomeRunMode.time],
      );
      expect(HomeWheelConfig.fromJson('[null,1,"distance"]').modes, [
        HomeRunMode.distance,
      ]);
    });

    test('空或损坏的配置回退默认', () {
      const badInputs = [
        null,
        '',
        '   ',
        'not-json',
        '{"a":1}',
        '[]',
        '["zzz"]',
        '[null]',
        '[1,2,3]',
      ];
      for (final raw in badInputs) {
        expect(
          HomeWheelConfig.fromJson(raw).modes,
          kDefaultHomeWheelModes,
          reason: 'raw = $raw',
        );
      }
    });

    test('序列化往返保持顺序', () {
      final built = HomeWheelConfig([
        HomeRunMode.time,
        HomeRunMode.free,
        HomeRunMode.plan,
      ]);
      expect(built.toJson(), '["time","free","plan"]');
      expect(HomeWheelConfig.fromJson(built.toJson()), built);
    });

    test('配置对象按内容比较相等', () {
      final a = HomeWheelConfig([HomeRunMode.free, HomeRunMode.plan]);
      final b = HomeWheelConfig([HomeRunMode.free, HomeRunMode.plan]);
      final c = HomeWheelConfig([HomeRunMode.plan, HomeRunMode.free]);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
    });
  });

  group('持久化', () {
    test('保存后可读回，键名为 reep_home_wheel_modes_v1', () async {
      SharedPreferences.setMockInitialValues({});
      await saveHomeWheelConfig(
        HomeWheelConfig([HomeRunMode.distance, HomeRunMode.plan]),
      );

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(kHomeWheelModesKey), '["distance","plan"]');
      expect((await loadHomeWheelConfig()).modes, [
        HomeRunMode.distance,
        HomeRunMode.plan,
      ]);
    });

    test('没有配置时读到默认顺序', () async {
      SharedPreferences.setMockInitialValues({});
      expect((await loadHomeWheelConfig()).modes, kDefaultHomeWheelModes);
    });

    test('损坏的配置读到默认顺序', () async {
      SharedPreferences.setMockInitialValues({kHomeWheelModesKey: '{{{'});
      expect((await loadHomeWheelConfig()).modes, kDefaultHomeWheelModes);
    });
  });
}
