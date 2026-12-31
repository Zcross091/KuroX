<div align="center">

   <img src="assets/images/banner.png" alt="KuroX — Open-source Anime & Manga Client" width="100%"/>

# KuroX — Free & Open-Source Anime & Manga Client for Android, Windows, Linux & macOS

[![Total Downloads](https://img.shields.io/github/downloads/Zcross091/KuroX/total?style=for-the-badge&color=22c55e&logo=github&label=Downloads)](https://github.com/Zcross091/KuroX/releases)
[![Latest Release](https://img.shields.io/github/v/release/Zcross091/KuroX?style=for-the-badge&color=6366f1&logo=github&label=Release)](https://github.com/Zcross091/KuroX/releases/latest)
[![Release CI](https://img.shields.io/github/actions/workflow/status/Zcross091/KuroX/release.yaml?branch=main&style=for-the-badge&logo=githubactions&label=Build)](https://github.com/Zcross091/KuroX/actions/workflows/release.yaml)
[![Tests](https://img.shields.io/github/actions/workflow/status/Zcross091/KuroX/tests.yaml?branch=main&style=for-the-badge&logo=flutter&label=Tests)](https://github.com/Zcross091/KuroX/actions/workflows/tests.yaml)
[![Website](https://img.shields.io/website?style=for-the-badge&up_color=00e676&down_color=ff1744&url=https%3A%2F%2Fzcross091.github.io%2FKuroX%2F&label=Website)](https://zcross091.github.io/KuroX/)
<a href="https://rookieenough.github.io/Orion-Data/app/?id=kurox-android"><img src="https://raw.githubusercontent.com/RookieEnough/Orion-Store/main/assets/orion-badge.png" alt="Get it on Orion Store" height="44"/></a>

<br/>

[![Flutter](https://img.shields.io/badge/Flutter-3.35.7-02569B?logo=flutter)](https://flutter.dev/)
[![Dart](https://img.shields.io/badge/Dart-3.9.2-0175C2?logo=dart)](https://dart.dev)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](https://www.gnu.org/licenses/gpl-3.0)
[![GitHub stars](https://img.shields.io/github/stars/Zcross091/KuroX?style=social)](https://github.com/Zcross091/KuroX/stargazers)
[![GitHub forks](https://img.shields.io/github/forks/Zcross091/KuroX?style=social)](https://github.com/Zcross091/KuroX/network/members)

**KuroX** is a free, open-source anime and manga client built with Flutter for **Android, Windows, Linux, macOS, and iOS**. Watch anime through built-in streaming sources, read manga, manhua, and manhwa from MangaDex, install community extensions (Aniyomi, CloudStream, Kotatsu, Mangayomi, Sora), download episodes and chapters for offline use, and sync progress with **AniList, MyAnimeList, and Simkl** — no ads, no tracking.

[✨ Features](#-key-features) • [📸 Screenshots](#-screenshots) • [📊 Live Stats](#-live-community--download-stats) • [⚙️ Extensions](#-extensions--sources) • [📥 Downloads](#-downloads--installation) • [💻 Build on PC](#-build-on-your-pc) • [🛠️ Building](#-building-from-source) • [❓ FAQ](#-faq) • [🤝 Contributing](#-contributing) • [⚖️ License](#-license) • [📄 Disclaimer](#-disclaimer)

</div>

---

## 🎬 Demo

<div align="center">

<img src="assets/screenshots/kurox-launch.gif" alt="KuroX launch demo" width="960" style="border-radius: 12px;"/>

</div>

---

## 📸 Screenshots

<div align="center">

<table>
  <tr>
    <td align="center"><img src="assets/screenshots/pclaunch.png" width="600" alt="KuroX desktop launch screen"/><br/><sub><b>Launch Screen</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="assets/screenshots/pchome.png" width="600" alt="KuroX desktop home"/><br/><sub><b>Home</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="assets/screenshots/pcmanga.png" width="600" alt="KuroX desktop manga discovery"/><br/><sub><b>Manga Discovery</b></sub></td>
  </tr>
</table>

<table>
  <tr>
    <td align="center"><img src="assets/screenshots/home.png" width="270" alt="KuroX Android home screen with anime discovery rows"/><br/><sub><b>Android Home</b></sub></td>
    <td align="center"><img src="assets/screenshots/discover.png" width="270" alt="KuroX Android anime discovery and search"/><br/><sub><b>Discover</b></sub></td>
    <td align="center"><img src="assets/screenshots/library.png" width="270" alt="KuroX Android library with saved and watched anime"/><br/><sub><b>Library</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="assets/screenshots/tracking.png" width="270" alt="KuroX Android tracking screen synced with AniList and MyAnimeList"/><br/><sub><b>Tracking</b></sub></td>
    <td align="center"><img src="assets/screenshots/downloads.png" width="270" alt="KuroX Android offline downloads screen"/><br/><sub><b>Downloads</b></sub></td>
    <td></td>
  </tr>
</table>

</div>

---

## 📊 Live Community & Download Stats

All metrics are fetched and updated in real time directly from GitHub:

<div align="center">

| Metric | Live Status / Counter | Description |
| :--- | :---: | :--- |
| **📥 Total App Downloads** | [![Total Downloads](https://img.shields.io/github/downloads/Zcross091/KuroX/total?style=for-the-badge&color=22c55e&logo=github&label=Downloads)](https://github.com/Zcross091/KuroX/releases) | Total binary downloads across all published releases & platforms |
| **🚀 Latest Release** | [![Latest Release](https://img.shields.io/github/v/release/Zcross091/KuroX?style=for-the-badge&color=6366f1&logo=github&label=Version)](https://github.com/Zcross091/KuroX/releases/latest) | Most recent stable production release tag |
| **⚡ Latest Version Downloads** | [![Latest Downloads](https://img.shields.io/github/downloads/Zcross091/KuroX/latest/total?style=for-the-badge&color=0284c7&logo=github&label=Latest%20Downloads)](https://github.com/Zcross091/KuroX/releases/latest) | Active adoption of the current release build |
| **🔄 Automated CI / CD Pipeline** | [![Release CI](https://img.shields.io/github/actions/workflow/status/Zcross091/KuroX/release.yaml?branch=main&style=for-the-badge&logo=githubactions&label=Build%20Status)](https://github.com/Zcross091/KuroX/actions/workflows/release.yaml) | Cross-platform build status across Android, Windows & Linux |
| **🌐 Official Web Portal** | [![Website](https://img.shields.io/website?style=for-the-badge&up_color=00e676&down_color=ff1744&url=https%3A%2F%2Fzcross091.github.io%2FKuroX%2F&label=Status)](https://zcross091.github.io/KuroX/) | Live status of the KuroX web showcase & download portal |
| **⭐ Repository Stars** | [![Stars](https://img.shields.io/github/stars/Zcross091/KuroX?style=for-the-badge&color=eab308&logo=github)](https://github.com/Zcross091/KuroX/stargazers) | Community interest & bookmarks |
| **🍴 Community Forks** | [![Forks](https://img.shields.io/github/forks/Zcross091/KuroX?style=for-the-badge&color=0ea5e9&logo=github)](https://github.com/Zcross091/KuroX/network/members) | Active forks and developer community |
| **🕒 Recent Activity** | [![Last Commit](https://img.shields.io/github/last-commit/Zcross091/KuroX?style=for-the-badge&logo=git&color=8b5cf6)](https://github.com/Zcross091/KuroX/commits/main) | Timestamp of the most recent commit |

</div>

<details>
<summary><b>📦 Platform Distribution & Compatibility</b> (Click to expand)</summary>

KuroX provides dedicated native builds for each ecosystem:

- **📱 Android & Android TV**:
  - `arm64-v8a`: Optimized for modern 64-bit phones and tablets.
  - `armeabi-v7a`: Compatibility for older 32-bit devices.
  - `Universal APK`: Single package supporting Android TV, Fire TV, and all architectures.
  - `x86_64`: Intel/AMD Android tablets, Chromebooks, and emulators.
- **🪟 Windows**:
  - `Setup.exe`: Inno Setup installer with automatic Start Menu shortcuts.
  - `Portable.zip`: Zero-installation standalone folder.
- **🐧 Linux**:
  - `.tar.gz` & `.zip`: Universal Linux release bundle.
- **🍏 macOS**:
  - `Universal.zip`: Universal binary for Apple Silicon (M1/M2/M3/M4) and Intel Macs with native window controls and Discord RPC.
- **📱 iOS & iPadOS**:
  - `Unsigned.ipa`: Lightweight IPA (~36 MB) for sideloading via AltStore, Sideloadly, TrollStore, Scarlet, or Feather.

> macOS and iOS binaries are produced by the dedicated `Apple (iOS & macOS) Builds` workflow on each release tag.

Check out all available downloads on the **[GitHub Releases Page](https://github.com/Zcross091/KuroX/releases)**.

</details>

---

## 🧪 Build & Test Status

<!-- kurox:benchmark:start -->

| Field | Value |
| :--- | :--- |
| **Automated tests** | 285/285 passed · 0 failed |
| **Static analysis** | 0 error(s) · 39 warning(s) |
| **Release gate** | ✅ PASS |
| **Last verified** | 2026-12-31 14:26 UTC |
| **Commit** | `d1dcf0d0` |
| **Details** | [workflow run](https://github.com/Zcross091/KuroX/actions/runs/52981249100) |

> Generated by the `Release Build → quality-gate` job from the same
> `flutter analyze` and `flutter test` run that gates every release.
> This block is refreshed automatically on each release; manual edits are overwritten.
<!-- kurox:benchmark:end -->

---

## ✨ Key Features

- 📡 **Built-in streaming sources**: watch and read without any setup. The built-in **Public API** source covers anime through HiAnime and western cartoons through RareToon; **HStream** adds another anime source, and **MangaDex** provides manga.
- 🔌 **Community extensions**: install third-party repositories for the Aniyomi, CloudStream, Kotatsu, Mangayomi, and Sora engines (anime, manga, and light novels) from **Settings → Extensions**.
- 📊 **Progress sync**: keep watch and read progress in sync with AniList, MyAnimeList, and Simkl, with offline local tracking as a fallback.
- 🧭 **Season navigator**: jump between seasons, sequels, and spin-offs directly from a title page.
- 🔒 **App lock**: protect your library and history with biometric or PIN unlock.
- 📥 **Offline downloads**: save full episodes and manga chapters for offline viewing.
- 🖥️ **Cross-platform**: builds for Android (phones, tablets, Android TV), Windows (installer & portable), Linux, macOS, and iOS.
- 🧰 **Additional features**: debrid stream resolution, Discord Rich Presence, airing calendar, episode comments, and WebDAV / Google Drive backup & restore.

---

## ⚙️ Extensions & Sources

KuroX resolves media through two complementary layers:

1. **Built-in sources** — always available with no setup: the **Public API** source (HiAnime for anime, RareToon for cartoons), **HStream** for anime, and **MangaDex** for manga.
2. **Community extensions** — loaded at runtime through the extension bridge. Supported engines: **Aniyomi**, **CloudStream**, **Kotatsu**, **Mangayomi**, and **Sora**.

### Installing community extensions

1. Open **Settings → Extensions**.
2. Tap **Manage Repositories** and add a repository URL for the engine you use.
3. Install any provider from the list, then pin it as your default source.

KuroX also ships a curated manifest (`kurox_repository.json`) that seeds community repositories on first launch and can be refreshed from **Extensions** at any time.

### Building a compatible extension

Extensions are authored in each engine's own format and published as a repository manifest. The complete specification — repository manifest schema, the `Source` / `Video` data contract, and the `SourceMethods` interface every provider implements — is documented in **[docs/extensions.md](docs/extensions.md)**.

---

## 📥 Downloads & Installation

Pre-built binaries are automatically compiled and published through GitHub Actions:

### 📱 Android
Download the latest `.apk` from **[GitHub Releases](https://github.com/Zcross091/KuroX/releases)**:
- **`KuroX-...-android-universal.apk`**: Recommended for all phones, tablets, and Android TV sideloading.
- **`KuroX-...-android-arm64-v8a.apk`**: Optimized for modern 64-bit Android smartphones.

### 🪟 Windows
Native Windows 10 / 11 builds — an installer with Start Menu shortcuts, plus a zero-install portable archive:
- **`KuroX-...-windows-setup.exe`**: Inno Setup installer.
- **`KuroX-...-windows-portable.zip`**: Zero-install standalone archive.

### 🐧 Linux
Standalone Linux builds for x86_64 — extract and run on Ubuntu, Debian, Fedora, Arch, or openSUSE:
- **`KuroX-...-linux-x86_64.tar.gz`**: Standalone Linux bundle.

### 🍏 macOS
- **`KuroX-...-macos-universal.zip`**: Universal bundle for Apple Silicon (M-series) & Intel Macs. Unzip and drag `KuroX.app` to `/Applications`. Run `xattr -cr /Applications/KuroX.app` if macOS displays an open-source Gatekeeper prompt.

### 📱 iOS & iPadOS
- **`KuroX-...-ios-unsigned.ipa`**: Stripped lightweight IPA for sideloading via **AltStore**, **Sideloadly**, **TrollStore**, **Scarlet**, or **Feather**.

---

## 💻 Build on Your PC

Prefer to compile KuroX yourself instead of waiting for a release? You can build a native app on your own Windows, Linux, macOS, or Android machine.

### ⚡ One-command build

Paste this into your terminal (requires Git and Flutter 3.35.7; on Windows use Git Bash):

```bash
git clone https://github.com/Zcross091/KuroX.git && cd KuroX && flutter pub get && case "$(uname -s)" in Linux*) flutter build linux --release ;; Darwin*) flutter build macos --release ;; MINGW*|MSYS*|CYGWIN*) flutter build windows --release ;; *) echo "Unsupported OS — see the manual build targets below." ;; esac
```

Windows PowerShell:

```powershell
git clone https://github.com/Zcross091/KuroX.git; if ($?) { cd KuroX; flutter pub get; flutter build windows --release }
```

Android APKs:

```bash
git clone https://github.com/Zcross091/KuroX.git && cd KuroX && flutter pub get && flutter build apk --release --split-per-abi
```

The desktop output is written to `build/linux/x64/release/bundle`, `build/macos/Build/Products/Release/KuroX.app`, or `build/windows/x64/runner/Release`. Android APKs are written to `build/app/outputs/flutter-apk/`. Make sure the platform toolchain for your target is installed first.

If the build needs API keys, copy `keys.example.json` to `keys.json` and fill in your own credentials. Never commit `keys.json`.

For prerequisites and step-by-step manual instructions, see **[Building From Source](#-building-from-source)**.

---

## 🛠️ Building From Source

**Prerequisites**

- **Flutter 3.35.7** with **Dart 3.9.2** — the version pinned in [`.fvmrc`](.fvmrc). With [FVM](https://fvm.app/), run `fvm install` and prefix the commands below with `fvm`.
- **Java 21** for Android builds.
- **Android SDK** with **API level 36** (`compileSdk`/`targetSdk` = 36, `minSdk` = 24).
- The platform toolchain for any desktop target you build (for example, Visual Studio with the C++ desktop workload for Windows).

```bash
# Clone the repository
git clone https://github.com/Zcross091/KuroX.git
cd KuroX

# Fetch dependencies
flutter pub get

# Run on a connected device or the current desktop target
flutter run
```

**Run the same quality gate the release pipeline uses:**

```bash
# Static analysis (errors block a release)
flutter analyze --no-fatal-infos --no-fatal-warnings

# Unit tests
flutter test
```

Tests live in `test/` and cover the version comparator used by the in-app
updater, the release manifest parser, the stream-title cleaner, the season
resolver, and the shared formatting helpers. The GitHub Actions `Tests` workflow
runs them on every pull request, and `Release Build → quality-gate` runs them
before any release is published.

For a tour of the codebase, see **[docs/architecture.md](docs/architecture.md)** and
**[docs/modules.md](docs/modules.md)**; for the extension/source contract, see
**[docs/extensions.md](docs/extensions.md)**.

---

## ❓ FAQ

### What is KuroX?
KuroX is a free, open-source anime and manga client built with Flutter. It provides built-in streaming via the Public API (HiAnime, HStream) and MangaDex, offline downloads, and two-way progress sync with AniList, MyAnimeList, and Simkl.

### Is KuroX really free with no ads?
Yes. KuroX is licensed under GPL-3.0 — no subscriptions, paywalls, banner ads, popup ads, or tracking. The full source is public on GitHub.

### Which platforms does KuroX support?
Android phones and tablets, Android TV, Windows 10/11 (installer and portable), Linux (x86_64 bundle), macOS (universal Apple Silicon + Intel), and iOS/iPadOS via sideloading (AltStore, Sideloadly, TrollStore, Scarlet).

### Does KuroX support manga, manhua, and manhwa?
Yes. KuroX includes a built-in manga reader backed by MangaDex, offline chapter downloads, and reading-progress sync with AniList, MyAnimeList, and Simkl.

### Does KuroX support community extensions?
Yes. Install repositories for the **Aniyomi**, **CloudStream**, **Kotatsu**, **Mangayomi**, and **Sora** engines from **Settings → Extensions**. See **[docs/extensions.md](docs/extensions.md)** for the extension and source format.

### Is KuroX safe to download?
Yes. KuroX is fully open source under GPL-3.0, every stable release is built from public code by the release workflow, and downloads come directly from official GitHub Releases — no third-party mirrors or bundled installers.

### Why does Windows SmartScreen warn about the installer?
KuroX is free open-source software without a paid code-signing certificate, so Windows shows the standard "unrecognized app" notice. Click **More info → Run anyway**. The installer is the same verified build published on GitHub for every user.

### How do I install KuroX on Android TV?
Download the universal APK from the releases page and sideload it with a file-transfer app (such as Send Files to TV) or a USB drive.

---

## 🤝 Contributing

Contributions of all kinds are welcome — bug fixes, features, sources, and documentation. Please read **[CONTRIBUTING.md](CONTRIBUTING.md)** for the development setup, branching model, commit style, and pull-request checklist.

- Run `flutter analyze` and `flutter test` locally before opening a pull request.
- Pull requests target the `main` branch.
- Documentation- and CI-only changes do not trigger a release build.

---

## 👥 Contributors

Contributions are welcome! If you contribute code, bug fixes, or documentation, your name and avatar will be listed here.

<table>
  <tbody>
    <tr>
      <td align="center">
        <a href="https://github.com/roshancodespace">
          <img src="https://avatars.githubusercontent.com/u/230851258?v=4" width="64" alt="roshancodespace"/>
          <br />
          <sub><b>roshancodespace</b></sub>
        </a>
      </td>
      <td align="center">
        <a href="https://github.com/Darkx-dev">
          <img src="https://avatars.githubusercontent.com/u/130650239?v=4" width="64" alt="Darkx-dev"/>
          <br />
          <sub><b>Darkx-dev</b></sub>
        </a>
      </td>
      <td align="center">
        <a href="https://github.com/Zcross091">
          <img src="https://avatars.githubusercontent.com/u/126247344?v=4" width="64" alt="Zcross091"/>
          <br />
          <sub><b>Zcross091</b></sub>
        </a>
      </td>
      <td align="center">
        <a href="https://github.com/Shebyyy">
          <img src="https://avatars.githubusercontent.com/u/83452219?v=4" width="64" alt="Shebyyy"/>
          <br />
          <sub><b>Shebyyy</b></sub>
        </a>
      </td>
      <td align="center">
        <a href="https://github.com/DUke-io">
          <img src="https://avatars.githubusercontent.com/u/154890184?v=4" width="64" alt="StateCraft"/>
          <br />
          <sub><b>StateCraft</b></sub>
        </a>
      </td>
    </tr>
  </tbody>
</table>

---

## ⚖️ License

KuroX is free software released under the **GNU General Public License v3.0**. See [LICENSE](LICENSE) for the full text.

KuroX is a fork of the GPLv3-licensed [ShonenX](https://github.com/roshancodespace/ShonenX) project (forked September 2026). As a derivative work it remains under the GPLv3; contributions are accepted under the same license.

---

## 📄 Disclaimer

KuroX is a client application. It does not host, upload, or own any media. Metadata, synopses, and cover art are provided by AniList, MyAnimeList, and Simkl. Users are responsible for the sources and extensions they choose and for complying with local law and the terms of the services they use.

---

<div align="center">

**Developed by [Zcross091](https://github.com/Zcross091) and the community**

⭐ Star the project on GitHub to support active development!

</div>
