import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:system_inverter_likenew/widgets/customer/workshop_map_view.dart';

class _TestTileProvider extends TileProvider {
  _TestTileProvider();

  // Valid 1x1 transparent PNG
  static final Uint8List _transparentPng = Uint8List.fromList([
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
    0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
    0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
    0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
  ]);

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return MemoryImage(_transparentPng);
  }
}

void main() {
  testWidgets('WorkshopMapView renders pin, supports pan/drag, zoom, and recenter', (
    tester,
  ) async {
    const lat = 10.854611;
    const lng = 106.703212;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 240,
            child: WorkshopMapView(
              latitude: lat,
              longitude: lng,
              workshopTitle: 'Xưởng Inverter LikeNew',
              workshopAddress: '243 QL1A, TP. Hồ Chí Minh',
              tileProvider: _TestTileProvider(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Xưởng Inverter LikeNew'), findsOneWidget);
    expect(find.text('Kéo để xem bản đồ'), findsOneWidget);
    expect(find.text('© OpenStreetMap'), findsOneWidget);

    final initialPinPos = tester.getCenter(find.text('Xưởng Inverter LikeNew'));

    // Pan/drag the map horizontally and vertically
    await tester.drag(find.byType(FlutterMap), const Offset(-80, -40));
    await tester.pumpAndSettle();

    final draggedPinPos = tester.getCenter(find.text('Xưởng Inverter LikeNew'));
    expect(draggedPinPos, isNot(equals(initialPinPos)));

    // Zoom in and zoom out buttons work
    await tester.tap(find.byKey(const ValueKey('btn-map-zoom-in')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('btn-map-zoom-out')));
    await tester.pumpAndSettle();

    // Recenter moves marker back to center
    await tester.tap(find.byKey(const ValueKey('btn-map-recenter')));
    await tester.pumpAndSettle();

    final recenteredPinPos = tester.getCenter(
      find.text('Xưởng Inverter LikeNew'),
    );
    expect((recenteredPinPos.dx - initialPinPos.dx).abs(), lessThan(2.0));
    expect((recenteredPinPos.dy - initialPinPos.dy).abs(), lessThan(2.0));
  });

  testWidgets('showWorkshopMapFullscreen opens fullscreen dialog with actions', (
    tester,
  ) async {
    var directionsTapped = false;
    var externalMapTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showWorkshopMapFullscreen(
                  context,
                  latitude: 10.854611,
                  longitude: 106.703212,
                  workshopTitle: 'Xưởng Inverter LikeNew',
                  workshopAddress: '243 QL1A, TP. Hồ Chí Minh',
                  onOpenDirections: () => directionsTapped = true,
                  onOpenExternalMap: () => externalMapTapped = true,
                ),
                child: const Text('Mở toàn màn hình'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Mở toàn màn hình'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Vị trí xưởng sửa chữa'), findsOneWidget);
    expect(find.text('243 QL1A, TP. Hồ Chí Minh'), findsOneWidget);
    expect(find.text('Chỉ đường bằng Google Maps'), findsOneWidget);

    await tester.tap(find.text('Chỉ đường bằng Google Maps'));
    await tester.tap(find.text('Google Maps'));
    expect(directionsTapped, isTrue);
    expect(externalMapTapped, isTrue);
  });
}
