import 'dart:typed_data';

import 'package:shonenx/source_engine/models/chapter_page.dart';

/// Deterministic layout engine for continuous vertical (Webtoon) reading.
///
/// Maintains a persistent aspect-ratio cache independent of widget mount
/// lifecycles and computes exact cumulative offsets for every page. Tall
/// pages (e.g. 3000px+ strips) keep their intrinsic aspect ratio instead of
/// being stretched to a fixed viewport slot.
class WebtoonLayoutEngine {
  static const double defaultPageAspectRatio = 0.7;

  final Map<String, double> _aspectRatios = {};
  List<ChapterPage> _pages = const [];
  Float64List _offsets = Float64List(1);

  double _baseWidth = 400.0;
  double _pageGap = 0.0;
  double _scale = 1.0;

  int get pageCount => _pages.length;
  double get baseWidth => _baseWidth;
  double get pageGap => _pageGap;
  double get scale => _scale;
  double get totalHeight => _offsets.length > _pages.length
      ? _offsets[_pages.length]
      : 0.0;

  double? aspectRatioFor(String cacheKey) => _aspectRatios[cacheKey];

  /// Stable cache key for the page at [index].
  String cacheKeyAt(int index) {
    if (index < 0 || index >= _pages.length) return '';
    return _pages[index].url;
  }

  /// Rebuilds the page list. Cached aspect ratios survive rebuilds.
  void rebuildPages({
    required List<ChapterPage> pages,
    required double baseWidth,
    required double pageGap,
    required double scale,
  }) {
    _pages = pages;
    _baseWidth = baseWidth > 0 ? baseWidth : 400.0;
    _pageGap = pageGap < 0 ? 0.0 : pageGap;
    _scale = scale;
    _recomputeOffsets();
  }

  /// Updates layout geometry (width, gap, or zoom scale) and recomputes offsets.
  /// Returns true if any geometry parameter changed.
  bool updateGeometry({
    required double baseWidth,
    required double pageGap,
    required double scale,
  }) {
    final safeWidth = baseWidth > 0 ? baseWidth : 400.0;
    if ((safeWidth - _baseWidth).abs() < 0.01 &&
        (pageGap - _pageGap).abs() < 0.01 &&
        (scale - _scale).abs() < 0.0001) {
      return false;
    }
    _baseWidth = safeWidth;
    _pageGap = pageGap < 0 ? 0.0 : pageGap;
    _scale = scale;
    _recomputeOffsets();
    return true;
  }

  /// Records the resolved intrinsic aspect ratio (width / height) for a page.
  /// Returns true if the stored ratio changed and offsets were recomputed.
  bool setAspectRatio(String cacheKey, double aspectRatio) {
    if (!aspectRatio.isFinite ||
        aspectRatio <= 0 ||
        !(_baseWidth / aspectRatio).isFinite) {
      return false;
    }
    final prev = _aspectRatios[cacheKey];
    if (prev != null && (prev - aspectRatio).abs() / prev < 0.002) {
      return false;
    }
    _aspectRatios[cacheKey] = aspectRatio;
    _recomputeOffsets();
    return true;
  }

  /// Unscaled image height at `scale == 1.0` for page at [index].
  double baseImageHeightAt(int index) {
    if (index < 0 || index >= _pages.length) return 0.0;
    final ratio =
        _aspectRatios[_pages[index].url] ?? defaultPageAspectRatio;
    return _baseWidth / ratio;
  }

  /// Unscaled extent (image + trailing gap) for page at [index].
  double baseExtentAt(int index) {
    if (index < 0 || index >= _pages.length) return 0.0;
    final gap = index < _pages.length - 1 ? _pageGap : 0.0;
    return baseImageHeightAt(index) + gap;
  }

  /// Scaled layout extent of page at [index] in logical scroll pixels.
  double extentAt(int index) {
    if (index < 0 || index >= _pages.length) return 0.0;
    return _offsets[index + 1] - _offsets[index];
  }

  /// Cumulative scroll offset of page at [index].
  double offsetOf(int index) {
    if (index <= 0) return 0.0;
    if (index >= _pages.length) return totalHeight;
    return _offsets[index];
  }

  /// Finds the page index covering [scrollOffset] in O(log N) time.
  int indexAtOffset(double scrollOffset) {
    if (_pages.isEmpty) return 0;
    if (scrollOffset <= 0) return 0;
    if (scrollOffset >= totalHeight) return _pages.length - 1;

    int low = 0;
    int high = _pages.length - 1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      final start = _offsets[mid];
      final end = _offsets[mid + 1];
      if (scrollOffset < start) {
        high = mid - 1;
      } else if (scrollOffset >= end) {
        low = mid + 1;
      } else {
        return mid;
      }
    }
    return low.clamp(0, _pages.length - 1);
  }

  void _recomputeOffsets() {
    final len = _pages.length;
    if (_offsets.length != len + 1) {
      _offsets = Float64List(len + 1);
    }
    double acc = 0.0;
    _offsets[0] = 0.0;
    for (int i = 0; i < len; i++) {
      acc += baseExtentAt(i) * _scale;
      _offsets[i + 1] = acc;
    }
  }
}
