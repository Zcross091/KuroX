/// Pure decision logic for the AnymeX runtime startup update prompt.
library;

import 'package:shonenx/core/updates/version_compare.dart';

/// The GitHub API tag for the latest AnymeX runtime release.
const String runtimeLatestReleaseUrl =
    'https://api.github.com/repos/RyanYuuki/AnymeXExtensionRuntimeBridge/releases/latest';

/// Normalises a release tag to the bare version string used in metadata.json.
String normaliseRuntimeTag(String? tag) => (tag ?? '')
    .trim()
    .replaceFirst(RegExp(r'^v', caseSensitive: false), '');

/// Returns the latest version (without a leading `v`) when the installed
/// runtime is behind it, otherwise `null`.
///
/// An empty or unknown installed version is deliberately treated as "no
/// update". A runtime backed by system Java has no downloaded version file,
/// so treating it as version `''` used to produce a repeating "update
/// available" popup on every launch.
String? runtimeUpdateTag(String installedVersion, String? latestTag) {
  final latest = normaliseRuntimeTag(latestTag);
  if (latest.isEmpty) return null;

  final installed = installedVersion.trim();
  if (installed.isEmpty) return null;

  return compareVersions(latest, installed) > 0 ? latest : null;
}
