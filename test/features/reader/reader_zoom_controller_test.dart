import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/features/reader/engine/reader_zoom_controller.dart';

void main() {
  group('ReaderZoomController', () {
    test('initializes with default scale 1.0 and zero pan', () {
      final zoom = ReaderZoomController();
      addTearDown(zoom.dispose);

      expect(zoom.scale, 1.0);
      expect(zoom.pan, Offset.zero);
      expect(zoom.isZoomed, isFalse);
    });

    test('clamps scale to [minScale, maxScale] and resets pan at 1.0', () {
      final zoom = ReaderZoomController(minScale: 1.0, maxScale: 3.5);
      addTearDown(zoom.dispose);

      zoom.setZoom(scale: 10.0, pan: const Offset(-50, -30));
      expect(zoom.scale, 3.5);
      expect(zoom.pan, const Offset(-50, -30));
      expect(zoom.isZoomed, isTrue);

      zoom.setZoom(scale: 0.5, pan: const Offset(-20, -20));
      expect(zoom.scale, 1.0);
      expect(zoom.pan, Offset.zero);
      expect(zoom.isZoomed, isFalse);
    });

    test('clampPagedPan bounds offset to scaled viewport', () {
      const viewport = Size(400, 800);

      expect(
        ReaderZoomController.clampPagedPan(
          pan: const Offset(50, 20),
          scale: 2.0,
          viewportSize: viewport,
        ),
        Offset.zero,
      );

      expect(
        ReaderZoomController.clampPagedPan(
          pan: const Offset(-600, -1000),
          scale: 2.0,
          viewportSize: viewport,
        ),
        const Offset(-400, -800),
      );
    });

    test('computePagedZoom keeps focal point anchored', () {
      final zoom = ReaderZoomController();
      addTearDown(zoom.dispose);

      const viewport = Size(400, 800);
      const focal = Offset(200, 400);

      final result = zoom.computePagedZoom(
        targetScale: 2.0,
        focalPoint: focal,
        viewportSize: viewport,
      );

      expect(result.scale, 2.0);
      expect(result.pan, const Offset(-200, -400));
    });

    test('reset restores scale 1.0 and zero pan', () {
      final zoom = ReaderZoomController();
      addTearDown(zoom.dispose);

      zoom.setZoom(scale: 2.5, pan: const Offset(-100, -150));
      zoom.reset();

      expect(zoom.scale, 1.0);
      expect(zoom.pan, Offset.zero);
      expect(zoom.isZoomed, isFalse);
    });
  });
}
