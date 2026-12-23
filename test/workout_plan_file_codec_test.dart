import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:reep/models/workout_plan.dart';
import 'package:reep/services/workout_plan_file_codec.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const codec = WorkoutPlanFileCodec();
  const plan = WorkoutPlan(
    id: 'local-id',
    name: '间歇跑',
    modules: [
      WorkoutModule(
        type: WorkoutModuleType.warmUp,
        unit: WorkoutModuleUnit.minutes,
        value: 5,
      ),
      WorkoutModule(
        type: WorkoutModuleType.run,
        unit: WorkoutModuleUnit.meters,
        value: 800,
      ),
      WorkoutModule(
        type: WorkoutModuleType.rest,
        unit: WorkoutModuleUnit.minutes,
        value: 2,
      ),
      WorkoutModule(
        type: WorkoutModuleType.coolDown,
        unit: WorkoutModuleUnit.minutes,
        value: 3,
      ),
    ],
  );

  group('WorkoutPlanFileCodec', () {
    test('round trips every module type without local id', () {
      final encoded = codec.encode(plan);
      final json = jsonDecode(encoded) as Map<String, dynamic>;
      expect(json['format'], WorkoutPlanFileCodec.format);
      expect(json['schemaVersion'], WorkoutPlanFileCodec.schemaVersion);
      expect((json['plan'] as Map<String, dynamic>).containsKey('id'), isFalse);

      final result = codec.decode(utf8.encode(encoded));
      expect(result, isA<WorkoutPlanImportSuccess>());
      final restored = (result as WorkoutPlanImportSuccess).plan;
      expect(restored.id, isNull);
      expect(restored.contentEquals(plan), isTrue);
    });

    test('ignores unknown fields for forward compatibility', () {
      final encoded = codec.encode(plan);
      final json = jsonDecode(encoded) as Map<String, dynamic>;
      json['futureField'] = {'enabled': true};
      final result = codec.decode(utf8.encode(jsonEncode(json)));
      expect(result, isA<WorkoutPlanImportSuccess>());
    });

    test('rejects malformed and unsupported documents', () {
      final documents = <String>[
        '{',
        '[]',
        '{"format":"other","schemaVersion":1,"plan":{}}',
        '{"format":"reep.workout-plan","schemaVersion":2,"plan":{}}',
        '{"format":"reep.workout-plan","schemaVersion":1,"plan":null}',
        '{"format":"reep.workout-plan","schemaVersion":1,"plan":{"name":"","modules":[]}}',
        '{"format":"reep.workout-plan","schemaVersion":1,"plan":{"name":"x","modules":[]}}',
        '{"format":"reep.workout-plan","schemaVersion":1,"plan":{"name":"x","modules":[{"type":"walk","unit":"minutes","value":1}]}}',
        '{"format":"reep.workout-plan","schemaVersion":1,"plan":{"name":"x","modules":[{"type":"run","unit":"seconds","value":1}]}}',
        '{"format":"reep.workout-plan","schemaVersion":1,"plan":{"name":"x","modules":[{"type":"run","unit":"meters","value":0}]}}',
        '{"format":"reep.workout-plan","schemaVersion":1,"plan":{"name":"x","modules":[{"type":"run","unit":"meters","value":-1}]}}',
      ];

      for (final document in documents) {
        expect(
          codec.decode(utf8.encode(document)),
          isA<WorkoutPlanImportFailure>(),
          reason: document,
        );
      }
    });

    test('rejects oversized documents and invalid local plans', () {
      final huge = List<String>.filled(200, '"x"').join(',');
      final document =
          '{"format":"reep.workout-plan","schemaVersion":1,"plan":{"name":"x","modules":[{"type":"run","unit":"meters","value":1},$huge]}}';
      expect(
        codec.decode(utf8.encode(document)),
        isA<WorkoutPlanImportFailure>(),
      );

      expect(
        () => codec.encode(
          const WorkoutPlan(
            name: 'bad',
            modules: [
              WorkoutModule(
                type: WorkoutModuleType.run,
                unit: WorkoutModuleUnit.meters,
                value: double.nan,
              ),
            ],
          ),
        ),
        throwsFormatException,
      );
    });
  });

  group('WorkoutPlanRepository import', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('imports as a new plan and avoids id/name collisions', () async {
      final repository = WorkoutPlanRepository();
      final existing = await repository.add(plan.copyWith(id: 'existing-id'));
      final firstImport = await repository.addImported(
        plan.copyWith(id: 'existing-id'),
      );
      final secondImport = await repository.addImported(plan);

      expect(firstImport.id, isNot(existing.id));
      expect(firstImport.name, '间歇跑（导入）');
      expect(secondImport.name, '间歇跑（导入2）');
      expect(await repository.load(), hasLength(3));
    });

    test('detects equal content while ignoring local id', () {
      final copy = plan.copyWith(id: 'another-local-id');
      expect(plan.contentEquals(copy), isTrue);
    });
  });
}
