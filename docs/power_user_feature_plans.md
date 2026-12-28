# Power-User Feature Plans

This document is the Phase 6 deliverable: one implementation plan for each of the
13 power-user feature requests gathered from the code review. **None of these
features are implemented in this phase.** Each plan describes the current gap,
the proposed design, the files/systems likely to change, testing, risks, and a
suggested delivery order.

## Summary and suggested sequencing

| # | Feature | Effort | Main risk | Suggested wave |
|---|---------|--------|-----------|----------------|
| 1 | Playback failover chains | L | Playback state/telemetry complexity | 3 |
| 2 | Reliable multi-tracker sync outbox | M | Tracker API rate limits/conflicts | 1 |
| 3 | Real download policy enforcement | M | Platform Wi-Fi/storage APIs | 2 |
| 4 | Merge-based cloud sync + full backup coverage | L | Destructive restore / schema migration | 2 |
| 5 | Library search, sort, filters, bulk edit | L | Large Isar/UI refactor | 4 |
| 6 | Subtitle memory, persistence, timing offset | M | Player engine parity across platforms | 1 |
| 7 | Background audio + desktop mini-player | M | Platform channels / Android service | 4 |
| 8 | Real next-episode/chapter precache | M | Bandwidth and signed URL expiry | 3 |
| 9 | Global proxy, custom DoH, 403 challenge retry | L | TLS/network stack changes | 5 |
| 10 | Rebindable global + player shortcuts | M | Focus conflicts with text fields | 2 |
| 11 | Auto-next threshold, per-series overrides, resume controls | S | Subtle state precedence | 1 |
| 12 | Advanced content filters + PIN lock | M | Feed consistency across providers | 3 |
| 13 | Named profiles + multiple tracker accounts | L | Token isolation and data migration | 5 |

Wave 1 contains the small, high-leverage fixes that improve existing behavior
first (2, 6, 11). Waves 2–5 add progressively larger features. Every plan
should keep the existing "do not remove features, make them work" rule: new
settings must be honored by the engines/providers, not just persisted.

---

## 1. Playback failover to another server or source

**Current gap:** playback keeps a single preferred source and only falls back
between servers inside that source. A dead stream leaves the player in an error
state. There is no ordered chain across mirrors, servers, or matched sources.

**Plan**
- Model a `PlaybackFallbackPolicy` (global/offline per-title override) with an
  ordered list of steps: next mirror on current server → next server → next
  matched source via saved `matchedMediaId`/episode mapping. Expose an enable
  toggle and a maximum attempt count in playback settings.
- Centralize failover in `PlayerController` (`player_controller.dart`) and
  `SelectionResolver` (`selection_resolver.dart`): on a fatal stream error,
  record the failed `(sourceId, serverId, mirrorId)`, advance to the next
  candidate, preserve position, playback speed, audio language, and subtitle
  language, and restore the resolved subtitle when possible.
- Add a non-blocking snackbar/banner ("Stream failed — trying next server…")
  and a "Remember working source" action that writes the existing per-title
  source/server preference.
- Keep source-specific URL resolution (`getServers`/`getSources`) inside each
  source adapter; add a test seam/fake source for deterministic failover tests.
- Add telemetry-free logging behind the existing logger; never retry infinitely.

**Files:** `player/providers/player_controller.dart`,
`player/providers/selection_resolver.dart`,
`discovery/providers/media_preference_provider.dart`,
`player/presentation/widgets/*`, settings screen, new unit tests.

**Testing:** unit-test candidate ordering, duplicate candidate skipping,
position/subtitle preservation, and "remember" persistence; widget tests for
snackbar behavior; manual smoke with an invalid mirror and alternate server.

**Risks:** source matching must not silently switch to a different anime or dub;
only use explicit matched IDs/episode mappings.

---

## 2. Persistent multi-tracker sync outbox

**Current gap:** sync runs only for manual links, skips rewatches and finales,
drops failures from an in-memory set, `toggleTracker` clobbers the primary
tracker, and `autoTrackPrimary` is persisted but unused.

**Plan**
- Define a small Isar collection (`PendingSyncOperation`) with fields:
  `id`, `trackerType`, `mediaKey`, `externalId`, `episode`, `status`,
  `score`, `operationType`, `attempts`, `nextAttemptAt`, `lastError`,
  `createdAt`, `updatedAt`.
- In `SyncEngine`, enqueue operations in the same transaction as local history
  updates, then process the queue when online. Use exponential backoff with a
  cap and jitter. Deduplicate queued updates for the same media/episode.
- Resolve tracker IDs through existing `externalIds`/`idMal` helpers in
  `media_tracking_provider.dart` before enqueuing, so unlinked titles can sync
  to secondary trackers with explicit ID namespaces.
- Make progress updates rewatch-aware: compare local episode numbers and allow
  rewatch increments; add an optional "complete at finale" preference. Never
  lower progress unless the user explicitly edits it; use the tracker's remove
  endpoint only for explicit resets.
- Fix `tracking_prefs_provider.dart`: enabling a tracker must not overwrite an
  already-valid primary; disabling the primary selects the next enabled tracker,
  not `local`; honor `autoTrackPrimary` in details auto-link flow.
- Add a "Pending sync" badge and retry-now action in settings/details; show
  per-tracker last sync/error.
- Add separate anime/manga threshold settings if the existing UI already
  exposes a single threshold.

**Files:** `tracking/engine/sync_engine.dart`, `tracking/providers/*`,
`tracking/domain/models/*`, Isar schema, `details_screen.dart` auto-link logic,
settings UI.

**Testing:** fake tracker API tests for success/429/500/offline, outbox
persistence across restart, dedupe, rewatch, finale completion, primary
selection invariants.

**Risks:** migrations for existing Isar databases; tracker-specific rate limits.

---

## 3. Enforce Wi-Fi-only, auto-delete, storage cap, retry, auto-download

**Current gap:** download preference switches are persisted but not read.
Failed tasks keep expired URLs; retries reuse the old task URL. Subscriptions
exist but are not tied to auto-download.

**Plan**
- Add a `DownloadPolicyEvaluator` consulted by the queue before starting a task
  or segment: `wifiOnly` uses `connectivity_plus`/platform network status;
  `autoDeleteWatched` reacts to the existing watch threshold and optional
  tracker-sync confirmation; storage cap checks available/total download size.
- On failure, retain the original search/resolution metadata (source, media,
  episode, server, quality) so retry calls `getServers`/`getSources` again to
  refresh expired CDN URLs. Add exponential backoff and a max-retry setting;
  expose a manual retry action.
- Implement oldest-watched eviction before a new download when the storage cap
  would be exceeded, with a confirmation/setting and never deleting active or
  in-progress tasks.
- For auto-delete, run after playback progress reaches the threshold and (if
  enabled) tracker sync succeeds; keep the downloaded row/bookkeeping only if
  the user asked to retain history.
- Hook subscription checks into the existing airing notification worker: when
  a subscribed episode airs and Wi-Fi/policy permits, enqueue an auto-download
  using the same resolver metadata as manual downloads.
- Add settings UI for cap, retry count, and auto-download toggle; explain
  permissions (network status, notifications) inline.

**Files:** `downloads/providers/download_provider.dart`,
`downloads/providers/download_prefs_provider.dart`,
`downloads/engine/*`, `downloads/repository`, notifications/airing worker,
player progress/history flow.

**Testing:** fake connectivity and filesystem tests; expired URL retry test;
cap eviction ordering; auto-delete only after both conditions; subscription
enqueue test.

**Risks:** platforms differ in background/network access; auto-deletion is
irreversible, so default off and make the rule explicit.

---

## 4. Merge-based cloud sync with diff preview and full key coverage

**Current gap:** restore clears collections before inserting; merge compares
manifests instead of item timestamps; scheduled sync only runs at startup; many
settings keys are omitted and home-layout key names do not match what is saved.

**Plan**
- Introduce a versioned backup envelope with a schema version and per-record
  metadata (`updatedAt`, `deletedAt` tombstones for records supporting them).
  Migrate existing backups by treating missing timestamps as old.
- Implement a pure merge engine: for each collection, match by stable IDs/keys,
  choose the newer `updatedAt`, and preserve local-only records. Produce a
  structured diff (`adds`, `updates`, `deletes`, `conflicts`) without mutating
  local storage.
- Change restore flows (`backup_service.dart`, Google Drive sync provider, and
  `ImportPreviewScreen`) to preview the diff and apply only approved changes.
  Keep an automatic pre-restore snapshot for rollback.
- Replace the hardcoded `_prefKeys` list with an explicit, tested allowlist
  covering subtitle styling/translation, reader prefs, DoH prefs, content prefs,
  source order, enabled extension managers, and the actual home-layout keys
  (`home_layout_source`, `home_layout_tracker_*`); exclude device-specific
  paths/permissions.
- Add periodic background sync (startup + timer) and connectivity-restored sync
  through a single coordinator with a lock so runs do not overlap. Respect
  manual-only mode.

**Files:** `core/services/backup_service.dart`,
`backup/providers/cloud_sync_provider.dart`,
`sync/providers/google_drive_sync_provider.dart`,
`settings/presentation/import_preview_screen.dart`, `main.dart`,
`home_layout_provider.dart`, tests.

**Testing:** golden tests for merge matrix (newer local, newer remote, both
changed, tombstones), diff preview rendering, round-trip backup of all allowed
keys, interrupted restore rollback, concurrent sync guard.

**Risks:** destructive restore is sensitive; keep explicit previews and backups.
Remote old clients may not send timestamps; define deterministic fallback.

---

## 5. Library search, sort, filters, unified view, bulk edit, tags/notes

**Current gap:** library state only has mode/status/media type and five status
chips; cloud mode is single-primary-tracker; editing is one item at a time with
status/progress/score only.

**Plan**
- Extend `LibraryViewState` with `query`, `sortKey` (`title`, `score`,
  `progress`, `updatedAt`, `year`), sort direction, filters (`genres`, `tags`,
  `scoreMin/Max`, `yearMin/Max`, `trackerTypes`), and selection set mode.
- Keep domain data in `LibraryEntry`; add optional `tags`, `notes`, and
  `rewatchCount` fields with Isar migrations. Where trackers support `repeat`,
  map the count on edit/sync.
- Build a merged library loader for cloud mode: fetch each enabled tracker's
  list, group by `MediaIdentity`/external IDs, expose per-entry tracker badges
  and status/progress per tracker instead of defaulting to one primary.
- Add debounced client-side search and sort/filter bar (consistent with existing
  UI components), multi-select via long-press/checkbox, and bulk actions for
  status/score/progress/link/unlink. Route bulk mutations through existing
  edit/tracker services and show a progress/result summary.
- Add a tags/notes editor in `EditTrackerSheet` and display tags as filterable
  chips. Keep local tags/notes in sync backup.
- Ensure filtering applies after merging and does not drop local-only entries.

**Files:** `library/providers/*`, `library/presentation/*`,
`tracking/domain/models/*`, `tracking/presentation/widgets/edit_tracker_sheet.dart`,
`tracking/providers/*`, backup key list, Isar schemas.

**Testing:** provider unit tests for filter/sort/search, merge across multiple
trackers, bulk partial failure rollback/reporting, migration from old entries.

**Risks:** large libraries need pagination/virtualization; tracker writes are
not transactional across services.

---

## 6. Subtitle memory, external persistence, timing offset

**Current gap:** `changeStream` resets to `subtitles.firstOrNull`, manually
picked subtitles are memory-only, and there is no timing-offset API or setting.

**Plan**
- Add `subtitleDelaySeconds` (range −10..+10 in 0.05s steps) to player runtime
  state and `SubtitlePrefs`; expose engine hooks. Implement where the engine
  supports native delay; for unsupported engines, apply a clock offset in the
  subtitle rendering layer/cue scheduler so all platforms behave consistently.
- Persist a per-title/per-episode subtitle preference (language, track id/path,
  delay) using existing preferences/storage. Resolve the preferred language on
  stream/server/episode changes; only fall back to the first track when no
  preference exists. Keep manual track selection sticky across mirrors.
- Persist external subtitle file paths per episode/series, re-validate file
  existence/permission on load, and auto-match sidecar files in the download
  folder (same basename `.srt/.vtt/.ass`) offline. Copy chosen files into app
  storage if the platform grants only temporary access.
- Add hotkeys/gesture overlay affordances for delay ±0.05s and a reset action;
  show delay in the subtitle menu.

**Files:** `player/providers/player_controller.dart`,
`player/providers/subtitle_prefs_provider.dart`, `player/engine/*`,
`player/presentation/widgets/subtitle_*`, `settings/presentation/widgets/subtitle_settings_sheet.dart`,
storage/backup keys.

**Testing:** state tests for stream switching preserving language, persistence
across restart, delay clamping, external file missing handling, sidecar matching.

**Risks:** engine-specific timing implementations must be verified on all
platforms; raw offsets must not desync AI-translated cues (offset source cues
before translation).

---

## 7. Background/audio-only mode and desktop mini-player

**Current gap:** Android backgrounding pauses unless PiP is active; desktop PiP
is a no-op stub.

**Plan**
- Split playback lifecycle into explicit modes: foreground video, Android PiP,
  background audio-only, and desktop mini-player. Persist user preferences for
  auto-PiP and background-audio behavior.
- Android: add a foreground media service (media3/exoplayer notification channel
  if the engine permits, otherwise a Flutter foreground service with playback
  notification controls), handle audio focus/phone calls, and keep playback
  alive with screen off in audio-only mode. Request notification/foreground
  permissions in settings.
- Desktop: implement a compact always-on-top player window with
  `window_manager` (size constraints, opacity, show/hide, restore to main
  window) and attach the existing engine output; avoid creating a second engine
  instance.
- Update `onAppBackgrounded()` to honor the selected mode and only pause when
  background audio/PiP is disabled. Ensure audio-session focus and notification
  action callbacks map to the same controller.
- Avoid showing the video surface in audio-only mode and keep subtitles/controls
  accessible when resumed.

**Files:** `player/engine/video_engine_pip.dart`,
`player/providers/player_controller.dart`, `player/presentation/player_screen.dart`,
Android manifest/service code, desktop window setup, settings UI.

**Testing:** platform integration checks on Android/desktop; unit tests for
mode transitions and controller state; verify no pause on screen-off in audio
mode and no duplicate playback when restoring.

**Risks:** Android background restrictions/foreground service requirements;
desktop windowing differs across Windows/Linux/macOS.

---

## 8. Real precache for next episode/chapter

**Current gap:** `PrecacheService` caches only next-episode URL metadata in
memory without TTL and always uses the first server; no media segments or
manga pages beyond the first five are warmed.

**Plan**
- Resolve candidates using the same sub/dub, source, server, and quality
  resolution as playback. Store metadata with `cachedAt`, `expiresAt`, and an
  invalidation key; refresh signed URLs before expiry and on playback request.
- Add a bounded prefetch queue with a user setting ("aggressive buffer" off /
  Wi-Fi only / always) and a byte/segment cap. Prefetch only on allowed networks
  and cancel when navigating away or changing episode.
- For HLS/DASH, fetch the manifest and first N segments (using existing segment
  parser/range requests and cache) into the existing cache/disk store; for
  direct files, optionally range-fetch the first N MB. Do not download full
  episodes without explicit user action.
- For manga, prefetch first 15–20 pages of the next chapter through the existing
  image cache with concurrency limits and cancellation.
- Surface cache hit/miss and prefetch status in diagnostics, not noisy UI.

**Files:** `core/services/precache_service.dart`,
`player/providers/player_controller.dart`, HLS/download/cache utilities,
reader providers.

**Testing:** metadata TTL/refresh, candidate resolution matches controller,
network policy gate, cancellation, bounded byte cap, image count limits.

**Risks:** bandwidth/data usage; signed URL expiry; avoid contention with active
playback.

---

## 9. App-wide proxy, custom DoH URL, automatic 403/Cloudflare retry

**Current gap:** DoH is a fixed enum; HTTP client has no proxy support; 403 is
not retried; proxy and WebView CF bypass are per-source and mutually exclusive.

**Plan**
- Extend network settings with an app-wide proxy (HTTP/SOCKS5, optional auth)
  and per-source override precedence (source > global). Apply to the shared
  HTTP client, image loading (`CachedNetworkImage` HTTP client), stream
  requests, and downloads through one configured client factory.
- Add a custom DoH URL option (validate HTTPS URL and resolver response) while
  preserving presets; ensure DNS resolution used by the proxy/WebView is
  consistent and document platform limitations.
- Add a single-flight 403/503 challenge retry policy: on challenge, call
  `CFClient` once, merge cookies/UA into `SessionManager`, and retry the
  original request once. Never loop; remember cleared challenges per host for a
  short TTL. Coordinate with source-level WebView bypass instead of conflicting.
- Expose connection test/diagnostics for proxy/DoH and clear error messages when
  proxy auth fails.

**Files:** `core/network/http_client.dart`, `core/network/doh/*`,
`core/network/session_manager.dart`, CF client, source settings sheet, settings
UI, image/download clients.

**Testing:** local proxy test server, custom DoH resolver validation, 403
challenge single retry and cookie propagation, precedence source/global, auth
failure handling.

**Risks:** rhttp/platform support for SOCKS5 auth differs; image libraries may
need a custom cache manager; avoid leaking credentials in logs.

---

## 10. Rebindable global + player keyboard shortcuts

**Current gap:** player shortcuts are a hardcoded `if/else` chain; no skip-intro,
cycling, frame-step, or sub-delay keys; `?` opens help without Shift; startup
shortcut sheet defaults on.

**Plan**
- Define a serializable keybinding model (`actionId`, `keys`, optional scope:
  global/player, platform modifiers) with defaults in JSON. Add a binding
  registry shared by global navigation (search, library, downloads, settings)
  and player actions (play/pause, seek, volume, fullscreen/PiP, AniSkip run,
  cycle subtitle/audio/quality/server, subtitle delay ±, frame-step, 0–9 % seek).
- Replace `PlayerKeyboardListener`'s chain with action dispatch through the
  registry; handle `?` via Shift+slash and ignore shortcuts while text fields
  have focus. Add conflict detection and reset-to-defaults in a settings
  screen; import/export JSON with validation/versioning.
- Default the shortcut help sheet to off; show it on first-run only via an
  explicit toggle or keep it closed unless requested.
- Add tests for binding resolution, modifier handling, conflicts, and text-field
  suppression.

**Files:** `player/presentation/widgets/player_keyboard_listener.dart`,
new keybinding service/storage, settings screen, app-level shortcut wrapper,
import/export utilities.

**Testing:** unit tests for parsing/matching/conflict detection; widget tests
for player actions and focus behavior; manual desktop keyboard smoke.

**Risks:** desktop platform key events differ; avoid triggering while typing in
search/dialogs.

---

## 11. Auto-next threshold, per-series overrides, resume controls

**Current gap:** `nextEpisodeThreshold` drives the ring but the controller only
skips at time remaining <= 0; manual server/quality changes overwrite global
defaults; resume cutoff/window are hardcoded.

**Plan**
- Use `nextEpisodeThreshold` in `PlayerController`'s end-of-episode check
  (`remaining <= threshold`, with 0 meaning play to the end). Keep the existing
  ring UI in sync and make behavior deterministic when the threshold exceeds
  duration (clamp to duration).
- Add a per-series playback override store keyed by media identity for
  server/source, quality, audio language (sub/dub), and playback speed. Manual
  changes in the player write the per-series override, not global preferences;
  a "Reset for this series" action clears it. Resolution order: per-series >
  global > source default.
- Add configurable resume rewind (e.g., replay N seconds from saved position)
  and resume cutoff/window settings in playback settings, with defaults
  preserving current behavior. Apply consistently on episode load and
  background/resume.
- Add unit tests for threshold boundaries (0, > duration), override precedence,
  reset, and resume position clamping.

**Files:** `player/providers/player_controller.dart`,
`player/providers/player_prefs_provider.dart`, `media_preference_provider.dart`,
settings screen, bottom controls ring.

**Testing:** pure controller tests with fake engine clock and duration;
persistence tests for overrides.

**Risks:** changing override precedence may surprise existing users; expose
reset clearly and document defaults.

---

## 12. Advanced content filters and PIN-gated lock

**Current gap:** `ContentPrefs` only has global adult content mode, title
preference, and episode metadata provider. `SourceInfo.isNsfw` exists but is
not used for per-source muting.

**Plan**
- Extend `ContentPrefs` with excluded tags/genres, excluded source IDs, and a
  per-source NSFW mute map. Apply one filter evaluator in every content entry
  point: home feeds, recommendations, calendar, multi-source search, library
  add/search, and details recommendations. Apply filtering after metadata
  normalization and keep filter reasons available for diagnostics.
- Add a settings screen with tag/genre chip pickers (populated from metadata
  facets), per-source switches, and a preview count of affected entries.
- Add an optional PIN gate for changing filters or viewing blocked content;
  reuse existing PIN verification primitives rather than a separate PIN store.
  If locked, show a clear apply-to-unlock flow and never bypass filters through
  deep links or search.
- Include filter prefs in backup and make reset explicit.

**Files:** `shared/providers/content_prefs_provider.dart`,
discovery/search/recommendation/calendar providers and widgets,
library filtering, settings UI, security PIN service, backup keys.

**Testing:** filter evaluator tests across all entry points, per-source mute,
PIN lock/unlock flows, backup round-trip. Use fake media with tags/NSFW flags.

**Risks:** provider metadata may lack tags leading to inconsistent filtering;
document that filters apply where metadata is available and prefer safe defaults.

---

## 13. Named profiles and multiple tracker accounts

**Current gap:** auth stores one token per tracker type under a single key;
profiles are keyed only by tracker type; PIN, incognito, filters, history, and
preferences are global.

**Plan**
- Introduce a `UserProfile` model (`id`, `name`, `avatar/color`, `pinHash` or
  biometric requirement, `isOpen`, timestamps) and a migration that creates a
  "Default" profile owning existing tokens and data. Store the active profile
  ID in a small bootstrap preference.
- Scope auth credentials by `(profileId, trackerType, accountId)` with a
  separate account list per tracker type. Update `AuthProvider`/authenticators
  to read/write the active profile+account and migrate legacy keys into the
  default profile. Keep refresh sidecars scoped likewise.
- Partition per-profile data: library cache/history/incognito state, content
  filters, subtitle/player prefs, enabled sources, and optionally watch history.
  Shared global settings (device appearance/network) remain global unless the
  profile overrides them. Use profile ID in Isar records or per-profile
  partitions with migration and cleanup on delete.
- Add a profile switcher in the app shell/account menu with optional PIN on
  switch and "open profile" access. Enforce isolation in background workers
  (notifications, sync, downloads) so they operate on the active profile or
  explicit owning profile, never leak data across profiles.
- Deletion/export flows must remove/export all profile-scoped rows and revoke
  tracker tokens cleanly.

**Files:** auth providers/models, all secure-storage key builders, Isar schemas
and repositories, app bootstrap/router, shell/settings UI, security service,
tracking/player/reader/content/preferences providers.

**Testing:** migration from single-account storage, profile isolation tests
across auth/library/history/prefs, PIN-on-switch, refresh token isolation, and
background task scoping.

**Risks:** largest schema/security change; avoid partial migration. Ship behind
a feature flag after backup/export is verified, and never log tokens.

---

## Cross-cutting delivery notes

- **Schema changes:** Isar collections and shared preferences need explicit
  migration tests. Prefer additive schemas and lazy migration over destructive
  clears.
- **Settings honesty:** every new toggle/slider must be read by runtime code and
  covered by a provider/controller test; otherwise do not ship the control.
- **Localization:** new user-facing strings need English and Chinese ARB entries
  and generated localization updates using the project's established workflow.
- **Backup coverage:** when adding persistent prefs or collections, update the
  backup allowlist and merge logic in the same change.
- **Platform verification:** CI analyzer/tests are the minimum; Android/desktop
  behavior (background audio, proxy, shortcuts, Wi-Fi policy) needs a manual
  matrix.
- **Incremental delivery:** each numbered item should be independently
  shippable behind a setting or safe default, with no regressions to AniList/MAL
  login, hianime playback, downloads, or existing motion/accessibility work.
