# KuroX Distribution Channels (Phase 5)

Status of external listings and backlinks. Each listing is a landing page that
ranks for platform queries (e.g. "anime app windows") and links back to KuroX.

| Channel | Status | What it gives you |
| :--- | :--- | :--- |
| **winget** (`microsoft/winget-pkgs`) | 🟡 PR open — [#521736](https://github.com/microsoft/winget-pkgs/pull/521736) | `winget install Zcross091.KuroX`, ranks for Windows queries |
| **IzzyOnDroid** | ⚪ Not started | Android repo listing trusted by F-Droid users |
| **Flathub** | ⚪ Not started | `flatpak install flathub ...`, ranks for Linux queries |
| **alternative.to** | ⚪ Not started | Ranks for "KuroX alternative to Aniyomi/CloudStream" |
| **awesome-lists** | ⚪ Not started | Curated GitHub lists — permanent dofollow links |
| **Homebrew** | ⚪ Optional | `brew install --cask kurox` (needs a tap or cask acceptance) |

---

## winget

Manifests for the current release live in [`winget/`](winget/):

- `Zcross091.KuroX.yaml` (version)
- `Zcross091.KuroX.installer.yaml` (installer: Inno Setup, x64)
- `Zcross091.KuroX.locale.en-US.yaml` (description, links, tags)

**PR:** [microsoft/winget-pkgs#521736](https://github.com/microsoft/winget-pkgs/pull/521736)

**Required before merge:** reply on the PR with the Microsoft CLA command the
bot asks for:

```text
@microsoft-github-policy-service agree
```

Then wait for the validation checks (Installer Metadata → Installers Scan →
Installation Validation — they run automatically and take a while).

**Updating for a new release** — edit the three files in `winget/`:

1. Bump `PackageVersion` in all three files.
2. Update `InstallerUrl` to the new tag
   (`https://github.com/Zcross091/KuroX/releases/download/vX.Y.Z/KuroX-vX.Y.Z-windows-setup.exe`).
3. Replace `InstallerSha256` with the new installer's SHA-256. GitHub's release
   API exposes it as the asset `digest`:
   `https://api.github.com/repos/Zcross091/KuroX/releases/latest` →
   `assets[name=KuroX-vX.Y.Z-windows-setup.exe].digest` (`sha256:...`, uppercase
   it for the manifest).
4. Update `ReleaseNotesUrl`.
5. Open a PR titled `Update: Zcross091.KuroX version X.Y.Z` to
   `microsoft/winget-pkgs` under `manifests/z/Zcross091/KuroX/X.Y.Z/`.

> Tip: `winget-pkgs` also supports automated updates via
> [Komac](https://github.com/russellbanks/Komac) / `wingetcreate update`.

---

## IzzyOnDroid

Requirements/notes:

- FOSS app distributed via GitHub Releases with versioned tags (KuroX matches).
- Open an inclusion request on [izzyondroid.org](https://apt.izzysoft.de/fdroid/)
  ("Request an app") with the repo link and the universal APK.
- They track GitHub Releases automatically after acceptance.
- Useful metadata to attach: app description (see alternative.to copy below),
  screenshots from `assets/screenshots/`, license GPL-3.0.

---

## Flathub

More involved — needs a Flatpak manifest that builds the Flutter Linux bundle
into `/app` (runtime `org.freedesktop.Platform`, plus GTK3 / libmpv from the
runtime or bundled shared modules).

- Submission is a PR to `flathub/flathub` with the app id manifest.
- Only worth doing once the Linux desktop build is stable enough to support
  Flatpak users — Flathub expects the maintainer to respond to issues.
- Keep `KuroX-vX.Y.Z-linux-x86_64.tar.gz` releases as the fallback until then.

---

## alternative.to

Create an app entry at `alternativeto.net` (free account). Ready-to-paste copy:

- **Name:** KuroX
- **Tagline:** Free, open-source anime & manga client for Android, Windows, Linux & macOS
- **Categories:** Anime, Manga, Video Streaming, Media Player, Open Source
- **Platforms:** Android, Android TV, Windows, Linux, Mac, iPad, iPhone
- **License:** Free, Open Source (GPL-3.0)
- **Alternatives to:** Aniyomi, CloudStream, Kotatsu, Miru, Hayase
- **Description:** KuroX is a free, open-source anime and manga client built with
  Flutter. It ships with built-in streaming sources (HiAnime, HStream), a
  MangaDex-backed manga reader (manga, manhua, manhwa), offline downloads, and
  two-way progress sync with AniList, MyAnimeList and Simkl. Community
  extensions for the Aniyomi, CloudStream, Kotatsu, Mangayomi and Sora engines
  are supported. No ads, no tracking, no accounts required.
- **Links:** GitHub https://github.com/Zcross091/KuroX ·
  Website https://zcross091.github.io/KuroX/ ·
  Downloads https://github.com/Zcross091/KuroX/releases
- **Screenshots:** `assets/screenshots/` (desktop + Android captures)

---

## awesome-lists

Candidate lists (check each list's contributing rules and "open source apps"
sections before opening a PR):

- `awesome-flutter` — apps/non-core sections (verify current policy on app
  submissions; they may be strict about self-promotion).
- `awesome-anime` / anime-tools lists — look for a "clients / apps" section.
- `awesome-foss` / self-hosted alternatives lists if relevant.

PR etiquette: one entry, matching the list's format, no existing duplicate,
and mention the GPL-3.0 license. Don't mass-PR the same day.

---

## Homebrew (optional)

Homebrew `cask` for the macOS universal zip:

```ruby
cask "kurox" do
  version "3.0.11"
  sha256 "<sha256 of KuroX-v3.0.11-macos-universal.zip>"

  url "https://github.com/Zcross091/KuroX/releases/download/v#{version}/KuroX-v#{version}-macos-universal.zip"
  name "KuroX"
  desc "Free, open-source anime and manga client"
  homepage "https://zcross091.github.io/KuroX/"

  app "KuroX.app"
end
```

Homebrew's main cask repo has notability requirements for new casks; a
self-hosted tap (`Zcross091/homebrew-kurox`) works immediately if the main repo
rejects it. Not started — optional.

---

*When a channel goes live, update the status table above.*
