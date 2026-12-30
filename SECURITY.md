# Security Policy

## Supported Versions

Only the **latest stable release** of KuroX receives security fixes. Please make
sure you are on the newest version before reporting an issue — see the
[Releases page](https://github.com/Zcross091/KuroX/releases/latest).

## Reporting a Vulnerability

**Please do not open a public issue for security problems.**

Use GitHub's private vulnerability reporting instead:

1. Open the repository's **[Security tab](https://github.com/Zcross091/KuroX/security)**
2. Click **Report a vulnerability** (direct link:
   [new advisory](https://github.com/Zcross091/KuroX/security/advisories/new))
3. Describe the issue, the steps to reproduce it, and the affected version/platform.

If private reporting is unavailable, contact the maintainer privately (see the
GitHub profile [@Zcross091](https://github.com/Zcross091)) before disclosing
anything publicly.

### What to include

- Affected version (and platform: Android, Windows, Linux, macOS, iOS)
- Steps to reproduce, or a proof-of-concept
- Impact: what an attacker could read, change, or break
- Any suggested fix (optional)

### What to expect

- Acknowledgement as soon as possible — typically within a few days
- A fix released in the next stable build, with credit in the advisory and
  release notes unless you prefer to stay anonymous
- Please allow time for a fix before public disclosure

## Scope

**In scope**

- The KuroX application code in this repository (Android, desktop, iOS)
- The release workflow and update mechanism (`.github/workflows/`)
- The documentation website (`index.html`, `download.html`, `main.js`, …)

**Out of scope**

- Vulnerabilities in third-party **community extensions or sources** — report
  those to their respective authors
- Vulnerabilities in third-party services KuroX talks to (AniList, MyAnimeList,
  Simkl, MangaDex, HiAnime, HStream, …)
- Missing security headers or SPF/DMARC on unrelated domains
- Results from automated scanners without a demonstrated impact

## Safe Downloading

Official KuroX builds are published **only** on the
[GitHub Releases page](https://github.com/Zcross091/KuroX/releases) and linked
from the [official website](https://zcross091.github.io/KuroX/). We do not
distribute through third-party APK mirrors. If you find KuroX binaries hosted
elsewhere claiming to be official, treat them as untrusted and let us know.
