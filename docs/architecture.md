# KuroX Architecture — Feature-First Flutter App Design

KuroX is a cross-platform Flutter application (Android, iOS, Windows, macOS, Linux) built with a feature-first, Riverpod-driven architecture.

## High-Level Layers

1. **Entry & Initialization (`lib/main.dart`, `lib/app_init.dart`)**
   - Bootstraps Hive/Isar local storage, security/environment configuration, extension runtime bridges, and the root `ProviderScope`.
   - Configures global routing (`go_router`), theming, and app lifecycle hooks.

2. **Core (`lib/core/`)**
   - Shared infrastructure used across features: HTTP client, stream proxy server, logging, routing, security policies, caching, and utility helpers (such as `StreamCleaner` and `SubtitleExtractor`).

3. **Source Engine (`lib/source_engine/` & `packages/anymex_extension_bridge/`)**
   - Abstracts anime/manga content providers behind unified interfaces.
   - Supports built-in native sources (e.g., HiAnime) as well as dynamically loaded community extensions via `AnymeXRuntimeBridge`.

4. **Features (`lib/features/`)**
   - Self-contained feature modules, typically structured into:
     - `domain/`: Immutable models, enums, and preference schemas.
     - `data/`: Repositories, API clients, parsers, and local caches.
     - `providers/`: Riverpod `Notifier` / `AsyncNotifier` / `FutureProvider` state management.
     - `presentation/`: Screens, sheets, and reusable widgets.

5. **Shared (`lib/shared/`)**
   - Cross-feature models (`UnifiedMedia`, `UnifiedEpisode`, `VideoStream`, `VideoServer`, `SubtitleTrack`) and common UI components (`AppScaffold`, `AppBottomSheet`, `AppDialog`, `MarqueeText`).

## Key Data Flows

### Media Discovery & Playback
1. **Discovery**: Metadata and episodes are fetched from the active metadata provider or tracker, then matched against the active streaming source via `SelectionResolver` and `MediaMatchService`.
2. **Stream Resolution**: `PlayerController` fetches servers (`getServers`) and streams (`getSources`), parses HLS manifests into selectable qualities, and proxies streams when custom headers are required.
3. **Video Engine**: `videoEngineProvider` abstracts playback behind `VideoEngine` (supporting MediaKit/MPV on all platforms and ExoPlayer on Android).
4. **Progress & Lifecycle**: `ProgressTracker` periodically saves watch history and syncs progress to linked trackers. `WidgetsBindingObserver` in `PlayerScreen` pauses playback, releases wakelocks, and flushes progress when backgrounded.

### Live Subtitle Translation Pipeline
1. `rawCustomSubtitleProvider` fetches and parses `.srt`, `.vtt`, or `.ass`/`.ssa` tracks into `SubtitleCue` lists.
2. `TranslationChainService` translates cues using the user's prioritized provider chain (Google Translate, Google Gemini, DeepL, OpenAI-compatible APIs) with automatic failover and MD5 disk caching (`SubtitleCacheService`).
3. `customSubtitleProvider` transparently serves translated cues to the player overlay when enabled, without interrupting video playback.

#### Translation Provider Resilience
- Every provider (`google_translate`, `gemini`, `deepl`, `openai_compatible`) implements `_retryWithBackoff`: up to 3 attempts for 429 / 5xx responses, exponential backoff (1 s base, capped at 30 s) with random jitter, and honors the `Retry-After` header when present. Non-retryable errors (e.g. 400) fail fast and trigger chain failover to the next provider.
- All provider methods and `TranslationChainService.translateCues` accept an optional `CancellationToken` (threaded through chunked loops and sleep waits) so playback disposal or user-initiated cancellation aborts in-flight translation work.

#### Subtitle Translation Cache
- `SubtitleCacheService` stores translated cues as per-key JSON files under `<documents>/subtitle_translations/`.
- Cache keys are the **MD5** hash of `"$sourceUrl|$targetLang|$count"` (`SubtitleCacheService.generateKey`).
- TTL: entries older than 30 days are evicted on read.
- Size cap: 50 MB, enforced via LRU eviction (files sorted by last-access time; `setLastAccessed` on read/write).
- Public API: `getCachedCues`, `saveCachedCues` (auto-prunes after save), `getCacheSizeBytes`, `pruneCache`, `clearAllCache` (used by the settings sheet's "Clear Cache" action).

### Tracking & Cloud Sync
- **Trackers**: `RemoteTracker` implementations (AniList, MyAnimeList, Simkl, Kitsu, Trakt) and local offline tracking share a unified `TrackingService` interface.
- **Auth**: `AuthTokensNotifier` manages OAuth2 / manual token flows and persists tokens in secure storage.
- **Backup & Sync**: Supports local backups, WebDAV/Google Drive cloud sync, and P2P/SyncPlay room synchronization.

---

## Related Documentation

- **[KuroX Architecture](architecture.md)** — feature-first Flutter app design.
- **[KuroX Extensions](extensions.md)** — custom anime and manga sources (Aniyomi, CloudStream, Kotatsu, Mangayomi, Sora).
- **[KuroX Modules](modules.md)** — map of every package and module in the app.
- **[README](../README.md)** — features, downloads, and build instructions.
