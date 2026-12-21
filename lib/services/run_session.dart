import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/run_record.dart';
import '../models/workout_plan.dart';
import 'module_announcement.dart';
import 'workout_progress.dart';

enum RunState { idle, running, paused, finished }

/// 训练模块状态。
enum ModulePhase { active, completed }

/// 当前正在执行的训练模块信息。
class ActiveModule {
  ActiveModule({
    required this.index,
    required this.module,
    required this.phase,
  });

  final int index;
  final WorkoutModule module;
  ModulePhase phase;

  /// 当前模块已用时间（秒）。
  double elapsedInModule = 0;

  /// 当前模块已跑距离（米）。
  double distanceInModule = 0;

  /// 当前模块的进度（0.0 ~ 1.0）。
  double get progress {
    if (phase == ModulePhase.completed) return 1.0;
    final dur = module.durationSeconds;
    final dist = module.distanceMeters;
    if (dur > 0) return (elapsedInModule / dur).clamp(0.0, 1.0);
    if (dist > 0) return (distanceInModule / dist).clamp(0.0, 1.0);
    return 0.0;
  }

  bool get isComplete {
    if (phase == ModulePhase.completed) return true;
    final dur = module.durationSeconds;
    final dist = module.distanceMeters;
    if (dur > 0 && elapsedInModule >= dur) return true;
    if (dist > 0 && distanceInModule >= dist) return true;
    return false;
  }
}

/// 跑步会话：负责计时、GPS 采样、距离累计。
class RunSession extends ChangeNotifier {
  RunSession({ModuleAnnouncer? announcer})
      : _announcer = announcer ?? const NoopModuleAnnouncer();

  final ModuleAnnouncer _announcer;

  RunState _state = RunState.idle;
  Duration _elapsed = Duration.zero;
  double _distanceMeters = 0;
  double? _currentSpeedMps;
  DateTime? _startedAt;
  String? _error;

  final List<TrackPoint> _track = [];
  Timer? _ticker;
  StreamSubscription<Position>? _positionSub;
  Position? _lastLocation;

  /// 当前训练计划（null 表示自由跑）。
  WorkoutPlan? _workoutPlan;

  /// 训练模块游标；定位权限成功后创建，是模块状态的唯一写入者。
  WorkoutProgress? _progress;

  bool _disposed = false;
  int _startAttempt = 0;

  RunState get state => _state;
  Duration get elapsed => _elapsed;
  double get distanceMeters => _distanceMeters;
  double get distanceKm => _distanceMeters / 1000;
  List<TrackPoint> get track => List.unmodifiable(_track);
  DateTime? get startedAt => _startedAt;
  String? get error => _error;
  bool get hasGpsFix => _lastLocation != null;

  /// 当前训练计划。
  WorkoutPlan? get workoutPlan => _workoutPlan;

  /// 是否在使用训练计划。
  bool get isWorkout =>
      _workoutPlan != null && _workoutPlan!.modules.isNotEmpty;

  /// 当前模块信息（仅在训练模式下有效）。
  ActiveModule? get activeModule {
    if (!isWorkout) return null;
    final progress = _progress;
    if (progress == null) {
      return ActiveModule(
        index: 0,
        module: _workoutPlan!.modules.first,
        phase: ModulePhase.active,
      );
    }
    if (!progress.hasCurrent) return null;
    final module = _workoutPlan!.modules[progress.currentIndex];
    return ActiveModule(
      index: progress.currentIndex,
      module: module,
      phase: ModulePhase.active,
    );
  }

  /// 已完成模块数。
  int get completedModuleCount {
    if (!isWorkout) return 0;
    return _progress?.currentIndex ?? 0;
  }

  /// 总模块数。
  int get totalModuleCount {
    if (!isWorkout) return 0;
    return _workoutPlan!.modules.length;
  }

  /// 实时配速（秒/公里）。速度过低或无信号时为 null。
  double? get currentPaceSecPerKm {
    final speed = _currentSpeedMps;
    if (speed == null || speed < 0.5) return null;
    return 1000 / speed;
  }

  /// 平均配速（秒/公里）。
  double? get avgPaceSecPerKm {
    if (_distanceMeters < 50 || _elapsed.inSeconds == 0) return null;
    return _elapsed.inSeconds / distanceKm;
  }

  /// 设置训练计划。在 start() 之前调用。
  void setWorkoutPlan(WorkoutPlan? plan) {
    _workoutPlan = plan;
    notifyListeners();
  }

  /// 定位权限检查。
  ///
  /// 这里刻意不调用 [Geolocator.isLocationServiceEnabled]：它在 Android 上固定
  /// 走 fused 实现（geolocator_android 的
  /// `GeolocationManager.isLocationServiceEnabled` 内部硬编码
  /// `createLocationClient(context, false, null)`），最终调用 Google Play
  /// services 的 `SettingsClient.checkLocationSettings()`。本机上正是这条 GMS
  /// 设置检查反复拉起 `LocationSettingsCheckerActivity` 并销毁当前 Activity，
  /// 导致定位请求始终注册不上。
  ///
  /// 定位服务是否开启改由 [Geolocator.getPositionStream] 的
  /// `forceLocationManager` 路径检查（纯 `LocationManager.isProviderEnabled`，
  /// 不经过 GMS），结果在 [_onPositionError] 中映射为 [error]。
  Future<bool> _ensurePermission() async {
    LocationPermission permission;
    try {
      permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
    } catch (_) {
      _error = '无法获取定位权限，请稍后重试';
      notifyListeners();
      return false;
    }

    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      _error = '需要定位权限才能记录轨迹';
      notifyListeners();
      return false;
    }

    _error = null;
    return true;
  }

  Future<void> start() async {
    if (_state == RunState.running) return;
    final attempt = ++_startAttempt;
    _announcer.stop();

    if (!await _ensurePermission()) return;
    if (_disposed || attempt != _startAttempt) return;

    _state = RunState.running;
    _startedAt = DateTime.now();
    _elapsed = Duration.zero;
    _distanceMeters = 0;
    _track.clear();
    _lastLocation = null;
    _progress = null;

    // 权限成功后创建游标；start 在返回前同步播报第一个模块。
    if (isWorkout) {
      _progress = WorkoutProgress.start(
        _workoutPlan!,
        now: DateTime.now(),
        distanceMeters: _distanceMeters,
        onModuleStart: _onModuleStart,
      );
    }

    notifyListeners();

    _startTicker();
    _startPositionStream();
  }

  void pause() {
    if (_state != RunState.running) return;
    _state = RunState.paused;
    _ticker?.cancel();
    notifyListeners();
  }

  void resume() {
    if (_state != RunState.paused) return;
    _state = RunState.running;
    _lastLocation = null;

    // 恢复时重置模块计时，避免暂停期间被计入。
    _progress?.markResumed(
      now: DateTime.now(),
      distanceMeters: _distanceMeters,
    );

    _startTicker();
    notifyListeners();
  }

  /// 结束并返回本次记录；调用方负责持久化。
  RunRecord finish() {
    _announcer.stop();
    _ticker?.cancel();
    _positionSub?.cancel();
    _positionSub = null;
    _state = RunState.finished;
    notifyListeners();

    return RunRecord(
      id: (_startedAt ?? DateTime.now()).millisecondsSinceEpoch.toString(),
      startedAt: _startedAt ?? DateTime.now(),
      duration: _elapsed,
      distanceMeters: _distanceMeters,
      track: List.of(_track),
    );
  }

  void reset() {
    _startAttempt++;
    _announcer.stop();
    _ticker?.cancel();
    _positionSub?.cancel();
    _positionSub = null;
    _state = RunState.idle;
    _elapsed = Duration.zero;
    _distanceMeters = 0;
    _currentSpeedMps = null;
    _startedAt = null;
    _lastLocation = null;
    _workoutPlan = null;
    _progress = null;
    _track.clear();
    notifyListeners();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _elapsed += const Duration(seconds: 1);

      // 训练模式：推进当前模块计时。
      _advanceModule(ModuleAdvanceSource.ticker);

      notifyListeners();
    });
  }

  /// 唯一的模块推进入口；计时器与 GPS 距离都从这里进入。
  void _advanceModule(ModuleAdvanceSource source) {
    _progress?.advance(
      source: source,
      now: DateTime.now(),
      distanceMeters: _distanceMeters,
    );
  }

  void _onModuleStart(ModuleStart start) {
    try {
      _announcer.announce(start.module);
    } catch (_) {
      // 播报器违反不抛出契约时也不打断跑步状态机。
    }
  }

  void _startPositionStream() {
    _positionSub?.cancel();
    try {
      _positionSub = Geolocator.getPositionStream(
        locationSettings: AndroidSettings(
          // 强制走系统 LocationManager，绕开 fused provider 与 Google Play
          // services 的设置检查（本机上那条路径会反复拉起
          // LocationSettingsCheckerActivity 并销毁 Activity）。
          forceLocationManager: true,
          accuracy: LocationAccuracy.high,
          distanceFilter: 5,
          intervalDuration: const Duration(seconds: 1),
        ),
      ).listen(
        _onLocation,
        onError: _onPositionError,
        cancelOnError: false,
      );
    } catch (e) {
      _onPositionError(e);
    }
  }

  /// 定位流错误：全部收敛到 [error]，不向页面抛出。
  void _onPositionError(Object error) {
    if (_disposed) return;
    if (_state == RunState.idle || _state == RunState.finished) return;

    if (error is LocationServiceDisabledException) {
      _error = '请先打开手机定位服务';
    } else if (error is PermissionDeniedException ||
        error is PermissionDefinitionsNotFoundException ||
        error is InvalidPermissionException) {
      _error = '需要定位权限才能记录轨迹';
    } else {
      _error = '定位服务异常，请稍后重试';
    }
    notifyListeners();
  }

  void _onLocation(Position location) {
    if (_disposed) return;
    if (location.accuracy > 30) return;
    if (_state != RunState.running) {
      _lastLocation = null;
      return;
    }

    _currentSpeedMps = location.speed >= 0 ? location.speed : null;

    final last = _lastLocation;
    if (last != null) {
      final delta = _haversine(
        last.latitude,
        last.longitude,
        location.latitude,
        location.longitude,
      );

      final dt = _timeDiffSeconds(last, location);
      if (delta >= 2 && (dt <= 0 || delta / dt < 50)) {
        _distanceMeters += delta;

        // 训练模式：检查距离模块是否完成。
        _advanceModule(ModuleAdvanceSource.gpsDistance);
      }
    }

    _lastLocation = location;
    _track.add(
      TrackPoint(
        lat: location.latitude,
        lng: location.longitude,
        timestamp: location.timestamp.toLocal(),
      ),
    );
    notifyListeners();
  }

  /// Haversine 公式计算两点间距离（米）。
  static double _haversine(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371000;
    final dLat = _toRad(lat2 - lat1);
    final dLng = _toRad(lng2 - lng1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRad(lat1)) *
            math.cos(_toRad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return 2 * r * math.asin(math.sqrt(a));
  }

  static double _toRad(double deg) => deg * math.pi / 180;

  static double _timeDiffSeconds(Position a, Position b) {
    return b.timestamp.difference(a.timestamp).inMilliseconds / 1000;
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    _positionSub?.cancel();
    _announcer.stop();
    _announcer.dispose();
    super.dispose();
  }
}
