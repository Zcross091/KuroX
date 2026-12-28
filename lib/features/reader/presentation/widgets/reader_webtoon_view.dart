import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:shonenx/features/reader/engine/document_layout.dart';
import 'package:shonenx/features/reader/engine/reader_zoom_controller.dart';
import 'package:shonenx/features/reader/providers/reader_prefs_provider.dart';
import 'package:shonenx/source_engine/models/chapter_page.dart';

import 'reader_image.dart';
import 'package:shonenx/core/utils/motion.dart';

/// Continuous vertical (Webtoon) manga reader with deterministic layout,
/// container-level zoom, and scroll-compensated aspect-ratio resolution.
///
/// Tall pages keep their intrinsic aspect ratio instead of being stretched to
/// a fixed viewport slot, and pinch / trackpad / ctrl-wheel zoom is anchored
/// to the focal point under the fingers or cursor.
class ReaderWebtoonView extends StatefulWidget {
  final List<ChapterPage> pages;
  final int initialPage;
  final ReaderScaleType scaleType;
  final Color textColor;
  final void Function(int) onPageChanged;
  final double pageGap;
  final double maxWidth;
  final int preloadPagesCount;
  final ReaderZoomController? zoomController;

  const ReaderWebtoonView({
    super.key,
    required this.pages,
    required this.initialPage,
    required this.scaleType,
    required this.textColor,
    required this.onPageChanged,
    this.pageGap = 0.0,
    this.maxWidth = 820.0,
    this.preloadPagesCount = 2,
    this.zoomController,
  });

  @override
  State<ReaderWebtoonView> createState() => ReaderWebtoonViewState();
}

class ReaderWebtoonViewState extends State<ReaderWebtoonView>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  final WebtoonLayoutEngine _layout = WebtoonLayoutEngine();
  late ReaderZoomController _zoom;
  final ReaderPinchTracker _pinch = ReaderPinchTracker();
  late final AnimationController _zoomAnimController;

  Size _viewportSize = Size.zero;
  double _zoomAnimStartScale = 1.0;
  double _zoomAnimTargetScale = 1.0;
  Offset _zoomAnimFocal = Offset.zero;
  Offset? _pointerDownPos;

  int _lastReportedPage = -1;
  bool _initialJumpDone = false;
  bool _isJumping = false;

  double get _baseWidth {
    if (_viewportSize.width <= 0) return 400.0;
    return (_viewportSize.width >= 600 && widget.maxWidth > 0)
        ? math.min(_viewportSize.width, widget.maxWidth)
        : _viewportSize.width;
  }

  @override
  void initState() {
    super.initState();
    _zoom = widget.zoomController ?? ReaderZoomController();
    _lastReportedPage = widget.initialPage.clamp(
      0,
      widget.pages.isEmpty ? 0 : widget.pages.length - 1,
    );

    _scrollController.addListener(_onScroll);
    _zoomAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(_onZoomAnimTick);

    _rebuildLayout(preserveAnchor: false);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.initialPage > 0) {
        _initialJumpDone = true;
        jumpToPage(widget.initialPage);
      } else {
        _initialJumpDone = true;
        _prefetchCurrent();
      }
    });
  }

  @override
  void didUpdateWidget(covariant ReaderWebtoonView oldWidget) {
    super.didUpdateWidget(oldWidget);

    final pagesChanged = widget.pages != oldWidget.pages;
    final initialChanged = widget.initialPage != oldWidget.initialPage;

    if (pagesChanged) {
      _rebuildLayout(preserveAnchor: _initialJumpDone);
    } else if (widget.pageGap != oldWidget.pageGap ||
        widget.maxWidth != oldWidget.maxWidth) {
      _layout.updateGeometry(
        baseWidth: _baseWidth,
        pageGap: widget.pageGap,
        scale: _zoom.scale,
      );
    }

    if (initialChanged) {
      _lastReportedPage = widget.initialPage;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) jumpToPage(widget.initialPage);
      });
    }
  }

  @override
  void dispose() {
    _zoomAnimController.dispose();
    if (widget.zoomController == null) {
      _zoom.dispose();
    }
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _rebuildLayout({required bool preserveAnchor}) {
    String? anchorKey;
    double anchorSubOffset = 0.0;

    if (preserveAnchor &&
        _scrollController.hasClients &&
        _layout.pageCount > 0) {
      final pixels = _scrollController.position.pixels;
      final anchorIdx = _layout.indexAtOffset(pixels);
      anchorKey = _layout.cacheKeyAt(anchorIdx);
      anchorSubOffset = pixels - _layout.offsetOf(anchorIdx);
    }

    _layout.rebuildPages(
      pages: widget.pages,
      baseWidth: _baseWidth,
      pageGap: widget.pageGap,
      scale: _zoom.scale,
    );

    if (anchorKey != null && _scrollController.hasClients) {
      final newIdx = widget.pages.indexWhere((p) => p.url == anchorKey);
      if (newIdx >= 0) {
        final targetPixels = _layout.offsetOf(newIdx) + anchorSubOffset;
        final pos = _scrollController.position;
        final clamped = targetPixels.clamp(
          pos.minScrollExtent,
          pos.maxScrollExtent,
        );
        if ((clamped - pos.pixels).abs() > 0.5) {
          pos.correctPixels(clamped);
        }
      }
    }
  }

  void jumpToPage(int page) {
    if (page < 0 || page >= widget.pages.length) return;
    _lastReportedPage = page;
    if (!_scrollController.hasClients) return;
    _isJumping = true;
    final pos = _scrollController.position;
    final target = _layout.offsetOf(page).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    _scrollController.jumpTo(target);
    _isJumping = false;
    _prefetchCurrent();
  }

  /// Smoothly scrolls the webtoon viewport by [delta] logical pixels.
  void scrollBy(double delta) {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final target = (pos.pixels + delta).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    if (Motion.reduceMotion(context)) {
      _scrollController.jumpTo(target);
      return;
    }
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
    );
  }

  /// Animates zoom to [targetScale] anchored at the viewport center.
  void zoomToScale(double targetScale) {
    if (_viewportSize == Size.zero) return;
    _zoomAnimStartScale = _zoom.scale;
    _zoomAnimTargetScale = targetScale.clamp(_zoom.minScale, _zoom.maxScale);
    _zoomAnimFocal = Offset(
      _viewportSize.width * 0.5,
      _viewportSize.height * 0.5,
    );
    if (Motion.reduceMotion(context)) {
      _zoomAnimController.stop();
      _applyZoom(targetScale: _zoomAnimTargetScale, focalPoint: _zoomAnimFocal);
      return;
    }
    _zoomAnimController.forward(from: 0);
  }

  void _prefetchCurrent() {
    if (!mounted || widget.pages.isEmpty) return;
    ReaderImage.prefetchPages(
      context,
      widget.pages,
      _lastReportedPage,
      widget.preloadPagesCount,
    );
  }

  void _onScroll() {
    if (!mounted || !_scrollController.hasClients || _isJumping) return;
    final probeY = _scrollController.position.pixels + _viewportSize.height * 0.4;
    final pageIdx = _layout.indexAtOffset(probeY);
    if (pageIdx != _lastReportedPage) {
      _lastReportedPage = pageIdx;
      widget.onPageChanged(pageIdx);
      _prefetchCurrent();
    }
  }

  void _onAspectRatioResolved(
    int index,
    String cacheKey,
    double ratio,
  ) {
    if (!mounted) return;
    final oldExtent = _layout.extentAt(index);
    final oldOffset = _layout.offsetOf(index);

    final changed = _layout.setAspectRatio(cacheKey, ratio);
    if (!changed) return;

    if (_scrollController.hasClients) {
      final newExtent = _layout.extentAt(index);
      final delta = newExtent - oldExtent;
      final currentPixels = _scrollController.position.pixels;
      // If this page is above the viewport, compensate the scroll offset so
      // visible content never shifts when a tall page resolves its height.
      if (oldOffset + oldExtent <= currentPixels + 1.0 && delta.abs() > 0.5) {
        final maxExtent = _scrollController.position.maxScrollExtent + delta;
        _scrollController.position.correctPixels(
          (currentPixels + delta).clamp(0.0, math.max(0.0, maxExtent)),
        );
      }
    }

    if (mounted) setState(() {});
  }

  // ── Container-level Zoom & Horizontal Pan ──

  void _applyZoom({
    required double targetScale,
    required Offset focalPoint,
    Offset? prevFocalPoint,
  }) {
    if (_viewportSize == Size.zero) return;
    final currentScrollY = _scrollController.hasClients
        ? _scrollController.position.pixels
        : 0.0;
    final unscaledTotal = _layout.scale > 0
        ? _layout.totalHeight / _layout.scale
        : 0.0;

    final res = _zoom.computeWebtoonZoom(
      targetScale: targetScale,
      focalPoint: focalPoint,
      prevFocalPoint: prevFocalPoint,
      currentScrollY: currentScrollY,
      baseWidth: _baseWidth,
      unscaledTotalHeight: unscaledTotal,
      viewportSize: _viewportSize,
    );

    _layout.updateGeometry(
      baseWidth: _baseWidth,
      pageGap: widget.pageGap,
      scale: res.scale,
    );
    _zoom.setZoom(scale: res.scale, pan: Offset(res.panX, 0));

    if (_scrollController.hasClients) {
      _scrollController.position.correctPixels(res.scrollY);
    }
    setState(() {});
  }

  void _onZoomAnimTick() {
    final t = Curves.easeOutCubic.transform(_zoomAnimController.value);
    final nextScale =
        _zoomAnimStartScale + (_zoomAnimTargetScale - _zoomAnimStartScale) * t;
    _applyZoom(targetScale: nextScale, focalPoint: _zoomAnimFocal);
  }

  void _handleDoubleTap(Offset focal) {
    _zoomAnimStartScale = _zoom.scale;
    _zoomAnimTargetScale = _zoom.isZoomed ? 1.0 : _zoom.doubleTapScale;
    _zoomAnimFocal = focal;
    if (Motion.reduceMotion(context)) {
      _zoomAnimController.stop();
      _applyZoom(targetScale: _zoomAnimTargetScale, focalPoint: focal);
      return;
    }
    _zoomAnimController.forward(from: 0);
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final isCtrl =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    if (!isCtrl) return;

    final factor = event.scrollDelta.dy < 0 ? 1.15 : 0.87;
    _applyZoom(
      targetScale: _zoom.scale * factor,
      focalPoint: event.localPosition,
    );
  }

  void _onPointerMove(PointerMoveEvent event) {
    final pinchUpdate = _pinch.onPointerMove(
      event.pointer,
      event.localPosition,
      _zoom.scale,
    );
    if (pinchUpdate != null) {
      _applyZoom(
        targetScale: pinchUpdate.targetScale,
        focalPoint: pinchUpdate.focalPoint,
        prevFocalPoint: pinchUpdate.prevFocalPoint,
      );
      return;
    }

    if (_pinch.pointerCount != 1) return;
    final docWidth = _baseWidth * _zoom.scale;
    if (docWidth <= _viewportSize.width || event.delta.dx == 0) return;

    final nextPanX = ReaderZoomController.clampPanX(
      panX: _zoom.pan.dx + event.delta.dx,
      docWidth: docWidth,
      viewportWidth: _viewportSize.width,
    );
    if (nextPanX != _zoom.pan.dx) {
      _zoom.setPan(Offset(nextPanX, 0));
      setState(() {});
    }
  }

  Widget _buildPageItem(BuildContext context, int index, double docWidth) {
    final page = widget.pages[index];
    final scale = _zoom.scale;
    final extent = _layout.extentAt(index);
    final imgHeight = _layout.baseImageHeightAt(index) * scale;
    final cacheKey = page.url;

    final imageWidget = ReaderImage(
      key: ValueKey(cacheKey),
      url: page.url,
      headers: page.headers ?? const {},
      index: index,
      width: docWidth,
      height: imgHeight,
      scaleType: widget.scaleType,
      overrideFit: BoxFit.contain,
      textColor: widget.textColor,
      onAspectRatioResolved: (ratio) =>
          _onAspectRatioResolved(index, cacheKey, ratio),
    );

    return Align(
      alignment: Alignment.topCenter,
      child: SizedBox(
        width: docWidth,
        height: extent,
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: docWidth,
            height: imgHeight,
            child: imageWidget,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final nextSize = constraints.biggest;
        if (nextSize != _viewportSize) {
          _viewportSize = nextSize;
          _layout.updateGeometry(
            baseWidth: _baseWidth,
            pageGap: widget.pageGap,
            scale: _zoom.scale,
          );
        }

        return ListenableBuilder(
          listenable: _zoom,
          builder: (context, _) {
            final scale = _zoom.scale;
            final docWidth = _baseWidth * scale;
            final surfaceWidth = math.max(_viewportSize.width, docWidth);
            // When docWidth <= viewportWidth the scroll view spans the full
            // viewport width and every item centers itself via Align(topCenter),
            // so panX must be 0.
            final panX = docWidth <= _viewportSize.width
                ? 0.0
                : ReaderZoomController.clampPanX(
                    panX: _zoom.pan.dx,
                    docWidth: docWidth,
                    viewportWidth: _viewportSize.width,
                  );

            final scrollView = CustomScrollView(
              controller: _scrollController,
              physics: _pinch.isPinching
                  ? const NeverScrollableScrollPhysics()
                  : const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
              slivers: [
                SliverVariedExtentList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) =>
                        _buildPageItem(context, index, docWidth),
                    childCount: widget.pages.length,
                  ),
                  itemExtentBuilder: (index, _) => _layout.extentAt(index),
                ),
              ],
            );

            return Listener(
              onPointerDown: (event) {
                final pinchStarted = _pinch.onPointerDown(
                  event.pointer,
                  event.localPosition,
                  _zoom.scale,
                );
                _pointerDownPos =
                    _pinch.pointerCount == 1 ? event.localPosition : null;
                if (pinchStarted) {
                  _zoomAnimController.stop();
                  if (mounted) setState(() {});
                }
              },
              onPointerMove: _onPointerMove,
              onPointerUp: (event) {
                final downPos = _pointerDownPos;
                final wasSingleTap =
                    _pinch.pointerCount == 1 &&
                    downPos != null &&
                    (event.localPosition - downPos).distance <= kTouchSlop;
                _pointerDownPos = null;
                final pinchEnded = _pinch.onPointerUpOrCancel(
                  event.pointer,
                  _zoom.scale,
                );
                if (pinchEnded && mounted) setState(() {});
                if (wasSingleTap && _zoom.recordTapUp(event.localPosition)) {
                  _handleDoubleTap(event.localPosition);
                }
              },
              onPointerCancel: (event) {
                _pointerDownPos = null;
                final pinchEnded = _pinch.onPointerUpOrCancel(
                  event.pointer,
                  _zoom.scale,
                );
                if (pinchEnded && mounted) setState(() {});
              },
              onPointerPanZoomStart: (event) {
                if (_pinch.onPanZoomStart(event.localPosition, _zoom.scale)) {
                  _zoomAnimController.stop();
                  if (mounted) setState(() {});
                }
              },
              onPointerPanZoomUpdate: (event) {
                final u = _pinch.onPanZoomUpdate(
                  event.scale,
                  event.localPosition,
                  event.panDelta,
                );
                _applyZoom(
                  targetScale: u.targetScale,
                  focalPoint: u.focalPoint,
                  prevFocalPoint: u.prevFocalPoint,
                );
              },
              onPointerPanZoomEnd: (_) {
                if (_pinch.onPanZoomEnd() && mounted) setState(() {});
              },
              onPointerSignal: _onPointerSignal,
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topLeft,
                  minWidth: _viewportSize.width,
                  maxWidth: surfaceWidth,
                  minHeight: _viewportSize.height,
                  maxHeight: _viewportSize.height,
                  child: Transform.translate(
                    offset: Offset(panX, 0),
                    child: SizedBox(
                      width: surfaceWidth,
                      height: _viewportSize.height,
                      child: scrollView,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
