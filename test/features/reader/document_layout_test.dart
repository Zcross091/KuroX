import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/features/reader/engine/document_layout.dart';
import 'package:shonenx/features/reader/engine/reader_zoom_controller.dart';
import 'package:shonenx/source_engine/models/chapter_page.dart';

List<ChapterPage> _makePages(String prefix, int count) {
  return List.generate(
    count,
    (i) => ChapterPage(url: 'https://example.com/${prefix}_$i.png'),
  );
}

void main() {
  group('WebtoonLayoutEngine', () {
    test('accepts very tall pages and updates their scroll extents', () {
      final engine = WebtoonLayoutEngine();
      engine.rebuildPages(
        pages: _makePages('long', 2),
        baseWidth: 400,
        pageGap: 0,
        scale: 1.0,
      );
      final cacheKey = engine.cacheKeyAt(0);
      expect(engine.setAspectRatio(cacheKey, 0.025), isTrue);
      expect(engine.extentAt(0), closeTo(16000, 0.01));
      expect(engine.offsetOf(1), closeTo(16000, 0.01));
      expect(engine.setAspectRatio(cacheKey, 0.024), isTrue);
      expect(engine.extentAt(0), closeTo(400 / 0.024, 0.01));
      expect(engine.setAspectRatio(cacheKey, 0), isFalse);
      expect(engine.setAspectRatio(cacheKey, double.nan), isFalse);
    });

    test('handles 250+ pages with deterministic offsets and O(log N) lookup', () {
      final engine = WebtoonLayoutEngine();
      engine.rebuildPages(
        pages: _makePages('ch1', 250),
        baseWidth: 400,
        pageGap: 8,
        scale: 1.0,
      );

      expect(engine.pageCount, 250);

      final page124Offset = engine.offsetOf(124);
      // Probe inside page 124 (after its own start offset).
      expect(engine.indexAtOffset(page124Offset + 10), 124);
      // Default ratio 0.7 at 400px wide => 571.43px + 8px gap per page.
      expect(engine.offsetOf(1), closeTo(400 / 0.7 + 8, 0.01));
    });

    test('preserves aspect ratios across rebuilds and zoom changes', () {
      final engine = WebtoonLayoutEngine();
      engine.rebuildPages(
        pages: _makePages('ch2', 200),
        baseWidth: 400,
        pageGap: 0,
        scale: 1.0,
      );

      final cacheKey = engine.cacheKeyAt(0);
      expect(engine.setAspectRatio(cacheKey, 0.5), isTrue);
      expect(engine.extentAt(0), closeTo(800.0, 0.01));

      // Zoom to 2.5x: extent scales proportionally.
      engine.updateGeometry(baseWidth: 400, pageGap: 0, scale: 2.5);
      expect(engine.extentAt(0), closeTo(2000.0, 0.01));

      // Rebuild with extra prepended page: cached ratio survives.
      engine.rebuildPages(
        pages: _makePages('ch1', 50) + _makePages('ch2', 200),
        baseWidth: 400,
        pageGap: 0,
        scale: 2.5,
      );
      expect(engine.extentAt(50), closeTo(2000.0, 0.01));
    });
  });

  group('ReaderZoomController', () {
    test('preserves focal point in Webtoon mode', () {
      final zoom = ReaderZoomController();
      const viewport = Size(400, 800);
      const baseWidth = 400.0;
      const unscaledTotal = 50000.0;
      const currentScrollY = 12000.0;
      const focal = Offset(200, 400);

      final res = zoom.computeWebtoonZoom(
        targetScale: 2.0,
        focalPoint: focal,
        currentScrollY: currentScrollY,
        baseWidth: baseWidth,
        unscaledTotalHeight: unscaledTotal,
        viewportSize: viewport,
      );

      expect(res.scale, 2.0);
      // Document Y under focal was (12000 + 400) / 1.0 = 12400.
      // At 2.0x, 12400 * 2.0 - 400 = 24400.
      expect(res.scrollY, closeTo(24400.0, 0.01));
      // Document X under focal was 200. At 2.0x, 200 - 200 * 2.0 = -200.
      expect(res.panX, closeTo(-200.0, 0.01));
    });

    test('pinch tracker computes focal point and scale updates', () {
      final pinch = ReaderPinchTracker();
      expect(pinch.onPointerDown(1, Offset(100, 100), 1.0), isFalse);
      expect(pinch.onPointerDown(2, Offset(300, 100), 1.0), isTrue);
      expect(pinch.isPinching, isTrue);

      // Spread fingers from 200px to 400px apart around the same center.
      final update = pinch.onPointerMove(2, Offset(500, 100), 2.0);
      expect(update, isNotNull);
      expect(update!.targetScale, closeTo(2.0, 0.001));
      expect(update.focalPoint, const Offset(300, 100));

      expect(pinch.onPointerUpOrCancel(2, 2.0), isTrue);
      expect(pinch.isPinching, isFalse);
      expect(pinch.onPointerUpOrCancel(1, 2.0), isFalse);
    });
  });
}
