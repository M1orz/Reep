import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../services/home_location_controller.dart';
import '../theme.dart';
import '../utils/coord_converter.dart';
import 'reep_map_style.dart';

/// 右上角的小尺寸实时地图：半透明、左下边缘渐隐、不可交互。
class LiveLocationMap extends StatefulWidget {
  const LiveLocationMap({
    super.key,
    this.active = true,
    this.source,
    this.zoom = 14.5,
  });

  final bool active;
  final HomeLocationSource? source;

  /// 较低的缩放级别让路网与地名保持稀疏。
  final double zoom;

  @override
  State<LiveLocationMap> createState() => _LiveLocationMapState();
}

class _LiveLocationMapState extends State<LiveLocationMap>
    with WidgetsBindingObserver {
  late final HomeLocationController _controller;
  final MapController _mapController = MapController();

  bool _mapReady = false;
  bool _hasCentered = false;

  @override
  void initState() {
    super.initState();
    _controller = HomeLocationController(source: widget.source);
    _controller.addListener(_onControllerChanged);
    WidgetsBinding.instance.addObserver(this);
    if (widget.active) {
      _controller.start();
    }
  }

  @override
  void didUpdateWidget(covariant LiveLocationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active == widget.active) return;
    if (widget.active) {
      _controller.start();
    } else {
      _controller.stop();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _controller.stop();
    } else if (state == AppLifecycleState.resumed && widget.active) {
      _controller.resume();
    }
  }

  void _onControllerChanged() {
    if (!mounted) return;
    setState(() {});
    _centerIfPossible();
  }

  void _onMapReady() {
    _mapReady = true;
    _centerIfPossible();
  }

  void _centerIfPossible() {
    final position = _controller.position;
    if (!_mapReady || _hasCentered || position == null) return;

    _hasCentered = true;
    final point = _toMapPoint(position);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final size = context.size ?? Size.zero;
      _mapController.move(
        point,
        widget.zoom,
        offset: Offset(size.width * 0.15, -size.height * 0.22),
      );
    });
  }

  LatLng _toMapPoint(Position position) {
    final converted = CoordConverter.wgs84ToGcj02(
      position.latitude,
      position.longitude,
    );
    return LatLng(converted.lat, converted.lng);
  }

  @override
  Widget build(BuildContext context) {
    final position = _controller.position;
    final point = position == null ? null : _toMapPoint(position);

    return ClipPath(
      clipper: const _DiagonalMapClipper(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 地图本身不接收手势，边缘渐隐让它融进首页背景。
          IgnorePointer(
            child: ShaderMask(
              shaderCallback: (rect) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.white,
                  Colors.white,
                  Colors.transparent,
                ],
                stops: [0.0, 0.18, 0.62, 1.0],
              ).createShader(rect),
              blendMode: BlendMode.dstIn,
              child: ShaderMask(
                shaderCallback: (rect) => const LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Colors.transparent,
                    Colors.transparent,
                    Colors.white,
                  ],
                  stops: [0.0, 0.24, 0.95],
                ).createShader(rect),
                blendMode: BlendMode.dstIn,
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: const LatLng(0, 0),
                    initialZoom: 2,
                    minZoom: 2,
                    maxZoom: 18,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.none,
                    ),
                    backgroundColor: AppColors.bg,
                    onMapReady: _onMapReady,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: reepMapTileUrl,
                      subdomains: reepMapSubdomains,
                      userAgentPackageName: 'com.reep.reep',
                      tileBuilder: reepHomeTileBuilder,
                    ),
                    if (point != null)
                      CircleLayer(
                        circles: [
                          CircleMarker(
                            point: point,
                            radius: position!.accuracy.isFinite
                                ? position.accuracy.clamp(10, 160).toDouble()
                                : 40,
                            useRadiusInMeter: true,
                            color: AppColors.danger.withValues(alpha: 0.05),
                            borderColor: AppColors.danger.withValues(
                              alpha: 0.18,
                            ),
                            borderStrokeWidth: 0.8,
                          ),
                        ],
                      ),
                    if (point != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: point,
                            width: 26,
                            height: 26,
                            child: const _LocationMarker(),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (_controller.status == HomeLocationStatus.requesting &&
              position == null)
            const _LocationStatusOverlay.loading()
          else if (_controller.status == HomeLocationStatus.permissionDenied)
            _LocationStatusOverlay.permission(
              onEnable: () => _controller.restart(),
              onSettings: _controller.openSettings,
            )
          else if (_controller.status == HomeLocationStatus.serviceDisabled)
            _LocationStatusOverlay.settings(
              message: _controller.errorMessage ?? '定位服务未开启',
              onSettings: _controller.openSettings,
            )
          else if (_controller.status == HomeLocationStatus.error)
            _LocationStatusOverlay.error(
              message: _controller.errorMessage ?? '定位暂不可用',
              onRetry: () => _controller.restart(requestPermission: false),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    _mapController.dispose();
    super.dispose();
  }
}

/// 细红线环 + 小红点：比旧的荧光绿标记更克制，也不会盖住路网。
/// 左边缘顶部向左、底部向右收的斜切：下方左侧文字露得更多。
class _DiagonalMapClipper extends CustomClipper<ui.Path> {
  const _DiagonalMapClipper();

  @override
  ui.Path getClip(Size size) {
    return ui.Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width * 0.18, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant _DiagonalMapClipper oldClipper) => false;
}

class _LocationMarker extends StatelessWidget {
  const _LocationMarker();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.danger.withValues(alpha: 0.10),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.32),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.danger.withValues(alpha: 0.30),
              blurRadius: 8,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.danger,
          ),
        ),
      ),
    );
  }
}

/// 状态提示压成一列，保证在小尺寸地图里不溢出。
class _LocationStatusOverlay extends StatelessWidget {
  const _LocationStatusOverlay._({
    required this.icon,
    required this.message,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  const _LocationStatusOverlay.loading()
    : this._(icon: Icons.location_searching, message: '正在定位');

  const _LocationStatusOverlay.permission({
    required VoidCallback onEnable,
    required VoidCallback onSettings,
  }) : this._(
         icon: Icons.location_disabled_outlined,
         message: '定位未开启',
         primaryLabel: '开启定位',
         onPrimary: onEnable,
         secondaryLabel: '去设置',
         onSecondary: onSettings,
       );

  const _LocationStatusOverlay.settings({
    required String message,
    required VoidCallback onSettings,
  }) : this._(
         icon: Icons.location_off_outlined,
         message: message,
         primaryLabel: '去设置',
         onPrimary: onSettings,
       );

  const _LocationStatusOverlay.error({
    required String message,
    required VoidCallback onRetry,
  }) : this._(
         icon: Icons.wifi_off_outlined,
         message: message,
         primaryLabel: '重试',
         onPrimary: onRetry,
       );

  final IconData icon;
  final String message;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final hasActions = primaryLabel != null || secondaryLabel != null;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 164),
        child: Container(
          padding: EdgeInsets.fromLTRB(10, 8, 10, hasActions ? 4 : 8),
          decoration: BoxDecoration(
            color: AppColors.surface.withValues(alpha: 0.93),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.surfaceHigh, width: 0.8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 14, color: AppColors.textSecondary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.3,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              if (hasActions)
                Wrap(
                  spacing: 0,
                  runSpacing: 0,
                  children: [
                    if (primaryLabel != null)
                      _OverlayAction(
                        label: primaryLabel!,
                        onPressed: onPrimary,
                      ),
                    if (secondaryLabel != null)
                      _OverlayAction(
                        label: secondaryLabel!,
                        onPressed: onSecondary,
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OverlayAction extends StatelessWidget {
  const _OverlayAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(0, 28),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
      ),
      child: Text(label),
    );
  }
}
