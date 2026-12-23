import 'package:flutter/material.dart';

import '../models/workout_plan.dart';
import '../theme.dart';

/// 首页跑步入口的两种模式。
enum HomeRunMode { plan, free }

/// 计划摘要：总时长 / 总距离，两者都为零时回退为模块数。
String planSummary(WorkoutPlan plan) {
  final parts = <String>[];
  final minutes = plan.totalDurationSeconds / 60;
  final km = plan.totalDistanceMeters / 1000;
  if (minutes > 0) parts.add('${minutes.toStringAsFixed(0)} 分钟');
  if (km > 0) parts.add('${km.toStringAsFixed(1)} 公里');
  if (parts.isEmpty) return '${plan.modules.length} 个模块';
  return parts.join(' · ');
}

/// 横向转盘式模式选择器：选中项抬升强调，相邻项淡出。
class RunModeSelector extends StatelessWidget {
  const RunModeSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final HomeRunMode value;
  final ValueChanged<HomeRunMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        border: Border.all(color: AppColors.surfaceHigh),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SelectorSegment(
              label: '计划',
              selected: value == HomeRunMode.plan,
              onTap: () => onChanged(HomeRunMode.plan),
            ),
          ),
          Expanded(
            child: _SelectorSegment(
              label: '自由跑',
              selected: value == HomeRunMode.free,
              onTap: () => onChanged(HomeRunMode.free),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectorSegment extends StatelessWidget {
  const _SelectorSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.accent.withValues(alpha: 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.chip),
            border: Border.all(
              color: selected
                  ? AppColors.accent.withValues(alpha: 0.55)
                  : Colors.transparent,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(
                  fontSize: selected ? 15 : 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  letterSpacing: 1.5,
                  color: selected
                      ? AppColors.textPrimary
                      : AppColors.textSecondary,
                ),
                child: Text(label),
              ),
              const SizedBox(height: 5),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: selected ? 18 : 0,
                height: 2,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 选择「计划」后出现在选择器下方的计划窗口。
class PlanWindow extends StatelessWidget {
  const PlanWindow({
    super.key,
    required this.plans,
    required this.selectedPlan,
    required this.onSelect,
    required this.onManage,
    this.loading = false,
  });

  final List<WorkoutPlan> plans;
  final WorkoutPlan? selectedPlan;
  final ValueChanged<WorkoutPlan> onSelect;
  final VoidCallback onManage;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxHeight: 176),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.surfaceHigh),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '训练计划',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.6,
                    color: AppColors.textTertiary,
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onManage,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Text(
                      '管理',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.accent,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (loading)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 20),
              child: Text(
                '加载中...',
                style: TextStyle(fontSize: 13, color: AppColors.textTertiary),
              ),
            )
          else if (plans.isEmpty)
            _PlanWindowEmpty(onManage: onManage)
          else
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                children: [
                  for (final plan in plans)
                    _PlanTile(
                      plan: plan,
                      selected: _isSelected(plan),
                      onTap: () => onSelect(plan),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  bool _isSelected(WorkoutPlan plan) {
    final selected = selectedPlan;
    if (selected == null) return false;
    if (identical(selected, plan)) return true;
    return selected.id != null && selected.id == plan.id;
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required this.plan,
    required this.selected,
    required this.onTap,
  });

  final WorkoutPlan plan;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      label: plan.name,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          margin: const EdgeInsets.symmetric(vertical: 2),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.accent.withValues(alpha: 0.10)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? AppColors.accent.withValues(alpha: 0.45)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      planSummary(plan),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 8),
                const Icon(
                  Icons.check_circle,
                  size: 16,
                  color: AppColors.accent,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanWindowEmpty extends StatelessWidget {
  const _PlanWindowEmpty({required this.onManage});

  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '暂无训练计划',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onManage,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.chip),
                border: Border.all(
                  color: AppColors.accent.withValues(alpha: 0.40),
                ),
              ),
              child: const Text(
                '创建或导入计划',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.accent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
