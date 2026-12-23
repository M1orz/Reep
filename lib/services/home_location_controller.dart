import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

enum HomeLocationStatus {
  idle,
  requesting,
  ready,
  permissionDenied,
  serviceDisabled,
  error,
}

abstract interface class HomeLocationSource {
  Future<LocationPermission> checkPermission();

  Future<LocationPermission> requestPermission();

  Future<Position?> lastKnownPosition();

  Stream<Position> positionStream();

  Future<bool> openAppSettings();
}

class GeolocatorHomeLocationSource implements HomeLocationSource {
  const GeolocatorHomeLocationSource();

  @override
  Future<LocationPermission> checkPermission() => Geolocator.checkPermission();

  @override
  Future<LocationPermission> requestPermission() =>
      Geolocator.requestPermission();

  @override
  Future<Position?> lastKnownPosition() => Geolocator.getLastKnownPosition(
    forceAndroidLocationManager:
        defaultTargetPlatform == TargetPlatform.android,
  );

  @override
  Stream<Position> positionStream() {
    final settings = defaultTargetPlatform == TargetPlatform.android
        ? AndroidSettings(
            forceLocationManager: true,
            accuracy: LocationAccuracy.medium,
            distanceFilter: 15,
            intervalDuration: const Duration(seconds: 3),
          )
        : const LocationSettings(
            accuracy: LocationAccuracy.medium,
            distanceFilter: 15,
          );
    return Geolocator.getPositionStream(locationSettings: settings);
  }

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();
}

/// Owns the home page location stream independently from RunSession.
class HomeLocationController extends ChangeNotifier {
  HomeLocationController({HomeLocationSource? source})
    : _source = source ?? const GeolocatorHomeLocationSource();

  final HomeLocationSource _source;
  StreamSubscription<Position>? _subscription;

  HomeLocationStatus _status = HomeLocationStatus.idle;
  Position? _position;
  String? _errorMessage;
  bool _active = false;
  bool _disposed = false;

  HomeLocationStatus get status => _status;
  Position? get position => _position;
  String? get errorMessage => _errorMessage;
  bool get isActive => _active;

  Future<void> start({bool requestPermission = true}) async {
    if (_disposed || _active) return;
    _active = true;
    _status = HomeLocationStatus.requesting;
    _errorMessage = null;
    notifyListeners();

    LocationPermission permission;
    try {
      permission = await _source.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await _source.requestPermission();
      }
    } catch (error) {
      _handleError(error);
      return;
    }

    if (_disposed || !_active) return;
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      _status = HomeLocationStatus.permissionDenied;
      notifyListeners();
      return;
    }

    try {
      final lastKnown = await _source.lastKnownPosition();
      if (_disposed || !_active) return;
      if (lastKnown != null) {
        _position = lastKnown;
      }

      await _subscription?.cancel();
      _subscription = _source.positionStream().listen(
        _onPosition,
        onError: _handleError,
        cancelOnError: false,
      );
      _status = HomeLocationStatus.ready;
      notifyListeners();
    } catch (error) {
      _handleError(error);
    }
  }

  Future<void> restart({bool requestPermission = true}) async {
    stop();
    await start(requestPermission: requestPermission);
  }

  Future<void> resume() async {
    if (_disposed) return;
    if (_status == HomeLocationStatus.permissionDenied ||
        _status == HomeLocationStatus.serviceDisabled) {
      await restart(requestPermission: false);
    } else if (!_active) {
      await start(requestPermission: false);
    }
  }

  Future<bool> openSettings() => _source.openAppSettings();

  void stop() {
    if (_disposed) return;
    _active = false;
    _subscription?.cancel();
    _subscription = null;
    if (_status == HomeLocationStatus.requesting) {
      _status = HomeLocationStatus.idle;
    }
    notifyListeners();
  }

  void _onPosition(Position position) {
    if (_disposed) return;
    _position = position;
    _status = HomeLocationStatus.ready;
    notifyListeners();
  }

  void _handleError(Object error) {
    if (_disposed) return;
    _subscription?.cancel();
    _subscription = null;
    if (error is LocationServiceDisabledException) {
      _status = HomeLocationStatus.serviceDisabled;
      _errorMessage = '请先打开手机定位服务';
    } else if (error is PermissionDeniedException) {
      _status = HomeLocationStatus.permissionDenied;
      _errorMessage = '需要定位权限才能显示当前位置';
    } else {
      _status = HomeLocationStatus.error;
      _errorMessage = '定位暂不可用，请稍后重试';
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _active = false;
    _subscription?.cancel();
    _subscription = null;
    super.dispose();
  }
}
