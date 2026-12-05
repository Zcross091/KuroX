import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/core/updates/version_compare.dart';

void main() {
  group('compareVersions', () {
    test('detects a newer patch release', () {
      expect(compareVersions('v2.1.38', '2.1.24+1'), 1);
    });

    test('detects an older release', () {
      expect(compareVersions('v2.0.9', '2.1.0'), -1);
    });

    test('treats identical tags as equal', () {
      expect(compareVersions('v2.1.24+1', '2.1.24+1'), 0);
    });

    test('ignores a leading "v" and surrounding whitespace', () {
      expect(compareVersions('  V2.1.38  ', '2.1.38'), 0);
    });

    test('compares major and minor numerically, not lexicographically', () {
      expect(compareVersions('v2.10.0', '2.9.9'), 1);
      expect(compareVersions('v2.9.9', '2.10.0'), -1);
    });

    test('missing segments default to zero', () {
      expect(compareVersions('v2.1', '2.1.0'), 0);
      expect(compareVersions('v2', '2.0.0'), 0);
    });

    test('a final release outranks a pre-release of the same version', () {
      expect(compareVersions('v2.1.39', '2.1.39-alpha.1'), 1);
    });

    test('a pre-release is older than the final release', () {
      expect(compareVersions('v2.1.39-alpha.1', '2.1.39'), -1);
    });

    test('compares pre-release numbers numerically', () {
      expect(compareVersions('v2.1.39-alpha.10', '2.1.39-alpha.9'), 1);
      expect(compareVersions('v2.1.39-alpha.2', '2.1.39-alpha.10'), -1);
    });

    test('compares non-numeric pre-release identifiers lexicographically', () {
      expect(compareVersions('v2.1.39-beta', '2.1.39-alpha'), greaterThan(0));
    });

    test('uses the build number to break a tie', () {
      expect(compareVersions('v2.1.24+2', '2.1.24+1'), 1);
      expect(compareVersions('v2.1.24+1', '2.1.24+2'), -1);
    });
  });
}
