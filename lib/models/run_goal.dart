import '../utils/format.dart';

/// 目标数值格式化：整数不带小数点，小数最多两位并去掉尾随零。
///
/// 用于按钮、窗口输入与目标文案，保证「3」「7.5」这类值读起来干净。
String formatGoalValue(double value) {
  if (value == value.roundToDouble()) return value.round().toString();
  var text = value.toStringAsFixed(2);
  while (text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) text = text.substring(0, text.length - 1);
  return text;
}

/// 跑步目标：距离目标或时长目标。
///
/// 纯 Dart 模型，不依赖 Flutter，方便单独测试；判定逻辑集中在
/// [isReached]，跑步页据此在达成时自动结束。
sealed class RunGoal {
  const RunGoal();

  /// 距离目标，[kilometers] 单位公里。
  const factory RunGoal.distance(double kilometers) = DistanceGoal;

  /// 时长目标。
  const factory RunGoal.duration(Duration duration) = DurationGoal;

  /// 目标短描述，如「3 公里」「30 分钟」，用于开始按钮。
  String get shortLabel;

  /// 指标行的目标文案，如「目标 3 公里」。
  String get targetLabel => '目标 $shortLabel';

  /// 完成进度，0.0 ~ 1.0。
  double progress({required double distanceMeters, required Duration elapsed});

  /// 是否已达成。
  bool isReached({required double distanceMeters, required Duration elapsed});

  /// 剩余量文案，如「剩余 1.20 公里」「剩余 08:12」。
  String remainingLabel({
    required double distanceMeters,
    required Duration elapsed,
  });
}

/// 距离目标：跑够 [kilometers] 公里即完成。
final class DistanceGoal extends RunGoal {
  const DistanceGoal(this.kilometers);

  /// 目标距离，单位公里。
  final double kilometers;

  /// 目标距离，单位米。
  double get targetMeters => kilometers * 1000;

  @override
  String get shortLabel => '${formatGoalValue(kilometers)} 公里';

  @override
  double progress({required double distanceMeters, required Duration elapsed}) {
    if (targetMeters <= 0) return 1.0;
    return (distanceMeters / targetMeters).clamp(0.0, 1.0);
  }

  @override
  bool isReached({required double distanceMeters, required Duration elapsed}) =>
      distanceMeters >= targetMeters;

  @override
  String remainingLabel({
    required double distanceMeters,
    required Duration elapsed,
  }) {
    final remain = targetMeters - distanceMeters;
    return '剩余 ${formatDistance(remain < 0 ? 0 : remain)} 公里';
  }

  @override
  bool operator ==(Object other) =>
      other is DistanceGoal && other.kilometers == kilometers;

  @override
  int get hashCode => kilometers.hashCode;
}

/// 时长目标：跑够 [duration] 即完成；暂停时计时停止，进度自然停住。
final class DurationGoal extends RunGoal {
  const DurationGoal(this.duration);

  /// 目标时长。
  final Duration duration;

  @override
  String get shortLabel {
    final minutes = duration.inMinutes;
    if (minutes > 0) return '$minutes 分钟';
    return '${duration.inSeconds} 秒';
  }

  @override
  double progress({required double distanceMeters, required Duration elapsed}) {
    final target = duration.inMilliseconds;
    if (target <= 0) return 1.0;
    return (elapsed.inMilliseconds / target).clamp(0.0, 1.0);
  }

  @override
  bool isReached({required double distanceMeters, required Duration elapsed}) =>
      elapsed >= duration;

  @override
  String remainingLabel({
    required double distanceMeters,
    required Duration elapsed,
  }) {
    final remain = duration - elapsed;
    return '剩余 ${formatDuration(remain.isNegative ? Duration.zero : remain)}';
  }

  @override
  bool operator ==(Object other) =>
      other is DurationGoal && other.duration == duration;

  @override
  int get hashCode => duration.hashCode;
}
