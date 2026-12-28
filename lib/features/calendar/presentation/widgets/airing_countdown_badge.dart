import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/features/calendar/domain/models/calendar_entry.dart';
import 'package:shonenx/features/notifications/providers/notification_subscriptions_provider.dart';

/// Interactive live-updating countdown badge with 1-tap notification subscription toggle.
class AiringCountdownBadge extends ConsumerStatefulWidget {
  final CalendarEntry entry;
  final bool compact;

  const AiringCountdownBadge({
    super.key,
    required this.entry,
    this.compact = false,
  });

  @override
  ConsumerState<AiringCountdownBadge> createState() =>
      _AiringCountdownBadgeState();
}

class _AiringCountdownBadgeState extends ConsumerState<AiringCountdownBadge>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  Timer? _ticker;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  bool _reduceMotion = false;
  bool _tickerEnabled = true;
  bool _appActive = true;
  bool _pulsing = false;
  bool _depsInitialized = false;

  @override
  void initState() {
    super.initState();
    _appActive =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

  }

  void _updateTicker() {
    if (_tickerEnabled && _appActive) {
      _ticker ??= Timer.periodic(const Duration(seconds: 30), (_) {
        if (!mounted || !_tickerEnabled || !_appActive) return;
        _syncPulse();
        setState(() {});
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (active == _appActive) return;
    _appActive = active;
    _updateTicker();
    _syncPulse();
    if (mounted && active) setState(() {});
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
      _updateTicker();
      _syncPulse();
    }
  }

  @override
  void didUpdateWidget(covariant AiringCountdownBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entry.airingAt != widget.entry.airingAt ||
        oldWidget.entry.isAired != widget.entry.isAired) {
      _syncPulse();
    }
  }

  void _syncPulse() {
    if (!mounted) return;
    final airingAt = widget.entry.airingAt;
    final diff = airingAt?.difference(DateTime.now());
    final isAired = widget.entry.isAired || (diff != null && diff.isNegative);
    final isImminent = diff != null && !diff.isNegative && diff.inHours < 2;
    final shouldPulse =
        isImminent &&
        !isAired &&
        !_reduceMotion &&
        _tickerEnabled &&
        _appActive;

    if (shouldPulse && !_pulsing) {
      _pulsing = true;
      _pulseController.repeat(reverse: true);
    } else if (!shouldPulse && _pulsing) {
      _pulsing = false;
      _pulseController.stop();
      _pulseController.value = 0;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _ticker = null;
    _pulseController.dispose();
    super.dispose();
  }

  String _formatCountdown(Duration diff) {
    if (diff.isNegative) return 'Live now';
    if (diff.inDays > 0) {
      final days = diff.inDays;
      final hours = diff.inHours % 24;
      return hours > 0 ? '${days}d ${hours}h' : '${days}d';
    }
    if (diff.inHours > 0) {
      final hours = diff.inHours;
      final mins = diff.inMinutes % 60;
      return '${hours}h ${mins}m';
    }
    if (diff.inMinutes > 0) {
      return '${diff.inMinutes}m';
    }
    return '< 1m';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final airingAt = widget.entry.airingAt;
    final now = DateTime.now();
    final diff = airingAt != null ? airingAt.difference(now) : null;
    final isAired = widget.entry.isAired || (diff != null && diff.isNegative);
    final isImminent = diff != null && !diff.isNegative && diff.inHours < 2;

    // Check notification subscription status for this entry
    final subscriptions = ref.watch(notificationSubscriptionsProvider);
    final subKey = 'animeAiring_${widget.entry.mediaId}';
    final isSubscribed =
        subscriptions.containsKey(subKey) && subscriptions[subKey]!.isEnabled;

    final countdownText = diff != null ? _formatCountdown(diff) : '';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (countdownText.isNotEmpty)
          AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, child) {
              return Transform.scale(
                scale: isImminent && _pulsing ? _pulseAnimation.value : 1.0,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.compact ? 4.5 : 6,
                    vertical: widget.compact ? 1.5 : 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: isAired
                        ? Colors.black.withValues(alpha: 0.6)
                        : (isImminent
                            ? cs.error.withValues(alpha: 0.9)
                            : cs.primary.withValues(alpha: 0.88)),
                    borderRadius: BorderRadius.circular(4),
                    boxShadow: isImminent
                        ? [
                            BoxShadow(
                              color: cs.error.withValues(alpha: 0.4),
                              blurRadius: 6,
                              spreadRadius: 1,
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isImminent) ...[
                        const Icon(
                          Icons.bolt_rounded,
                          size: 10,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 2),
                      ],
                      Text(
                        countdownText,
                        style: TextStyle(
                          fontSize: widget.compact ? 8.5 : 9.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.2,
                          color: isAired ? Colors.white70 : Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        if (!isAired) ...[
          const SizedBox(width: 4),
          InkWell(
            onTap: () async {
              HapticFeedback.lightImpact();
              final media = widget.entry.toUnifiedMedia();
              final notifier =
                  ref.read(notificationSubscriptionsProvider.notifier);

              await notifier.toggleSubscription(media);

              if (context.mounted) {
                final nowSubscribed = !isSubscribed;
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    duration: const Duration(seconds: 2),
                    behavior: SnackBarBehavior.floating,
                    content: Row(
                      children: [
                        Icon(
                          nowSubscribed
                              ? Icons.notifications_active_rounded
                              : Icons.notifications_off_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            nowSubscribed
                                ? 'Alert scheduled for ${widget.entry.displayTitle}'
                                : 'Alerts cancelled for ${widget.entry.displayTitle}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: isSubscribed
                    ? cs.primary
                    : Colors.black.withValues(alpha: 0.55),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isSubscribed
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                size: widget.compact ? 11 : 13,
                color: isSubscribed ? cs.onPrimary : Colors.white70,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
