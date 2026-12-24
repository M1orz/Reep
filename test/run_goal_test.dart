import 'package:flutter_test/flutter_test.dart';
import 'package:reep/models/run_goal.dart';

void main() {
  group('formatGoalValue', () {
    test('整数不带小数点，小数最多两位并去尾随零', () {
      expect(formatGoalValue(3), '3');
      expect(formatGoalValue(3.0), '3');
      expect(formatGoalValue(7.5), '7.5');
      expect(formatGoalValue(2.50), '2.5');
      expect(formatGoalValue(0.05), '0.05');
    });
  });

  group('距离目标', () {
    test('达到目标距离即完成', () {
      const goal = RunGoal.distance(3);
      expect(
        goal.isReached(distanceMeters: 2999, elapsed: Duration.zero),
        isFalse,
      );
      expect(
        goal.isReached(distanceMeters: 3000, elapsed: Duration.zero),
        isTrue,
      );
      expect(
        goal.isReached(distanceMeters: 3500, elapsed: Duration.zero),
        isTrue,
      );
    });

    test('进度按距离折算并夹在 0~1', () {
      const goal = RunGoal.distance(3);
      expect(
        goal.progress(distanceMeters: 1500, elapsed: Duration.zero),
        closeTo(0.5, 1e-9),
      );
      expect(goal.progress(distanceMeters: 0, elapsed: Duration.zero), 0);
      expect(goal.progress(distanceMeters: 99999, elapsed: Duration.zero), 1);
    });

    test('与时间无关：跑再久没到距离就不算完成', () {
      const goal = RunGoal.distance(3);
      expect(
        goal.isReached(distanceMeters: 100, elapsed: const Duration(hours: 5)),
        isFalse,
      );
    });

    test('文案', () {
      const goal = RunGoal.distance(3);
      expect(goal.shortLabel, '3 公里');
      expect(goal.targetLabel, '目标 3 公里');
      expect(
        goal.remainingLabel(distanceMeters: 800, elapsed: Duration.zero),
        '剩余 2.20 公里',
      );
      expect(
        goal.remainingLabel(distanceMeters: 3000, elapsed: Duration.zero),
        '剩余 0.00 公里',
      );
    });

    test('小数目标', () {
      const goal = RunGoal.distance(2.5);
      expect(goal.shortLabel, '2.5 公里');
      expect(
        goal.isReached(distanceMeters: 2500, elapsed: Duration.zero),
        isTrue,
      );
      expect(
        goal.isReached(distanceMeters: 2499, elapsed: Duration.zero),
        isFalse,
      );
    });

    test('相等性', () {
      expect(const RunGoal.distance(5), const RunGoal.distance(5));
      expect(const RunGoal.distance(5), isNot(const RunGoal.distance(3)));
      expect(const RunGoal.distance(5), isA<DistanceGoal>());
    });
  });

  group('时长目标', () {
    test('达到目标时长即完成，与距离无关', () {
      const goal = RunGoal.duration(Duration(minutes: 30));
      expect(
        goal.isReached(distanceMeters: 0, elapsed: const Duration(seconds: 29)),
        isFalse,
      );
      expect(
        goal.isReached(distanceMeters: 0, elapsed: const Duration(minutes: 30)),
        isTrue,
      );
      expect(
        goal.isReached(
          distanceMeters: 100000,
          elapsed: const Duration(minutes: 31),
        ),
        isTrue,
      );
    });

    test('进度按时长折算并夹在 0~1', () {
      const goal = RunGoal.duration(Duration(minutes: 10));
      expect(
        goal.progress(
          distanceMeters: 99999,
          elapsed: const Duration(minutes: 5),
        ),
        closeTo(0.5, 1e-9),
      );
      expect(goal.progress(distanceMeters: 0, elapsed: Duration.zero), 0);
      expect(
        goal.progress(distanceMeters: 0, elapsed: const Duration(hours: 1)),
        1,
      );
    });

    test('文案', () {
      const goal = RunGoal.duration(Duration(minutes: 30));
      expect(goal.shortLabel, '30 分钟');
      expect(goal.targetLabel, '目标 30 分钟');
      expect(
        goal.remainingLabel(
          distanceMeters: 0,
          elapsed: const Duration(minutes: 18),
        ),
        '剩余 12:00',
      );
      expect(
        goal.remainingLabel(
          distanceMeters: 0,
          elapsed: const Duration(minutes: 40),
        ),
        '剩余 00:00',
      );
    });

    test('相等性', () {
      expect(
        const RunGoal.duration(Duration(minutes: 20)),
        const RunGoal.duration(Duration(minutes: 20)),
      );
      expect(
        const RunGoal.duration(Duration(minutes: 20)),
        isNot(const RunGoal.duration(Duration(minutes: 30))),
      );
      expect(
        const RunGoal.duration(Duration(minutes: 20)),
        isA<DurationGoal>(),
      );
    });
  });
}
