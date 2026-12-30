# KuroX Extensions — Custom Anime & Manga Sources (Aniyomi, CloudStream, Kotatsu, Mangayomi, Sora)

This document describes how KuroX discovers, installs, and runs content
providers so that you can build and publish a compatible extension without
reading the source.

KuroX resolves media through **two layers**:

1. **Built-in native sources** — compiled into the app. The **Public API** source
   (backed by `HiAnime` for anime and `RareToon` for cartoons), **HStream** for
   anime, and **MangaDex** for manga. They use the same
   normalized contract described below but ship with the app.
2. **Community extensions** — third-party providers loaded at runtime through
   the extension bridge (`packages/anymex_extension_bridge`).

---

## 1. Supported engines

KuroX does not invent a new extension format. It runs providers written in the
existing open ecosystems below and normalizes them behind one interface:

| Engine | Manager id | Media types | Notes |
| :--- | :--- | :--- | :--- |
| Aniyomi | `aniyomi` (`aniyomi-desktop`) | anime, manga | Standard Aniyomi extension index (`index.min.json`). |
| CloudStream | `cloudstream` (`cloudstream-desktop`) | anime, movies, TV | CloudStream extension repository format. |
| Kotatsu | `kotatsu` (`kotatsu-desktop`) | manga | Kotatsu parser/extension format. |
| Mangayomi | `mangayomi` | anime, manga, novel | Mangayomi source format (Dart-eval runtime). |
| Sora | `sora` | anime, manga, novel | Sora source format. |

The `-desktop` manager ids are the variants used on desktop platforms
(Windows, Linux, macOS) where a native Android plugin is unavailable.

To author a provider, follow the upstream engine's own extension template, then
publish it as a **repository** (see §2). KuroX's jobs are to discover the
repository, list its providers, install the ones the user picks, and call the
normalized methods in §4.

---

## 2. Repositories

A **repository** is a URL that returns a manifest describing one or more
providers. Repositories are added in the app under **Settings → Extensions →
Manage Repositories**, or seeded automatically from KuroX's curated manifest.

Internally each repository is modeled as:

```dart
class Repo {
  final String url;          // manifest URL
  final String? name;        // display name
  final String? iconUrl;     // repository icon
  final String? extensions;  // engine/type hint
  final String? managerId;   // which engine owns it
}
```

### Engine-native indexes

Each engine expects its own index shape at the repository URL — for example an
Aniyomi repository serves an `index.min.json` listing its extensions, their
`sources`, versions, icons, and download location. KuroX fetches the index,
parses it, and surfaces the entries as installable sources. Refer to the
engine's documentation for the exact index schema it produces.

### KuroX community manifest (`kurox_repository.json`)

KuroX ships a curated catalog at the repository root. On launch, the app fetches
it (with a fallback branch and an on-disk cache) and adds any repository the
user does not already have. The part that drives auto-installation is
`bundledRepositories`:

```jsonc
{
  "name": "KuroX Ultimate Universal Repository",
  "author": "Zcross091",
  "version": "1.0.0",
  "manifestVersion": 1,
  "iconUrl": "https://…/app_icon.png",
  "supportedEngines": ["cloudstream", "mangayomi", "aniyomi", "kotatsu", "keiyoushi"],
  "bundledRepositories": [
    {
      "name": "Example Aniyomi Repo",
      "engine": "aniyomi",          // must match a manager id in §1
      "url": "https://…/index.min.json",
      "types": ["anime", "manga"]   // anime | manga | manhwa | manhua | webtoons | novel
    }
  ],
  "categories": { "anime": [ /* human-readable provider metadata */ ] },
  "trackers": { /* tracker endpoints and fallback order */ },
  "lastSynced": "2026-12-09T19:53:42.760Z"
}
```

The sync service reads only `bundledRepositories[].{engine, url, types}` when
adding repositories; the other keys are informational. A repository is added for
each media type present in `types`.

---

## 3. The provider (`Source`) model

Once a provider is installed, it is represented by:

```jsonc
{
  "id": "unique-stable-id",
  "name": "Provider Name",
  "baseUrl": "https://site.example",   // "site" is also accepted
  "lang": "en",
  "iconUrl": "https://…/icon.png",
  "isNsfw": false,
  "version": "1.0.0",
  "versionLast": "1.0.0",
  "itemType": 1,                        // 0 = manga, 1 = anime, 2 = novel
  "repo": "https://…/index.min.json",
  "managerId": "aniyomi",
  "supportsLatest": true,
  "supportsPopular": true
}
```

`itemType` maps to the `ItemType` enum: `0 → manga`, `1 → anime`, `2 → novel`.
A Light-Novel Reader (`lnreader`) entry — identified by `site` + `url` without
`sourceCodeLanguage` — is treated as `novel` automatically.

---

## 4. The provider contract (`SourceMethods`)

Every provider adapter implements the following interface (from
`packages/anymex_extension_bridge/lib/Extensions/SourceMethods.dart`). Methods
with a default implementation are optional to override.

```dart
abstract class SourceMethods {
  Source get source;

  Future<Pages>  getPopular(int page, {SourceParams? parameters});
  Future<Pages>  getLatestUpdates(int page, {SourceParams? parameters});
  Future<Pages>  search(String query, int page, List<dynamic> filters,
                        {SourceParams? parameters});
  Future<DMedia> getDetail(DMedia media, {SourceParams? parameters});
  Future<List<PageUrl>> getPageList(DEpisode episode, {SourceParams? parameters});
  Future<List<Video>>   getVideoList(DEpisode episode, {SourceParams? parameters});

  // Optional
  Stream<Video>? getVideoListStream(DEpisode episode, {SourceParams? parameters}) => null;
  Future<List<dynamic>> getFilterList() async => [];
  Future<void> stopHttpServer() async {}
  Future<String?> getNovelContent(String chapterTitle, String chapterId,
                                  {SourceParams? parameters});

  // Required
  Future<void> cancelRequest(String token);
  Future<List<SourcePreference>> getPreference();
  Future<bool> setPreference(SourcePreference pref, dynamic value);
}
```

### Data models returned by the contract

**`Pages`** — a page of browse/search results:

```jsonc
{ "list": [ /* DMedia */ ], "hasNextPage": true }
```

**`DMedia`** — a media (anime/manga/novel) item:

```jsonc
{
  "title": "…", "url": "…", "cover": "…",
  "description": "…", "author": "…", "artist": "…",
  "genre": ["Action", "…"],
  "episodes": [ /* DEpisode */ ]
}
```

**`DEpisode`** — an episode or chapter:

```jsonc
{
  "url": "…", "name": "Episode 1",
  "dateUpload": "…", "scanlator": "…", "thumbnail": "…",
  "description": "…", "filler": false,
  "episodeNumber": "1",
  "sortMap": { "season": "1" }
}
```

**`PageUrl`** — a manga page image:

```jsonc
{ "url": "https://…/page.jpg", "headers": { "Referer": "https://…/" } }
```

**`Video`** — a playable stream returned by `getVideoList`:

```jsonc
{
  "title": "Server name",
  "url": "https://…/master.m3u8",
  "quality": "1080p",
  "headers": { "Referer": "https://…/", "User-Agent": "…" },
  "subtitles": [ { "file": "https://…/sub.vtt", "label": "English" } ],
  "audios":    [ { "file": "https://…/audio.m4a", "label": "Japanese" } ],
  "extraData": { /* engine-specific passthrough */ }
}
```

`Track` entries (subtitles/audio) use `{ "file", "label" }`. Note that a
`Referer` header without a trailing slash is normalized to include one.

---

## 5. Build checklist

Before publishing a repository:

- [ ] Providers implement every required `SourceMethods` method and return the
      normalized models above.
- [ ] `Source.id` is stable across releases (it is the install/update key).
- [ ] `Source.version` increases when the provider changes, so KuroX can detect
      updates.
- [ ] `itemType` is correct, and `supportsLatest` / `supportsPopular` reflect the
      methods the provider actually implements.
- [ ] Video URLs play directly (HLS `.m3u8`, MKV, or MP4) and required
      `headers` (e.g. `Referer`) are returned with each `Video`.
- [ ] The repository index is reachable over HTTPS and lists the provider's
      download location.

To have a repository considered for KuroX's curated defaults, open a pull
request that adds an entry to `bundledRepositories` in `kurox_repository.json`.

---

## Related Documentation

- **[KuroX Architecture](architecture.md)** — feature-first Flutter app design.
- **[KuroX Extensions](extensions.md)** — custom anime and manga sources (Aniyomi, CloudStream, Kotatsu, Mangayomi, Sora).
- **[KuroX Modules](modules.md)** — map of every package and module in the app.
- **[README](../README.md)** — features, downloads, and build instructions.
