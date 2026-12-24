import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// 首页轮盘可选的模块。
///
/// 枚举名即持久化格式：`plan` / `free` / `distance` / `time`。
enum HomeRunMode { plan, free, distance, time }

/// 轮盘配置在 SharedPreferences 中的键。
const String kHomeWheelModesKey = 'reep_home_wheel_modes_v1';

/// 默认顺序：与未配置时的既有行为完全一致。
const List<HomeRunMode> kDefaultHomeWheelModes = [
  HomeRunMode.plan,
  HomeRunMode.free,
  HomeRunMode.distance,
  HomeRunMode.time,
];

/// 按 [HomeRunMode.name] 解析；未知名称返回 null。
HomeRunMode? homeRunModeByName(String? name) {
  if (name == null) return null;
  for (final mode in HomeRunMode.values) {
    if (mode.name == name) return mode;
  }
  return null;
}

/// 规范化模块列表：忽略 null / 未知项与重复项。
///
/// 结果为空（配置缺失、损坏或全部非法）时回退到 [kDefaultHomeWheelModes]。
List<HomeRunMode> normalizeHomeWheelModes(Iterable<HomeRunMode?> modes) {
  final seen = <HomeRunMode>{};
  final result = <HomeRunMode>[];
  for (final mode in modes) {
    if (mode == null) continue;
    if (seen.add(mode)) result.add(mode);
  }
  if (result.isEmpty) return List<HomeRunMode>.of(kDefaultHomeWheelModes);
  return result;
}

/// 轮盘配置：启用的模块及其顺序，顺序即轮盘从左到右的页面顺序。
class HomeWheelConfig {
  HomeWheelConfig(Iterable<HomeRunMode?> modes)
    : modes = List<HomeRunMode>.unmodifiable(normalizeHomeWheelModes(modes));

  /// 从持久化的 JSON 解析；任何异常或非法内容都回退默认配置。
  factory HomeWheelConfig.fromJson(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return HomeWheelConfig(kDefaultHomeWheelModes);
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return HomeWheelConfig(kDefaultHomeWheelModes);
      return HomeWheelConfig(
        decoded.map(
          (entry) => homeRunModeByName(entry is String ? entry : null),
        ),
      );
    } catch (_) {
      return HomeWheelConfig(kDefaultHomeWheelModes);
    }
  }

  final List<HomeRunMode> modes;

  bool contains(HomeRunMode mode) => modes.contains(mode);

  String toJson() => jsonEncode([for (final mode in modes) mode.name]);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! HomeWheelConfig || other.modes.length != modes.length) {
      return false;
    }
    for (var i = 0; i < modes.length; i++) {
      if (other.modes[i] != modes[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(modes);

  @override
  String toString() =>
      'HomeWheelConfig(${modes.map((m) => m.name).join(', ')})';
}

/// 读取轮盘配置；读取失败时回退默认配置。
Future<HomeWheelConfig> loadHomeWheelConfig() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return HomeWheelConfig.fromJson(prefs.getString(kHomeWheelModesKey));
  } catch (_) {
    return HomeWheelConfig(kDefaultHomeWheelModes);
  }
}

/// 持久化轮盘配置。
Future<void> saveHomeWheelConfig(HomeWheelConfig config) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(kHomeWheelModesKey, config.toJson());
}
