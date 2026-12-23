import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../models/workout_plan.dart';
import 'workout_plan_file_codec.dart';

abstract interface class WorkoutPlanTransfer {
  Future<void> sharePlan(WorkoutPlan plan);

  /// Returns null when the user cancels the file picker.
  Future<WorkoutPlanImportResult?> pickPlan();
}

class SystemWorkoutPlanTransfer implements WorkoutPlanTransfer {
  SystemWorkoutPlanTransfer({WorkoutPlanFileCodec? codec})
    : _codec = codec ?? const WorkoutPlanFileCodec();

  final WorkoutPlanFileCodec _codec;

  @override
  Future<void> sharePlan(WorkoutPlan plan) async {
    final bytes = Uint8List.fromList(utf8.encode(_codec.encode(plan)));
    final fileName = _fileName(plan);
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(bytes, name: fileName, mimeType: 'application/json'),
        ],
        fileNameOverrides: [fileName],
        subject: 'Reep 训练计划：${plan.name.trim()}',
        text: '分享 Reep 训练计划：${plan.name.trim()}',
      ),
    );
  }

  @override
  Future<WorkoutPlanImportResult?> pickPlan() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: '选择训练计划文件',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (files.isEmpty) return null;

    final file = files.first;
    final length = await file.length();
    if (length != null && length > WorkoutPlanFileCodec.maxFileBytes) {
      return const WorkoutPlanImportFailure('????????? 256 KiB');
    }

    final bytes = await file.readAsBytes();
    return _codec.decode(bytes);
  }

  String _fileName(WorkoutPlan plan) {
    final safeName = plan.name.trim().replaceAll(
      RegExp(r'[\\/:*?"<>|\r\n]'),
      '_',
    );
    final baseName = safeName.isEmpty ? '训练计划' : safeName;
    return '$baseName.reep-plan.json';
  }
}
