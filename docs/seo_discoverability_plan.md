# KuroX — README, Docs & Web Discoverability Plan

> Goal: make KuroX easy to **find** — in GitHub search, Google, app listings and
> community link-outs — purely through metadata, on-page content and distribution.
> Non-goal: star-growth tactics, star prompts, or star verification.

---

## 0. Current-state audit (Dec 2026)

### Already good (keep, don't touch)
| Asset | Status |
| :--- | :--- |
| Website `index.html` | Full meta set: title, description, robots, canonical, OG, Twitter, JSON-LD (`Organization`, `WebSite`, `SoftwareApplication`, `FAQPage`, `BreadcrumbList`), goatcounter analytics |
| `robots.txt` + `sitemap.xml` | Present, correct, live on `zcross091.github.io/KuroX` |
| README | Banner with alt text, badges with labels, one-line intro, nav anchors, screenshots with alt text, FAQ-worthy content spread across sections |
| Community files | `LICENSE`, `CONTRIBUTING.md`, `CHANGELOG.md`, issue templates, PR template |
| `docs/*.md` | Three real docs (architecture, extensions, modules) — most repos this size have zero |

### Gaps (ordered by impact)
1. **Repo description** is the single most-read snippet (it *is* the `<title>` body on
   Google for `GitHub - Zcross091/KuroX: …`) — currently a run-on: `"...watching anime
   and manga.  Features  Sync with..."` (double spaces, reads like a changelog).
2. **README has no H1.** The title is only a banner image. GitHub repo/README search
   and crawlers get no heading text.
3. **Homepage field vs canonical mismatch:** repo `homepage` → `kurox-lyart.vercel.app`,
   but the site's own `<link rel="canonical">` → `zcross091.github.io/KuroX`. Two live
   copies split search signals; canonical already declares the winner.
4. **Topics:** 17/20 used; nothing for *manga-reader / tracker* search intents.
5. **No social preview image** set (the 1280×640 card shown when the repo is linked
   on Discord, Reddit, X, Telegram — the main viral surface for this kind of app).
6. **Site static fallbacks are stale:** HTML + JSON-LD say `v2.1.60`; actual release is
   `v3.0.11`. `main.js` fixes the DOM at runtime, but **crawlers index the static
   HTML**, so Google sees a 5-month-old version string.
7. **og:image is a 512×512 app icon** while `twitter:card` asks for `summary_large_image`
   (expects ~1200×630). Shared links get a small, awkward card.
8. **Sitemap lists 2 URLs**; the site links `docs/extensions.md` which isn't in it.
9. **Missing community-standard files:** `CODE_OF_CONDUCT.md`, `SECURITY.md` (the
   Security tab is empty; "KuroX security" queries land nowhere).
10. **docs/*.md H1s are keyword-thin** ("KuroX Modules") and there are no
    README ↔ docs cross-links, so the docs neither rank nor funnel.
11. **README screenshots are desktop-only** although `assets/screenshots/` has five
    Android captures (`home.png`, `discover.png`, `library.png`, `downloads.png`,
    `tracking.png`) — most of the audience is on Android.
12. **Distribution:** no Flathub / winget / Homebrew / IzzyOnDroid presence; each of
    those listings ranks on Google for platform+app queries and is a permanent backlink.

### Target queries (realistic long-tail)
| Intent | Example query | Served by |
| :--- | :--- | :--- |
| Discovery | open source anime app / free anime app for pc | description, topics, README H1 |
| Platform | anime app windows / anime streaming app linux | README install section, Flathub/winget |
| Tracker | anilist client app / myanimelist sync app | README features, description |
| Manga | manga reader windows open source / manhwa reader | README, topics |
| Trust | is kurox safe / kurox security | SECURITY.md, site FAQ |
| Brand | kurox / kurox anime | H1, site, listings |

---

## Phase 1 — Repository metadata (highest ROI, ~30 min)

**1.1 Description (single biggest fix).** Replace with one keyword-dense sentence
(≤160 chars — it is truncated beyond that in Google/GitHub snippets):

> Free, open-source anime & manga app for Android, Windows, Linux & macOS. Built-in
> sources, manga reader, AniList / MyAnimeList / Simkl sync.

**1.2 Topics — add 3 (20/20 slots).** Recommended: `manga-reader`, `anime-tracker`,
`flutter-app`. Alternatives: `manhwa`, `anilist-client`, `windows`.
Topics feed GitHub topic pages (`/topics/anime-app`) and GitHub's own search ranking.

**1.3 Homepage canonical.** Point the repo `homepage` field at
`https://zcross091.github.io/KuroX/` (what the site's canonical already declares).
Keep the Vercel deployment as a mirror; optionally add
`<meta name="robots" content="noindex">` to the Vercel copy so it never competes.

**1.4 Social preview image (manual, Settings → Social preview).** 1280×640, <1 MB:
dark background, app icon left, right side: `KuroX` + one line
"Free & open-source anime & manga client — Android · Windows · Linux · macOS".
Reuse `assets/images/banner.png` if its 1280×640 crop works.

*Automatable via API (description, topics, homepage); social preview upload is a
manual Settings click.*

---

## Phase 2 — README on-page (~1 h)

**2.1 Add a real H1** under the banner (visible, one line):

```markdown
# KuroX — Free & Open-Source Anime & Manga Client for Android, Windows, Linux & macOS
```

This is what GitHub README search matches; keep it honest, no keyword stuffing.

**2.2 Enrich the intro paragraph** (line 20) with the missing platform/source nouns
it already partly has: "Android TV", "Windows", "Linux", "macOS", "iOS", "HiAnime",
"MangaDex", "offline". Two sentences max, then badges/nav.

**2.3 Add Android screenshots.** Second table row using the five existing captures:
`home.png`, `discover.png`, `library.png`, `tracking.png`, `downloads.png` with
specific alt text ("KuroX Android home screen with anime grid", etc.). Alt text is
what ranks in Google Images and what screen readers announce.

**2.4 Install section → per-platform H3s** matching long-tail queries:

```markdown
### 📱 Android & Android TV
### 🪟 Windows 10 / 11
### 🐧 Linux
### 🍏 macOS
### 📱 iOS (sideload)
```

Each with one keyword sentence + download link. These become anchors Google can
deep-link ("KuroX README → macOS").

**2.5 Add a `## ❓ FAQ` section** to the README, mirroring the 8 Q&As already written
for the website (safe-to-download, SmartScreen, Android TV sideload, extensions…).
Same content, new surface: GitHub search and Google both index README FAQs.

**2.6 Cross-link docs.** In the Extensions section link `docs/extensions.md` and
`docs/architecture.md` directly (blob URLs) — passes readers and relevance both ways.

*Doc-only change: `*.md` pushes are ignored by the release workflow.*

---

## Phase 3 — `docs/*.md` (~30 min)

- **Retitle H1s** to searchable phrases:
  - `# KuroX Architecture` → `# KuroX Architecture — Feature-First Flutter App Design`
  - `# KuroX Extension & Source Format` → `# KuroX Extensions — Custom Anime & Manga Sources (Aniyomi, CloudStream, Kotatsu, Mangayomi, Sora)`
  - `# KuroX Modules` → `# KuroX Modules Reference — App Core, Source Engine, Players, Trackers`
- Add a 1–2 sentence keyword intro under each H1 (what it is, who it's for).
- Link each doc from the README and from each other (wiki-style internal linking is
  the only "link building" fully under our control).
- Optional: `docs/README.md` index page listing all docs with one-line descriptions.

---

## Phase 4 — Website fixes (~1 h, edit repo-root `index.html` / `download.html`)

1. **og:image → 1200×630 banner** (`https://zcross091.github.io/KuroX/assets/images/banner.png`)
   with `og:image:width/height` updated; keeps `twitter:card = summary_large_image` honest.
2. **Refresh static version strings** `v2.1.60` → current release in both HTML files
   *and* the JSON-LD `softwareVersion`. Crawlers see static HTML; runtime JS doesn't
   help them. (Consider a tiny release-workflow step that sed-replaces the version so
   it never goes stale again.)
3. **Fix `WebSite.SearchAction`** — it currently "searches" by pointing at
   `download.html`, which is invalid. Either drop `potentialAction` or implement a real
   search page first.
4. **Extend `sitemap.xml`**: add the docs HTML page (Phase 5) and bump `lastmod`.
5. **Add a `docs.html`** (or `/docs/` page): HTML version of the extensions guide +
   feature list, linked from the nav ("Docs"). A crawlable HTML docs page is the only
   way to rank for "kurox extensions", "kurox aniyomi", etc. — GitHub blob pages have
   fixed titles and rank poorly for these.
6. **Search Console + Bing Webmaster:** verify with an HTML file at repo root
   (`googleXXXXXXXX.html`, bing verification file) — then the *site's* queries,
   clicks and positions become measurable. GitHub.com pages can't be verified; the
   site is the SEO surface we control end-to-end.

---

## Phase 5 — Distribution & backlinks (ongoing, user-driven)

Each listing is a landing page that ranks for platform queries and links back:

| Channel | What | Effort |
| :--- | :--- | :--- |
| **Flathub** | Linux Flatpak submission (builds already exist) | High (build + review) |
| **winget** | `winget-pkgs` manifest PR per release; automatable later | Medium |
| **Homebrew** | Cask pointing at the macOS universal zip | Medium |
| **IzzyOnDroid** | Android repo listing (widely used by F-Droid users) | Medium |
| **alternativeto.net** | "KuroX" entry under Aniyomi/CloudStream alternatives | Low |
| **awesome-lists** | PR to `awesome-flutter` and anime-app lists | Low |
| **Reddit/Discord** | Post in relevant communities when there's real news (new platform, big feature) — not periodic bumps | Low |

Skip third-party APK mirrors (APKPure etc.) — the site FAQ already promises
"downloads come directly from official GitHub releases"; keep that trust position.

---

## Phase 6 — Measurement (15 min/month)

- **GitHub → Insights → Traffic:** unique views, top referrers, and — most valuable —
  *"search queries leading to this repo"* (the only keyword data GitHub gives you).
- **Google Search Console + Bing WMT** (after Phase 4.6): site queries, impressions,
  positions; submit new pages.
- **goatcounter** (already installed): landing pages + referrers on the site.
- Quarterly: revisit description/topics/README H1 against the actual query report —
  keep what converts, add what people actually type.

---

## Rollout order & who does what

| Step | Owner | Automatable from here |
| :--- | :--- | :--- |
| P1.1–1.3 description / topics / homepage | me | ✅ via GitHub API |
| P2–P3 README + docs edits | me | ✅ docs-only commits |
| P4 website HTML/sitemap | me | ✅ (site files live in repo root) |
| P1.4 social preview | user | ❌ Settings UI upload |
| P5 listings | user (needs accounts/review) | partly (can draft PRs) |
| P6 GSC/Bing verification | user clicks "Verify" | ✅ file can be committed |

*All README/docs/site edits are `*.md`/HTML changes and never trigger the release
workflow (`paths-ignore` covers `**.md`, `docs/**`; site HTML edits at root are also
ignored unless code paths change — verify before pushing `index.html`).*
