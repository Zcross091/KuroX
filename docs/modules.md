# KuroX Modules Reference — App Core, Source Engine, Players & Trackers

This page maps the packages and modules that make up the KuroX Flutter application — from the app core and source engine to players, trackers, and local packages.

## Application Core
- **`lib/core/`**: Networking (`HTTP`, stream proxy server), routing (`go_router`), security policies, backup/precache services, and shared utilities (`StreamCleaner`, `SubtitleExtractor`).
- **`lib/shared/`**: Cross-feature domain models (`UnifiedMedia`, `UnifiedEpisode`, `VideoStream`, `VideoServer`, `SubtitleTrack`) and shared UI widgets.
- **`lib/source_engine/`**: Unified source abstraction, search/matchmaking, and native/extension source registry.

## Feature Modules (`lib/features/`)

| Module | Purpose |
| :--- | :--- |
| `auth` | Token storage, sanitization, and login/logout state (`authTokensProvider`). |
| `backup` | Local backup/restore and cloud sync (WebDAV, Google Drive). |
| `calendar` | Airing schedule and release countdowns (AniList, etc.). |
| `comments` | Episode/media discussion tabs via `commentum_client`. |
| `debrid` | Torrent/debrid release lookup and stream unrestriction. |
| `discord` | Discord Rich Presence integration for active playback. |
| `discovery` | Home feeds, search, media details, episode lists, and download sheets. |
| `downloads` | Direct/torrent download engines and offline progress tracking. |
| `episode_metadata` | Episode titles, thumbnails, and metadata enrichment. |
| `extensions` | Extension management UI and runtime bridge integration. |
| `history` | Local watch/read history repository and resume state. |
| `library` | User library management and cloud library state. |
| `notifications` | In-app and scheduled episode/update notifications. |
| `onboarding` | First-run setup flow (theme, trackers, extensions). |
| `player` | Video player screen, `PlayerController`, `SelectionResolver`, `ProgressTracker`, `VideoEngine` (MediaKit/ExoPlayer), subtitle parsers, live AI subtitle translation, and SyncPlay. Translation providers live in `data/translation/` with a prioritized failover chain (`TranslationChainService`), 3-attempt retry/backoff honoring `Retry-After`, `CancellationToken` threading, and MD5-keyed on-disk caching (`SubtitleCacheService`: 30-day TTL, 50 MB LRU cap, `getCacheSizeBytes`/`pruneCache`/`clearAllCache`). |
| `reader` | Manga/comic reader and chapter navigation. |
| `recommendations` | Personalized media recommendations. |
| `security` | App lock / privacy settings. |
| `settings` | App, player, tracking, backup, and subtitle translation settings screens/sheets. |
| `splash` | Startup splash screen and initialization gate. |
| `sync` | Cross-device / P2P synchronization. |
| `tracking` | Tracker registry, `TrackingService`, and implementations for AniList, MAL, Simkl, Kitsu, Trakt, and local tracking. |
| `tv_mode` | Leanback / TV-friendly navigation and details UI. |

## Local Packages (`packages/`)
- **`anymex_extension_bridge`**: Runtime bridge for loading and executing community-built anime/manga extensions.
- **`commentum_client`**: Client library for fetching and posting media/episode comments.

---

## Related Documentation

- **[KuroX Architecture](architecture.md)** — feature-first Flutter app design.
- **[KuroX Extensions](extensions.md)** — custom anime and manga sources (Aniyomi, CloudStream, Kotatsu, Mangayomi, Sora).
- **[KuroX Modules](modules.md)** — map of every package and module in the app.
- **[README](../README.md)** — features, downloads, and build instructions.
