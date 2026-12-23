import 'dart:convert';

import '../models/workout_plan.dart';

sealed class WorkoutPlanImportResult {
  const WorkoutPlanImportResult();
}

final class WorkoutPlanImportSuccess extends WorkoutPlanImportResult {
  const WorkoutPlanImportSuccess(this.plan);

  final WorkoutPlan plan;
}

final class WorkoutPlanImportFailure extends WorkoutPlanImportResult {
  const WorkoutPlanImportFailure(this.message);

  final String message;
}

/// Stable, versioned file format for sharing one workout plan.
///
/// This is intentionally separate from the SharedPreferences JSON format.
/// The local format uses enum indexes; the file format uses stable strings.
class WorkoutPlanFileCodec {
  const WorkoutPlanFileCodec();

  static const format = 'reep.workout-plan';
  static const schemaVersion = 1;
  static const maxFileBytes = 256 * 1024;
  static const maxModules = 100;
  static const maxNameLength = 100;

  String encode(WorkoutPlan plan) {
    _validatePlan(plan);
    return const JsonEncoder.withIndent('  ').convert({
      'format': format,
      'schemaVersion': schemaVersion,
      'plan': {
        'name': plan.name.trim(),
        'modules': plan.modules
            .map(
              (module) => {
                'type': _typeToWire(module.type),
                'unit': _unitToWire(module.unit),
                'value': module.value,
              },
            )
            .toList(),
      },
    });
  }

  WorkoutPlanImportResult decode(List<int> bytes) {
    if (bytes.length > maxFileBytes) {
      return const WorkoutPlanImportFailure('文件过大，最大支持 256 KiB');
    }

    late final String source;
    try {
      source = utf8.decode(bytes, allowMalformed: false);
    } on FormatException {
      return const WorkoutPlanImportFailure('文件不是有效的 UTF-8 文本');
    }

    late final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      return const WorkoutPlanImportFailure('文件不是有效的 JSON 格式');
    }

    if (decoded is! Map<String, dynamic>) {
      return const WorkoutPlanImportFailure('文件格式不正确，缺少根对象');
    }

    if (decoded['format'] != format) {
      return const WorkoutPlanImportFailure('这不是 Reep 训练计划文件');
    }
    if (decoded['schemaVersion'] != schemaVersion) {
      return const WorkoutPlanImportFailure('训练计划版本不受支持，请升级 Reep');
    }

    final planJson = decoded['plan'];
    if (planJson is! Map<String, dynamic>) {
      return const WorkoutPlanImportFailure('文件缺少训练计划内容');
    }

    return _decodePlan(planJson);
  }

  WorkoutPlanImportResult _decodePlan(Map<String, dynamic> json) {
    final rawName = json['name'];
    if (rawName is! String) {
      return const WorkoutPlanImportFailure('计划名称必须是文本');
    }
    final name = rawName.trim();
    if (name.isEmpty) {
      return const WorkoutPlanImportFailure('计划名称不能为空');
    }
    if (name.length > maxNameLength) {
      return const WorkoutPlanImportFailure('计划名称不能超过 100 个字符');
    }

    final rawModules = json['modules'];
    if (rawModules is! List<dynamic>) {
      return const WorkoutPlanImportFailure('模块列表格式不正确');
    }
    if (rawModules.isEmpty) {
      return const WorkoutPlanImportFailure('训练计划至少需要一个模块');
    }
    if (rawModules.length > maxModules) {
      return const WorkoutPlanImportFailure('训练计划最多支持 100 个模块');
    }

    final modules = <WorkoutModule>[];
    for (var index = 0; index < rawModules.length; index++) {
      final item = rawModules[index];
      final moduleNumber = index + 1;
      if (item is! Map<String, dynamic>) {
        return WorkoutPlanImportFailure('第 $moduleNumber 个模块格式不正确');
      }

      final type = _typeFromWire(item['type']);
      if (type == null) {
        return WorkoutPlanImportFailure('第 $moduleNumber 个模块的类型不受支持');
      }

      final unit = _unitFromWire(item['unit']);
      if (unit == null) {
        return WorkoutPlanImportFailure('第 $moduleNumber 个模块的单位不受支持');
      }

      final rawValue = item['value'];
      if (rawValue is! num) {
        return WorkoutPlanImportFailure('第 $moduleNumber 个模块的数值必须是数字');
      }
      final value = rawValue.toDouble();
      if (!value.isFinite || value <= 0) {
        return WorkoutPlanImportFailure('第 $moduleNumber 个模块的数值必须大于 0');
      }

      modules.add(WorkoutModule(type: type, unit: unit, value: value));
    }

    return WorkoutPlanImportSuccess(WorkoutPlan(name: name, modules: modules));
  }

  void _validatePlan(WorkoutPlan plan) {
    final name = plan.name.trim();
    if (name.isEmpty) {
      throw const FormatException('计划名称不能为空');
    }
    if (name.length > maxNameLength) {
      throw const FormatException('计划名称不能超过 100 个字符');
    }
    if (plan.modules.isEmpty) {
      throw const FormatException('训练计划至少需要一个模块');
    }
    if (plan.modules.length > maxModules) {
      throw const FormatException('训练计划最多支持 100 个模块');
    }
    for (var index = 0; index < plan.modules.length; index++) {
      final module = plan.modules[index];
      if (!module.value.isFinite || module.value <= 0) {
        throw FormatException('第 ${index + 1} 个模块的数值必须大于 0');
      }
    }
  }

  String _typeToWire(WorkoutModuleType type) => switch (type) {
    WorkoutModuleType.warmUp => 'warmUp',
    WorkoutModuleType.run => 'run',
    WorkoutModuleType.rest => 'rest',
    WorkoutModuleType.coolDown => 'coolDown',
  };

  String _unitToWire(WorkoutModuleUnit unit) => switch (unit) {
    WorkoutModuleUnit.minutes => 'minutes',
    WorkoutModuleUnit.meters => 'meters',
  };

  WorkoutModuleType? _typeFromWire(Object? value) => switch (value) {
    'warmUp' => WorkoutModuleType.warmUp,
    'run' => WorkoutModuleType.run,
    'rest' => WorkoutModuleType.rest,
    'coolDown' => WorkoutModuleType.coolDown,
    _ => null,
  };

  WorkoutModuleUnit? _unitFromWire(Object? value) => switch (value) {
    'minutes' => WorkoutModuleUnit.minutes,
    'meters' => WorkoutModuleUnit.meters,
    _ => null,
  };
}
