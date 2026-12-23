import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// 模块类型。label 用于界面显示，voiceLabel 用于语音播报。
enum WorkoutModuleType {
  warmUp('热身', '热身'),
  run('跑', '跑步'),
  rest('休息', '休息'),
  coolDown('放松', '放松');

  const WorkoutModuleType(this.label, this.voiceLabel);

  final String label;
  final String voiceLabel;
}

/// 模块计量单位。suffix 用于界面显示，voiceUnit 用于语音播报。
enum WorkoutModuleUnit {
  minutes('min', '分钟'),
  meters('m', '米');

  const WorkoutModuleUnit(this.suffix, this.voiceUnit);

  final String suffix;
  final String voiceUnit;
}

/// 模块数值的显示格式：整数不带小数点。
String formatModuleValue(double value) => value == value.toInt().toDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);

/// 训练计划中的一个模块（如"跑 800m"、"休息 2min"）。
class WorkoutModule {
  const WorkoutModule({
    required this.type,
    required this.unit,
    required this.value,
  });

  final WorkoutModuleType type;
  final WorkoutModuleUnit unit;
  final double value;

  /// 显示标签，如 "跑 800m"、"休息 2min"。
  String get label => '${type.label} ${formatModuleValue(value)}${unit.suffix}';

  /// 语音目标，如 "800 米"、"2 分钟"，不含句子结构。
  String get voiceTarget => '${formatModuleValue(value)} ${unit.voiceUnit}';

  /// 总时长（秒）。按 unit 换算。
  double get durationSeconds {
    return switch (unit) {
      WorkoutModuleUnit.minutes => value * 60,
      WorkoutModuleUnit.meters => 0, // 距离模块时长由实际速度决定
    };
  }

  /// 总距离（米）。按 unit 换算。
  double get distanceMeters {
    return switch (unit) {
      WorkoutModuleUnit.meters => value,
      WorkoutModuleUnit.minutes => 0, // 时间模块距离由实际速度决定
    };
  }

  Map<String, dynamic> toJson() => {
    'type': type.index,
    'unit': unit.index,
    'value': value,
  };

  factory WorkoutModule.fromJson(Map<String, dynamic> json) => WorkoutModule(
    type: WorkoutModuleType.values[json['type'] as int],
    unit: WorkoutModuleUnit.values[json['unit'] as int],
    value: (json['value'] as num).toDouble(),
  );
}

/// 一个完整的训练计划。
class WorkoutPlan {
  const WorkoutPlan({required this.name, required this.modules, this.id});

  /// 唯一标识。新建时为 null，保存后由仓库分配。
  final String? id;
  final String name;
  final List<WorkoutModule> modules;

  WorkoutPlan copyWith({
    String? id,
    String? name,
    List<WorkoutModule>? modules,
  }) {
    return WorkoutPlan(
      id: id ?? this.id,
      name: name ?? this.name,
      modules: modules ?? this.modules,
    );
  }

  /// 计划总时长（秒），仅计算时间模块。
  double get totalDurationSeconds {
    return modules.fold(0, (sum, m) => sum + m.durationSeconds);
  }

  /// 计划总距离（米），仅计算距离模块。
  double get totalDistanceMeters {
    return modules.fold(0, (sum, m) => sum + m.distanceMeters);
  }

  /// Whether two plans have the same name and module sequence.
  ///
  /// Local ids are intentionally ignored because imported plans always get a
  /// new local id.
  bool contentEquals(WorkoutPlan other) {
    if (name.trim() != other.name.trim() ||
        modules.length != other.modules.length) {
      return false;
    }
    for (var index = 0; index < modules.length; index++) {
      final current = modules[index];
      final candidate = other.modules[index];
      if (current.type != candidate.type ||
          current.unit != candidate.unit ||
          current.value != candidate.value) {
        return false;
      }
    }
    return true;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'modules': modules.map((m) => m.toJson()).toList(),
  };

  factory WorkoutPlan.fromJson(Map<String, dynamic> json) => WorkoutPlan(
    id: json['id'] as String?,
    name: json['name'] as String? ?? '未命名计划',
    modules: (json['modules'] as List<dynamic>)
        .map((e) => WorkoutModule.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

/// 训练计划仓库。
class WorkoutPlanRepository {
  static const _key = 'reep_workout_plans_v1';

  Future<List<WorkoutPlan>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => WorkoutPlan.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> save(List<WorkoutPlan> plans) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(plans.map((p) => p.toJson()).toList()),
    );
  }

  /// 新增计划，返回分配了 id 的新计划。
  Future<WorkoutPlan> add(WorkoutPlan plan) async {
    final plans = await load();
    final saved = plan.copyWith(id: plan.id ?? _newId(plans));
    await save([...plans, saved]);
    return saved;
  }

  /// Import an external plan as a new local plan.
  ///
  /// The incoming id is never reused. Duplicate names get a readable suffix,
  /// while content duplicate checks remain the caller's responsibility.
  Future<WorkoutPlan> addImported(WorkoutPlan plan) async {
    final plans = await load();
    final name = _uniqueName(plan.name, plans);
    final imported = WorkoutPlan(name: name, modules: List.of(plan.modules));
    final saved = imported.copyWith(id: _newId(plans));
    await save([...plans, saved]);
    return saved;
  }

  String _newId(List<WorkoutPlan> plans) {
    final base = DateTime.now().microsecondsSinceEpoch.toString();
    var id = base;
    var suffix = 1;
    while (plans.any((plan) => plan.id == id)) {
      id = '$base-${suffix++}';
    }
    return id;
  }

  String _uniqueName(String name, List<WorkoutPlan> plans) {
    final base = name.trim();
    final existing = plans.map((plan) => plan.name).toSet();
    if (!existing.contains(base)) return base;

    var suffix = '\uFF08\u5BFC\u5165\uFF09';
    var candidate = '$base$suffix';
    var number = 2;
    while (existing.contains(candidate)) {
      candidate = '$base\uFF08\u5BFC\u5165$number\uFF09';
      number += 1;
    }
    return candidate;
  }

  /// 按 id 更新计划；不存在则新增。
  Future<WorkoutPlan> upsert(WorkoutPlan plan) async {
    final plans = await load();
    final index = plans.indexWhere((p) => p.id != null && p.id == plan.id);
    if (index >= 0) {
      plans[index] = plan;
      await save(plans);
      return plan;
    }
    return add(plan);
  }

  Future<void> removeById(String id) async {
    final plans = await load();
    plans.removeWhere((p) => p.id == id);
    await save(plans);
  }
}
