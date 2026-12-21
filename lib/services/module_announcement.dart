import '../models/workout_plan.dart';

/// 模块播报能力的最小端口。实现必须同步返回且不抛出异常。
abstract interface class ModuleAnnouncer {
  /// 排队播报一个模块，不等待音频结束。
  void announce(WorkoutModule module);

  /// 停止正在播报和尚未播报的内容；可重复调用。
  void stop();

  /// 释放底层引擎；可重复调用，stop() 之后仍可调用。
  void dispose();
}

/// 默认实现：自由跑、单元测试和权限失败路径使用。
class NoopModuleAnnouncer implements ModuleAnnouncer {
  const NoopModuleAnnouncer();

  @override
  void announce(WorkoutModule module) {}

  @override
  void stop() {}

  @override
  void dispose() {}
}

/// 模块播报文本，如 "接下来是热身，3 分钟"、"接下来是跑步，800 米"。
String moduleAnnouncementText(WorkoutModule module) =>
    '接下来是${module.type.voiceLabel}，${module.voiceTarget}';
