# Contributing to KuroX

Thanks for taking the time to contribute! This guide covers the development
setup, the branch/commit workflow, and the checks every pull request must pass.

By participating you agree to keep discussion respectful and constructive. For
real-time help, join the [Discord community](https://discord.gg/c2ZD8yEs4D).

---

## Development setup

**Toolchain** (matches the release pipeline):

| Tool | Version |
| :--- | :--- |
| Flutter | **3.35.7** (stable) |
| Dart | **3.9.2** |
| Java | **21** |
| Android SDK | **API 36** (`minSdk` 24) |

The Flutter version is pinned in [`.fvmrc`](.fvmrc). If you use
[FVM](https://fvm.app/), run `fvm install` and prefix commands with `fvm`.

```bash
# 1. Clone your fork
git clone https://github.com/<you>/KuroX.git
cd KuroX

# 2. Pull the vendored submodule used by the comments feature
git submodule update --init --recursive packages/commentum_client

# 3. Fetch Dart/Flutter dependencies
flutter pub get

# 4. Run the app on a connected device or the current desktop target
flutter run
```

Desktop builds need the platform toolchain for the target (for example, Visual
Studio with the C++ desktop workload on Windows).

---

## Project layout

```
lib/
  core/          # shared infrastructure: HTTP, routing, security, utilities
  features/      # feature-first modules (player, discovery, tracking, â€¦)
  shared/        # cross-feature models and widgets
  source_engine/ # built-in sources + unified source abstraction
packages/
  anymex_extension_bridge/  # runtime bridge for community extensions
  commentum_client/         # comments client (git submodule)
test/            # unit tests for the release gate
scripts/         # CI helpers (test summary, README status block)
docs/            # architecture, modules, and extension format docs
```

See [`docs/architecture.md`](docs/architecture.md) and
[`docs/modules.md`](docs/modules.md) for a deeper tour.

---

## Branching model

1. Fork the repository and create a topic branch from **`main`**:
   `git checkout -b fix/anilist-token-refresh`
2. Use a short, descriptive prefix: `feat/`, `fix/`, `docs/`, `chore/`, `refactor/`.
3. Keep pull requests focused â€” one logical change per PR.
4. Rebase on `main` before requesting review; avoid merge commits in the branch.

---

## Commit messages

Use [Conventional Commits](https://www.conventionalcommits.org/):

```
feat(player): add subtitle delay controls
fix(tracking): refresh AniList token before sync
docs(extensions): document repository manifest
chore(ci): cache Flutter SDK
```

Common types: `feat`, `fix`, `docs`, `refactor`, `perf`, `test`, `build`, `ci`,
`chore`.

---

## Quality gate

Every pull request must pass the same checks the release pipeline runs:

```bash
# Static analysis â€” errors are blocking
flutter analyze --no-fatal-infos --no-fatal-warnings

# Unit tests
flutter test
```

- Analyze must report **0 errors**.
- All tests must pass.
- Add tests under `test/` for new logic where practical.

The `Tests` GitHub Actions workflow runs on every pull request, and the
`Release Build â†’ quality-gate` job re-runs both before any release is published.

---

## Pull requests

- Target the **`main`** branch.
- Fill in the pull-request template: summary, type of change, platforms tested,
  and testing notes.
- Include screenshots or a short recording for UI changes.
- Link related issues (e.g. `Closes #123`).
- Make sure CI is green before requesting review.

Documentation- and CI-only changes do not trigger a release build.

---

## Adding a source or extension

Content providers come in two flavours:

- **Built-in native sources** live under `lib/source_engine/inbuilt_sources/`.
- **Community extensions** are authored per engine and published as a
  repository; see [`docs/extensions.md`](docs/extensions.md) for the manifest
  schema, the `Source`/`Video` data contract, and the `SourceMethods` interface.

To propose a repository for the curated defaults, add an entry to
`bundledRepositories` in `kurox_repository.json`.

---

## License

KuroX is released under the **GNU General Public License v3.0**
(see [LICENSE](LICENSE)). By submitting a contribution you agree that it is
licensed under the same terms.

