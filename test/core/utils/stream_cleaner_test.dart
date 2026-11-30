import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/core/utils/stream_cleaner.dart';

void main() {
  group('StreamCleaner.extractResolution', () {
    test('defaults to Auto for null or blank input', () {
      expect(StreamCleaner.extractResolution(null), 'Auto');
      expect(StreamCleaner.extractResolution('   '), 'Auto');
      expect(StreamCleaner.extractResolution('auto'), 'Auto');
    });

    test('maps common resolution labels', () {
      expect(StreamCleaner.extractResolution('4K'), '4K');
      expect(StreamCleaner.extractResolution('2160p'), '4K');
      expect(StreamCleaner.extractResolution('1080p'), '1080p');
      expect(StreamCleaner.extractResolution('FHD'), '1080p');
      expect(StreamCleaner.extractResolution('720'), '720p');
      expect(StreamCleaner.extractResolution('480p'), '480p');
    });
  });

  group('StreamCleaner.extractSize', () {
    test('returns null when no size is present', () {
      expect(StreamCleaner.extractSize('Vidcloud 1080p'), isNull);
      expect(StreamCleaner.extractSize(null), isNull);
    });

    test('extracts a bracketed file size', () {
      expect(StreamCleaner.extractSize('[13.13 GB]'), '13.13 GB');
    });

    test('extracts a non-bracketed file size', () {
      expect(StreamCleaner.extractSize('720p 245.5 MB'), '245.5 MB');
    });
  });

  group('StreamCleaner.isBloated', () {
    test('accepts a clean short title', () {
      expect(StreamCleaner.isBloated('Attack on Titan'), isFalse);
    });

    test('rejects release-style file names', () {
      expect(
        StreamCleaner.isBloated('Attack.on.Titan.S04E01.1080p.WEB-DL.x264-GROUP.mkv'),
        isTrue,
      );
    });

    test('rejects very long strings', () {
      expect(StreamCleaner.isBloated('x' * 60), isTrue);
    });
  });

  group('StreamCleaner.extractServer', () {
    test('combines provider and bracketed server name', () {
      expect(StreamCleaner.extractServer('HubCloud[Server 1]'), 'HubCloud [Server 1]');
    });

    test('extracts a delimiter separated provider name', () {
      expect(StreamCleaner.extractServer('Vidcloud - 1080p'), 'Vidcloud');
    });

    test('returns null when nothing server-like is present', () {
      expect(StreamCleaner.extractServer('1080p'), isNull);
    });
  });
}
