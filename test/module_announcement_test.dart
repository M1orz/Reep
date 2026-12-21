import 'package:flutter_test/flutter_test.dart';
import 'package:reep/models/workout_plan.dart';
import 'package:reep/services/module_announcement.dart';

void main() {
  group('moduleAnnouncementText', () {
    test('时间模块的中文播报', () {
      const warmUp = WorkoutModule(
        type: WorkoutModuleType.warmUp,
        unit: WorkoutModuleUnit.minutes,
        value: 3,
      );
      const rest = WorkoutModule(
        type: WorkoutModuleType.rest,
        unit: WorkoutModuleUnit.minutes,
        value: 1,
      );
      const coolDown = WorkoutModule(
        type: WorkoutModuleType.coolDown,
        unit: WorkoutModuleUnit.minutes,
        value: 2,
      );
      expect(moduleAnnouncementText(warmUp), '接下来是热身，3 分钟');
      expect(moduleAnnouncementText(rest), '接下来是休息，1 分钟');
      expect(moduleAnnouncementText(coolDown), '接下来是放松，2 分钟');
    });

    test('距离模块的中文播报', () {
      const run = WorkoutModule(
        type: WorkoutModuleType.run,
        unit: WorkoutModuleUnit.meters,
        value: 800,
      );
      expect(moduleAnnouncementText(run), '接下来是跑步，800 米');
    });

    test('小数目标的中文播报', () {
      const run = WorkoutModule(
        type: WorkoutModuleType.run,
        unit: WorkoutModuleUnit.minutes,
        value: 1.5,
      );
      expect(moduleAnnouncementText(run), '接下来是跑步，1.5 分钟');
    });
  });

  group('显示标签与 JSON 兼容', () {
    test('label 保持现有显示', () {
      const run = WorkoutModule(
        type: WorkoutModuleType.run,
        unit: WorkoutModuleUnit.meters,
        value: 800,
      );
      const warmUp = WorkoutModule(
        type: WorkoutModuleType.warmUp,
        unit: WorkoutModuleUnit.minutes,
        value: 3,
      );
      const coolDown = WorkoutModule(
        type: WorkoutModuleType.coolDown,
        unit: WorkoutModuleUnit.minutes,
        value: 1.5,
      );
      expect(run.label, '跑 800m');
      expect(warmUp.label, '热身 3min');
      expect(coolDown.label, '放松 1.5min');
    });

    test('JSON 仍按枚举下标序列化', () {
      const module = WorkoutModule(
        type: WorkoutModuleType.coolDown,
        unit: WorkoutModuleUnit.minutes,
        value: 2,
      );
      final json = module.toJson();
      expect(json['type'], WorkoutModuleType.coolDown.index);
      expect(json['unit'], WorkoutModuleUnit.minutes.index);
      expect(json['value'], 2);
      final restored = WorkoutModule.fromJson(json);
      expect(restored.label, module.label);
      expect(moduleAnnouncementText(restored), moduleAnnouncementText(module));
    });
  });

  group('NoopModuleAnnouncer', () {
    test('可重复调用且不抛出', () {
      const announcer = NoopModuleAnnouncer();
      const module = WorkoutModule(
        type: WorkoutModuleType.run,
        unit: WorkoutModuleUnit.meters,
        value: 800,
      );
      announcer.announce(module);
      announcer.stop();
      announcer.stop();
      announcer.dispose();
      announcer.dispose();
      announcer.announce(module);
    });
  });
}
