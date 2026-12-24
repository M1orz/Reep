import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/home_wheel_config.dart';
import '../models/run_goal.dart';
import '../models/workout_plan.dart';
import '../theme.dart';

// 首页轮盘的四种模块（计划 / 自由跑 / 距离 / 时间）定义在模型里，
// 这里转出，保持既有引用 home_run_selector.dart 不变。
export '../models/home_wheel_config.dart'
    show HomeRunMode, kDefaultHomeWheelModes;

/// 模块中文名。
String homeRunModeLabel(HomeRunMode mode) => switch (mode) {
  HomeRunMode.plan => '计划',
  HomeRunMode.free => '自由跑',
  HomeRunMode.distance => '距离',
  HomeRunMode.time => '时间',
};

/// 模块图标。
IconData homeRunModeIcon(HomeRunMode mode) => switch (mode) {
  HomeRunMode.plan => Icons.flag_outlined,
  HomeRunMode.free => Icons.directions_run_rounded,
  HomeRunMode.distance => Icons.straighten_rounded,
  HomeRunMode.time => Icons.timer_outlined,
};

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

/// 横向转盘式模式选择器：选中项居中放大强调，相邻项缩小淡出，
/// 支持横向滑动与点按侧边项切换，动画模拟转盘旋转。
///
/// 页面顺序与增删由 [modes] 决定（不是 [HomeRunMode.index]）；
class RunModeSelector extends StatefulWidget {
  const RunModeSelector({
    super.key,
    required this.value,
    required this.modes,
    required this.onChanged,
  });

  final HomeRunMode value;

  /// 当前启用的模块与顺序（轮盘从左到右的页面顺序），非空。
  final List<HomeRunMode> modes;

  final ValueChanged<HomeRunMode> onChanged;

  @override
  State<RunModeSelector> createState() => _RunModeSelectorState();
}

class _RunModeSelectorState extends State<RunModeSelector> {
  /// 每页占容器宽度的比例：中间项居中，另一项露出在侧边。
  static const double _viewportFraction = 0.42;
  static const Duration _turnDuration = Duration(milliseconds: 220);
  static const Curve _turnCurve = Curves.easeOutCubic;

  late final PageController _controller;

  /// [mode] 在 [RunModeSelector.modes] 中的页号；不在列表时回退 0。
  int _indexOf(HomeRunMode mode) {
    final index = widget.modes.indexOf(mode);
    return index < 0 ? 0 : index;
  }

  @override
  void initState() {
    super.initState();
    _controller = PageController(
      initialPage: _indexOf(widget.value),
      viewportFraction: _viewportFraction,
    );
  }

  @override
  void didUpdateWidget(covariant RunModeSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.modes, widget.modes)) {
      // 模块增删会改变页数：等 PageView 按新列表重建后再对齐当前值。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_controller.hasClients) return;
        final target = _indexOf(widget.value);
        if ((_controller.page?.round() ?? target) != target) {
          _controller.animateToPage(
            target,
            duration: _turnDuration,
            curve: _turnCurve,
          );
        }
      });
      return;
    }
    if (oldWidget.value == widget.value) return;
    final current = _controller.hasClients ? _controller.page?.round() : null;
    final target = _indexOf(widget.value);
    if (current != target) {
      _controller.animateToPage(
        target,
        duration: _turnDuration,
        curve: _turnCurve,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _turnTo(HomeRunMode mode) {
    if (mode == widget.value) return;
    _controller.animateToPage(
      _indexOf(mode),
      duration: _turnDuration,
      curve: _turnCurve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final modes = widget.modes;
    return Container(
      height: 64,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        border: Border.all(color: AppColors.surfaceHigh),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView(
            controller: _controller,
            onPageChanged: (index) {
              final mode = modes[index];
              if (mode != widget.value) widget.onChanged(mode);
            },
            children: [
              for (var index = 0; index < modes.length; index++)
                _WheelPage(
                  mode: modes[index],
                  index: index,
                  count: modes.length,
                  controller: _controller,
                  selected: modes[index] == widget.value,
                  onTap: () => _turnTo(modes[index]),
                ),
            ],
          ),
          // 两侧渐隐：相邻项像转盘边缘一样淡出，中间保持清晰。
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    AppColors.surface,
                    Colors.transparent,
                    Colors.transparent,
                    AppColors.surface,
                  ],
                  stops: [0.0, 0.10, 0.90, 1.0],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 开始按钮右上角外侧的「编辑」按钮。
class WheelEditButton extends StatelessWidget {
  const WheelEditButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '编辑轮盘模块',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Text(
            '编辑',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              letterSpacing: 1,
              color: AppColors.textTertiary,
            ),
          ),
        ),
      ),
    );
  }
}

class _WheelPage extends StatelessWidget {
  const _WheelPage({
    required this.mode,
    required this.index,
    required this.count,
    required this.controller,
    required this.selected,
    required this.onTap,
  });

  final HomeRunMode mode;

  /// 在 [RunModeSelector.modes] 中的位置，用于计算与中心页的距离。
  final int index;
  final int count;

  final PageController controller;
  final bool selected;
  final VoidCallback onTap;

  String get _label => homeRunModeLabel(mode);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      label: _label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            // 距离中心页越远，字号越小、越暗，强调越弱。
            final other = index == 0 ? (count > 1 ? 1 : 0) : 0;
            final page = controller.hasClients
                ? (controller.page ?? index.toDouble())
                : (selected ? index.toDouble() : other.toDouble());
            final diff = (page - index).abs().clamp(0.0, 1.0);
            final emphasis = 1 - diff;

            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              decoration: BoxDecoration(
                color: Color.lerp(
                  Colors.transparent,
                  AppColors.accent.withValues(alpha: 0.10),
                  emphasis,
                ),
                borderRadius: BorderRadius.circular(AppRadius.chip),
                border: Border.all(
                  color: Color.lerp(
                    Colors.transparent,
                    AppColors.accent.withValues(alpha: 0.35),
                    emphasis,
                  )!,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 17 - 4 * diff,
                      fontWeight: diff < 0.5
                          ? FontWeight.w600
                          : FontWeight.w500,
                      letterSpacing: 1.5,
                      color: Color.lerp(
                        AppColors.textSecondary,
                        AppColors.textPrimary,
                        emphasis,
                      )!.withValues(alpha: 0.55 + 0.45 * emphasis),
                    ),
                  ),
                  SizedBox(height: 4 * emphasis),
                  Opacity(
                    opacity: emphasis,
                    child: Container(
                      width: 24 * emphasis,
                      height: 2,
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 目标类型：距离（公里）或时长（分钟）。
enum GoalTarget { distance, time }

/// 选择「距离」「时间」后出现在轮盘上方的目标设置窗口。
///
/// 与 [PlanWindow] 占同一块固定区域（轮盘上方），不会推动轮盘和开始按钮；
/// 键盘弹出时整体上移，避免输入框被遮住。
class GoalWindow extends StatefulWidget {
  const GoalWindow({
    super.key,
    required this.target,
    required this.value,
    required this.onChanged,
  });

  final GoalTarget target;

  /// 当前目标值：距离为公里，时长为分钟。
  final double value;

  final ValueChanged<double> onChanged;

  @override
  State<GoalWindow> createState() => _GoalWindowState();
}

class _GoalWindowState extends State<GoalWindow> {
  static const List<double> _distancePresets = [1, 3, 5, 10];
  static const List<double> _timePresets = [10, 20, 30, 60];

  late final TextEditingController _controller;

  bool get _isDistance => widget.target == GoalTarget.distance;
  List<double> get _presets => _isDistance ? _distancePresets : _timePresets;
  String get _unit => _isDistance ? '公里' : '分钟';
  String get _title => _isDistance ? '目标距离' : '目标时长';

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: formatGoalValue(widget.value));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 只接受正数；空输入或非法输入保留上一个有效目标。
  void _commit(double value) {
    if (value.isNaN || value.isInfinite || value <= 0) return;
    widget.onChanged(value);
  }

  void _selectPreset(double preset) {
    _controller.text = formatGoalValue(preset);
    _commit(preset);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        constraints: const BoxConstraints(maxHeight: 176),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.surfaceHigh),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _title,
              style: const TextStyle(
                fontSize: 11,
                letterSpacing: 1.6,
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    keyboardType: _isDistance
                        ? const TextInputType.numberWithOptions(decimal: true)
                        : TextInputType.number,
                    inputFormatters: _isDistance
                        ? [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'\d*\.?\d*'),
                            ),
                          ]
                        : [FilteringTextInputFormatter.digitsOnly],
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w400,
                      color: AppColors.textPrimary,
                      fontFeatures: kTabularFigures,
                    ),
                    onChanged: (text) =>
                        _commit(double.tryParse(text.trim()) ?? double.nan),
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.only(top: 0, bottom: 6),
                      border: UnderlineInputBorder(
                        borderSide: BorderSide(color: AppColors.surfaceHigh),
                      ),
                      enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: AppColors.surfaceHigh),
                      ),
                      focusedBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: AppColors.accent),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  _unit,
                  style: const TextStyle(
                    fontSize: 15,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (var i = 0; i < _presets.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: _preset(_presets[i])),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _preset(double preset) {
    final selected = (preset - widget.value).abs() < 0.001;
    final label = '${formatGoalValue(preset)} $_unit';
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _selectPreset(preset),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.accent.withValues(alpha: 0.12)
                : AppColors.surfaceHigh,
            borderRadius: BorderRadius.circular(AppRadius.chip),
            border: Border.all(
              color: selected ? AppColors.accent : Colors.transparent,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? AppColors.accent : AppColors.textSecondary,
            ),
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

/// 打开轮盘模块编辑器（底部弹窗），返回保存后的模块顺序；取消返回 null。
Future<List<HomeRunMode>?> showHomeWheelEditor(
  BuildContext context,
  List<HomeRunMode> modes,
) {
  return showModalBottomSheet<List<HomeRunMode>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _WheelEditorSheet(initial: modes),
  );
}

const _wheelSectionStyle = TextStyle(
  fontSize: 11,
  letterSpacing: 1.6,
  color: AppColors.textTertiary,
);

/// 轮盘模块编辑器：调整顺序、增删模块，保存后持久化。
class _WheelEditorSheet extends StatefulWidget {
  const _WheelEditorSheet({required this.initial});

  final List<HomeRunMode> initial;

  @override
  State<_WheelEditorSheet> createState() => _WheelEditorSheetState();
}

class _WheelEditorSheetState extends State<_WheelEditorSheet> {
  late final List<HomeRunMode> _enabled;

  /// 暂时无法移除时的行内提示（弹窗会盖住 SnackBar，这里保证可见）。
  String? _hint;
  Timer? _hintTimer;

  @override
  void initState() {
    super.initState();
    _enabled = List<HomeRunMode>.of(widget.initial);
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    super.dispose();
  }

  List<HomeRunMode> get _available => [
    for (final mode in HomeRunMode.values)
      if (!_enabled.contains(mode)) mode,
  ];

  void _move(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _enabled.length) return;
    setState(() {
      final swapped = _enabled[index];
      _enabled[index] = _enabled[target];
      _enabled[target] = swapped;
    });
  }

  void _remove(HomeRunMode mode) {
    if (_enabled.length <= 1) {
      _showHint('至少保留一个模块');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('至少保留一个模块')));
      return;
    }
    setState(() {
      _hint = null;
      _enabled.remove(mode);
    });
  }

  void _add(HomeRunMode mode) {
    setState(() {
      _hint = null;
      _enabled.add(mode);
    });
  }

  void _showHint(String text) {
    _hintTimer?.cancel();
    setState(() => _hint = text);
    _hintTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _hint = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.card),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '轮盘设置',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      '已启用 ${_enabled.length} 个模块',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(8, 4, 8, 6),
                        child: Text('已启用', style: _wheelSectionStyle),
                      ),
                      for (var i = 0; i < _enabled.length; i++)
                        _EditorRow(
                          key: ValueKey('wheel-row-${_enabled[i].name}'),
                          mode: _enabled[i],
                          canUp: i > 0,
                          canDown: i < _enabled.length - 1,
                          onUp: () => _move(i, -1),
                          onDown: () => _move(i, 1),
                          onRemove: () => _remove(_enabled[i]),
                        ),
                      if (_hint != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                          child: Text(
                            _hint!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.danger,
                            ),
                          ),
                        ),
                      if (_available.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.fromLTRB(8, 14, 8, 6),
                          child: Text('可添加', style: _wheelSectionStyle),
                        ),
                        for (final mode in _available)
                          _EditorRow(
                            key: ValueKey('wheel-row-${mode.name}'),
                            mode: mode,
                            canUp: false,
                            canDown: false,
                            onAdd: () => _add(mode),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: _SheetButton(
                        label: '取消',
                        primary: false,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _SheetButton(
                        label: '完成',
                        primary: true,
                        onTap: () =>
                            Navigator.of(context).pop(List.of(_enabled)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 编辑器里的一行模块：图标 + 名称 + 排序 / 移除 / 添加控件。
class _EditorRow extends StatelessWidget {
  const _EditorRow({
    super.key,
    required this.mode,
    required this.canUp,
    required this.canDown,
    this.onUp,
    this.onDown,
    this.onRemove,
    this.onAdd,
  });

  final HomeRunMode mode;
  final bool canUp;
  final bool canDown;
  final VoidCallback? onUp;
  final VoidCallback? onDown;
  final VoidCallback? onRemove;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final name = homeRunModeLabel(mode);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(homeRunModeIcon(mode), size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              name,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          if (onAdd != null)
            _RowIcon(
              icon: Icons.add_circle_outline_rounded,
              label: '添加$name',
              color: AppColors.accent,
              onTap: onAdd,
            )
          else ...[
            _RowIcon(
              icon: Icons.keyboard_arrow_up_rounded,
              label: '上移$name',
              enabled: canUp,
              onTap: onUp,
            ),
            _RowIcon(
              icon: Icons.keyboard_arrow_down_rounded,
              label: '下移$name',
              enabled: canDown,
              onTap: onDown,
            ),
            _RowIcon(
              icon: Icons.remove_circle_outline_rounded,
              label: '移除$name',
              color: AppColors.danger,
              onTap: onRemove,
            ),
          ],
        ],
      ),
    );
  }
}

/// 行内小图标按钮；禁用时仍保留占位，避免行内布局跳动。
class _RowIcon extends StatelessWidget {
  const _RowIcon({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          child: Icon(
            icon,
            size: 20,
            color: enabled
                ? (color ?? AppColors.textSecondary)
                : AppColors.textTertiary.withValues(alpha: 0.35),
          ),
        ),
      ),
    );
  }
}

/// 弹窗底部的主 / 次按钮。
class _SheetButton extends StatelessWidget {
  const _SheetButton({
    required this.label,
    required this.primary,
    required this.onTap,
  });

  final String label;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: primary ? AppColors.accent : AppColors.surfaceHigh,
            borderRadius: BorderRadius.circular(AppRadius.chip),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: primary
                  ? const Color(0xFF0A0A0B)
                  : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
