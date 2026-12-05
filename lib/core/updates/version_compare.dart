/// Semantic version comparison used by the in-app updater.
///
/// Kept as a standalone, dependency-free function so the release gate can
/// unit-test it without booting Flutter, Riverpod, or the network stack.
library;

/// Compares a remote release [tag] (e.g. `v2.1.38`, `2.1.39-alpha.2+7`)
/// against the currently installed [currentVersion].
///
/// Returns:
/// * `1` when [tag] is newer than [currentVersion] (an update is available),
/// * `-1` when [tag] is older,
/// * `0` when both refer to the same build.
///
/// Rules, in order:
/// 1. A leading `v` and surrounding whitespace are ignored.
/// 2. Major, minor and patch are compared numerically.
/// 3. A final release outranks a pre-release of the same base version.
/// 4. Pre-release identifiers are compared segment by segment (numeric when
///    both sides are numeric, lexicographic otherwise).
/// 5. `+build` numbers break remaining ties.
int compareVersions(String tag, String currentVersion) {
  final cleanTag = tag.trim().replaceFirst(RegExp(r'^v', caseSensitive: false), '');
  final cleanCurrent = currentVersion
      .trim()
      .replaceFirst(RegExp(r'^v', caseSensitive: false), '');

  // Extract build numbers (+number) if present.
  final tagBuildIndex = cleanTag.indexOf('+');
  final currentBuildIndex = cleanCurrent.indexOf('+');

  final tagNoBuild =
      tagBuildIndex != -1 ? cleanTag.substring(0, tagBuildIndex) : cleanTag;
  final currentNoBuild = currentBuildIndex != -1
      ? cleanCurrent.substring(0, currentBuildIndex)
      : cleanCurrent;

  final tagBuildStr =
      tagBuildIndex != -1 ? cleanTag.substring(tagBuildIndex + 1) : '';
  final currentBuildStr = currentBuildIndex != -1
      ? cleanCurrent.substring(currentBuildIndex + 1)
      : '';

  final tagParts = tagNoBuild.split('-');
  final currentParts = currentNoBuild.split('-');

  final tagNums = tagParts[0].split('.').map((e) => int.tryParse(e) ?? 0).toList();
  final currentNums =
      currentParts[0].split('.').map((e) => int.tryParse(e) ?? 0).toList();

  for (var i = 0; i < 3; i++) {
    final a = i < tagNums.length ? tagNums[i] : 0;
    final b = i < currentNums.length ? currentNums[i] : 0;
    if (a > b) return 1;
    if (a < b) return -1;
  }

  // Main major.minor.patch versions are equal. Check pre-release identifiers.
  final tagPre = tagParts.length > 1 ? tagParts.sublist(1).join('-') : '';
  final currentPre =
      currentParts.length > 1 ? currentParts.sublist(1).join('-') : '';

  // If the remote release is final but the local build is a pre-release of the
  // same version, the remote is newer.
  if (tagPre.isEmpty && currentPre.isNotEmpty) return 1;
  // If the remote is a pre-release but the local build is final, local wins.
  if (tagPre.isNotEmpty && currentPre.isEmpty) return -1;

  if (tagPre.isNotEmpty && currentPre.isNotEmpty) {
    final tagSegments = tagPre.split('.');
    final currentSegments = currentPre.split('.');
    final len = tagSegments.length > currentSegments.length
        ? tagSegments.length
        : currentSegments.length;
    for (var i = 0; i < len; i++) {
      final segA = i < tagSegments.length ? tagSegments[i] : '';
      final segB = i < currentSegments.length ? currentSegments[i] : '';
      final numA = int.tryParse(segA);
      final numB = int.tryParse(segB);
      if (numA != null && numB != null) {
        if (numA > numB) return 1;
        if (numA < numB) return -1;
      } else {
        final cmp = segA.compareTo(segB);
        if (cmp != 0) return cmp;
      }
    }
  }

  // Check build number (+number) when versions and pre-releases are identical.
  final tagBuild = int.tryParse(tagBuildStr) ?? 0;
  final currentBuild = int.tryParse(currentBuildStr) ?? 0;
  if (tagBuild > currentBuild) return 1;
  if (tagBuild < currentBuild) return -1;

  return 0;
}
