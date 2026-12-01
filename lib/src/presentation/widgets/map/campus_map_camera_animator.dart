import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Animador suave de cámara para transiciones de centro, zoom y rotación
/// sobre [MapController], con interpolación por el arco angular más corto.
class CampusMapCameraAnimator {
  final MapController mapController;
  final AnimationController _controller;

  LatLng? _startCenter;
  LatLng? _endCenter;
  double _startZoom = 16.5;
  double _endZoom = 16.5;
  double _startRotation = 0.0;
  double _endRotation = 0.0;

  CampusMapCameraAnimator({
    required this.mapController,
    required TickerProvider vsync,
    Duration duration = const Duration(milliseconds: 360),
  }) : _controller = AnimationController(vsync: vsync, duration: duration) {
    _controller.addListener(_onTick);
  }

  void animateTo({
    required LatLng center,
    double? zoom,
    double? rotation,
  }) {
    try {
      final cam = mapController.camera;
      _startCenter = cam.center;
      _endCenter = center;
      _startZoom = cam.zoom;
      _endZoom = zoom ?? cam.zoom;
      _startRotation = cam.rotation;
      _endRotation = rotation ?? cam.rotation;
      _controller
        ..reset()
        ..forward();
    } catch (_) {
      try {
        mapController.move(center, zoom ?? 16.5);
        if (rotation != null) {
          mapController.rotate(rotation);
        }
      } catch (_) {}
    }
  }

  void _onTick() {
    final start = _startCenter;
    final end = _endCenter;
    if (start == null || end == null) return;

    final t = Curves.easeOutCubic.transform(_controller.value);
    final lat = start.latitude + (end.latitude - start.latitude) * t;
    final lng = start.longitude + (end.longitude - start.longitude) * t;
    final zoom = _startZoom + (_endZoom - _startZoom) * t;

    final deltaRot = ((_endRotation - _startRotation + 540.0) % 360.0) - 180.0;
    final rot = _startRotation + deltaRot * t;

    try {
      mapController.moveAndRotate(LatLng(lat, lng), zoom, rot);
    } catch (_) {}
  }

  void dispose() {
    _controller.removeListener(_onTick);
    _controller.dispose();
  }
}
