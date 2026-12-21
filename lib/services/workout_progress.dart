import 'package:flutter/foundation.dart';

import '../models/workout_plan.dart';

/// 一次模块激活事件；index 为 0 基下标。
@immutable
class ModuleStart {
  const ModuleStart({required this.index, required this.module});

  final int index;
  final WorkoutModule module;
}

typedef ModuleStartHandler = void Function(ModuleStart start);

/// 模块推进的来源。
enum ModuleAdvanceSource { ticker, gpsDistance }

/// 判断模块是否达到目标。目标不大于 0 的维度永不完成。
bool moduleIsComplete(
  WorkoutModule module, {
  required double elapsedSeconds,
  required double distanceMeters,
}) {
  final duration = module.durationSeconds;
  final distance = module.distanceMeters;
  if (duration > 0 && elapsedSeconds >= duration) return true;
  if (distance > 0 && distanceMeters >= distance) return true;
  return false;
}

/// 训练计划游标：持有当前模块下标与模块内时间/距离基线，
/// 是这些状态的唯一写入者，并在模块切换时同步发出 [ModuleStart]。
class WorkoutProgress {
  WorkoutProgress._(this._plan, this._onModuleStart);

  /// 创建游标并同步发出第一个模块的 [ModuleStart]。
  factory WorkoutProgress.start(
    WorkoutPlan plan, {
    required DateTime now,
    required double distanceMeters,
    required ModuleStartHandler onModuleStart,
  }) {
    if (plan.modules.isEmpty) {
      throw ArgumentError('plan.modules must not be empty');
    }
    final progress = WorkoutProgress._(plan, onModuleStart);
    progress._moduleStartedAt = now;
    progress._moduleStartDistance = distanceMeters;
    onModuleStart(ModuleStart(index: 0, module: plan.modules.first));
    return progress;
  }

  final WorkoutPlan _plan;
  final ModuleStartHandler _onModuleStart;

  int _currentIndex = 0;
  DateTime _moduleStartedAt = DateTime(0);
  double _moduleStartDistance = 0;

  int get currentIndex => _currentIndex;

  bool get hasCurrent => _currentIndex < _plan.modules.length;

  bool get isFinished => !hasCurrent;

  /// 唯一的模块推进入口；计时器和 GPS 都调用它。
  /// 只有来源与当前模块的计量单位匹配且达到目标时才切换下标，
  /// 下标切换后重复调用不会再次发出事件。
  void advance({
    required ModuleAdvanceSource source,
    required DateTime now,
    required double distanceMeters,
  }) {
    if (!hasCurrent) return;
    final module = _plan.modules[_currentIndex];

    final sourceMatches = switch (source) {
      ModuleAdvanceSource.ticker =>
        module.unit == WorkoutModuleUnit.minutes,
      ModuleAdvanceSource.gpsDistance =>
        module.unit == WorkoutModuleUnit.meters,
    };
    if (!sourceMatches) return;

    final elapsedSeconds = now
        .difference(_moduleStartedAt)
        .inSeconds
        .toDouble();
    final moduleDistance = distanceMeters - _moduleStartDistance;
    if (!moduleIsComplete(
      module,
      elapsedSeconds: elapsedSeconds,
      distanceMeters: moduleDistance,
    )) {
      return;
    }

    _currentIndex += 1;
    if (!hasCurrent) return;
    _moduleStartedAt = now;
    _moduleStartDistance = distanceMeters;
    _onModuleStart(
      ModuleStart(index: _currentIndex, module: _plan.modules[_currentIndex]),
    );
  }

  /// 恢复跑步时重置当前模块基线；不发出 [ModuleStart]。
  void markResumed({
    required DateTime now,
    required double distanceMeters,
  }) {
    if (!hasCurrent) return;
    _moduleStartedAt = now;
    _moduleStartDistance = distanceMeters;
  }
}
