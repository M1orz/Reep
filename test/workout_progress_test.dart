import 'package:flutter_test/flutter_test.dart';
import 'package:reep/models/workout_plan.dart';
import 'package:reep/services/workout_progress.dart';

WorkoutPlan _plan(List<WorkoutModule> modules) =>
    WorkoutPlan(name: '测试计划', modules: modules);

const _warmUp3 = WorkoutModule(
  type: WorkoutModuleType.warmUp,
  unit: WorkoutModuleUnit.minutes,
  value: 3,
);
const _run800 = WorkoutModule(
  type: WorkoutModuleType.run,
  unit: WorkoutModuleUnit.meters,
  value: 800,
);
const _rest1 = WorkoutModule(
  type: WorkoutModuleType.rest,
  unit: WorkoutModuleUnit.minutes,
  value: 1,
);

void main() {
  final t0 = DateTime(2026, 1, 1, 8);

  group('WorkoutProgress', () {
    test('首个模块在 start 时只发一次事件', () {
      final starts = <ModuleStart>[];
      final progress = WorkoutProgress.start(
        _plan([_warmUp3]),
        now: t0,
        distanceMeters: 0,
        onModuleStart: starts.add,
      );

      expect(starts, hasLength(1));
      expect(starts.single.index, 0);
      expect(starts.single.module, same(_warmUp3));
      expect(progress.currentIndex, 0);
      expect(progress.isFinished, isFalse);
    });

    test('后续模块完成时各只发一次事件，重复回调不重复触发', () {
      final starts = <ModuleStart>[];
      final progress = WorkoutProgress.start(
        _plan([_warmUp3, _run800, _rest1]),
        now: t0,
        distanceMeters: 0,
        onModuleStart: starts.add,
      );
      expect(starts, hasLength(1));

      progress.advance(
        source: ModuleAdvanceSource.ticker,
        now: t0.add(const Duration(seconds: 180)),
        distanceMeters: 0,
      );
      expect(starts, hasLength(2));
      expect(starts[1].index, 1);

      progress.advance(
        source: ModuleAdvanceSource.ticker,
        now: t0.add(const Duration(seconds: 180)),
        distanceMeters: 0,
      );
      expect(starts, hasLength(2));

      progress.advance(
        source: ModuleAdvanceSource.gpsDistance,
        now: t0.add(const Duration(seconds: 181)),
        distanceMeters: 800,
      );
      expect(starts, hasLength(3));
      expect(starts[2].index, 2);

      progress.advance(
        source: ModuleAdvanceSource.gpsDistance,
        now: t0.add(const Duration(seconds: 182)),
        distanceMeters: 800,
      );
      expect(starts, hasLength(3));
      expect(progress.currentIndex, 2);
    });

    test('模块完成后的基线重置，重复推进不会跳过下一个模块', () {
      final timeStarts = <ModuleStart>[];
      final timeProgress = WorkoutProgress.start(
        _plan([
          const WorkoutModule(
            type: WorkoutModuleType.warmUp,
            unit: WorkoutModuleUnit.minutes,
            value: 1,
          ),
          _rest1,
        ]),
        now: t0,
        distanceMeters: 0,
        onModuleStart: timeStarts.add,
      );
      timeProgress.advance(
        source: ModuleAdvanceSource.ticker,
        now: t0.add(const Duration(seconds: 60)),
        distanceMeters: 0,
      );
      expect(timeStarts, hasLength(2));
      timeProgress.advance(
        source: ModuleAdvanceSource.ticker,
        now: t0.add(const Duration(seconds: 60)),
        distanceMeters: 0,
      );
      expect(timeProgress.currentIndex, 1);

      final distStarts = <ModuleStart>[];
      final distProgress = WorkoutProgress.start(
        _plan([
          _run800,
          const WorkoutModule(
            type: WorkoutModuleType.run,
            unit: WorkoutModuleUnit.meters,
            value: 400,
          ),
        ]),
        now: t0,
        distanceMeters: 0,
        onModuleStart: distStarts.add,
      );
      distProgress.advance(
        source: ModuleAdvanceSource.gpsDistance,
        now: t0.add(const Duration(seconds: 30)),
        distanceMeters: 800,
      );
      expect(distStarts, hasLength(2));
      distProgress.advance(
        source: ModuleAdvanceSource.gpsDistance,
        now: t0.add(const Duration(seconds: 31)),
        distanceMeters: 800,
      );
      expect(distProgress.currentIndex, 1);
    });

    test('暂停恢复不重新发出模块事件', () {
      final starts = <ModuleStart>[];
      final progress = WorkoutProgress.start(
        _plan([_warmUp3, _run800]),
        now: t0,
        distanceMeters: 0,
        onModuleStart: starts.add,
      );
      expect(starts, hasLength(1));

      progress.advance(
        source: ModuleAdvanceSource.ticker,
        now: t0.add(const Duration(seconds: 120)),
        distanceMeters: 0,
      );
      expect(starts, hasLength(1));

      progress.markResumed(
        now: t0.add(const Duration(seconds: 150)),
        distanceMeters: 0,
      );
      expect(starts, hasLength(1));

      progress.advance(
        source: ModuleAdvanceSource.ticker,
        now: t0.add(const Duration(seconds: 270)),
        distanceMeters: 0,
      );
      expect(starts, hasLength(1));
      expect(progress.currentIndex, 0);

      progress.advance(
        source: ModuleAdvanceSource.ticker,
        now: t0.add(const Duration(seconds: 330)),
        distanceMeters: 0,
      );
      expect(starts, hasLength(2));
      expect(progress.currentIndex, 1);
    });

    test('时间模块只由 ticker 推进，距离模块只由 GPS 推进', () {
      final timeStarts = <ModuleStart>[];
      final timeProgress = WorkoutProgress.start(
        _plan([_warmUp3]),
        now: t0,
        distanceMeters: 0,
        onModuleStart: timeStarts.add,
      );
      timeProgress.advance(
        source: ModuleAdvanceSource.gpsDistance,
        now: t0.add(const Duration(seconds: 10000)),
        distanceMeters: 99999,
      );
      expect(timeProgress.currentIndex, 0);
      expect(timeStarts, hasLength(1));
      timeProgress.advance(
        source: ModuleAdvanceSource.ticker,
        now: t0.add(const Duration(seconds: 180)),
        distanceMeters: 99999,
      );
      expect(timeProgress.isFinished, isTrue);
      expect(timeStarts, hasLength(1));

      final distStarts = <ModuleStart>[];
      final distProgress = WorkoutProgress.start(
        _plan([_run800]),
        now: t0,
        distanceMeters: 0,
        onModuleStart: distStarts.add,
      );
      distProgress.advance(
        source: ModuleAdvanceSource.ticker,
        now: t0.add(const Duration(seconds: 100000)),
        distanceMeters: 0,
      );
      expect(distProgress.currentIndex, 0);
      distProgress.advance(
        source: ModuleAdvanceSource.gpsDistance,
        now: t0.add(const Duration(seconds: 10)),
        distanceMeters: 799,
      );
      expect(distProgress.currentIndex, 0);
      distProgress.advance(
        source: ModuleAdvanceSource.gpsDistance,
        now: t0.add(const Duration(seconds: 11)),
        distanceMeters: 800,
      );
      expect(distProgress.isFinished, isTrue);
      expect(distStarts, hasLength(1));
    });

    test('计划结束后不再发出事件', () {
      final starts = <ModuleStart>[];
      final progress = WorkoutProgress.start(
        _plan([_warmUp3]),
        now: t0,
        distanceMeters: 0,
        onModuleStart: starts.add,
      );
      progress.advance(
        source: ModuleAdvanceSource.ticker,
        now: t0.add(const Duration(seconds: 180)),
        distanceMeters: 0,
      );
      expect(progress.isFinished, isTrue);
      expect(starts, hasLength(1));

      progress.advance(
        source: ModuleAdvanceSource.ticker,
        now: t0.add(const Duration(seconds: 600)),
        distanceMeters: 0,
      );
      progress.advance(
        source: ModuleAdvanceSource.gpsDistance,
        now: t0.add(const Duration(seconds: 601)),
        distanceMeters: 5000,
      );
      progress.markResumed(now: t0.add(const Duration(seconds: 602)), distanceMeters: 5000);
      expect(starts, hasLength(1));
    });
  });
}
