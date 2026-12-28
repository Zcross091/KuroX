import 'dart:async';

import 'package:flutter/material.dart';

class StaggeredFadeIn extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration delay;
  final Duration duration;

  const StaggeredFadeIn({
    super.key,
    required this.child,
    required this.index,
    this.delay = const Duration(milliseconds: 50),
    this.duration = const Duration(milliseconds: 500),
  });

  @override
  State<StaggeredFadeIn> createState() => _StaggeredFadeInState();
}

class _StaggeredFadeInState extends State<StaggeredFadeIn>
    with SingleTickerProviderStateMixin {
  /// Cap the stagger so long lists never hold late items invisible for seconds.
  static const int _maxStaggerIndex = 8;

  late AnimationController _controller;
  late Animation<double> _fade;
  late Animation<Offset> _slide;
  Timer? _timer;
  bool _reduceMotion = false;
  bool _tickerEnabled = true;
  bool _started = false;

  int get _effectiveIndex => widget.index.clamp(0, _maxStaggerIndex);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);

    _slide = Tween<Offset>(
      begin: const Offset(0.0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final tickerEnabled = TickerMode.of(context);
    if (!_started ||
        reduceMotion != _reduceMotion ||
        tickerEnabled != _tickerEnabled) {
      final wasStarted = _started;
      _reduceMotion = reduceMotion;
      _tickerEnabled = tickerEnabled;
      _started = true;
      if (_reduceMotion || !_tickerEnabled) {
        _timer?.cancel();
        _controller.value = 1.0;
      } else if (!wasStarted || _controller.value < 1.0) {
        _scheduleStart();
      }
    }
  }

  @override
  void didUpdateWidget(covariant StaggeredFadeIn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    final timingChanged =
        oldWidget.index != widget.index ||
        oldWidget.delay != widget.delay ||
        oldWidget.duration != widget.duration;
    if (timingChanged && _started && !_reduceMotion && _tickerEnabled) {
      _controller.reset();
      _scheduleStart();
    }
  }

  void _scheduleStart() {
    _timer?.cancel();
    if (_reduceMotion || !_tickerEnabled) {
      _controller.value = 1.0;
      return;
    }
    final totalDelay = widget.delay * _effectiveIndex;
    if (totalDelay <= Duration.zero) {
      _controller.forward();
      return;
    }
    _timer = Timer(totalDelay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_reduceMotion) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}
