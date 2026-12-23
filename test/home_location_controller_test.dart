import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:reep/services/home_location_controller.dart';

Position _position(double latitude, double longitude, {double accuracy = 12}) {
  return Position(
    longitude: longitude,
    latitude: latitude,
    timestamp: DateTime(2026, 12, 22, 10),
    accuracy: accuracy,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
}

class _FakeLocationSource implements HomeLocationSource {
  _FakeLocationSource({
    this.permission = LocationPermission.whileInUse,
    this.requestResult = LocationPermission.whileInUse,
    this.lastKnown,
  });

  LocationPermission permission;
  LocationPermission requestResult;
  Position? lastKnown;
  final StreamController<Position> positions =
      StreamController<Position>.broadcast();
  int checkPermissionCalls = 0;
  int requestPermissionCalls = 0;
  int positionStreamCalls = 0;

  @override
  Future<LocationPermission> checkPermission() async {
    checkPermissionCalls++;
    return permission;
  }

  @override
  Future<LocationPermission> requestPermission() async {
    requestPermissionCalls++;
    permission = requestResult;
    return permission;
  }

  @override
  Future<Position?> lastKnownPosition() async => lastKnown;

  @override
  Stream<Position> positionStream() {
    positionStreamCalls++;
    return positions.stream;
  }

  @override
  Future<bool> openAppSettings() async => true;
}

void main() {
  test(
    'starts with permission, last known position, and live updates',
    () async {
      final source = _FakeLocationSource(
        permission: LocationPermission.denied,
        lastKnown: _position(39.9, 116.4),
      );
      final controller = HomeLocationController(source: source);
      addTearDown(() async {
        controller.dispose();
        await source.positions.close();
      });

      await controller.start();

      expect(source.requestPermissionCalls, 1);
      expect(source.positionStreamCalls, 1);
      expect(controller.status, HomeLocationStatus.ready);
      expect(controller.position?.latitude, 39.9);

      source.positions.add(_position(39.91, 116.41));
      await Future<void>.delayed(Duration.zero);
      expect(controller.position?.longitude, 116.41);

      controller.stop();
      expect(controller.isActive, isFalse);
      expect(source.positions.hasListener, isFalse);
    },
  );

  test('does not subscribe when permission remains denied', () async {
    final source = _FakeLocationSource(
      permission: LocationPermission.denied,
      requestResult: LocationPermission.denied,
    );
    final controller = HomeLocationController(source: source);
    addTearDown(() async {
      controller.dispose();
      await source.positions.close();
    });

    await controller.start(requestPermission: false);

    expect(source.checkPermissionCalls, 1);
    expect(source.requestPermissionCalls, 0);
    expect(source.positionStreamCalls, 0);
    expect(controller.status, HomeLocationStatus.permissionDenied);

    await controller.restart();
    expect(source.requestPermissionCalls, 1);
    expect(controller.status, HomeLocationStatus.permissionDenied);
  });

  test('resume reuses the stream and stop cancels it', () async {
    final source = _FakeLocationSource(lastKnown: _position(31.2, 121.4));
    final controller = HomeLocationController(source: source);
    addTearDown(() async {
      controller.dispose();
      await source.positions.close();
    });

    await controller.start();
    controller.stop();
    await controller.resume();

    expect(source.positionStreamCalls, 2);
    expect(source.positions.hasListener, isTrue);

    controller.stop();
    expect(source.positions.hasListener, isFalse);
  });

  test('location service errors become a recoverable state', () async {
    final source = _FakeLocationSource();
    final controller = HomeLocationController(source: source);
    addTearDown(() async {
      controller.dispose();
      await source.positions.close();
    });

    await controller.start();
    source.positions.addError(LocationServiceDisabledException());
    await Future<void>.delayed(Duration.zero);

    expect(controller.status, HomeLocationStatus.serviceDisabled);
    expect(controller.errorMessage, '请先打开手机定位服务');
  });
}
