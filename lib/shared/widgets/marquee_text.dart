import 'dart:async';

import 'package:flutter/material.dart';

class MarqueeText extends StatefulWidget {
  final String text;
  final TextStyle style;
  final double velocity;

  const MarqueeText({
    super.key,
    required this.text,
    required this.style,
    this.velocity = 30.0,
  });

  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText> {
  late final ScrollController _scrollController;
  bool _isOverflowing = false;
  bool _reduceMotion = false;
  bool _tickerEnabled = true;
  bool _isLooping = false;
  int _loopGeneration = 0;
  bool _checkScheduled = false;
  bool _pendingReset = false;
  bool _depsInitialized = false;
  double? _lastWidth;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final tickerEnabled = TickerMode.of(context);
    if (!_depsInitialized ||
        reduceMotion != _reduceMotion ||
        tickerEnabled != _tickerEnabled) {
      _depsInitialized = true;
      _reduceMotion = reduceMotion;
      _tickerEnabled = tickerEnabled;
      _scheduleCheck();
    }
  }

  @override
  void didUpdateWidget(MarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _pendingReset = true;
      _scheduleCheck();
    } else if (oldWidget.style != widget.style ||
        oldWidget.velocity != widget.velocity) {
      _scheduleCheck();
    }
  }

  void _scheduleCheck() {
    if (_checkScheduled) return;
    _checkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      _checkOverflow();
    });
  }

  void _checkOverflow() {
    if (!mounted || !_scrollController.hasClients) return;

    final disabled = _reduceMotion || !_tickerEnabled;
    if (_pendingReset || disabled) {
      _pendingReset = false;
      if (_scrollController.position.pixels != 0) {
        _scrollController.jumpTo(0);
      }
    }

    final maxScroll = _scrollController.position.maxScrollExtent;
    final overflowing = !disabled && maxScroll > 0;

    if (overflowing != _isOverflowing) {
      setState(() => _isOverflowing = overflowing);
    }

    if (overflowing) {
      _startLoop();
    } else {
      _stopLoop();
    }
  }

  void _stopLoop() {
    _loopGeneration++;
    _isLooping = false;
  }

  bool _isActive(int generation) {
    if (!mounted || generation != _loopGeneration || !_isLooping) return false;
    if (_reduceMotion || !_tickerEnabled) return false;
    if (!_scrollController.hasClients) return false;
    return true;
  }

  void _startLoop() {
    if (_isLooping || _reduceMotion || !_tickerEnabled) return;
    if (!_scrollController.hasClients) return;

    _isLooping = true;
    final generation = ++_loopGeneration;
    unawaited(_runLoop(generation));
  }

  Future<void> _runLoop(int generation) async {
    try {
      while (_isActive(generation)) {
        await Future<void>.delayed(const Duration(seconds: 1));
        if (!_isActive(generation)) break;

        final maxScroll = _scrollController.position.maxScrollExtent;
        if (maxScroll <= 0) break;

        final velocity = widget.velocity <= 0 ? 30.0 : widget.velocity;
        final durationMs = (maxScroll / velocity * 1000).round().clamp(
          200,
          60000,
        );
        await _scrollController.animateTo(
          maxScroll,
          duration: Duration(milliseconds: durationMs),
          curve: Curves.linear,
        );
        if (!_isActive(generation)) break;

        await Future<void>.delayed(const Duration(seconds: 1));
        if (!_isActive(generation)) break;

        await _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    } catch (_) {
      // The scroll position can be detached or cancelled during layout
      // changes or dispose; _checkOverflow restarts the loop when needed.
    } finally {
      if (generation == _loopGeneration) {
        _isLooping = false;
      }
    }
  }

  @override
  void dispose() {
    _loopGeneration++;
    _isLooping = false;
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (_lastWidth != constraints.maxWidth) {
          final hadWidth = _lastWidth != null;
          _lastWidth = constraints.maxWidth;
          if (hadWidth) {
            _pendingReset = true;
            _scheduleCheck();
          }
        }
        return SingleChildScrollView(
          controller: _scrollController,
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          child: Text(
            widget.text,
            style: widget.style,
            maxLines: 1,
            softWrap: false,
          ),
        );
      },
    );
  }
}
