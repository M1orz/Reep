import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';

import '../models/workout_plan.dart';
import 'module_announcement.dart';

/// 基于 flutter_tts 的模块播报实现。
/// announce/stop/dispose 同步返回且永不抛出，插件错误全部在本类内消化。
class FlutterModuleAnnouncer implements ModuleAnnouncer {
  FlutterModuleAnnouncer({FlutterTts? tts}) : _tts = tts ?? FlutterTts();

  static const _language = 'zh-CN';
  static const _speechRate = 0.45;
  static const _speakTimeout = Duration(seconds: 20);

  final FlutterTts _tts;

  String? _pendingText;
  bool _disposed = false;
  bool _configured = false;
  Future<void>? _worker;

  @override
  void announce(WorkoutModule module) {
    if (_disposed) return;
    _pendingText = moduleAnnouncementText(module);
    _ignoreErrors(() => _tts.stop());
    _ensureWorker();
  }

  @override
  void stop() {
    _pendingText = null;
    _ignoreErrors(() => _tts.stop());
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _pendingText = null;
    _ignoreErrors(() => _tts.stop());
  }

  void _ensureWorker() {
    if (_worker != null) return;
    _worker = _drain();
  }

  /// 串行处理初始化与播报；latest-wins：只保留最新一条待播文本。
  Future<void> _drain() async {
    try {
      await _configure();
      while (!_disposed && _pendingText != null) {
        final text = _pendingText!;
        _pendingText = null;
        try {
          await _tts.stop();
          await _tts.speak(text).timeout(_speakTimeout);
        } catch (_) {
          // 单次播报失败只影响语音，不向外传播。
        }
      }
    } catch (_) {
      // 初始化失败时静默降级为无播报。
    } finally {
      _worker = null;
      if (!_disposed && _pendingText != null) _ensureWorker();
    }
  }

  Future<void> _configure() async {
    if (_configured) return;
    _configured = true;
    try {
      await _tts.awaitSpeakCompletion(true);
      await _tts.setSpeechRate(_speechRate);
      await _tts.setLanguage(_language);
    } catch (_) {
      // 中文语音不可用时回退设备默认引擎，只尝试一次。
    }
  }

  void _ignoreErrors(Future<dynamic> Function() action) {
    try {
      unawaited(action().then((_) {}, onError: (_) {}));
    } catch (_) {
      // 同步抛出的插件错误同样不允许逃出端口边界。
    }
  }
}
