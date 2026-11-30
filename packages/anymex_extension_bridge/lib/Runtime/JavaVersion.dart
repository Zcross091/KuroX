/// Parsing helpers for `java -version` output.
///
/// Kept dependency-free (no Flutter, no `dart:io`) so the release gate can
/// unit-test it without booting a platform plugin.
library;

/// Returns the major version reported by `java -version`, or `null` when the
/// output does not contain a recognisable version string.
///
/// Handles both legacy and modern formats:
///
/// ```text
/// java version "1.8.0_411"            -> 8
/// openjdk version "17.0.12" 2024-07-16 -> 17
/// openjdk version "21.0.4" 2024-07-16  -> 21
/// ```
int? parseJavaMajorVersion(String output) {
  final match = RegExp(r'version\s+"(\d+)(?:\.(\d+))?').firstMatch(output);
  if (match == null) return null;

  final first = int.tryParse(match.group(1) ?? '');
  if (first == null) return null;

  // Legacy versions are `1.<major>.<minor>`, everything from Java 9 on is
  // `<major>.<minor>.<patch>`.
  if (first == 1) return int.tryParse(match.group(2) ?? '');
  return first;
}
