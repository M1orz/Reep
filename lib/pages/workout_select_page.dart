import 'package:flutter/material.dart';

import '../models/workout_plan.dart';
import '../services/workout_plan_file_codec.dart';
import '../services/workout_plan_transfer.dart';
import '../theme.dart';
import 'workout_editor_page.dart';

/// 用户选择的跑步模式。
enum RunMode { free, workout }

class WorkoutSelectPage extends StatefulWidget {
  const WorkoutSelectPage({
    super.key,
    this.transfer,
    this.repository,
    this.managePlans = false,
  });

  final WorkoutPlanTransfer? transfer;
  final WorkoutPlanRepository? repository;

  /// true 表示只做计划管理：隐藏「自由跑」入口，标题改为计划管理。
  final bool managePlans;

  @override
  State<WorkoutSelectPage> createState() => _WorkoutSelectPageState();
}

/// 模式选择页的返回值。
class WorkoutSelection {
  const WorkoutSelection({required this.mode, required this.plan});

  final RunMode mode;
  final WorkoutPlan? plan;
}

class _WorkoutSelectPageState extends State<WorkoutSelectPage> {
  late final WorkoutPlanRepository _repository;
  late final WorkoutPlanTransfer _transfer;

  List<WorkoutPlan> _plans = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? WorkoutPlanRepository();
    _transfer = widget.transfer ?? SystemWorkoutPlanTransfer();
    _loadPlans();
  }

  Future<void> _loadPlans() async {
    final plans = await _repository.load();
    if (!mounted) return;
    setState(() {
      _plans = plans;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.managePlans ? '管理训练计划' : '选择跑步模式',
                style: text.headlineSmall,
              ),
              const SizedBox(height: 32),

              // 自由跑（计划管理入口不提供）
              if (!widget.managePlans) ...[
                _ModeCard(
                  icon: Icons.directions_run,
                  title: '自由跑',
                  subtitle: '无结构跑步，随意记录',
                  onTap: () => Navigator.of(
                    context,
                  ).pop(const WorkoutSelection(mode: RunMode.free, plan: null)),
                ),
                const SizedBox(height: 16),
              ],

              // 自定义训练
              _ModeCard(
                icon: Icons.schedule,
                title: '自定义训练',
                subtitle: _loading
                    ? '加载中...'
                    : (_plans.isEmpty
                          ? '暂无计划，点击创建或导入'
                          : '${_plans.length} 个可用计划'),
                onTap: _plans.isEmpty
                    ? () => _openEditor(null)
                    : () => _showPlanPicker(),
              ),

              const Spacer(),

              _BottomAction(
                icon: Icons.file_download_outlined,
                label: '导入训练计划',
                onTap: _importPlan,
              ),

              if (_plans.isNotEmpty) ...[
                const SizedBox(height: 12),
                _BottomAction(
                  icon: Icons.add,
                  label: '创建新训练计划',
                  onTap: () => _openEditor(null),
                ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  void _showPlanPicker() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Material(
        color: AppColors.surface,
        clipBehavior: Clip.antiAlias,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('选择训练计划', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 16),
              ..._plans.map(
                (plan) => ListTile(
                  title: Text(plan.name),
                  subtitle: Text(
                    '${plan.modules.length} 个模块 · '
                    '${_formatPlanSummary(plan)}',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                  trailing: PopupMenuButton<_PlanAction>(
                    icon: const Icon(Icons.more_horiz, size: 18),
                    onSelected: (action) {
                      Navigator.of(ctx).pop();
                      if (action == _PlanAction.edit) {
                        _openEditor(plan);
                      } else {
                        _exportPlan(plan);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: _PlanAction.edit,
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 18),
                            SizedBox(width: 8),
                            Text('编辑'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: _PlanAction.share,
                        child: Row(
                          children: [
                            Icon(Icons.share, size: 18),
                            SizedBox(width: 8),
                            Text('导出分享'),
                          ],
                        ),
                      ),
                    ],
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(
                      context,
                    ).pop(WorkoutSelection(mode: RunMode.workout, plan: plan));
                  },
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportPlan(WorkoutPlan plan) async {
    try {
      await _transfer.sharePlan(plan);
    } on FormatException catch (error) {
      _showSnackBar(error.message);
    } catch (_) {
      _showSnackBar('导出失败，请稍后重试');
    }
  }

  Future<void> _importPlan() async {
    WorkoutPlanImportResult? result;
    try {
      result = await _transfer.pickPlan();
    } catch (_) {
      _showSnackBar('无法读取文件，请重新选择');
      return;
    }
    if (!mounted || result == null) return;

    switch (result) {
      case WorkoutPlanImportFailure(:final message):
        _showSnackBar(message);
        return;
      case WorkoutPlanImportSuccess(:final plan):
        List<WorkoutPlan> existing;
        try {
          existing = await _repository.load();
        } catch (_) {
          _showSnackBar('读取本地训练计划失败');
          return;
        }
        if (!mounted) return;

        final isDuplicate = existing.any(plan.contentEquals);
        final confirmed = await _showImportPreview(
          plan,
          isDuplicate: isDuplicate,
        );
        if (!confirmed || !mounted) return;

        try {
          final saved = await _repository.addImported(plan);
          if (!mounted) return;
          await _loadPlans();
          if (!mounted) return;
          _showSnackBar('已导入「${saved.name}」');
        } catch (_) {
          _showSnackBar('保存训练计划失败，请稍后重试');
        }
    }
  }

  Future<bool> _showImportPreview(
    WorkoutPlan plan, {
    required bool isDuplicate,
  }) async {
    final summary = _formatPlanSummary(plan);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('导入训练计划'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              plan.name,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              '${plan.modules.length} 个模块${summary.isEmpty ? '' : ' · $summary'}',
            ),
            const SizedBox(height: 12),
            Text(
              plan.modules.take(3).map((module) => module.label).join(' · '),
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            if (isDuplicate) ...[
              const SizedBox(height: 12),
              const Text(
                '已有内容相同的计划，导入后会创建新副本。',
                style: TextStyle(color: AppColors.danger),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(isDuplicate ? '仍然导入' : '导入'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _openEditor(WorkoutPlan? existing) async {
    final saved = await Navigator.of(context).push<WorkoutPlan>(
      MaterialPageRoute(
        builder: (_) => WorkoutEditorPage(existingPlan: existing),
      ),
    );
    if (saved != null) {
      await _loadPlans();
      // 新建计划保存后，直接进入训练；编辑已有计划则停留在选择页。
      if (existing == null && mounted) {
        Navigator.of(
          context,
        ).pop(WorkoutSelection(mode: RunMode.workout, plan: saved));
      }
    }
  }

  String _formatPlanSummary(WorkoutPlan plan) {
    final totalMin = plan.totalDurationSeconds / 60;
    final totalDist = plan.totalDistanceMeters;
    final parts = <String>[];
    if (totalMin > 0) parts.add('${totalMin.toStringAsFixed(0)}分钟');
    if (totalDist > 0) parts.add('${(totalDist / 1000).toStringAsFixed(1)}公里');
    return parts.join(' · ');
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

enum _PlanAction { edit, share }

class _BottomAction extends StatelessWidget {
  const _BottomAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.surfaceHigh),
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: AppColors.accent),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.accent,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.surfaceHigh),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: AppColors.accent, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textTertiary),
          ],
        ),
      ),
    );
  }
}
