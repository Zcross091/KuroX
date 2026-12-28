import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/core/router/app_navigator.dart';
import 'package:shonenx/app_init.dart';
import 'package:shonenx/features/onboarding/providers/onboarding_provider.dart';
import 'package:shonenx/features/splash/presentation/splash_quotes.dart';
import 'package:shonenx/shared/widgets/app_scaffold.dart';
import 'package:shonenx/shared/widgets/svg_icon.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  String _status = 'Setting up runtime environment...';
  late final AnimationController _animController;
  late final Animation<double> _logoScaleAnimation;
  late final Animation<double> _logoFadeAnimation;
  late final Animation<double> _punchlineFadeAnimation;
  late final Animation<Offset> _punchlineSlideAnimation;

  SplashQuote? _currentQuote;
  Timer? _quoteTimer;
  Timer? _quoteDelayTimer;
  bool _showQuotes = false;
  bool _isInitialized = false;
  bool _reduceMotion = false;
  bool _depsInitialized = false;

  @override
  void initState() {
    super.initState();
    _currentQuote = SplashQuotes.getRandomQuote();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );

    // Crunchyroll-style Logo entrance: scale bounce from 0.2 -> 1.05 -> 1.0
    _logoScaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.2, end: 1.08)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 60.0,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.08, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 40.0,
      ),
    ]).animate(_animController);

    _logoFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.4, curve: Curves.easeIn),
      ),
    );

    // "The New AniFlix" punchline slides up smoothly after logo pops up
    _punchlineFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.4, 0.85, curve: Curves.easeOut),
      ),
    );

    _punchlineSlideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.4),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.4, 0.85, curve: Curves.easeOutCubic),
      ),
    );

    _animController.forward();

    // If loading takes longer than 2.8s, show anime quotes at bottom
    _quoteDelayTimer = Timer(const Duration(milliseconds: 2800), () {
      if (mounted && !_isInitialized) {
        setState(() {
          _showQuotes = true;
        });
        _scheduleNextQuote();
      }
    });

    _initializeApp();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_depsInitialized) return;
    _depsInitialized = true;
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_reduceMotion) {
      // Skip the entrance animation and quote rotation; show a static splash.
      _animController.value = 1.0;
      _quoteDelayTimer?.cancel();
      _quoteTimer?.cancel();
      _showQuotes = true;
    }
  }

  int _calculateReadingTime(String quote) {
    final msPerChar = quote.length * 40;
    return msPerChar.clamp(2800, 7000);
  }

  void _scheduleNextQuote() {
    if (_currentQuote == null || _reduceMotion) return;
    _quoteTimer?.cancel();
    final durationMs = _calculateReadingTime(_currentQuote!.quote);

    _quoteTimer = Timer(Duration(milliseconds: durationMs), () {
      if (mounted && !_isInitialized) {
        setState(() {
          _currentQuote = SplashQuotes.getRandomQuote(_currentQuote);
        });
        _scheduleNextQuote();
      }
    });
  }

  @override
  void dispose() {
    _quoteTimer?.cancel();
    _quoteDelayTimer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _initializeApp() async {
    final stopwatch = Stopwatch()..start();

    try {
      await AppInit.setupBridge(ref);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to initialize bridge: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      stopwatch.stop();
      _isInitialized = true;
      _quoteTimer?.cancel();
      _quoteDelayTimer?.cancel();

      // Cinematic intro display time (3.2 seconds) so the full Crunchyroll intro plays nicely
      const minDisplayMs = 3200;
      final elapsed = stopwatch.elapsedMilliseconds;
      if (elapsed < minDisplayMs) {
        await Future.delayed(Duration(milliseconds: minDisplayMs - elapsed));
      }

      if (mounted) {
        setState(() {
          _status = 'Ready';
        });

        final pendingLink = AppInit.pendingDeepLink;
        if (pendingLink != null) {
          AppInit.pendingDeepLink = null;
          final onboardingComplete = ref.read(onboardingProvider);
          if (onboardingComplete) {
            context.goHome();
          } else {
            context.goOnboarding();
          }
          context.pushSettings();
          context.pushPendingLink(pendingLink);
        } else {
          final onboardingComplete = ref.read(onboardingProvider);
          if (onboardingComplete) {
            context.goHome();
          } else {
            context.goOnboarding();
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return AppScaffold(
      body: Center(
        child: AnimatedBuilder(
          animation: _animController,
          builder: (context, child) {
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Crunchyroll-Style Logo Pop with Soft Radial Glow
                FadeTransition(
                  opacity: _logoFadeAnimation,
                  child: ScaleTransition(
                    scale: _logoScaleAnimation,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: cs.primary.withValues(alpha: 0.25),
                            blurRadius: 50,
                            spreadRadius: 15,
                          ),
                        ],
                      ),
                      child: HeroMode(
                        enabled: !_reduceMotion,
                        child: Hero(
                          tag: 'app_logo',
                          child: SvgIcon(
                          '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 400"><path d="M 225.4 194.6 C 225.3 196.6 225.0 203.4 224.8 206.5 C 224.6 209.6 224.4 211.3 224.0 213.4 C 223.6 215.4 223.1 217.2 222.5 218.9 C 221.9 220.6 221.3 222.1 220.5 223.6 C 219.8 225.1 219.1 226.4 218.2 227.7 C 217.4 229.1 216.6 230.3 215.7 231.5 C 214.8 232.7 213.9 233.9 213.0 235.1 C 212.0 236.3 211.0 237.4 209.9 238.6 C 208.8 239.7 207.7 240.9 206.5 242.1 C 205.3 243.2 204.0 244.4 202.6 245.5 C 201.2 246.7 199.7 247.9 198.1 249.0 C 196.5 250.1 194.7 251.3 192.8 252.4 C 190.9 253.4 188.9 254.5 186.7 255.5 C 184.5 256.5 182.2 257.4 179.7 258.2 C 177.2 259.1 174.5 259.8 171.6 260.4 C 168.8 261.0 165.7 261.4 162.5 261.7 C 159.4 262.0 156.0 262.1 152.5 261.9 C 149.0 261.8 145.3 261.5 141.6 260.8 C 137.8 260.2 133.9 259.3 129.9 258.1 C 125.9 256.9 121.8 255.4 117.6 253.5 C 113.5 251.6 109.3 249.4 105.1 246.8 C 101.0 244.2 96.7 241.3 92.6 237.9 C 88.5 234.6 84.4 230.8 80.4 226.6 C 76.4 222.5 72.5 217.9 68.7 212.9 C 64.9 207.9 61.7 202.5 57.6 196.6 C 53.4 190.8 45.9 181.1 43.5 178.0 L 43.5 178.0 C 42.4 182.0 37.5 193.9 36.6 201.7 C 35.7 209.6 36.9 217.5 38.1 225.1 C 39.3 232.8 41.3 240.4 43.9 247.6 C 46.5 254.9 49.7 262.0 53.5 268.6 C 57.2 275.3 61.5 281.7 66.3 287.6 C 71.0 293.5 76.2 299.1 81.8 304.1 C 87.3 309.1 93.3 313.7 99.5 317.6 C 105.7 321.6 112.3 325.1 118.9 328.0 C 125.6 330.9 132.5 333.2 139.4 335.0 C 146.3 336.7 153.4 337.8 160.3 338.4 C 167.3 339.0 174.3 338.9 181.1 338.4 C 187.9 337.8 194.6 336.6 201.1 335.0 C 207.5 333.3 213.8 331.0 219.7 328.4 C 225.6 325.7 231.3 322.5 236.4 319.0 C 241.6 315.5 246.5 311.5 250.8 307.2 C 255.2 303.0 259.1 298.3 262.5 293.5 C 265.9 288.7 268.8 283.6 271.1 278.5 C 273.5 273.4 275.3 268.0 276.5 262.8 C 277.8 257.5 278.5 252.2 278.7 247.0 C 278.9 241.9 278.6 236.7 277.7 231.9 C 276.9 227.1 275.5 222.3 273.8 218.1 C 272.0 213.8 269.7 209.7 267.1 206.2 C 264.6 202.7 261.6 199.5 258.4 196.9 C 255.2 194.4 251.7 192.3 248.2 190.9 C 244.6 189.6 241.0 188.2 237.2 188.9 C 233.4 189.5 227.4 193.6 225.4 194.6" fill="#ff5a1f"/><path d="M 174.6 205.4 C 174.7 203.4 175.0 196.6 175.2 193.5 C 175.4 190.4 175.6 188.7 176.0 186.6 C 176.4 184.6 176.9 182.8 177.5 181.1 C 178.1 179.4 178.7 177.9 179.5 176.4 C 180.2 174.9 180.9 173.6 181.8 172.3 C 182.6 170.9 183.4 169.7 184.3 168.5 C 185.2 167.3 186.1 166.1 187.0 164.9 C 188.0 163.7 189.0 162.6 190.1 161.4 C 191.2 160.3 192.3 159.1 193.5 157.9 C 194.7 156.8 196.0 155.6 197.4 154.5 C 198.8 153.3 200.3 152.1 201.9 151.0 C 203.5 149.9 205.3 148.7 207.2 147.6 C 209.1 146.6 211.1 145.5 213.3 144.5 C 215.5 143.5 217.8 142.6 220.3 141.8 C 222.8 140.9 225.5 140.2 228.4 139.6 C 231.2 139.0 234.3 138.6 237.5 138.3 C 240.6 138.0 244.0 137.9 247.5 138.1 C 251.0 138.2 254.7 138.5 258.4 139.2 C 262.2 139.8 266.1 140.7 270.1 141.9 C 274.1 143.1 278.2 144.6 282.4 146.5 C 286.5 148.4 290.7 150.6 294.9 153.2 C 299.0 155.8 303.3 158.7 307.4 162.1 C 311.5 165.4 315.6 169.2 319.6 173.4 C 323.6 177.5 327.5 182.1 331.3 187.1 C 335.1 192.1 338.3 197.5 342.4 203.4 C 346.6 209.2 354.1 218.9 356.5 222.0 L 356.5 222.0 C 357.6 218.0 362.5 206.1 363.4 198.3 C 364.3 190.4 363.1 182.5 361.9 174.9 C 360.7 167.2 358.7 159.6 356.1 152.4 C 353.5 145.1 350.3 138.0 346.5 131.4 C 342.8 124.7 338.5 118.3 333.7 112.4 C 329.0 106.5 323.8 100.9 318.2 95.9 C 312.7 90.9 306.7 86.3 300.5 82.4 C 294.3 78.4 287.7 74.9 281.1 72.0 C 274.4 69.1 267.5 66.8 260.6 65.0 C 253.7 63.3 246.6 62.2 239.7 61.6 C 232.7 61.0 225.7 61.1 218.9 61.6 C 212.1 62.2 205.4 63.4 198.9 65.0 C 192.5 66.7 186.2 69.0 180.3 71.6 C 174.4 74.3 168.7 77.5 163.6 81.0 C 158.4 84.5 153.5 88.5 149.2 92.8 C 144.8 97.0 140.9 101.7 137.5 106.5 C 134.1 111.3 131.2 116.4 128.9 121.5 C 126.5 126.6 124.7 132.0 123.5 137.2 C 122.2 142.5 121.5 147.8 121.3 153.0 C 121.1 158.1 121.4 163.3 122.3 168.1 C 123.1 172.9 124.5 177.7 126.2 181.9 C 128.0 186.2 130.3 190.3 132.9 193.8 C 135.4 197.3 138.4 200.5 141.6 203.1 C 144.8 205.6 148.3 207.7 151.8 209.1 C 155.4 210.4 159.0 211.8 162.8 211.1 C 166.6 210.5 172.6 206.4 174.6 205.4" fill="#ff5a1f"/></svg>',
                            size: 170,
                            color: cs.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                // "The New AniFlix" Punchline Text Slide & Fade
                FadeTransition(
                  opacity: _punchlineFadeAnimation,
                  child: SlideTransition(
                    position: _punchlineSlideAnimation,
                    child: Column(
                      children: [
                        Text(
                          'THE NEW ANIFLIX',
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2.5,
                                color: cs.onSurface,
                              ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'ANIME & MANGA REIMAGINED',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: cs.primary,
                                letterSpacing: 3.0,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 48),
                // Progress Indicator
                FadeTransition(
                  opacity: _punchlineFadeAnimation,
                  child: SizedBox(
                    width: 160,
                    child: Column(
                      children: [
                        LinearProgressIndicator(
                          color: cs.primary,
                          backgroundColor: cs.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(4),
                          minHeight: 3,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _status,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: cs.onSurfaceVariant.withValues(alpha: 0.8),
                                letterSpacing: 0.8,
                                fontWeight: FontWeight.w500,
                              ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
                // Conditionally show anime quotes at bottom if loading takes longer (> 2.8s)
                if (_showQuotes && _currentQuote != null) ...[
                  const SizedBox(height: 32),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32.0),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 440,
                        minHeight: 80,
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 600),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, animation) {
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0, 0.15),
                                end: Offset.zero,
                              ).animate(animation),
                              child: child,
                            ),
                          );
                        },
                        child: Column(
                          key: ValueKey<String>(_currentQuote!.quote),
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '“${_currentQuote!.quote}”',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: cs.onSurface.withValues(
                                      alpha: 0.88,
                                    ),
                                    fontStyle: FontStyle.italic,
                                    height: 1.4,
                                    letterSpacing: 0.2,
                                  ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '— ${_currentQuote!.formattedAuthor}',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: cs.primary.withValues(alpha: 0.95),
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                  ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
