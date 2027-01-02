import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:shonenx/core/localization/l10n_extension.dart';
import 'package:shonenx/core/router/app_navigator.dart';
import 'package:shonenx/core/utils/responsive.dart';
import 'package:shonenx/features/discovery/domain/media_args.dart';
import 'package:shonenx/features/discovery/presentation/widgets/episodes_panel/episode_tiles.dart';
import 'package:shonenx/features/discovery/presentation/widgets/sheets/batch_download/batch_download_sheet.dart';
import 'package:shonenx/features/discovery/providers/episodes_provider.dart';
import 'package:shonenx/features/discovery/providers/matched_media_provider.dart';
import 'package:shonenx/features/reader/providers/preferred_scanlator_provider.dart';
import 'package:shonenx/shared/models/unified_episode.dart';
import 'package:shonenx/shared/models/unified_media.dart';
import 'package:shonenx/shared/providers/ui_prefs_provider.dart';
import 'package:shonenx/shared/utils/season_resolver.dart';
import 'package:shonenx/shared/widgets/app_bottom_sheet.dart';
import 'package:shonenx/shared/widgets/source_selector_list.dart';
import 'package:shonenx/shared/widgets/staggered_fade_in.dart';
import 'package:shonenx/source_engine/utils/media_type_extensions.dart';
import 'package:shonenx/core/network/cf_client.dart';
import 'package:shonenx/features/discovery/providers/media_preference_provider.dart';
import 'package:shonenx/source_engine/models/source_info.dart';
import 'package:shonenx/source_engine/source_registry.dart';

import 'package:shonenx/features/history/providers/read_history_provider.dart';
import 'package:shonenx/features/history/providers/watch_history_provider.dart';
import 'package:shonenx/features/tracking/providers/media_tracking_provider.dart';
import 'package:shonenx/features/tracking/providers/tracker_registry.dart';
import 'package:shonenx/features/episode_metadata/providers/episode_metadata_providers.dart';
import 'package:shonenx/features/tv_mode/presentation/widgets/tv_episode_list_panel.dart';
import 'package:shonenx/features/discovery/domain/models/episode_playback_progress.dart';

export 'episode_tiles.dart';

class _Chunk {
  final String label;
  final double? min;
  final double? max;
  _Chunk(this.label, this.min, this.max);
}

class EpisodeListPanel extends ConsumerStatefulWidget {
  final UnifiedMedia media;

  final double? currentEpisodeNumber;
  final double watchedProgress;

  final bool useScrollController;
  final bool isTv;

  final void Function(UnifiedEpisode episode, SourceInfo sourceInfo)
  onEpisodeTap;

  final List<Widget> Function(
    BuildContext context,
    UnifiedEpisode episode,
    bool isCurrent,
    bool isWatched,
  )?
  episodeActionsBuilder;

  final EpisodeImageFadeDirection imageFadeDirection;
  final List<double>? imageFadeStops;
  final double imageOpacity;
  final double imageBlurSigma;

  const EpisodeListPanel({
    super.key,
    required this.media,
    required this.onEpisodeTap,
    this.currentEpisodeNumber,
    this.watchedProgress = 0,
    this.episodeActionsBuilder,
    this.imageFadeDirection = EpisodeImageFadeDirection.left,
    this.useScrollController = true,
    this.isTv = false,
    this.imageFadeStops,
    this.imageOpacity = 0.3,
    this.imageBlurSigma = 0,
  });

  @override
  ConsumerState<EpisodeListPanel> createState() => _EpisodeListPanelState();
}

class _EpisodeListPanelState extends ConsumerState<EpisodeListPanel> {
  bool _descending = false;
  int _chunkIndex = 0;
  int? _selectedSeason;
  bool _hasInitializedSeason = false;
  final ScrollController _scrollController = ScrollController();
  bool _hasAutoScrolled = false;
  bool _isRetrying = false;
  int? _lastAutoChunkEpisode;
  bool _hasInitializedSort = false;

  @override
  void didUpdateWidget(covariant EpisodeListPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentEpisodeNumber != widget.currentEpisodeNumber ||
        oldWidget.media.id != widget.media.id) {
      _hasAutoScrolled = false;
      _lastAutoChunkEpisode = null;
      _hasInitializedSort = false;
    }
    if (oldWidget.media.id != widget.media.id) {
      _hasInitializedSeason = false;
      _selectedSeason = null;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _triggerRetry(MediaArgs matchArgs) {
    if (_isRetrying) return;
    setState(() {
      _isRetrying = true;
    });
    ref.invalidate(matchedMediaProvider);
    ref.invalidate(episodesListProvider);
    ref.invalidate(sourceEpisodesProvider);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _isRetrying = false;
        });
      }
    });
  }

  void _showSourceSelector(BuildContext context, MediaArgs matchArgs) {
    final availableSources =
        ref.read(widget.media.type.availableSourcesProvider).value ?? [];
    final currentPref = ref.read(mediaPreferenceProvider(matchArgs)).value;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return AppBottomSheet(
          title: context.l10n.selectSourceOrExtension,
          child: SourceSelectorList(
            availableSources: availableSources,
            currentSource: currentPref?.sourceInfo,
            mediaType: widget.media.type,
            onSourceSelected: (ctx, source) {
              ref
                  .read(mediaPreferenceProvider(matchArgs).notifier)
                  .updateSource(source);
              ref.invalidate(matchedMediaProvider(matchArgs));
              ref.invalidate(episodesListProvider(matchArgs));
              if (widget.media.sourceId != null) {
                ref.invalidate(
                  sourceEpisodesProvider((
                    providerId: widget.media.id,
                    sourceId: widget.media.sourceId!,
                    type: widget.media.type,
                  )),
                );
              }
              Navigator.pop(sheetContext);
            },
            onSettingsClosed: () {
              ref.invalidate(matchedMediaProvider(matchArgs));
              ref.invalidate(episodesListProvider(matchArgs));
              if (widget.media.sourceId != null) {
                ref.invalidate(
                  sourceEpisodesProvider((
                    providerId: widget.media.id,
                    sourceId: widget.media.sourceId!,
                    type: widget.media.type,
                  )),
                );
              }
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewMode = ref.watch(
      uiPrefsProvider.select((s) => s.episodeViewMode),
    );
    final matchArgs = MediaArgs.fromMedia(widget.media);
    final episodesAsync = ref.watch(episodesListProvider(matchArgs));
    final isBusy =
        _isRetrying || episodesAsync.isRefreshing || episodesAsync.isLoading;

    final primaryTracker = ref.watch(primaryTrackerProvider);
    final trackingState = ref.watch(
      mediaTrackingProvider(TrackingQuery(primaryTracker.type, widget.media)),
    );
    final trackedProgress = trackingState.value?.progress.toDouble() ?? 0;

    final watchHistoryEntries =
        ref.watch(historyEpisodesProvider((
            id: widget.media.id,
            providerId: widget.media.providerId,
            idMal: widget.media.idMal,
          ))).value ?? [];
    final readHistoryEntries =
        ref.watch(historyChaptersProvider(widget.media.id)).value ?? [];

    final historyWatchedSet = widget.media.type == MediaType.ANIME
        ? watchHistoryEntries.map((e) => e.episodeNumber).toSet()
        : readHistoryEntries.map((e) => e.chapterNumber).toSet();

    final maxHistoryEp = historyWatchedSet.fold<double>(
      0.0,
      (max, epNum) => epNum > max ? epNum : max,
    );

    final effectiveWatchedProgress = widget.watchedProgress > 0
        ? widget.watchedProgress
        : (trackedProgress > 0 ? trackedProgress : maxHistoryEp);

    final Map<double, EpisodePlaybackProgress> progressMap = {};
    if (widget.media.type == MediaType.ANIME) {
      for (final entry in watchHistoryEntries) {
        final isMarkedWatched = historyWatchedSet.contains(entry.episodeNumber) ||
            effectiveWatchedProgress >= entry.episodeNumber;
        progressMap[entry.episodeNumber] =
            EpisodePlaybackProgress.fromWatchEntry(
          entry,
          isMarkedWatched: isMarkedWatched,
        );
      }
    } else {
      for (final entry in readHistoryEntries) {
        final isMarkedRead = historyWatchedSet.contains(entry.chapterNumber) ||
            effectiveWatchedProgress >= entry.chapterNumber;
        progressMap[entry.chapterNumber] =
            EpisodePlaybackProgress.fromReadEntry(
          entry,
          isMarkedRead: isMarkedRead,
        );
      }
    }

    return episodesAsync.when(
      loading: () {
        final progressMsg = ref.watch(episodeMetadataProgressProvider).value;
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                if (progressMsg != null && progressMsg.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    progressMsg,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
      error: (e, _) {
        final errText = e.toString().toLowerCase();
        final isCfError = errText.contains('cloudflare') ||
            errText.contains('403') ||
            errText.contains('503') ||
            errText.contains('turnstile') ||
            errText.contains('challenge');

        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isCfError ? Icons.security_rounded : Icons.error_outline_rounded,
                  size: 48,
                  color: isCfError
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.error,
                ),
                const SizedBox(height: 16),
                Text(
                  isCfError
                      ? context.l10n.cloudflareProtectionDetected
                      : context.l10n.failedToFetchEpisodes(e.toString()),
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 16),
                if (isCfError) ...[
                  FilledButton.icon(
                    onPressed: isBusy
                        ? null
                        : () async {
                            final currentPref = ref
                                .read(mediaPreferenceProvider(matchArgs))
                                .value;
                            final currentSource = currentPref?.sourceInfo;
                            final allSources = ref
                                    .read(allAvailableSourcesProvider)
                                    .value ??
                                [];
                            final matchedSource = allSources
                                .where((s) => s.id == currentSource?.id)
                                .firstOrNull;
                            final url = currentSource?.baseUrl ??
                                matchedSource?.baseUrl;

                            if (url != null && url.isNotEmpty) {
                              final solved = await CFClient.solveForUrl(
                                context,
                                url,
                                title: context.l10n.sourceVerificationTitle(
                                  currentSource?.name ??
                                      context.l10n.sourceGeneric,
                                ),
                              );
                              if (solved && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      context.l10n
                                          .verificationCompletedRetrying(
                                            currentSource?.name ??
                                                context.l10n.sourceGeneric,
                                          ),
                                    ),
                                  ),
                                );
                                _triggerRetry(matchArgs);
                              }
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    context.l10n.noBaseUrlToSolveCloudflare,
                                  ),
                                ),
                              );
                            }
                          },
                    icon: const Icon(Icons.verified_user_rounded),
                    label: Text(context.l10n.solveCloudflareVerification),
                  ),
                  const SizedBox(height: 8),
                ],
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      onPressed: isBusy ? null : () => _triggerRetry(matchArgs),
                      icon: isBusy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded),
                      label: Text(
                        isBusy ? context.l10n.fetching : context.l10n.retrySearch,
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _showSourceSelector(context, matchArgs),
                      icon: const Icon(Icons.swap_horiz_rounded),
                      label: Text(context.l10n.switchSourceOrExtension),
                    ),
                    TextButton.icon(
                      onPressed: () => context.pushSettingsExtensions(),
                      icon: const Icon(Icons.extension_rounded),
                      label: Text(context.l10n.browseExtensions),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
      data: (state) {
        if (state.episodes.isEmpty) {
          final hasBaseUrl = state.source.baseUrl != null &&
              state.source.baseUrl!.isNotEmpty;
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.folder_open_rounded,
                    size: 48,
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    widget.media.type == MediaType.MANGA
                        ? context.l10n.noChaptersFound
                        : context.l10n.noEpisodesFound,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.l10n.providerIndexingHint,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  if (hasBaseUrl) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.security_rounded, size: 18),
                      label: Text(context.l10n.solveCloudflareVerifySource),
                      onPressed: () async {
                        final solved = await CFClient.solveForUrl(
                          context,
                          state.source.baseUrl!,
                          title: context.l10n.sourceVerificationTitle(
                            state.source.name,
                          ),
                        );
                        if (solved && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                context.l10n.verificationCompletedRetrying(
                                  state.source.name,
                                ),
                              ),
                            ),
                          );
                          _triggerRetry(matchArgs);
                        }
                      },
                    ),
                  ],
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        onPressed: isBusy ? null : () => _triggerRetry(matchArgs),
                        icon: isBusy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.refresh_rounded),
                        label: Text(
                          isBusy
                              ? context.l10n.fetching
                              : context.l10n.retryFetching,
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _showSourceSelector(context, matchArgs),
                        icon: const Icon(Icons.swap_horiz_rounded),
                        label: Text(context.l10n.switchSourceOrExtension),
                      ),
                      TextButton.icon(
                        onPressed: () => context.pushSettingsExtensions(),
                        icon: const Icon(Icons.extension_rounded),
                        label: Text(context.l10n.browseExtensions),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }

        // 1. Extract and Sort Unique Seasons
        final uniqueSeasons = state.episodes
            .map((e) => e.season)
            .toSet()
            .toList();
        uniqueSeasons.sort((a, b) {
          if (a == null && b == null) return 0;
          if (a == null) return 1; // Put nulls (specials/extras) at the end
          if (b == null) return -1;
          return a.compareTo(b);
        });

        if (!_hasInitializedSeason && uniqueSeasons.isNotEmpty) {
          _hasInitializedSeason = true;
          final inferred = inferSeasonFromTitles([
            widget.media.title.english,
            widget.media.title.romaji,
            widget.media.title.native,
          ]);
          _selectedSeason =
              inferred != null && uniqueSeasons.contains(inferred)
                  ? inferred
                  : uniqueSeasons.firstOrNull;
        }

        // 2. Resolve Active Season (Fallback to the first available season if not set)
        int? activeSeason = _selectedSeason;
        if (!uniqueSeasons.contains(activeSeason)) {
          activeSeason = uniqueSeasons.firstOrNull;
        }

        // 3. Filter episodes strictly by the active season
        final seasonEpisodes = state.episodes
            .where((e) => e.season == activeSeason)
            .toList();

        // 4. Generate Chunks for the current season
        final uniqueNums = seasonEpisodes.map((e) => e.number).toSet().toList()
          ..sort();

        if (!_hasInitializedSort && uniqueNums.isNotEmpty) {
          _hasInitializedSort = true;
          final maxEpNum = uniqueNums.last;
          final currentProgress =
              widget.currentEpisodeNumber ?? widget.watchedProgress;
          if (maxEpNum > 0 && currentProgress >= maxEpNum * 0.5) {
            _descending = true;
          }
        }

        final chunks = <_Chunk>[_Chunk('All', null, null)];

        if (uniqueNums.length > 100) {
          String fmt(num n) => n % 1 == 0 ? n.toInt().toString() : n.toString();
          final rawChunks = <_Chunk>[];
          for (int i = 0; i < uniqueNums.length; i += 100) {
            final min = uniqueNums[i];
            final max = uniqueNums[(i + 99).clamp(0, uniqueNums.length - 1)];
            rawChunks.add(_Chunk('${fmt(min)} – ${fmt(max)}', min, max));
          }
          if (_descending) {
            chunks.addAll(rawChunks.reversed);
          } else {
            chunks.addAll(rawChunks);
          }
        }

        if (chunks.length > 1 &&
            widget.currentEpisodeNumber != null &&
            _lastAutoChunkEpisode != widget.currentEpisodeNumber?.toInt()) {
          _lastAutoChunkEpisode = widget.currentEpisodeNumber?.toInt();
          final target = widget.currentEpisodeNumber!;
          final autoIdx = chunks.indexWhere(
            (c) =>
                c.min != null &&
                c.max != null &&
                target >= c.min! &&
                target <= c.max!,
          );
          if (autoIdx > 0) {
            _chunkIndex = autoIdx;
          }
        }

        final safeIdx = _chunkIndex < chunks.length ? _chunkIndex : 0;
        final activeChunk = chunks[safeIdx];
        final prefScanlator = ref.read(
          preferredScanlatorProvider(widget.media.id),
        );

        // 5. Single-pass Deduplication & Chunk Filtering
        final dedupedMap = <double, UnifiedEpisode>{};

        for (final ep in seasonEpisodes) {
          if (activeChunk.min != null &&
              (ep.number < activeChunk.min! || ep.number > activeChunk.max!)) {
            continue;
          }
          if (!dedupedMap.containsKey(ep.number) ||
              ep.scanlator == prefScanlator) {
            dedupedMap[ep.number] = ep;
          }
        }

        final finalEpisodes = dedupedMap.values.toList()
          ..sort(
            (a, b) => _descending
                ? b.number.compareTo(a.number)
                : a.number.compareTo(b.number),
          );

        int staggerIndex = 2;
        final cs = Theme.of(context).colorScheme;

        // Helper for building minimalist dropdown capsules
        Widget buildFilterCapsule<T>({
          required T current,
          required List<T> items,
          required String Function(T) labelBuilder,
          required void Function(T) onSelected,
          required IconData icon,
        }) {
          return Theme(
            data: Theme.of(context).copyWith(
              hoverColor: Colors.transparent,
              highlightColor: Colors.transparent,
              splashColor: Colors.transparent,
            ),
            child: PopupMenuButton<T>(
              initialValue: current,
              onSelected: onSelected,
              tooltip: '',
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              color: cs.surfaceContainerHigh,
              position: PopupMenuPosition.under,
              itemBuilder: (context) {
                return items.map((item) {
                  final isSelected = item == current;
                  return PopupMenuItem<T>(
                    value: item,
                    child: Row(
                      children: [
                        Text(
                          labelBuilder(item),
                          style: TextStyle(
                            color: isSelected ? cs.primary : cs.onSurface,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            fontSize: 14,
                          ),
                        ),
                        if (isSelected) ...[
                          const Spacer(),
                          Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: cs.primary,
                          ),
                        ],
                      ],
                    ),
                  );
                }).toList();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 15, color: cs.primary),
                    const SizedBox(width: 6),
                    Text(
                      labelBuilder(current),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.expand_more_rounded,
                      size: 16,
                      color: cs.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StaggeredFadeIn(
              index: staggerIndex++,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(016, 5, 16, 5),
                child: Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (uniqueSeasons.length > 1) ...[
                              buildFilterCapsule<int?>(
                                current: activeSeason,
                                items: uniqueSeasons,
                                labelBuilder: (s) =>
                                    s == null ? 'Specials' : 'S$s',
                                icon: Icons.layers_rounded,
                                onSelected: (s) => setState(() {
                                  _selectedSeason = s;
                                  _chunkIndex = 0;
                                }),
                              ),
                              const SizedBox(width: 8),
                            ],
                            if (chunks.length > 1) ...[
                              buildFilterCapsule<int>(
                                current: safeIdx,
                                items: List.generate(chunks.length, (i) => i),
                                labelBuilder: (i) => chunks[i].label,
                                icon: Icons.tag_rounded,
                                onSelected: (i) =>
                                    setState(() => _chunkIndex = i),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Text(
                              '${finalEpisodes.length} ${widget.media.type == MediaType.MANGA ? 'ch' : 'ep'}',
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!widget.isTv) ...[
                          if (widget.media.type == MediaType.ANIME &&
                              finalEpisodes.isNotEmpty)
                            IconButton(
                              onPressed: () => BatchDownloadSheet.show(
                                context,
                                finalEpisodes,
                                widget.watchedProgress,
                                state.source,
                                widget.media,
                              ),
                              icon: const Icon(
                                Icons.download_for_offline_outlined,
                              ),
                              iconSize: 20,
                              color: cs.primary,
                              tooltip: context.l10n.batchDownload,
                            ),
                          _ViewModeToggle(
                            current: viewMode,
                            onChanged: (m) => ref
                                .read(uiPrefsProvider.notifier)
                                .updateEpisodeViewMode(m),
                          ),
                        ],
                        IconButton(
                          onPressed: () {
                            setState(() {
                              _descending = !_descending;
                              _chunkIndex = 0;
                            });
                          },
                          icon: Icon(
                            _descending
                                ? Icons.arrow_downward
                                : Icons.arrow_upward,
                          ),
                          iconSize: 18,
                          tooltip: _descending
                              ? context.l10n.sortedNewestFirst
                              : context.l10n.sortedOldestFirst,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            StaggeredFadeIn(
              index: staggerIndex++,
              child: Divider(height: 1, color: cs.surfaceContainerHighest),
            ),

            Expanded(
              child: StaggeredFadeIn(
                index: staggerIndex++,
                child: _buildEpisodeView(
                  context,
                  episodes: finalEpisodes,
                  source: state.source,
                  viewMode: viewMode,
                  effectiveWatchedProgress: effectiveWatchedProgress,
                  historyWatchedSet: historyWatchedSet,
                  progressMap: progressMap,
                  currentIndex: finalEpisodes.indexWhere(
                    (ep) => ep.number == widget.currentEpisodeNumber,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildEpisodeView(
    BuildContext context, {
    required List<UnifiedEpisode> episodes,
    required SourceInfo source,
    required EpisodeViewMode viewMode,
    required double effectiveWatchedProgress,
    required Set<double> historyWatchedSet,
    required Map<double, EpisodePlaybackProgress> progressMap,
    int currentIndex = -1,
  }) {
    if (widget.isTv) {
      return TvEpisodeListPanel(
        episodes: episodes,
        media: widget.media,
        source: source,
        effectiveWatchedProgress: effectiveWatchedProgress,
        historyWatchedSet: historyWatchedSet,
        progressMap: progressMap,
        currentEpisodeNumber: widget.currentEpisodeNumber,
        onEpisodeTap: widget.onEpisodeTap,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final panelWidth = constraints.maxWidth;

        final WidthTier panelTier;
        if (panelWidth >= 1600) {
          panelTier = WidthTier.ultraLarge;
        } else if (panelWidth >= 1200) {
          panelTier = WidthTier.large;
        } else if (panelWidth >= 640) {
          panelTier = WidthTier.expanded;
        } else if (panelWidth >= 500) {
          panelTier = WidthTier.medium;
        } else {
          panelTier = WidthTier.compact;
        }

        if (currentIndex >= 0 && !_hasAutoScrolled) {
          _hasAutoScrolled = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            final activeScrollController = widget.useScrollController
                ? _scrollController
                : (PrimaryScrollController.maybeOf(context) ??
                      _scrollController);

            if (!activeScrollController.hasClients) return;
            final position = activeScrollController.positions.lastOrNull;
            if (position == null) return;
            final maxExt = position.maxScrollExtent;
            if (maxExt <= 0) return;

            double offset;
            switch (viewMode) {
              case EpisodeViewMode.classic:
                offset = currentIndex * 72.0;
              case EpisodeViewMode.compact:
                offset = currentIndex * 52.0;
              case EpisodeViewMode.cover:
                offset = currentIndex * 140.0;
              case EpisodeViewMode.grid:
                final cols = panelTier.pick(
                  compact: 2,
                  medium: 3,
                  expanded: 4,
                  large: 5,
                  ultraLarge: 6,
                );
                final pad = panelTier.pickOrFold(
                  compact: 8.0,
                  medium: 12.0,
                  large: 16.0,
                );
                final spacing = panelTier.pickOrFold(
                  compact: 8.0,
                  medium: 10.0,
                  large: 14.0,
                );
                final cellW =
                    (panelWidth - pad * 2 - spacing * (cols - 1)) / cols;
                final cellH = cellW * (10 / 16);
                final row = currentIndex ~/ cols;
                offset = pad + row * (cellH + spacing);
              case EpisodeViewMode.box:
                final boxSize = panelTier.pickOrFold(
                  compact: 46.0,
                  medium: 50.0,
                  large: 58.0,
                );
                final boxPad = panelTier.pickOrFold(
                  compact: 8.0,
                  medium: 12.0,
                  large: 16.0,
                );
                final boxSpacing = panelTier.pickOrFold(
                  compact: 6.0,
                  medium: 8.0,
                  large: 10.0,
                );
                final cols = (panelWidth / boxSize).floor().clamp(1, 50);
                final row = currentIndex ~/ cols;
                offset = boxPad + row * (boxSize + boxSpacing);
            }

            final targetOffset = offset.clamp(0.0, maxExt);
            final delta = (targetOffset - position.pixels).abs();

            if (delta > 200) {
              final preOffset = (targetOffset - 60.0).clamp(0.0, maxExt);
              position.jumpTo(preOffset);
              position.animateTo(
                targetOffset,
                duration: const Duration(milliseconds: 150),
                curve: Curves.easeOut,
              );
            } else if (delta > 0) {
              position.animateTo(
                targetOffset,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
              );
            }
          });
        }

        final fallbackThumbnailUrl = widget.media.banner ?? widget.media.cover;

        switch (viewMode) {
          case EpisodeViewMode.classic:
            return ListView.builder(
              controller: widget.useScrollController ? _scrollController : null,
              itemCount: episodes.length,
              itemBuilder: (context, i) {
                final ep = episodes[i];
                final isCurrent = widget.currentEpisodeNumber == ep.number;
                final isWatched =
                    effectiveWatchedProgress >= ep.number ||
                    historyWatchedSet.contains(ep.number);

                return EpisodeClassicTile(
                  episode: ep,
                  mediaType: widget.media.type,
                  isCurrent: isCurrent,
                  isWatched: isWatched,
                  progress: progressMap[ep.number],
                  imageFadeDirection: widget.imageFadeDirection,
                  imageFadeStops: widget.imageFadeStops,
                  imageOpacity: widget.imageOpacity,
                  imageBlurSigma: widget.imageBlurSigma,
                  isFiller: ep.isFiller,
                  fallbackThumbnailUrl: fallbackThumbnailUrl,
                  actions:
                      widget.episodeActionsBuilder?.call(
                        context,
                        ep,
                        isCurrent,
                        isWatched,
                      ) ??
                      const [],
                  onTap: () => widget.onEpisodeTap(ep, source),
                );
              },
            );

          case EpisodeViewMode.compact:
            return ListView.builder(
              controller: widget.useScrollController ? _scrollController : null,
              itemCount: episodes.length,
              itemBuilder: (context, i) {
                final ep = episodes[i];
                final isCurrent = widget.currentEpisodeNumber == ep.number;
                final isWatched =
                    effectiveWatchedProgress >= ep.number ||
                    historyWatchedSet.contains(ep.number);

                return EpisodeCompactTile(
                  episode: ep,
                  mediaType: widget.media.type,
                  isCurrent: isCurrent,
                  isWatched: isWatched,
                  progress: progressMap[ep.number],
                  isFiller: ep.isFiller,
                  fallbackThumbnailUrl: fallbackThumbnailUrl,
                  actions:
                      widget.episodeActionsBuilder?.call(
                        context,
                        ep,
                        isCurrent,
                        isWatched,
                      ) ??
                      const [],
                  onTap: () => widget.onEpisodeTap(ep, source),
                );
              },
            );

          case EpisodeViewMode.cover:
            final coverColumns = panelTier.pick(
              compact: 2,
              medium: 3,
              expanded: 4,
              large: 5,
              ultraLarge: 6,
            );
            final coverPad = panelTier.pickOrFold(
              compact: 8.0,
              medium: 12.0,
              large: 16.0,
            );
            final coverSpacing = panelTier.pickOrFold(
              compact: 8.0,
              medium: 10.0,
              large: 14.0,
            );

            return GridView.builder(
              controller: widget.useScrollController ? _scrollController : null,
              padding: EdgeInsets.all(coverPad),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: coverColumns,
                crossAxisSpacing: coverSpacing,
                mainAxisSpacing: coverSpacing,
                childAspectRatio: 16 / 10,
              ),
              itemCount: episodes.length,
              itemBuilder: (context, i) {
                final ep = episodes[i];
                final isCurrent = widget.currentEpisodeNumber == ep.number;
                final isWatched =
                    effectiveWatchedProgress >= ep.number ||
                    historyWatchedSet.contains(ep.number);

                return EpisodeCoverTile(
                  episode: ep,
                  mediaType: widget.media.type,
                  isCurrent: isCurrent,
                  isWatched: isWatched,
                  progress: progressMap[ep.number],
                  isFiller: ep.isFiller,
                  fallbackThumbnailUrl: fallbackThumbnailUrl,
                  actions:
                      widget.episodeActionsBuilder?.call(
                        context,
                        ep,
                        isCurrent,
                        isWatched,
                      ) ??
                      const [],
                  onTap: () => widget.onEpisodeTap(ep, source),
                );
              },
            );

          case EpisodeViewMode.grid:
            final gridColumns = panelTier.pick(
              compact: 2,
              medium: 3,
              expanded: 4,
              large: 5,
              ultraLarge: 6,
            );
            final gridPad = panelTier.pickOrFold(
              compact: 8.0,
              medium: 12.0,
              large: 16.0,
            );
            final gridSpacing = panelTier.pickOrFold(
              compact: 8.0,
              medium: 10.0,
              large: 14.0,
            );

            return GridView.builder(
              controller: widget.useScrollController ? _scrollController : null,
              padding: EdgeInsets.all(gridPad),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: gridColumns,
                crossAxisSpacing: gridSpacing,
                mainAxisSpacing: gridSpacing,
                childAspectRatio: 16 / 10,
              ),
              itemCount: episodes.length,
              itemBuilder: (context, i) {
                final ep = episodes[i];
                final isCurrent = widget.currentEpisodeNumber == ep.number;
                final isWatched =
                    effectiveWatchedProgress >= ep.number ||
                    historyWatchedSet.contains(ep.number);

                return EpisodeGridTile(
                  episode: ep,
                  mediaType: widget.media.type,
                  isCurrent: isCurrent,
                  isWatched: isWatched,
                  progress: progressMap[ep.number],
                  isFiller: ep.isFiller,
                  fallbackThumbnailUrl: fallbackThumbnailUrl,
                  actions:
                      widget.episodeActionsBuilder?.call(
                        context,
                        ep,
                        isCurrent,
                        isWatched,
                      ) ??
                      const [],
                  onTap: () => widget.onEpisodeTap(ep, source),
                );
              },
            );

          case EpisodeViewMode.box:
            final boxSize = panelTier.pickOrFold(
              compact: 46.0,
              medium: 50.0,
              large: 58.0,
            );
            final boxPad = panelTier.pickOrFold(
              compact: 8.0,
              medium: 12.0,
              large: 16.0,
            );
            final boxSpacing = panelTier.pickOrFold(
              compact: 6.0,
              medium: 8.0,
              large: 10.0,
            );

            return GridView.builder(
              controller: widget.useScrollController ? _scrollController : null,
              padding: EdgeInsets.all(boxPad),
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: boxSize,
                crossAxisSpacing: boxSpacing,
                mainAxisSpacing: boxSpacing,
                childAspectRatio: 1,
              ),
              itemCount: episodes.length,
              itemBuilder: (context, i) {
                final ep = episodes[i];
                final isCurrent = widget.currentEpisodeNumber == ep.number;
                final isWatched =
                    effectiveWatchedProgress >= ep.number ||
                    historyWatchedSet.contains(ep.number);

                return EpisodeBoxTile(
                  episode: ep,
                  mediaType: widget.media.type,
                  isCurrent: isCurrent,
                  isFiller: ep.isFiller,
                  isWatched: isWatched,
                  progress: progressMap[ep.number],
                  fallbackThumbnailUrl: fallbackThumbnailUrl,
                  onTap: () => widget.onEpisodeTap(ep, source),
                );
              },
            );
        }
      },
    );
  }
}

class _ViewModeToggle extends StatelessWidget {
  final EpisodeViewMode current;
  final ValueChanged<EpisodeViewMode> onChanged;

  const _ViewModeToggle({required this.current, required this.onChanged});

  static IconData _iconForMode(EpisodeViewMode mode) => switch (mode) {
    EpisodeViewMode.classic => Icons.view_agenda_outlined,
    EpisodeViewMode.grid => Icons.grid_view_outlined,
    EpisodeViewMode.box => Icons.tag_outlined,
    EpisodeViewMode.compact => Icons.format_list_bulleted_rounded,
    EpisodeViewMode.cover => Icons.movie_creation_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Theme(
      data: Theme.of(context).copyWith(
        hoverColor: Colors.transparent,
        highlightColor: Colors.transparent,
        splashColor: Colors.transparent,
      ),
      child: PopupMenuButton<EpisodeViewMode>(
        initialValue: current,
        onSelected: onChanged,
        tooltip: context.l10n.episodeViewMode,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GlobalUI.uiRoundness),
        ),
        color: cs.surfaceContainerHigh,
        position: PopupMenuPosition.under,
        itemBuilder: (context) {
          return EpisodeViewMode.values.map((mode) {
            final isSelected = mode == current;
            return PopupMenuItem<EpisodeViewMode>(
              value: mode,
              child: Row(
                children: [
                  Icon(
                    _iconForMode(mode),
                    size: 20,
                    color: isSelected ? cs.primary : cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    mode.displayName,
                    style: TextStyle(
                      color: isSelected ? cs.primary : cs.onSurface,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      fontSize: 14,
                    ),
                  ),
                  if (isSelected) ...[
                    const Spacer(),
                    Icon(Icons.check_rounded, size: 18, color: cs.primary),
                  ],
                ],
              ),
            );
          }).toList();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_iconForMode(current), size: 16, color: cs.primary),
              const SizedBox(width: 6),
              Text(
                current.displayName,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.expand_more_rounded,
                size: 16,
                color: cs.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
