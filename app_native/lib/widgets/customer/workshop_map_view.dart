import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Interactive OpenStreetMap widget for viewing and panning around the workshop location.
class WorkshopMapView extends StatefulWidget {
  const WorkshopMapView({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.workshopTitle,
    required this.workshopAddress,
    this.isFullscreen = false,
    this.tileProvider,
    this.onOpenFullscreen,
    this.onOpenDirections,
  });

  final double latitude;
  final double longitude;
  final String workshopTitle;
  final String workshopAddress;
  final bool isFullscreen;
  final TileProvider? tileProvider;
  final VoidCallback? onOpenFullscreen;
  final VoidCallback? onOpenDirections;

  @override
  State<WorkshopMapView> createState() => _WorkshopMapViewState();
}

class _WorkshopMapViewState extends State<WorkshopMapView> {
  late final MapController _mapController = MapController();
  double _currentZoom = 16.0;

  static const double _minZoom = 5.0;
  static const double _maxZoom = 19.0;

  @override
  void initState() {
    super.initState();
    _currentZoom = widget.isFullscreen ? 16.5 : 15.8;
  }

  @override
  void didUpdateWidget(covariant WorkshopMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.latitude != widget.latitude ||
        oldWidget.longitude != widget.longitude) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _moveTo(LatLng(widget.latitude, widget.longitude), _currentZoom);
      });
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  LatLng get _workshopPoint => LatLng(widget.latitude, widget.longitude);

  void _moveTo(LatLng target, double zoom) {
    final clampedZoom = zoom.clamp(_minZoom, _maxZoom);
    try {
      _mapController.move(target, clampedZoom);
      setState(() {
        _currentZoom = clampedZoom;
      });
    } catch (_) {
      // Ignore if controller is not yet attached to a rendered map.
    }
  }

  void _zoomBy(double delta) {
    double currentZoom = _currentZoom;
    LatLng currentCenter = _workshopPoint;
    try {
      currentZoom = _mapController.camera.zoom;
      currentCenter = _mapController.camera.center;
    } catch (_) {}
    _moveTo(currentCenter, currentZoom + delta);
  }

  void _recenter() {
    _moveTo(_workshopPoint, widget.isFullscreen ? 16.5 : 15.8);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Subtle fallback background while map tiles load
        const Positioned.fill(
          child: ColoredBox(color: Color(0xFFE2E8F0)),
        ),

        Positioned.fill(
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _workshopPoint,
              initialZoom: _currentZoom,
              minZoom: _minZoom,
              maxZoom: _maxZoom,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onPositionChanged: (camera, hasGesture) {
                _currentZoom = camera.zoom;
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.suachuabientan.system',
                tileProvider:
                    widget.tileProvider ??
                    NetworkTileProvider(silenceExceptions: true),
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: _workshopPoint,
                    width: 190,
                    height: 68,
                    alignment: Alignment.topCenter,
                    child: _WorkshopPinMarker(title: widget.workshopTitle),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Top-left drag hint pill on inline preview
        if (!widget.isFullscreen)
          Positioned(
            top: 10,
            left: 10,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.move, size: 11, color: Colors.white),
                    SizedBox(width: 4),
                    Text(
                      'Kéo để xem bản đồ',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        // Bottom-right Zoom & Recenter controls
        Positioned(
          right: 10,
          bottom: 10,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MapControlButton(
                key: ValueKey(
                  widget.isFullscreen
                      ? 'btn-map-recenter-full'
                      : 'btn-map-recenter',
                ),
                icon: LucideIcons.locateFixed,
                tooltip: 'Về vị trí xưởng',
                onTap: _recenter,
              ),
              const SizedBox(height: 6),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      key: ValueKey(
                        widget.isFullscreen
                            ? 'btn-map-zoom-in-full'
                            : 'btn-map-zoom-in',
                      ),
                      onTap: () => _zoomBy(1),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(10),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(7),
                        child: Icon(
                          LucideIcons.plus,
                          size: 16,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    const SizedBox(
                      width: 24,
                      height: 1,
                      child: ColoredBox(color: Color(0xFFE2E8F0)),
                    ),
                    InkWell(
                      key: ValueKey(
                        widget.isFullscreen
                            ? 'btn-map-zoom-out-full'
                            : 'btn-map-zoom-out',
                      ),
                      onTap: () => _zoomBy(-1),
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(10),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(7),
                        child: Icon(
                          LucideIcons.minus,
                          size: 16,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // OpenStreetMap Attribution
        Positioned(
          left: 8,
          bottom: 8,
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                '© OpenStreetMap',
                style: TextStyle(
                  fontSize: 9,
                  color: Color(0xFF475569),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _WorkshopPinMarker extends StatelessWidget {
  const _WorkshopPinMarker({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: const Color(0xFF2563EB),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2563EB).withValues(alpha: 0.45),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: const Center(
            child: Icon(
              LucideIcons.mapPin,
              size: 14,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.95),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        elevation: 2,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Icon(icon, size: 16, color: const Color(0xFF0F172A)),
          ),
        ),
      ),
    );
  }
}

/// Fullscreen interactive map dialog so customers can comfortably pan and zoom.
Future<void> showWorkshopMapFullscreen(
  BuildContext context, {
  required double latitude,
  required double longitude,
  required String workshopTitle,
  required String workshopAddress,
  required VoidCallback onOpenDirections,
  required VoidCallback onOpenExternalMap,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (dialogContext) => Scaffold(
        appBar: AppBar(
          backgroundColor: const Color(0xFF0F172A),
          foregroundColor: Colors.white,
          title: const Text(
            'Vị trí xưởng sửa chữa',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          actions: [
            TextButton.icon(
              onPressed: onOpenExternalMap,
              icon: const Icon(
                LucideIcons.externalLink,
                size: 15,
                color: Color(0xFF93C5FD),
              ),
              label: const Text(
                'Google Maps',
                style: TextStyle(
                  color: Color(0xFF93C5FD),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: WorkshopMapView(
                latitude: latitude,
                longitude: longitude,
                workshopTitle: workshopTitle,
                workshopAddress: workshopAddress,
                isFullscreen: true,
              ),
            ),
            SafeArea(
              top: false,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      workshopTitle,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      workshopAddress,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1D4ED8),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: onOpenDirections,
                        icon: const Icon(LucideIcons.navigation, size: 16),
                        label: const Text(
                          'Chỉ đường bằng Google Maps',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
