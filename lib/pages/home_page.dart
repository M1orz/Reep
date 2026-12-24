import 'package:flutter/material.dart';

import '../models/home_wheel_config.dart';
import '../models/run_goal.dart';
import '../models/run_record.dart';
import '../models/workout_plan.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/home_run_selector.dart';
import '../widgets/live_location_map.dart';
import 'history_page.dart';
import 'running_page.dart';
import 'workout_select_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.repository});

  final RunRepository repository;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<RunRecord> _records = [];
  List<WorkoutPlan> _plans = [];
  bool _loading = true;
  bool _locationActive = true;
  HomeRunMode _mode = HomeRunMode.free;
  WorkoutPlan? _selectedPlan;

  /// 轮盘启用的模块与顺序；加载配置前用默认值，保证首帧与既有行为一致。
  List<HomeRunMode> _modes = kDefaultHomeWheelModes;

  /// 目标模式的设定值：距离为公里，时间为分钟。
  double _distanceKm = 3;
  int _timeMinutes = 30;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final records = await widget.repository.load();
    final plans = await _loadPlans();
    final config = await loadHomeWheelConfig();
    if (!mounted) return;
    setState(() {
      _records = records;
      _plans = plans;
      _selectedPlan = _repairSelectedPlan(plans);
      _applyWheelModes(config.modes);
      _loading = false;
    });
  }

  /// 应用轮盘配置：当前模式被移除时回退到第一个剩余模块，
  /// 「计划」被移除时清掉已选计划，避免残留的计划窗口。
  void _applyWheelModes(List<HomeRunMode> modes) {
    final next = modes.isEmpty ? kDefaultHomeWheelModes : modes;
    _modes = next;
    if (!next.contains(_mode)) _mode = next.first;
    if (!next.contains(HomeRunMode.plan)) _selectedPlan = null;
  }

  /// 打开轮盘编辑器；保存后立即生效并写入本地。
  Future<void> _editWheel() async {
    final next = await showHomeWheelEditor(context, _modes);
    if (next == null || next.isEmpty || !mounted) return;
    await saveHomeWheelConfig(HomeWheelConfig(next));
    if (!mounted) return;
    setState(() => _applyWheelModes(next));
  }

  Future<List<WorkoutPlan>> _loadPlans() async {
    try {
      return await WorkoutPlanRepository().load();
    } catch (_) {
      return const [];
    }
  }

  /// 计划列表刷新后，让选中项指向最新实例；被删除时清空选择。
  WorkoutPlan? _repairSelectedPlan(List<WorkoutPlan> plans) {
    final selected = _selectedPlan;
    if (selected == null) return null;
    for (final plan in plans) {
      if (selected.id != null && plan.id == selected.id) return plan;
    }
    for (final plan in plans) {
      if (plan.contentEquals(selected)) return plan;
    }
    return null;
  }

  bool get _startEnabled => switch (_mode) {
    HomeRunMode.free => true,
    HomeRunMode.plan => _selectedPlan != null,
    HomeRunMode.distance => _distanceKm > 0,
    HomeRunMode.time => _timeMinutes > 0,
  };

  /// 当前模式对应的目标；计划与自由跑不带目标。
  RunGoal? get _goal => switch (_mode) {
    HomeRunMode.distance => RunGoal.distance(_distanceKm),
    HomeRunMode.time => RunGoal.duration(Duration(minutes: _timeMinutes)),
    HomeRunMode.plan || HomeRunMode.free => null,
  };

  String get _startLabel {
    final goal = _goal;
    return switch (_mode) {
      HomeRunMode.free => '开始跑步',
      HomeRunMode.plan => _selectedPlan == null ? '请选择计划' : '开始训练',
      HomeRunMode.distance || HomeRunMode.time => '开始 ${goal!.shortLabel}',
    };
  }

  List<RunRecord> get _thisWeek {
    final now = DateTime.now();
    final monday = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));
    return _records.where((r) => r.startedAt.isAfter(monday)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final week = _thisWeek;
    final weekKm = week.fold<double>(0, (sum, r) => sum + r.distanceKm);
    final weekDuration = week.fold<Duration>(
      Duration.zero,
      (sum, r) => sum + r.duration,
    );

    final size = MediaQuery.sizeOf(context);
    final topInset = MediaQuery.paddingOf(context).top;

    // 底部固定区：开始按钮 → 轮盘 → 计划/目标窗口，三者互不推动。
    final startBottom = size.height * 0.08;
    final wheelBottom = startBottom + 64 + 28;
    final windowBottom = wheelBottom + 64 + 12;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(-1, -1),
                  radius: 1.05,
                  colors: [
                    AppColors.bg.withValues(alpha: 0.88),
                    AppColors.bg.withValues(alpha: 0.32),
                    Colors.transparent,
                  ],
                  stops: [0.0, 0.48, 1.0],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.bg.withValues(alpha: 0.35),
                    AppColors.bg.withValues(alpha: 0.65),
                    AppColors.bg.withValues(alpha: 0.94),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: topInset + 76,
            right: 0,
            width: size.width * 0.7,
            height: size.height * 0.42,
            child: LiveLocationMap(active: _locationActive),
          ),
          SafeArea(
            child: RefreshIndicator(
              onRefresh: _refresh,
              color: AppColors.accent,
              backgroundColor: AppColors.surface,
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  24,
                  16,
                  24,
                  size.height * 0.08 + 64 + 28 + 64 + 12 + 176 + 24,
                ),
                children: [
                  _Header(onHistory: _openHistory),
                  const SizedBox(height: 44),
                  Text('本周', style: Theme.of(context).textTheme.labelSmall),
                  const SizedBox(height: 14),
                  _WeekSummary(
                    km: weekKm,
                    duration: weekDuration,
                    runs: week.length,
                    loading: _loading,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: wheelBottom,
            child: RunModeSelector(
              value: _mode,
              modes: _modes,
              onChanged: (mode) => setState(() => _mode = mode),
            ),
          ),
          if (_mode == HomeRunMode.plan)
            Positioned(
              left: 24,
              right: 24,
              bottom: windowBottom,
              child: PlanWindow(
                plans: _plans,
                selectedPlan: _selectedPlan,
                loading: _loading,
                onSelect: (plan) => setState(() => _selectedPlan = plan),
                onManage: _managePlans,
              ),
            ),
          if (_mode == HomeRunMode.distance || _mode == HomeRunMode.time)
            Positioned(
              left: 24,
              right: 24,
              bottom: windowBottom,
              child: GoalWindow(
                target: _mode == HomeRunMode.distance
                    ? GoalTarget.distance
                    : GoalTarget.time,
                value: _mode == HomeRunMode.distance
                    ? _distanceKm
                    : _timeMinutes.toDouble(),
                onChanged: _setGoalValue,
              ),
            ),
          Positioned(
            left: 24,
            right: 24,
            bottom: startBottom,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 28),
                    _StartButton(
                      label: _startLabel,
                      enabled: _startEnabled,
                      onTap: _startRun,
                    ),
                  ],
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: WheelEditButton(onPressed: _editWheel),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _setLocationActive(bool active) {
    if (!mounted || _locationActive == active) return;
    setState(() => _locationActive = active);
  }

  /// 目标窗口回调：距离存公里，时间存分钟（输入只允许整数）。
  void _setGoalValue(double value) {
    setState(() {
      if (_mode == HomeRunMode.distance) {
        _distanceKm = value;
      } else if (_mode == HomeRunMode.time) {
        _timeMinutes = value.round();
      }
    });
  }

  Future<void> _startRun() async {
    if (!_startEnabled) return;

    final plan = _mode == HomeRunMode.plan ? _selectedPlan : null;
    final goal = _goal;
    _setLocationActive(false);
    try {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RunningPage(
            repository: widget.repository,
            workoutPlan: plan,
            goal: goal,
          ),
        ),
      );
    } finally {
      if (mounted) _setLocationActive(true);
    }
    _refresh();
  }

  /// 打开既有的计划选择页做增删改；返回后刷新列表并修复选中项。
  Future<void> _managePlans() async {
    _setLocationActive(false);
    try {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const WorkoutSelectPage(managePlans: true),
        ),
      );
    } finally {
      if (mounted) _setLocationActive(true);
    }
    final plans = await _loadPlans();
    if (!mounted) return;
    setState(() {
      _plans = plans;
      _selectedPlan = _repairSelectedPlan(plans);
    });
  }

  Future<void> _openHistory() async {
    _setLocationActive(false);
    try {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => HistoryPage(repository: widget.repository),
        ),
      );
    } finally {
      if (mounted) _setLocationActive(true);
    }
    _refresh();
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onHistory});

  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'REEP',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: 4,
            color: AppColors.textPrimary,
          ),
        ),
        IconButton(
          onPressed: onHistory,
          icon: const Icon(
            Icons.history_rounded,
            color: AppColors.textSecondary,
            size: 22,
          ),
        ),
      ],
    );
  }
}

class _WeekSummary extends StatelessWidget {
  const _WeekSummary({
    required this.km,
    required this.duration,
    required this.runs,
    required this.loading,
  });

  final double km;
  final Duration duration;
  final int runs;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              loading ? '--' : km.toStringAsFixed(1),
              style: text.displayLarge,
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('公里', style: text.bodyMedium?.copyWith(fontSize: 15)),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            _MiniStat(label: '次数', value: loading ? '--' : '$runs'),
            const SizedBox(width: 36),
            _MiniStat(
              label: '时长',
              value: loading ? '--' : formatDuration(duration),
            ),
          ],
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            letterSpacing: 1.2,
            color: AppColors.textTertiary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _StartButton extends StatelessWidget {
  const _StartButton({
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        height: 64,
        decoration: BoxDecoration(
          color: enabled ? AppColors.accent : AppColors.surfaceHigh,
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 2,
            color: enabled ? const Color(0xFF0A0A0B) : AppColors.textTertiary,
          ),
        ),
      ),
    );
  }
}

class RunListTile extends StatelessWidget {
  const RunListTile({super.key, required this.record, this.onTap});

  final RunRecord record;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    formatDate(record.startedAt),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        formatDistance(record.distanceMeters),
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w400,
                          letterSpacing: -1,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'km',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatDuration(record.duration),
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${formatPace(record.paceSecPerKm)} /km',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
