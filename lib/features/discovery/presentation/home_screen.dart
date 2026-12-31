import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/core/localization/l10n_extension.dart';
import 'package:shonenx/core/router/app_navigator.dart';
import 'package:shonenx/core/shell/shell_floating_insets.dart';
import 'package:shonenx/features/discovery/domain/models/home_section.dart';
import 'package:shonenx/features/discovery/presentation/widgets/cards/media_card.dart';
import 'package:shonenx/features/discovery/presentation/widgets/continue/continue_media_row.dart';
import 'package:shonenx/features/discovery/presentation/widgets/rows/horizontal_section.dart';
import 'package:shonenx/features/discovery/presentation/widgets/rows/library_row.dart';
import 'package:shonenx/features/discovery/presentation/widgets/sheets/discovery_mode_sheet.dart';
import 'package:shonenx/features/discovery/providers/discovery_prefs_provider.dart';
import 'package:shonenx/features/discovery/providers/home_feed_provider.dart';
import 'package:shonenx/features/library/providers/cloud_library_provider.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';
import 'package:shonenx/features/tracking/presentation/widgets/tracker_profile_sheet.dart';
import 'package:shonenx/features/tracking/providers/tracker_profile_provider.dart';
import 'package:shonenx/features/tracking/providers/tracker_registry.dart';
import 'package:shonenx/shared/models/unified_media.dart';
import 'package:shonenx/shared/providers/theme_prefs_provider.dart';
import 'package:shonenx/shared/providers/ui_prefs_provider.dart';
import 'package:shonenx/shared/widgets/app_page_insets.dart';
import 'package:shonenx/shared/widgets/app_scaffold.dart';
import 'package:shonenx/shared/widgets/github_star_banner.dart';
import 'package:shonenx/shared/widgets/tracker_avatar.dart';
import 'package:shonenx/source_engine/source_registry.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shonenx/features/discovery/presentation/widgets/sheets/star_repo_sheet.dart';
import 'package:shonenx/features/recommendations/domain/models/recommended_anime.dart';
import 'package:shonenx/features/recommendations/presentation/widgets/quick_status_sheet.dart';
import 'package:shonenx/features/recommendations/providers/recommendations_provider.dart';

class _HeaderButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final String tooltip;
  final bool active;
  final Color? iconColor;

  const _HeaderButton({
    required this.icon,
    required this.onTap,
    this.onLongPress,
    required this.tooltip,
    this.active = false,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: active
                    ? theme.colorScheme.primary.withValues(alpha: 0.5)
                    : theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
              ),
            ),
            child: Icon(
              icon,
              size: 20,
              color: iconColor ??
                  (active
                      ? theme.colorScheme.onPrimaryContainer
                      : theme.colorScheme.onSurface),
            ),
          ),
        ),
      ),
    );
  }
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final activeSections = ref.watch(homeFeedSectionsProvider);
    final topInset = ShellFloatingInsets.of(context).top;

    return AppScaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(singleSourceFeedProvider);
          ref.invalidate(userTasteProfileProvider);
          ref.invalidate(recommendedAnimeFeedProvider);
          for (final section in activeSections) {
            if (section.isDiscovery) {
              ref.invalidate(homeSectionFeedProvider(section));
            } else if (section.isLibraryStatus &&
                section.homeSection?.libraryStatus != null &&
                section.homeSection?.targetTracker != TrackerType.local) {
              ref
                  .read(
                    cloudLibraryProvider((
                      status: section.homeSection!.libraryStatus!,
                      trackerType: section.homeSection!.targetTracker,
                      mediaType: section.mediaType,
                    )).notifier,
                  )
                  .refresh();
            }
          }
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            if (topInset > 0)
              SliverToBoxAdapter(child: SizedBox(height: topInset)),

            // Star prompt banner (shown once, dismissed after any action)
            const GithubStarBanner.sliver(),

            // Top Header Bar (hidden when the floating shell top bar already shows profile & actions)
            if (topInset <= 0)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  child: _buildHeader(context, ref, theme),
                ),
              ),

            if (activeSections.isEmpty)
              SliverToBoxAdapter(
                child: Consumer(
                  builder: (context, emptyRef, _) {
                    final prefs = emptyRef.watch(discoveryPrefsProvider);
                    if (prefs.mode != MetadataMode.source) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: Text(
                            context.l10n.noActiveSectionsOrSources,
                          ),
                        ),
                      );
                    }

                    final animeSources = emptyRef.watch(
                      availableAnimeSourcesProvider,
                    );
                    final mangaSources = emptyRef.watch(
                      availableMangaSourcesProvider,
                    );
                    if (animeSources.isLoading || mangaSources.isLoading) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 48),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircularProgressIndicator(strokeWidth: 2),
                            const SizedBox(height: 12),
                            Text(context.l10n.loadingSources),
                          ],
                        ),
                      );
                    }

                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 48,
                        horizontal: 24,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            prefs.activeSources.isEmpty
                                ? context.l10n.noDiscoverySourcesSelected
                                : context.l10n.noSourcesAvailableYet,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          FilledButton.tonal(
                            onPressed: () => showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              useSafeArea: true,
                              useRootNavigator: true,
                              builder: (_) => const DiscoveryModeSheet(),
                            ),
                            child: Text(context.l10n.selectSources),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final section = activeSections[index];
                    return Padding(
                      key: ValueKey('sec_pad_${section.id}'),
                      padding: EdgeInsets.only(
                        bottom: AppPageInsets.gapOf(context),
                      ),
                      child: HomeFeedSectionRow(
                        key: ValueKey('sec_row_${section.id}'),
                        section: section,
                      ),
                    );
                  },
                  childCount: activeSections.length,
                  findChildIndexCallback: (Key key) {
                    if (key is ValueKey<String>) {
                      final id = key.value.replaceFirst('sec_pad_', '');
                      final idx = activeSections.indexWhere((s) => s.id == id);
                      return idx >= 0 ? idx : null;
                    }
                    return null;
                  },
                ),
              ),

            SliverToBoxAdapter(
              child: SizedBox(height: AppPageInsets.gapOf(context)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, WidgetRef ref, ThemeData theme) {
    final profiles = ref.watch(trackerProfileProvider);
    final primaryTrackerType = ref.watch(
      primaryTrackerProvider.select((s) => s.type),
    );
    final uiRoundness = ref.watch(
      themePrefsProvider.select((s) => s.uiRoundness),
    );

    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              useRootNavigator: true,
              useSafeArea: true,
              builder: (_) =>
                  TrackerProfileSheet(trackerType: primaryTrackerType),
            ),
            behavior: HitTestBehavior.opaque,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(uiRoundness),
                    color: theme.colorScheme.primaryContainer,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(GlobalUI.uiRoundness),
                    child: TrackerAvatarWidget(
                      imageUrl: profiles[primaryTrackerType]?.avatarUrl,
                      size: 48,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        context.l10n.welcomeBack,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        profiles[primaryTrackerType]?.username ?? 'Guest',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _HeaderButton(
              tooltip: context.l10n.starOnGitHub,
              icon: Icons.star_rounded,
              iconColor: Colors.amber.shade400,
              onTap: () => StarRepoSheet.show(context),
              onLongPress: () async {
                final url = Uri.parse('https://github.com/Zcross091/KuroX');
                if (await canLaunchUrl(url)) {
                  await launchUrl(url, mode: LaunchMode.externalApplication);
                }
              },
            ),
            const SizedBox(width: 8),
            Consumer(
              builder: (context, modeRef, _) {
                final mode = modeRef.watch(
                  discoveryPrefsProvider.select((p) => p.mode),
                );
                final isTracker = mode == MetadataMode.tracker;

                return _HeaderButton(
                  tooltip: context.l10n.discoveryMode,
                  onTap: () => showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    useRootNavigator: true,
                    builder: (_) => const DiscoveryModeSheet(),
                  ),
                  icon: isTracker
                      ? Icons.cloud_outlined
                      : Icons.extension_outlined,
                  active: isTracker,
                );
              },
            ),
            const SizedBox(width: 8),
            _HeaderButton(
              tooltip: context.l10n.airingCalendar,
              onTap: () => context.pushCalendar(),
              icon: Icons.calendar_month_outlined,
            ),
            const SizedBox(width: 8),
            _HeaderButton(
              tooltip: context.l10n.settings,
              onTap: () => context.pushSettings(),
              icon: Icons.settings_outlined,
            ),
          ],
        ),
      ],
    );
  }

}

class HomeFeedSectionRow extends ConsumerStatefulWidget {
  final HomeFeedSection section;

  const HomeFeedSectionRow({super.key, required this.section});

  @override
  ConsumerState<HomeFeedSectionRow> createState() => _HomeFeedSectionRowState();
}

class _HomeFeedSectionRowState extends ConsumerState<HomeFeedSectionRow>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final section = widget.section;

    switch (section.type) {
      case HomeSectionType.continueMedia:
        return ContinueMediaRow(title: section.title, type: section.mediaType);

      case HomeSectionType.libraryStatus:
        final hs = section.homeSection;
        if (hs == null || hs.libraryStatus == null) {
          return const SizedBox.shrink();
        }
        final activeTracker = hs.targetTracker != null
            ? ref
                  .watch(availableTrackersProvider)
                  .firstWhere((t) => t.type == hs.targetTracker!)
            : ref.watch(primaryTrackerProvider);

        return LibraryRow(
          title: section.title,
          status: hs.libraryStatus!,
          targetTracker: activeTracker.type,
          targetMediaType: section.mediaType,
        );

      case HomeSectionType.recommendation:
        final style = ref.watch(uiPrefsProvider.select((p) => p.cardStyle));
        final isWide = ref.watch(
          uiPrefsProvider.select((p) => p.isMediaCardWide(style.name)),
        );
        final recData = ref.watch(
          recommendedAnimeFeedProvider(section.mediaType),
        );

        return recData.when(
          data: (items) {
            if (items.isEmpty) {
              return Container(
                margin: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .surfaceContainerHighest
                      .withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Theme.of(context)
                        .colorScheme
                        .outlineVariant
                        .withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: Theme.of(context).colorScheme.primary,
                      size: 26,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.personalizeRecommendations,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            context.l10n.personalizeRecommendationsHint,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }

            return HorizontalSection<RecommendedAnime>(
              title: section.title,
              height: style.getLayout(isWideMode: isWide).height,
              data: recData,
              itemBuilder: (context, rec) {
                final item = rec.media;
                return MediaCard(
                  tag: 'rec-${section.id}-${item.id}',
                  format: item.format,
                  score: item.score,
                  status: item.status,
                  genres: item.genres,
                  year: item.season,
                  subtitle: rec.reason,
                  title: item.title.availableTitle,
                  imageUrl: item.cover ?? '',
                  style: style,
                  onTap: () => context.pushDetails(
                    mediaType: item.type,
                    media: item,
                    tag: 'rec-${section.id}-${item.id}',
                  ),
                  onLongPress: () => QuickStatusSheet.show(context, item),
                );
              },
            );
          },
          loading: () => HorizontalSection<UnifiedMedia>(
            title: section.title,
            height: style.getLayout(isWideMode: isWide).height,
            data: const AsyncValue.loading(),
            itemBuilder: (_, __) => const SizedBox.shrink(),
          ),
          error: (_, __) => const SizedBox.shrink(),
        );

      case HomeSectionType.discovery:
        final style = ref.watch(uiPrefsProvider.select((p) => p.cardStyle));
        final isWide = ref.watch(
          uiPrefsProvider.select((p) => p.isMediaCardWide(style.name)),
        );
        final feedData = ref.watch(homeSectionFeedProvider(section));

        return HorizontalSection<UnifiedMedia>(
          title: section.title,
          height: style.getLayout(isWideMode: isWide).height,
          onMoreTap: () => context.pushDiscover(
            category: section.title,
            type: section.mediaType,
            source: section.sourceInfo?.id,
          ),
          data: feedData,
          skeletonItemBuilder: (context, index) {
            return MediaCard(
              tag: 'skeleton-${section.id}-$index',
              title: 'Placeholder Media Title Name',
              imageUrl: '',
              style: style,
              format: 'TV',
              score: 8.5,
              year: '2026',
              onTap: () {},
            );
          },
          itemBuilder: (context, item) {
            return MediaCard(
              tag: '${section.id}-${item.id}',
              format: item.format,
              score: item.score,
              status: item.status,
              genres: item.genres,
              year: item.season,
              title: item.title.availableTitle,
              imageUrl: item.cover ?? '',
              style: style,
              onTap: () => context.pushDetails(
                mediaType: item.type,
                media: item,
                tag: '${section.id}-${item.id}',
              ),
              onLongPress: () => QuickStatusSheet.show(context, item),
            );
          },
        );
    }
  }
}
