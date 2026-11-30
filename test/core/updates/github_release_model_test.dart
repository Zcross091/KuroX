import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/core/updates/models/github_release.dart';

void main() {
  group('ReleaseAsset.fromJson', () {
    test('reads name, download url and size', () {
      final asset = ReleaseAsset.fromJson({
        'name': 'KuroX-v2.1.38-android-arm64-v8a.apk',
        'browser_download_url':
            'https://github.com/Zcross091/KuroX/releases/download/v2.1.38/KuroX-v2.1.38-android-arm64-v8a.apk',
        'size': 52428800,
      });

      expect(asset.name, 'KuroX-v2.1.38-android-arm64-v8a.apk');
      expect(asset.downloadUrl, contains('releases/download/v2.1.38'));
      expect(asset.size, 52428800);
    });

    test('falls back to safe defaults when fields are missing', () {
      final asset = ReleaseAsset.fromJson({});

      expect(asset.name, '');
      expect(asset.downloadUrl, '');
      expect(asset.size, 0);
    });
  });

  group('GitHubRelease.fromJson', () {
    test('parses a full release payload', () {
      final release = GitHubRelease.fromJson({
        'id': 42,
        'tag_name': 'v2.1.38',
        'name': 'KuroX v2.1.38',
        'body': 'Release notes',
        'prerelease': false,
        'draft': false,
        'published_at': '2026-11-30T09:00:00Z',
        'html_url': 'https://github.com/Zcross091/KuroX/releases/tag/v2.1.38',
        'assets': [
          {
            'name': 'KuroX-v2.1.38-windows-setup.exe',
            'browser_download_url': 'https://example.test/setup.exe',
            'size': 1024,
          },
        ],
      });

      expect(release.id, 42);
      expect(release.tagName, 'v2.1.38');
      expect(release.name, 'KuroX v2.1.38');
      expect(release.body, 'Release notes');
      expect(release.prerelease, isFalse);
      expect(release.draft, isFalse);
      expect(release.publishedAt.toUtc().year, 2026);
      expect(release.publishedAt.toUtc().month, 11);
      expect(release.publishedAt.toUtc().day, 30);
      expect(release.assets, hasLength(1));
      expect(release.assets.single.size, 1024);
    });

    test('uses the tag name when the release name is missing', () {
      final release = GitHubRelease.fromJson({'tag_name': 'v9.9.9'});

      expect(release.name, 'v9.9.9');
    });

    test('supplies defaults for an empty payload', () {
      final release = GitHubRelease.fromJson({});

      expect(release.id, 0);
      expect(release.tagName, '');
      expect(release.name, 'New Release');
      expect(release.body, 'No release notes provided.');
      expect(release.prerelease, isFalse);
      expect(release.draft, isFalse);
      expect(release.assets, isEmpty);
    });

    test('falls back to created_at when published_at is absent', () {
      final release = GitHubRelease.fromJson({
        'created_at': '2025-01-02T03:04:05Z',
      });

      expect(release.publishedAt.toUtc().year, 2025);
      expect(release.publishedAt.toUtc().month, 1);
      expect(release.publishedAt.toUtc().day, 2);
    });
  });
}
