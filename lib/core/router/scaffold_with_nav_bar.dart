import 'dart:async';
import 'dart:ui';

import 'package:app_links/app_links.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shonenx/core/router/app_navigator.dart';

import 'package:shonenx/shared/providers/ui_prefs_provider.dart';
import 'package:shonenx/core/remote_config/providers/remote_config_provider.dart';
import 'package:shonenx/core/remote_config/ui/remote_config_ui.dart';
import 'package:shonenx/core/updates/services/update_service.dart';
import 'package:shonenx/core/updates/ui/update_ui.dart';
import 'package:shonenx/core/router/app_router.dart';
import 'package:shonenx/core/utils/responsive.dart';
import 'package:shonenx/features/downloads/domain/models/download_task.dart';
import 'package:shonenx/features/downloads/providers/download_provider.dart';
import 'package:shonenx/shared/widgets/app_scaffold.dart';
import 'package:shonenx/shared/providers/navbar_action_provider.dart';
import 'package:shonenx/app_init.dart';
import 'package:shonenx/shared/models/unified_media.dart';
import 'package:shonenx/features/extensions/presentation/widgets/runtime_setup_sheet.dart';
import 'package:shonenx/features/extensions/providers/runtime_update_provider.dart';
import 'package:shonenx/features/tv_mode/presentation/tv_shell.dart';
import 'package:shonenx/core/utils/swallowed_error.dart';
import 'package:shonenx/core/shell/shell_island.dart';
import 'package:shonenx/core/shell/shell_models.dart';
import 'package:shonenx/core/shell/shell_modules.dart';
import 'package:shonenx/core/shell/shell_prefs_provider.dart';
import 'package:shonenx/core/shell/shell_floating_insets.dart';
import 'package:shonenx/core/shell/shell_theme.dart' show ShellTheme;
import 'package:shonenx/core/utils/motion.dart';

final _navBreakpoints = ResponsiveBreakpoints.defaults.copyWith(
  heightNormal: 750,
  heightCompact: 600,
  heightTight: 500,
);

class ScaffoldWithNavBar extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;
  const ScaffoldWithNavBar({super.key, required this.navigationShell});

  @override
  ConsumerState<ScaffoldWithNavBar> createState() => _ScaffoldWithNavBarState();
}

class _ScaffoldWithNavBarState extends ConsumerState<ScaffoldWithNavBar> {
  late final AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;
  DateTime? _lastBackPressed;
  double _bottomBarHeight = 0;

  void _handleBottomBarHeight(double height) {
    if ((_bottomBarHeight - height).abs() <= 0.5) return;
    if (!mounted) return;
    setState(() => _bottomBarHeight = height);
  }

  @override
  void initState() {
    super.initState();
    _initDeepLinks();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkRemoteAnnouncements();
      _checkPendingDeepLink();
    });
  }

  @override
  void didUpdateWidget(covariant ScaffoldWithNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _checkPendingDeepLink();
  }

  void _checkPendingDeepLink() {
    final pendingLink = AppInit.pendingDeepLink;
    if (pendingLink != null) {
      AppInit.pendingDeepLink = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.pushSettings();
          context.pushPendingLink(pendingLink);
        }
      });
    }
  }

  void _initDeepLinks() {
    _appLinks = AppLinks();
    _linkSubscription = _appLinks.uriLinkStream.listen((uri) {
      _handleDeepLink(uri);
    });
    _appLinks.getInitialLink().then((uri) {
      if (uri != null) _handleDeepLink(uri);
    });
  }

  void _handleDeepLink(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    final host = uri.host.toLowerCase();

    if (host == 'anilist.co' ||
        host == 'myanimelist.net' ||
        host == 'kitsu.io' ||
        host == 'kitsu.app') {
      final pathSegments = uri.pathSegments;
      if (pathSegments.length >= 2) {
        final mediaTypeStr = pathSegments[0].toLowerCase();
        final id = pathSegments[1];
        MediaType? mediaType;
        if (mediaTypeStr == 'anime') mediaType = MediaType.ANIME;
        if (mediaTypeStr == 'manga') mediaType = MediaType.MANGA;

        if (mediaType != null) {
          String providerId = 'anilist';
          if (host == 'myanimelist.net') providerId = 'myanimelist';
          if (host == 'kitsu.io' || host == 'kitsu.app') providerId = 'kitsu';

          final media = UnifiedMedia(
            id: id,
            title: MediaTitle(english: 'Loading...'),
            type: mediaType,
            providerId: providerId,
          );

          context.pushDetails(mediaType: mediaType, media: media);
          return;
        }
      }
    }

    if ((scheme == 'aniyomi' ||
            scheme == 'tachiyomi' ||
            scheme == 'mangayomi' ||
            scheme.contains('cloudstream') ||
            scheme == 'kotatsu' ||
            scheme == 'sora' ||
            scheme == 'shonenx') &&
        (host == 'add-repo' ||
            host == 'add-repository' ||
            scheme == 'cloudstreamrepo' ||
            uri.queryParameters.containsKey('url'))) {
      String? url = uri.queryParameters['url'];
      String? managerId;
      String? type;

      if (scheme == 'aniyomi') {
        managerId = 'aniyomi';
        type = 'anime';
      } else if (scheme == 'tachiyomi') {
        managerId = 'aniyomi';
        type = 'manga';
      } else if (scheme == 'mangayomi') {
        managerId = 'mangayomi';
      } else if (scheme.contains('cloudstream')) {
        managerId = 'cloudstream';
        if (url == null &&
            host.isNotEmpty &&
            host != 'add-repo' &&
            host != 'add-repository') {
          url = uri.toString().replaceFirst(
            RegExp(
              r'^cloudstreamrepo://|^cloudstream://',
              caseSensitive: false,
            ),
            '',
          );
          if (!url.startsWith('http://') && !url.startsWith('https://')) {
            url = 'https://$url';
          }
        }
      } else if (scheme == 'kotatsu') {
        managerId = 'kotatsu';
        type = 'manga';
      } else if (scheme == 'sora') {
        managerId = 'sora';
        type = 'novel';
      } else if (scheme == 'shonenx' && host == 'add-repo') {
        managerId = uri.queryParameters['manager'] ?? 'aniyomi';
        type = uri.queryParameters['type'];
      }

      final targetUri = Uri(
        path: '/settings/extensions',
        queryParameters: {
          if (url != null && url.isNotEmpty && url != '()') 'autoAddUrl': url,
          if (managerId != null) 'autoAddManager': managerId,
          if (type != null) 'autoAddType': type,
        },
      );
      final target = targetUri.toString();

      try {
        final currentUri = GoRouterState.of(context).uri;
        if (currentUri.path == '/settings/extensions' &&
            currentUri.queryParameters['autoAddUrl'] == url) {
          return;
        }
      } catch (e, st) {
        logSwallowedError(e, st);
      }

      context.pushSettings();
      context.pushPendingLink(target);
    }
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  Future<void> _checkRemoteAnnouncements() async {
    final config = await ref.read(remoteConfigStateProvider.future);
    if (config != null && !config.applicationEnabled) return;
    if (!mounted) return;

    final navContext = rootNavigatorKey.currentContext;
    if (navContext == null || !navContext.mounted) return;

    // 1. Check GitHub Release Updates
    try {
      final updatePrefs = ref.read(updatePrefsProvider);
      if (updatePrefs.autoCheckOnStartup) {
        final updateService = ref.read(updateServiceProvider);
        final release = await updateService.checkForUpdate();
        if (release != null && navContext.mounted) {
          await UpdateUI.showReleaseUpdateSheet(
            navContext,
            release: release,
            onDismiss: () => ref
                .read(updatePrefsProvider.notifier)
                .setLastDismissedReleaseId(release.id),
            onDownload: () => ref
                .read(updatePrefsProvider.notifier)
                .setLastSeenReleaseId(release.id),
          );
        }
      }
    } catch (e, st) {
      logSwallowedError(e, st);
    }

    if (!mounted || !navContext.mounted) return;

    // 1.5 Check Runtime Update
    try {
      final updateVersion = await ref.read(runtimeUpdateProvider.future);
      if (updateVersion != null && navContext.mounted) {
        await showRuntimeSetupSheet(navContext, ref);
      }
    } catch (e, st) {
      logSwallowedError(e, st);
    }

    if (!mounted || !navContext.mounted) return;

    // 2. Check Announcements
    final service = ref.read(remoteConfigServiceProvider);
    final announcement = service.getActiveAppAnnouncement();
    if (announcement != null) {
      await RemoteConfigUI.showAnnouncementSheet(
        navContext,
        announcement: announcement,
      );
      await service.markAnnouncementAsSeen(announcement.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final useNewUi = ref.watch(uiPrefsProvider.select((p) => p.useNewUi));
    if (useNewUi) {
      return TvShell(navigationShell: widget.navigationShell);
    }

    final shellPrefs = ref.watch(shellPrefsProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (widget.navigationShell.currentIndex != 0) {
          widget.navigationShell.goBranch(0);
          return;
        }
        final now = DateTime.now();
        if (_lastBackPressed == null ||
            now.difference(_lastBackPressed!) > const Duration(seconds: 2)) {
          _lastBackPressed = now;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text('Press back again to exit'),
                duration: Duration(seconds: 2),
              ),
            );
          return;
        }
        SystemNavigator.pop();
      },
      child: ResponsiveHandler(
        breakpoints: _navBreakpoints,
        builder: (context, r) {
          if (shellPrefs.style == ShellStyle.hidden) {
            return AppScaffold(
              extendBody: true,
              body: ShellFloatingInsets(
                insets: EdgeInsets.zero,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    widget.navigationShell,
                    _SideNavAttachment(navigationShell: widget.navigationShell),
                  ],
                ),
              ),
            );
          }

          if (shellPrefs.style == ShellStyle.island) {
            final visibleSlots = _visibleModules(shellPrefs);
            final islandDests = visibleSlots
                .where(
                  (slot) =>
                      slot.type != ShellModuleType.downloads ||
                      shellPrefs.showDownloadButton,
                )
                .map((slot) {
                  final branchIndex = _moduleBranchIndex(slot.type);
                  return IslandDest(
                    icon: shellModuleIcon(slot.type),
                    activeIcon: shellModuleActiveIcon(slot.type),
                    label: slot.type.label,
                    branchIndex: branchIndex,
                    onTap: branchIndex == null
                        ? () => context.push(slot.type.route)
                        : null,
                  );
                })
                .toList();
            final islandBottomInset =
                shellPrefs.islandAnchor == IslandAnchor.bottom ? 76.0 : 0.0;

            return AppScaffold(
              extendBody: true,
              body: ShellFloatingInsets(
                insets: EdgeInsets.only(bottom: islandBottomInset),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    widget.navigationShell,
                    _SideNavAttachment(navigationShell: widget.navigationShell),
                    ShellIsland(
                      navigationShell: widget.navigationShell,
                      destinations: islandDests,
                    ),
                  ],
                ),
              ),
            );
          }

          final useSidebar =
              shellPrefs.style == ShellStyle.sidebar ||
              r.isDesktop ||
              r.isTabletLandscape;

          return AppScaffold(
            extendBody: true,
            body: ShellFloatingInsets(
              insets: EdgeInsets.only(
                bottom: useSidebar ? 0 : _bottomBarHeight,
              ),
              child: useSidebar
                  ? Row(
                      children: [
                        _SideNavBar(navigationShell: widget.navigationShell),
                        Expanded(
                          child: Stack(
                            children: [
                              widget.navigationShell,
                              _SideNavAttachment(
                                navigationShell: widget.navigationShell,
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        widget.navigationShell,
                        _BottomNavBar(
                          navigationShell: widget.navigationShell,
                          onBarHeightChanged: _handleBottomBarHeight,
                        ),
                      ],
                    ),
            ),
          );
        },
      ),
    );
  }
}

List<ShellModuleSlot> _visibleModules(ShellPrefsState prefs) {
  final source = prefs.modules.isNotEmpty ? prefs.modules : kDefaultModuleSlots;
  return source.where((slot) => slot.visible).toList();
}

int? _moduleBranchIndex(ShellModuleType type) => switch (type) {
  ShellModuleType.home => 0,
  ShellModuleType.search => 1,
  ShellModuleType.library => 2,
  ShellModuleType.downloads => 3,
  ShellModuleType.calendar || ShellModuleType.notifications => null,
};

bool _shouldShowDownloadButton(ShellPrefsState prefs) {
  if (!prefs.showDownloadButton) return false;
  if (prefs.modules.isEmpty) return true;
  final matches = prefs.modules.where(
    (s) => s.type == ShellModuleType.downloads,
  );
  return matches.isEmpty ? true : matches.first.visible;
}

Color _withBarOpacity(Color color, double opacity) {
  return color.withValues(alpha: (color.a * opacity.clamp(0.4, 1.0)).clamp(0.0, 1.0));
}

class _BottomNavBar extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;
  final ValueChanged<double>? onBarHeightChanged;
  const _BottomNavBar({
    required this.navigationShell,
    this.onBarHeightChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = context.responsive;
    final cs = Theme.of(context).colorScheme;
    final isDark = cs.brightness == Brightness.dark;
    final navState = ref.watch(navBarProvider);
    final shellPrefs = ref.watch(shellPrefsProvider);
    final navBarStyle = ShellTheme.toNavBarStyle(shellPrefs.style);
    final navSlots = _visibleModules(shellPrefs)
        .where((slot) => slot.type != ShellModuleType.downloads)
        .toList();
    final showDownloadBtn = _shouldShowDownloadButton(shellPrefs);
    final barOpacity = shellPrefs.barOpacity;

    if (navState.customBar != null) {
      return SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: _MeasureSize(
            onSizeChanged: (size) =>
                onBarHeightChanged?.call(size.height),
            child: AnimatedSwitcher(
              duration: Motion.duration(context, const Duration(milliseconds: 200)),
              child: navState.customBar!,
            ),
          ),
        ),
      );
    }

    final activeAttachmentWidget = navState.topForBranch(
      navigationShell.currentIndex,
    );

    final uiScale = GlobalUI.uiScaleFactor.clamp(0.85, 1.25);
    final double barHeight =
        (navBarStyle == NavBarStyle.minimal
            ? 54.0
            : (r.isPhone ? 68.0 : 80.0)) *
        uiScale;
    final iconSize = (r.isPhone ? 25.0 : 28.0) * uiScale;
    final fontSize = r.isPhone ? 14.5 : 16.0;
    final hPad = (r.isPhone ? 6.0 : 10.5) * uiScale;

    // Radius calculations
    final barRadius =
        (navBarStyle == NavBarStyle.material ||
            navBarStyle == NavBarStyle.minimal)
        ? barHeight / 2
        : GlobalUI.uiRoundness;
    final activeItemRadius =
        (navBarStyle == NavBarStyle.material ||
            navBarStyle == NavBarStyle.minimal)
        ? (barHeight - 2 * hPad) / 2
        : GlobalUI.uiRoundness;

    // Background blur config
    final double? blurAmount = !shellPrefs.blurBackground
        ? null
        : switch (navBarStyle) {
            NavBarStyle.classic => 14.0,
            NavBarStyle.frosted => 24.0,
            NavBarStyle.minimal => 12.0,
            _ => null,
          };

    // Main bar background decoration
    final barDecoration = switch (navBarStyle) {
      NavBarStyle.classic => BoxDecoration(
        color: _withBarOpacity(cs.surface.withValues(alpha: 0.75), barOpacity),
        borderRadius: BorderRadius.circular(barRadius),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.45)),
      ),
      NavBarStyle.minimal => BoxDecoration(
        color: _withBarOpacity(cs.surface.withValues(alpha: 0.95), barOpacity),
        borderRadius: BorderRadius.circular(barRadius),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.2),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            spreadRadius: 0.5,
          ),
        ],
      ),
      NavBarStyle.frosted => BoxDecoration(
        color: _withBarOpacity(
          isDark
              ? Colors.white.withValues(alpha: 0.08)
              : cs.surfaceContainerHigh.withValues(alpha: 0.88),
          barOpacity,
        ),
        borderRadius: BorderRadius.circular(barRadius),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.15)
              : cs.outlineVariant.withValues(alpha: 0.45),
          width: 0.8,
        ),
      ),
      NavBarStyle.material => BoxDecoration(
        color: _withBarOpacity(cs.surfaceContainerLow, barOpacity),
        borderRadius: BorderRadius.circular(barRadius),
      ),
    };

    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: _MeasureSize(
          onSizeChanged: (size) => onBarHeightChanged?.call(size.height),
          child: Padding(
            padding: EdgeInsets.only(bottom: r.height * 0.018),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSize(
                  duration: Motion.duration(context, const Duration(milliseconds: 250)),
                  curve: Curves.easeOutCubic,
                  child: AnimatedSwitcher(
                    duration: Motion.duration(context, const Duration(milliseconds: 200)),
                    child: activeAttachmentWidget != null
                        ? KeyedSubtree(
                            key: ValueKey(activeAttachmentWidget.hashCode),
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: activeAttachmentWidget,
                            ),
                          )
                        : const SizedBox.shrink(key: ValueKey('empty_nav_att')),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (navSlots.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(barRadius),
                        child: blurAmount != null
                            ? BackdropFilter(
                                filter: ImageFilter.blur(
                                  sigmaX: blurAmount,
                                  sigmaY: blurAmount,
                                ),
                                child: Container(
                                  height: barHeight,
                                  padding: EdgeInsets.all(hPad),
                                  decoration: barDecoration,
                                  child: _buildItemsRow(
                                    context,
                                    cs,
                                    iconSize,
                                    fontSize,
                                    activeItemRadius,
                                    navBarStyle,
                                    navSlots,
                                    shellPrefs.showLabels,
                                  ),
                                ),
                              )
                            : Container(
                                height: barHeight,
                                padding: EdgeInsets.all(hPad),
                                decoration: barDecoration,
                                child: _buildItemsRow(
                                  context,
                                  cs,
                                  iconSize,
                                  fontSize,
                                  activeItemRadius,
                                  navBarStyle,
                                  navSlots,
                                  shellPrefs.showLabels,
                                ),
                              ),
                      ),
                    if (navSlots.isNotEmpty && showDownloadBtn)
                      SizedBox(width: hPad + 4),
                    if (showDownloadBtn)
                      _DownloadButton(
                        colorScheme: cs,
                        size: barHeight,
                        iconSize: iconSize,
                        padding: hPad,
                        navBarStyle: navBarStyle,
                        navigationShell: navigationShell,
                        blurBackground: shellPrefs.blurBackground,
                        barOpacity: barOpacity,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildItemsRow(
    BuildContext context,
    ColorScheme cs,
    double iconSize,
    double fontSize,
    double itemRadius,
    NavBarStyle navBarStyle,
    List<ShellModuleSlot> slots,
    bool showLabels,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(slots.length, (i) {
        final slot = slots[i];
        final branchIndex = _moduleBranchIndex(slot.type);
        final active =
            branchIndex != null && navigationShell.currentIndex == branchIndex;
        final isDark = cs.brightness == Brightness.dark;

        // Colors based on NavBarStyle
        final activeIconColor = switch (navBarStyle) {
          NavBarStyle.material => cs.onSecondaryContainer,
          NavBarStyle.frosted => isDark ? Colors.white : cs.primary,
          NavBarStyle.minimal => cs.primary,
          _ => cs.onPrimary,
        };

        final inactiveIconColor = switch (navBarStyle) {
          NavBarStyle.frosted =>
            isDark ? Colors.white54 : cs.onSurfaceVariant,
          NavBarStyle.minimal => cs.onSurfaceVariant.withValues(alpha: 0.5),
          _ => cs.onSurfaceVariant,
        };

        final activeTextColor = switch (navBarStyle) {
          NavBarStyle.material => cs.onSecondaryContainer,
          NavBarStyle.frosted => isDark ? Colors.white : cs.primary,
          NavBarStyle.minimal => cs.primary,
          _ => cs.onPrimary,
        };

        // Item background decoration
        final itemDecoration = switch (navBarStyle) {
          NavBarStyle.classic => BoxDecoration(
            color: active ? cs.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(itemRadius),
          ),
          NavBarStyle.minimal => const BoxDecoration(color: Colors.transparent),
          NavBarStyle.frosted => BoxDecoration(
            color: active
                ? (isDark
                      ? Colors.white.withValues(alpha: 0.12)
                      : cs.primary.withValues(alpha: 0.12))
                : Colors.transparent,
            borderRadius: BorderRadius.circular(itemRadius),
            border: active
                ? Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.1)
                        : cs.primary.withValues(alpha: 0.2),
                    width: 0.5,
                  )
                : null,
          ),
          NavBarStyle.material => BoxDecoration(
            color: active ? cs.secondaryContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(itemRadius),
          ),
        };

        return InkWell(
          onTap: () {
            if (branchIndex != null) {
              navigationShell.goBranch(
                branchIndex,
                initialLocation: branchIndex == navigationShell.currentIndex,
              );
            } else {
              context.push(slot.type.route);
            }
          },
          borderRadius: BorderRadius.circular(itemRadius),
          focusColor: cs.primary.withValues(alpha: 0.2),
          child: AnimatedContainer(
            duration: Motion.duration(context, const Duration(milliseconds: 300)),
            curve: Curves.easeOutCubic,
            height: double.maxFinite,
            padding: EdgeInsets.symmetric(horizontal: active ? 18 : 14),
            decoration: itemDecoration,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedScale(
                      scale: active ? 1.15 : 1.0,
                      duration: Motion.duration(context, const Duration(milliseconds: 300)),
                      curve: Curves.easeOutBack,
                      child: AnimatedOpacity(
                        opacity: active ? 1.0 : 0.55,
                        duration: Motion.duration(context, const Duration(milliseconds: 250)),
                        child: Icon(
                          active
                              ? shellModuleActiveIcon(slot.type)
                              : shellModuleIcon(slot.type),
                          color: active ? activeIconColor : inactiveIconColor,
                          size: iconSize,
                        ),
                      ),
                    ),
                    ClipRect(
                      child: AnimatedSize(
                        duration: Motion.duration(context, const Duration(milliseconds: 300)),
                        curve: Curves.easeOutCubic,
                        child: active && showLabels
                            ? Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: Text(
                                  slot.type.label,
                                  style: TextStyle(
                                    fontSize: fontSize,
                                    fontWeight: FontWeight.w600,
                                    color: activeTextColor,
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ),
                if (navBarStyle == NavBarStyle.minimal && active) ...[
                  const SizedBox(height: 3),
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: cs.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }),
    );
  }
}

class _DownloadButton extends ConsumerWidget {
  final ColorScheme colorScheme;
  final double size;
  final double iconSize;
  final double padding;
  final NavBarStyle navBarStyle;
  final StatefulNavigationShell navigationShell;
  final bool blurBackground;
  final double barOpacity;

  const _DownloadButton({
    required this.colorScheme,
    required this.size,
    required this.iconSize,
    required this.padding,
    required this.navBarStyle,
    required this.navigationShell,
    required this.blurBackground,
    required this.barOpacity,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = colorScheme;
    final isDark = cs.brightness == Brightness.dark;
    final active = navigationShell.currentIndex == 3;
    final tasks = ref.watch(downloadTasksProvider).value ?? [];
    final activeTasks = tasks
        .where(
          (t) =>
              t.status == DownloadStatus.downloading ||
              t.status == DownloadStatus.pending,
        )
        .toList();
    final count = activeTasks.length;
    final hasActive = count > 0;

    double? progress;
    if (hasActive) {
      final valid = activeTasks.where((t) => t.progress >= 0);
      if (valid.isNotEmpty) {
        progress =
            valid.map((t) => t.progress).reduce((a, b) => a + b) / valid.length;
      }
    }

    final buttonRadius =
        (navBarStyle == NavBarStyle.material ||
            navBarStyle == NavBarStyle.minimal)
        ? size / 2
        : GlobalUI.uiRoundness;

    // Background blur config
    final double? blurAmount = !blurBackground
        ? null
        : switch (navBarStyle) {
            NavBarStyle.classic => 14.0,
            NavBarStyle.frosted => 24.0,
            NavBarStyle.minimal => 12.0,
            _ => null,
          };

    // Decoration matching the main Nav bar
    final btnDecoration = switch (navBarStyle) {
      NavBarStyle.classic => BoxDecoration(
        color: active
            ? cs.primary
            : _withBarOpacity(cs.surface.withValues(alpha: 0.75), barOpacity),
        borderRadius: BorderRadius.circular(buttonRadius),
        border: Border.all(
          color: active
              ? cs.primary
              : cs.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      NavBarStyle.minimal => BoxDecoration(
        color: _withBarOpacity(cs.surface.withValues(alpha: 0.95), barOpacity),
        borderRadius: BorderRadius.circular(buttonRadius),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.2),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            spreadRadius: 0.5,
          ),
        ],
      ),
      NavBarStyle.frosted => BoxDecoration(
        color: active
            ? _withBarOpacity(
                (isDark ? Colors.white : cs.primary).withValues(alpha: 0.18),
                barOpacity,
              )
            : _withBarOpacity(
                isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : cs.surfaceContainerHigh.withValues(alpha: 0.88),
                barOpacity,
              ),
        borderRadius: BorderRadius.circular(buttonRadius),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: active ? 0.3 : 0.15)
              : cs.outlineVariant.withValues(alpha: active ? 0.5 : 0.4),
          width: active ? 0.5 : 0.8,
        ),
      ),
      NavBarStyle.material => BoxDecoration(
        color: active
            ? cs.secondaryContainer
            : _withBarOpacity(cs.surfaceContainerLow, barOpacity),
        borderRadius: BorderRadius.circular(buttonRadius),
      ),
    };

    final Color iconColor = switch (navBarStyle) {
      NavBarStyle.material =>
        active ? cs.onSecondaryContainer : cs.onSurfaceVariant,
      NavBarStyle.frosted => isDark
          ? (active ? Colors.white : Colors.white54)
          : (active ? cs.primary : cs.onSurfaceVariant),
      NavBarStyle.minimal =>
        active ? cs.primary : cs.onSurfaceVariant.withValues(alpha: 0.5),
      _ => active ? cs.onPrimary : cs.onSurfaceVariant,
    };

    final content = AnimatedContainer(
      duration: Motion.duration(context, const Duration(milliseconds: 300)),
      curve: Curves.easeOutCubic,
      width: size,
      height: size,
      decoration: btnDecoration,
      child: IconButton(
        padding: EdgeInsets.zero,
        icon: Badge(
          isLabelVisible: hasActive,
          backgroundColor: cs.primary,
          textColor: cs.onPrimary,
          label: AnimatedSwitcher(
            duration: Motion.duration(context, const Duration(milliseconds: 200)),
            child: Text('$count', key: ValueKey(count)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedOpacity(
                    opacity: hasActive ? 1.0 : 0.0,
                    duration: Motion.duration(context, const Duration(milliseconds: 300)),
                    child: SizedBox(
                      width: iconSize + 8,
                      height: iconSize + 8,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 2.5,
                        color: active && navBarStyle == NavBarStyle.classic
                            ? cs.onPrimary
                            : cs.primary,
                      ),
                    ),
                  ),
                  AnimatedScale(
                    scale: hasActive ? 1.1 : (active ? 1.15 : 1.0),
                    duration: Motion.duration(context, const Duration(milliseconds: 350)),
                    curve: Curves.easeOutBack,
                    child: Icon(
                      Icons.download_outlined,
                      color: iconColor,
                      size: iconSize,
                    ),
                  ),
                ],
              ),
              if (navBarStyle == NavBarStyle.minimal && active) ...[
                const SizedBox(height: 3),
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: cs.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
        onPressed: () => navigationShell.goBranch(
          3,
          initialLocation: 3 == navigationShell.currentIndex,
        ),
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(buttonRadius),
      child: blurAmount != null
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blurAmount, sigmaY: blurAmount),
              child: content,
            )
          : content,
    );
  }
}

class _SideNavBar extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;
  const _SideNavBar({required this.navigationShell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = context.responsive;
    final cs = Theme.of(context).colorScheme;
    final isDark = cs.brightness == Brightness.dark;
    final h = r.heightTier;
    final shellPrefs = ref.watch(shellPrefsProvider);
    final navBarStyle = ShellTheme.toNavBarStyle(shellPrefs.style);
    final navSlots = _visibleModules(shellPrefs)
        .where((slot) => slot.type != ShellModuleType.downloads)
        .toList();
    final showDownloadBtn = _shouldShowDownloadButton(shellPrefs);

    final barWidth = h.pick(
      spacious: 72.0,
      normal: 72.0,
      compact: 70.0,
      tight: 68.0,
      cramped: 66.0,
    );
    final hPad = h.pick(
      spacious: 8.0,
      normal: 8.0,
      compact: 6.0,
      tight: 5.0,
      cramped: 4.0,
    );
    final vOuterPad = h.pick(
      spacious: 16.0,
      normal: 16.0,
      compact: 14.0,
      tight: 8.0,
      cramped: 6.0,
    );
    final hOuterPad = h.pick(
      spacious: 16.0,
      normal: 16.0,
      compact: 14.0,
      tight: 8.0,
      cramped: 6.0,
    );
    final gapBetween = h.pick(
      spacious: 14.0,
      normal: 12.0,
      compact: 10.0,
      tight: 8.0,
      cramped: 4.0,
    );

    final hideDownloadLabel = h.isBelowCompact || !shellPrefs.showLabels;
    final hideNavLabels = h == HeightTier.cramped || !shellPrefs.showLabels;

    final activeItemRadius = navBarStyle == NavBarStyle.material
        ? 999.0
        : GlobalUI.uiRoundness;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.symmetric(
          vertical: vOuterPad,
          horizontal: hOuterPad,
        ),
        child: Column(
          children: [
            if (navSlots.isNotEmpty)
              Expanded(
                flex: 3,
                child: _SideBarContainer(
                  width: barWidth,
                  padding: hPad,
                  navBarStyle: navBarStyle,
                  cs: cs,
                  blurBackground: shellPrefs.blurBackground,
                  barOpacity: shellPrefs.barOpacity,
                  child: Column(
                    children: List.generate(navSlots.length, (i) {
                      final slot = navSlots[i];
                      final branchIndex = _moduleBranchIndex(slot.type);
                      final active =
                          branchIndex != null &&
                          navigationShell.currentIndex == branchIndex;

                      final itemDecoration = switch (navBarStyle) {
                        NavBarStyle.classic => BoxDecoration(
                          color: active ? cs.primary : Colors.transparent,
                          borderRadius: BorderRadius.circular(activeItemRadius),
                        ),
                        NavBarStyle.minimal => const BoxDecoration(
                          color: Colors.transparent,
                        ),
                        NavBarStyle.frosted => BoxDecoration(
                          color: active
                              ? (isDark
                                    ? Colors.white.withValues(alpha: 0.12)
                                    : cs.primary.withValues(alpha: 0.12))
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(activeItemRadius),
                          border: active
                              ? Border.all(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.1)
                                      : cs.primary.withValues(alpha: 0.2),
                                  width: 0.5,
                                )
                              : null,
                        ),
                        NavBarStyle.material => BoxDecoration(
                          color: active
                              ? cs.secondaryContainer
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(activeItemRadius),
                        ),
                      };

                      return Expanded(
                        child: InkWell(
                          onTap: () {
                            if (branchIndex != null) {
                              navigationShell.goBranch(
                                branchIndex,
                                initialLocation:
                                    branchIndex == navigationShell.currentIndex,
                              );
                            } else {
                              context.push(slot.type.route);
                            }
                          },
                          borderRadius: BorderRadius.circular(activeItemRadius),
                          focusColor: cs.primary.withValues(alpha: 0.2),
                          child: AnimatedContainer(
                            duration: Motion.duration(context, const Duration(milliseconds: 350)),
                            curve: Curves.easeOutCubic,
                            width: double.infinity,
                            decoration: itemDecoration,
                            child: _PillContent(
                              icon: active
                                  ? shellModuleActiveIcon(slot.type)
                                  : shellModuleIcon(slot.type),
                              label: slot.type.label,
                              active: active,
                              cs: cs,
                              heightTier: h,
                              forceHideLabel: hideNavLabels,
                              navBarStyle: navBarStyle,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            if (navSlots.isNotEmpty && showDownloadBtn)
              SizedBox(height: gapBetween),
            if (showDownloadBtn)
              Expanded(
                flex: 1,
                child: _SideBarContainer(
                  width: barWidth,
                  padding: hPad,
                  navBarStyle: navBarStyle,
                  cs: cs,
                  blurBackground: shellPrefs.blurBackground,
                  barOpacity: shellPrefs.barOpacity,
                  child: _TallDownloadPillContent(
                    cs: cs,
                    heightTier: h,
                    hideLabel: hideDownloadLabel,
                    navBarStyle: navBarStyle,
                    navigationShell: navigationShell,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SideBarContainer extends StatelessWidget {
  final double width;
  final double padding;
  final Widget child;
  final NavBarStyle navBarStyle;
  final ColorScheme cs;
  final bool blurBackground;
  final double barOpacity;

  const _SideBarContainer({
    required this.width,
    required this.padding,
    required this.child,
    required this.navBarStyle,
    required this.cs,
    required this.blurBackground,
    required this.barOpacity,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = cs.brightness == Brightness.dark;
    final barRadius =
        (navBarStyle == NavBarStyle.material ||
            navBarStyle == NavBarStyle.minimal)
        ? 28.0
        : GlobalUI.uiRoundness;

    // Background blur config
    final double? blurAmount = !blurBackground
        ? null
        : switch (navBarStyle) {
            NavBarStyle.classic => 14.0,
            NavBarStyle.frosted => 24.0,
            NavBarStyle.minimal => 12.0,
            _ => null,
          };

    // Container background decoration
    final decoration = switch (navBarStyle) {
      NavBarStyle.classic => BoxDecoration(
        color: _withBarOpacity(cs.surface.withValues(alpha: 0.75), barOpacity),
        borderRadius: BorderRadius.circular(barRadius),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.45)),
      ),
      NavBarStyle.minimal => BoxDecoration(
        color: _withBarOpacity(cs.surface.withValues(alpha: 0.95), barOpacity),
        borderRadius: BorderRadius.circular(barRadius),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.2),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            spreadRadius: 0.5,
          ),
        ],
      ),
      NavBarStyle.frosted => BoxDecoration(
        color: _withBarOpacity(
          isDark
              ? Colors.white.withValues(alpha: 0.08)
              : cs.surfaceContainerHigh.withValues(alpha: 0.88),
          barOpacity,
        ),
        borderRadius: BorderRadius.circular(barRadius),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.15)
              : cs.outlineVariant.withValues(alpha: 0.45),
          width: 0.8,
        ),
      ),
      NavBarStyle.material => BoxDecoration(
        color: _withBarOpacity(cs.surfaceContainerLow, barOpacity),
        borderRadius: BorderRadius.circular(barRadius),
      ),
    };

    final content = Container(
      width: width,
      padding: EdgeInsets.all(padding),
      decoration: decoration,
      child: child,
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(barRadius),
      child: blurAmount != null
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blurAmount, sigmaY: blurAmount),
              child: content,
            )
          : content,
    );
  }
}

class _PillContent extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final ColorScheme cs;
  final bool isDownload;
  final HeightTier heightTier;
  final bool forceHideLabel;
  final NavBarStyle navBarStyle;

  const _PillContent({
    required this.icon,
    required this.label,
    required this.active,
    required this.cs,
    required this.heightTier,
    required this.navBarStyle,
    this.isDownload = false,
    this.forceHideLabel = false,
  });

  @override
  Widget build(BuildContext context) {
    final iconSize = heightTier.pick(
      spacious: 26.0,
      normal: 25.0,
      compact: 23.0,
      tight: 21.0,
      cramped: 20.0,
    );
    final labelSize = heightTier.pick(
      spacious: 14.0,
      normal: 14.0,
      compact: 13.0,
      tight: 12.0,
      cramped: 11.0,
    );
    final labelSpacing = heightTier.pick(
      spacious: 2.0,
      normal: 2.0,
      compact: 1.8,
      tight: 1.6,
      cramped: 1.4,
    );
    final labelTopPad = heightTier.pick(
      spacious: 14.0,
      normal: 12.0,
      compact: 10.0,
      tight: 7.0,
      cramped: 5.0,
    );

    final showLabel = !forceHideLabel && (active || isDownload);
    final isDark = cs.brightness == Brightness.dark;

    // Dynamic coloring based on NavBarStyle
    final activeIconColor = switch (navBarStyle) {
      NavBarStyle.material => cs.onSecondaryContainer,
      NavBarStyle.frosted => isDark ? Colors.white : cs.primary,
      NavBarStyle.minimal => cs.primary,
      _ => cs.onPrimary,
    };

    final inactiveIconColor = switch (navBarStyle) {
      NavBarStyle.frosted => isDark ? Colors.white54 : cs.onSurfaceVariant,
      NavBarStyle.minimal => cs.onSurfaceVariant.withValues(alpha: 0.5),
      _ => cs.onSurfaceVariant,
    };

    final activeTextColor = switch (navBarStyle) {
      NavBarStyle.material => cs.onSecondaryContainer,
      NavBarStyle.frosted => isDark ? Colors.white : cs.primary,
      NavBarStyle.minimal => cs.primary,
      _ => cs.onPrimary,
    };

    final resolvedColor = active ? activeIconColor : inactiveIconColor;

    final resolvedTextColor = active ? activeTextColor : inactiveIconColor;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AnimatedScale(
          scale: active ? 1.15 : 1.0,
          duration: Motion.duration(context, const Duration(milliseconds: 300)),
          curve: Curves.easeOutBack,
          child: AnimatedOpacity(
            opacity: active || isDownload ? 1.0 : 0.5,
            duration: Motion.duration(context, const Duration(milliseconds: 250)),
            child: Icon(icon, color: resolvedColor, size: iconSize),
          ),
        ),
        ClipRect(
          child: AnimatedSize(
            duration: Motion.duration(context, const Duration(milliseconds: 300)),
            curve: Curves.easeOutCubic,
            child: showLabel
                ? Padding(
                    padding: EdgeInsets.only(top: labelTopPad),
                    child: RotatedBox(
                      quarterTurns: -1,
                      child: Text(
                        label.toUpperCase(),
                        style: TextStyle(
                          fontSize: labelSize,
                          letterSpacing: labelSpacing,
                          fontWeight: FontWeight.bold,
                          color: resolvedTextColor,
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }
}

class _TallDownloadPillContent extends ConsumerWidget {
  final ColorScheme cs;
  final HeightTier heightTier;
  final bool hideLabel;
  final NavBarStyle navBarStyle;
  final StatefulNavigationShell navigationShell;

  const _TallDownloadPillContent({
    required this.cs,
    required this.heightTier,
    required this.hideLabel,
    required this.navBarStyle,
    required this.navigationShell,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = navigationShell.currentIndex == 3;
    final tasks = ref.watch(downloadTasksProvider).value ?? [];
    final count = tasks
        .where(
          (t) =>
              t.status == DownloadStatus.downloading ||
              t.status == DownloadStatus.pending,
        )
        .length;

    final activeItemRadius = navBarStyle == NavBarStyle.material
        ? 999.0
        : GlobalUI.uiRoundness;
    final isDark = cs.brightness == Brightness.dark;

    final itemDecoration = switch (navBarStyle) {
      NavBarStyle.classic => BoxDecoration(
        color: active ? cs.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(activeItemRadius),
      ),
      NavBarStyle.minimal => const BoxDecoration(color: Colors.transparent),
      NavBarStyle.frosted => BoxDecoration(
        color: active
            ? (isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : cs.primary.withValues(alpha: 0.12))
            : Colors.transparent,
        borderRadius: BorderRadius.circular(activeItemRadius),
        border: active
            ? Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.1)
                    : cs.primary.withValues(alpha: 0.2),
                width: 0.5,
              )
            : null,
      ),
      NavBarStyle.material => BoxDecoration(
        color: active ? cs.secondaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(activeItemRadius),
      ),
    };

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(activeItemRadius),
        focusColor: cs.primary.withValues(alpha: 0.2),
        onTap: () => navigationShell.goBranch(
          3,
          initialLocation: 3 == navigationShell.currentIndex,
        ),
        child: Badge(
          isLabelVisible: count > 0,
          backgroundColor: cs.primary,
          textColor: cs.onPrimary,
          label: AnimatedSwitcher(
            duration: Motion.duration(context, const Duration(milliseconds: 200)),
            child: Text('$count', key: ValueKey(count)),
          ),
          child: AnimatedContainer(
            duration: Motion.duration(context, const Duration(milliseconds: 350)),
            curve: Curves.easeOutCubic,
            width: double.infinity,
            decoration: itemDecoration,
            child: _PillContent(
              icon: Icons.download_outlined,
              label: 'DOWNLOAD',
              active: active,
              isDownload: true,
              cs: cs,
              heightTier: heightTier,
              forceHideLabel: hideLabel,
              navBarStyle: navBarStyle,
            ),
          ),
        ),
      ),
    );
  }
}

class _SideNavAttachment extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;
  const _SideNavAttachment({required this.navigationShell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final navState = ref.watch(navBarProvider);
    if (navState.customBar != null) {
      return SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: navState.customBar!,
          ),
        ),
      );
    }

    final activeWidget = navState.topForBranch(navigationShell.currentIndex);

    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: AnimatedSwitcher(
            duration: Motion.duration(context, const Duration(milliseconds: 250)),
            child: activeWidget ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

/// Reports the size of [child] to [onSizeChanged] whenever it changes.
class _MeasureSize extends SingleChildRenderObjectWidget {
  const _MeasureSize({required this.onSizeChanged, required Widget child})
      : super(child: child);

  final ValueChanged<Size> onSizeChanged;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureSize(onSizeChanged);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderMeasureSize).onSizeChanged = onSizeChanged;
  }
}

class _RenderMeasureSize extends RenderProxyBox {
  _RenderMeasureSize(this._onSizeChanged);
  ValueChanged<Size> _onSizeChanged;
  Size? _lastReportedSize;

  set onSizeChanged(ValueChanged<Size> value) {
    _onSizeChanged = value;
  }

  @override
  void performLayout() {
    super.performLayout();
    if (size != _lastReportedSize) {
      _lastReportedSize = size;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _onSizeChanged(size);
      });
    }
  }
}
