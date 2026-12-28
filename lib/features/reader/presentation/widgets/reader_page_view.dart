import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:shonenx/features/reader/engine/reader_zoom_controller.dart';
import 'package:shonenx/features/reader/providers/reader_prefs_provider.dart';
import 'package:shonenx/source_engine/models/chapter_page.dart';

import 'reader_image.dart';
import 'package:shonenx/core/utils/motion.dart';

/// Horizontal paged (LTR / RTL) reader with container-level pinch-to-zoom,
/// double-tap zoom and pan that stays out of the PageView gesture arena until
/// the surface is actually zoomed.
class ReaderPageView extends StatefulWidget {
  final List<ChapterPage> pages;
  final PageController controller;
  final ReaderDirection direction;
  final ReaderScaleType scaleType;
  final Color textColor;
  final void Function(int) onPageChanged;
  final int preloadPagesCount;
  final ReaderZoomController? zoomController;

  const ReaderPageView({
    super.key,
    required this.pages,
    required this.controller,
    required this.direction,
    required this.scaleType,
    required this.textColor,
    required this.onPageChanged,
    this.preloadPagesCount = 2,
    this.zoomController,
  });

  @override
  State<ReaderPageView> createState() => _ReaderPageViewState();
}

class _ReaderPageViewState extends State<ReaderPageView>
    with SingleTickerProviderStateMixin {
  late ReaderZoomController _zoom;
  final ReaderPinchTracker _pinch = ReaderPinchTracker();
  late final AnimationController _zoomAnimController;

  Size _viewportSize = Size.zero;
  double _edgeOverswipe = 0.0;
  bool _edgeTriggered = false;
  Offset? _pointerDownPos;

  double _animStartScale = 1.0;
  double _animTargetScale = 1.0;
  Offset _animStartPan = Offset.zero;
  Offset _animTargetPan = Offset.zero;

  @override
  void initState() {
    super.initState();
    _zoom = widget.zoomController ?? ReaderZoomController();
    _zoomAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(_onZoomAnimTick);
  }

  @override
  void dispose() {
    _zoomAnimController.dispose();
    if (widget.zoomController == null) {
      _zoom.dispose();
    }
    super.dispose();
  }

  void _onZoomAnimTick() {
    final t = Curves.easeOutCubic.transform(_zoomAnimController.value);
    final s = _animStartScale + (_animTargetScale - _animStartScale) * t;
    final p = Offset.lerp(_animStartPan, _animTargetPan, t) ?? Offset.zero;
    _zoom.setZoom(scale: s, pan: p);
  }

  void _animateZoomTo(double targetScale, Offset targetPan) {
    _animStartScale = _zoom.scale;
    _animTargetScale = targetScale.clamp(_zoom.minScale, _zoom.maxScale);
    _animStartPan = _zoom.pan;
    _animTargetPan = ReaderZoomController.clampPagedPan(
      pan: targetPan,
      scale: _animTargetScale,
      viewportSize: _viewportSize,
    );
    if (Motion.reduceMotion(context)) {
      _zoomAnimController.stop();
      _zoom.setZoom(scale: _animTargetScale, pan: _animTargetPan);
      return;
    }
    _zoomAnimController.forward(from: 0);
  }

  void _handleDoubleTap(Offset pos) {
    if (_zoom.isZoomed) {
      _animateZoomTo(1.0, Offset.zero);
    } else {
      final s = _zoom.doubleTapScale;
      _animateZoomTo(s, Offset(-pos.dx * (s - 1.0), -pos.dy * (s - 1.0)));
    }
  }

  void _applyZoom({
    required double targetScale,
    required Offset focalPoint,
    Offset? prevFocalPoint,
  }) {
    if (_viewportSize == Size.zero) return;
    final res = _zoom.computePagedZoom(
      targetScale: targetScale,
      focalPoint: focalPoint,
      prevFocalPoint: prevFocalPoint,
      viewportSize: _viewportSize,
    );
    _zoom.setZoom(scale: res.scale, pan: res.pan);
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

  void _onPointerMove(PointerMoveEvent event, bool isRtl) {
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

    if (_pinch.pointerCount != 1 || !_zoom.isZoomed) return;

    final delta = event.delta;
    final minX = -(_viewportSize.width * (_zoom.scale - 1.0));
    final minY = -(_viewportSize.height * (_zoom.scale - 1.0));
    final rawX = _zoom.pan.dx + delta.dx;
    final clampedX = rawX.clamp(minX, 0.0);
    final excessX = rawX - clampedX;

    if (excessX != 0 && !_edgeTriggered) {
      _edgeOverswipe += excessX;
      if (_edgeOverswipe > 56.0) {
        _edgeTriggered = true;
        _zoom.reset();
        _turnPage(isRtl ? 1 : -1);
        return;
      } else if (_edgeOverswipe < -56.0) {
        _edgeTriggered = true;
        _zoom.reset();
        _turnPage(isRtl ? -1 : 1);
        return;
      }
    } else if (excessX == 0) {
      _edgeOverswipe = 0.0;
    }

    final clampedY = (_zoom.pan.dy + delta.dy).clamp(minY, 0.0);
    _zoom.setPan(Offset(clampedX, clampedY));
  }

  void _turnPage(int direction) {
    if (!widget.controller.hasClients) return;
    final current = widget.controller.page?.round() ?? 0;
    final target = current + direction;
    if (target < 0 || target >= widget.pages.length) return;
    if (Motion.reduceMotion(context)) {
      widget.controller.jumpToPage(target);
      return;
    }
    widget.controller.animateToPage(
      target,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
    );
  }

  void _onPinchEnd() {
    if (!_zoom.isZoomed && (_zoom.scale != 1.0 || _zoom.pan != Offset.zero)) {
      _animateZoomTo(1.0, Offset.zero);
    }
  }

  void _onPageChanged(int index) {
    _zoom.reset();
    _edgeOverswipe = 0.0;
    _edgeTriggered = false;
    widget.onPageChanged(index);
    if (mounted) {
      ReaderImage.prefetchPages(
        context,
        widget.pages,
        index,
        widget.preloadPagesCount,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = widget.direction == ReaderDirection.rtl;

    return LayoutBuilder(
      builder: (context, constraints) {
        _viewportSize = constraints.biggest;
        return ListenableBuilder(
          listenable: _zoom,
          builder: (context, _) {
            final disablePageScroll = _zoom.isZoomed || _pinch.isPinching;

            return Listener(
              onPointerDown: (event) {
                final pinchStarted = _pinch.onPointerDown(
                  event.pointer,
                  event.localPosition,
                  _zoom.scale,
                );
                _pointerDownPos =
                    _pinch.pointerCount == 1 ? event.localPosition : null;
                if (_pinch.pointerCount == 1) {
                  _edgeOverswipe = 0.0;
                  _edgeTriggered = false;
                }
                if (pinchStarted) {
                  _zoomAnimController.stop();
                  if (mounted) setState(() {});
                }
              },
              onPointerMove: (event) => _onPointerMove(event, isRtl),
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
                if (pinchEnded) {
                  _onPinchEnd();
                  if (mounted) setState(() {});
                }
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
                if (pinchEnded) {
                  _onPinchEnd();
                  if (mounted) setState(() {});
                }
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
                if (_pinch.onPanZoomEnd()) {
                  _onPinchEnd();
                  if (mounted) setState(() {});
                }
              },
              onPointerSignal: _onPointerSignal,
              child: ClipRect(
                child: Transform(
                  alignment: Alignment.topLeft,
                  transform: Matrix4.identity()
                    ..translateByDouble(_zoom.pan.dx, _zoom.pan.dy, 0, 1)
                    ..scaleByDouble(_zoom.scale, _zoom.scale, 1, 1),
                  child: ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context).copyWith(
                      dragDevices: {
                        PointerDeviceKind.touch,
                        PointerDeviceKind.mouse,
                        PointerDeviceKind.trackpad,
                      },
                    ),
                    child: PageView.builder(
                      physics: disablePageScroll
                          ? const NeverScrollableScrollPhysics()
                          : const BouncingScrollPhysics(),
                      controller: widget.controller,
                      reverse: isRtl,
                      allowImplicitScrolling: true,
                      itemCount: widget.pages.length,
                      onPageChanged: _onPageChanged,
                      itemBuilder: (context, index) {
                        final page = widget.pages[index];
                        return Center(
                          child: ReaderImage(
                            key: ValueKey(page.url),
                            url: page.url,
                            headers: page.headers ?? const {},
                            index: index,
                            scaleType: widget.scaleType,
                            textColor: widget.textColor,
                          ),
                        );
                      },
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
