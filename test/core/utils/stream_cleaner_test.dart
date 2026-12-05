import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/core/utils/stream_cleaner.dart';

void main() {
  group('StreamCleaner.isBloated', () {
    test('returns false for clean titles under 50 chars without noise', () {
      expect(StreamCleaner.isBloated('Anime Title'), isFalse);
      expect(StreamCleaner.isBloated('[1080p] Anime Title'), isFalse);
      expect(StreamCleaner.isBloated('Anime Title (720p)'), isFalse);
      expect(StreamCleaner.isBloated('[SubsPlease] Anime Title'), isFalse);
      expect(StreamCleaner.isBloated('Anime Title [1.5GB]'), isFalse);
      expect(StreamCleaner.isBloated('Anime Title [AAC 2.0]'), isFalse);
      expect(StreamCleaner.isBloated(''), isFalse);
    });

    test('accepts a clean short title', () {
      expect(StreamCleaner.isBloated('Attack on Titan'), isFalse);
    });

    test('returns true for titles with file extension indicators', () {
      expect(StreamCleaner.isBloated('anime title mkv 1234567890'), isTrue);
      expect(StreamCleaner.isBloated('Show.m3u8 Episode 1'), isTrue);
    });

    test('returns true for titles with domain patterns', () {
      expect(StreamCleaner.isBloated('anime.example.com 1234'), isTrue);
    });

    test('returns true for titles with release tags', () {
      expect(StreamCleaner.isBloated('Show S01E01 1080p WEB-DL H.264'), isTrue);
      expect(StreamCleaner.isBloated('Show 2160p BluRay DDP5.1'), isTrue);
    });

    test('returns true for titles over 50 chars', () {
      expect(
        StreamCleaner.isBloated('This Is A Very Long Anime Title That Exceeds Fifty Characters'),
        isTrue,
      );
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

    test('returns true for double-dot release naming', () {
      expect(StreamCleaner.isBloated('Show.Name.E01.1080p'), isTrue);
    });
  });

  group('StreamCleaner.extractResolution', () {
    test('returns Auto for null or empty', () {
      expect(StreamCleaner.extractResolution(null), equals('Auto'));
      expect(StreamCleaner.extractResolution(''), equals('Auto'));
    });

    test('defaults to Auto for null or blank input', () {
      expect(StreamCleaner.extractResolution('   '), equals('Auto'));
    });

    test('normalizes auto aliases', () {
      expect(StreamCleaner.extractResolution('auto'), equals('Auto'));
      expect(StreamCleaner.extractResolution('AUTO'), equals('Auto'));
    });

    test('maps common resolution labels', () {
      expect(StreamCleaner.extractResolution('4K'), equals('4K'));
      expect(StreamCleaner.extractResolution('2160p'), equals('4K'));
      expect(StreamCleaner.extractResolution('1080p'), equals('1080p'));
      expect(StreamCleaner.extractResolution('FHD'), equals('1080p'));
      expect(StreamCleaner.extractResolution('720'), equals('720p'));
      expect(StreamCleaner.extractResolution('480p'), equals('480p'));
    });

    test('extracts direct resolution tokens', () {
      expect(StreamCleaner.extractResolution('1080p'), equals('1080p'));
      expect(StreamCleaner.extractResolution('720p'), equals('720p'));
      expect(StreamCleaner.extractResolution('4K'), equals('4K'));
      expect(StreamCleaner.extractResolution('4k'), equals('4K'));
      expect(StreamCleaner.extractResolution('1440'), equals('1440p'));
      expect(StreamCleaner.extractResolution('2160'), equals('4K'));
      expect(StreamCleaner.extractResolution('fhd'), equals('1080p'));
      expect(StreamCleaner.extractResolution('hd'), equals('720p'));
      expect(StreamCleaner.extractResolution('sd'), equals('480p'));
    });

    test('extracts resolution in brackets or parentheses', () {
      expect(StreamCleaner.extractResolution('[1080p] Title'), equals('1080p'));
      expect(StreamCleaner.extractResolution('Title (720p)'), equals('720p'));
      expect(StreamCleaner.extractResolution('(4K) Title'), equals('4K'));
    });

    test('extracts word-boundary resolution', () {
      expect(StreamCleaner.extractResolution('Title 1080p'), equals('1080p'));
      expect(StreamCleaner.extractResolution('1080p Title'), equals('1080p'));
    });

    test('extracts embedded numeric resolutions via dot/underscore separators', () {
      expect(StreamCleaner.extractResolution('Show.1080.Show'), equals('1080p'));
      expect(StreamCleaner.extractResolution('Show-2160-x'), equals('4K'));
      expect(StreamCleaner.extractResolution('Title_720_end'), equals('720p'));
    });

    test('passes through short unknown labels', () {
      expect(StreamCleaner.extractResolution('Unknown'), equals('Unknown'));
      expect(StreamCleaner.extractResolution('Source'), equals('Source'));
    });

    test('returns Auto when no resolution found', () {
      expect(StreamCleaner.extractResolution('Clean Title'), equals('Auto'));
      expect(StreamCleaner.extractResolution('Title 1920x1080'), equals('Auto'));
    });
  });

  group('StreamCleaner.extractSize', () {
    test('extracts size in GB', () {
      expect(StreamCleaner.extractSize('Title [1.5GB]'), equals('1.5GB'));
      expect(StreamCleaner.extractSize('Title (2GB)'), equals('2GB'));
    });

    test('extracts size in MB', () {
      expect(StreamCleaner.extractSize('Title [500MB]'), equals('500MB'));
      expect(StreamCleaner.extractSize('Title (100MB)'), equals('100MB'));
    });

    test('extracts size in KB', () {
      expect(StreamCleaner.extractSize('Title [200KB]'), equals('200KB'));
    });

    test('is case insensitive and accepts bare units', () {
      expect(StreamCleaner.extractSize('1.5gb'), equals('1.5gb'));
      expect(StreamCleaner.extractSize('show 2GB file'), equals('2GB'));
    });

    test('returns null when no size is present', () {
      expect(StreamCleaner.extractSize('Vidcloud 1080p'), isNull);
      expect(StreamCleaner.extractSize(null), isNull);
    });

    test('returns null when no size found', () {
      expect(StreamCleaner.extractSize('Clean Title'), isNull);
      expect(StreamCleaner.extractSize(''), isNull);
    });

    test('extracts a bracketed file size', () {
      expect(StreamCleaner.extractSize('[13.13 GB]'), equals('13.13 GB'));
    });

    test('extracts a non-bracketed file size', () {
      expect(StreamCleaner.extractSize('720p 245.5 MB'), equals('245.5 MB'));
    });
  });

  group('StreamCleaner.extractServer', () {
    test('extracts bracketed server names', () {
      expect(StreamCleaner.extractServer('[SubsPlease] Anime'), equals('SubsPlease'));
      expect(StreamCleaner.extractServer('[Erai-raws] Anime'), equals('Erai-raws'));
    });

    test('combines provider and bracketed server name', () {
      expect(StreamCleaner.extractServer('HubCloud[Server 1]'), equals('HubCloud [Server 1]'));
    });

    test('returns the prefix for dash and pipe separators', () {
      expect(StreamCleaner.extractServer('Anime - SubsPlease'), equals('Anime'));
      expect(StreamCleaner.extractServer('Anime | SubsPlease'), equals('Anime'));
    });

    test('extracts a delimiter separated provider name', () {
      expect(StreamCleaner.extractServer('Vidcloud - 1080p'), equals('Vidcloud'));
    });

    test('recognizes known host names', () {
      expect(StreamCleaner.extractServer('Vidcloud [1080p]'), equals('Vidcloud'));
      expect(StreamCleaner.extractServer('StreamTape link'), equals('StreamTape'));
    });

    test('extracts provider [inside] composites', () {
      expect(
        StreamCleaner.extractServer('V-Cloud[FSL Server]'),
        equals('V-Cloud [FSL Server]'),
      );
    });

    test('extracts Server N naming', () {
      expect(StreamCleaner.extractServer('Server 1 : 1080p'), equals('Server 1'));
    });

    test('returns null when no server found', () {
      expect(StreamCleaner.extractServer('Clean Title'), isNull);
      expect(StreamCleaner.extractServer('(HorribleSubs) Anime'), isNull);
      expect(StreamCleaner.extractServer(''), isNull);
    });

    test('returns null when nothing server-like is present', () {
      expect(StreamCleaner.extractServer('1080p'), isNull);
    });
  });

  group('StreamCleaner.extractAudioCodec', () {
    test('extracts AAC codec', () {
      expect(StreamCleaner.extractAudioCodec('Title [AAC 2.0]'), equals('AAC 2.0'));
      expect(StreamCleaner.extractAudioCodec('Title (AAC)'), equals('AAC'));
    });

    test('extracts audio channels and Atmos', () {
      expect(StreamCleaner.extractAudioCodec('Title [5.1]'), equals('5.1'));
      expect(StreamCleaner.extractAudioCodec('Atmos show'), equals('Atmos'));
    });

    test('extracts video codec and metadata tokens', () {
      expect(StreamCleaner.extractAudioCodec('H.265 10bit'), equals('H.265'));
      expect(StreamCleaner.extractAudioCodec('Dolby Vision'), equals('Dolby Vision'));
      expect(StreamCleaner.extractAudioCodec('Atmos H.265'), equals('Atmos H.265'));
    });

    test('returns null when no codec found', () {
      expect(StreamCleaner.extractAudioCodec('Title [FLAC]'), isNull);
      expect(StreamCleaner.extractAudioCodec('Title [Dolby Digital]'), isNull);
      expect(StreamCleaner.extractAudioCodec('Title (DTS-HD)'), isNull);
      expect(StreamCleaner.extractAudioCodec('Clean Title'), isNull);
      expect(StreamCleaner.extractAudioCodec(''), isNull);
    });
  });

  group('StreamCleaner.cleanStreamTitle', () {
    test('preserves clean short titles', () {
      expect(
        StreamCleaner.cleanStreamTitle('Clean Anime Title'),
        equals('Clean Anime Title'),
      );
    });

    test('returns Auto for empty or auto input', () {
      expect(StreamCleaner.cleanStreamTitle(null), equals('Auto'));
      expect(StreamCleaner.cleanStreamTitle(''), equals('Auto'));
      expect(StreamCleaner.cleanStreamTitle('auto'), equals('Auto'));
    });

    test('appends explicit size when not already present', () {
      expect(
        StreamCleaner.cleanStreamTitle('Anime Title', explicitSize: '2GB'),
        equals('Anime Title (2GB)'),
      );
      expect(
        StreamCleaner.cleanStreamTitle('Anime Title (2GB)', explicitSize: '2GB'),
        equals('Anime Title (2GB)'),
      );
    });

    test('composes server composite for bloated titles', () {
      // Bloated: double-dot release naming
      const input = 'Show.Name.E01.1080p.Vidcloud';
      final result = StreamCleaner.cleanStreamTitle(input);
      expect(result, isNot(equals(input)));
      expect(result, contains('1080p'));
      expect(result, contains('Vidcloud'));
    });

    test('strips noise as a last resort', () {
      // Over 50 chars with a domain → bloated, no recognizable composite parts
      const input = 'https-watch.example-site.com/some-very-long-show-title.mkv';
      final result = StreamCleaner.cleanStreamTitle(input);
      expect(result, isNot(contains('.mkv')));
      expect(result, isNot(contains('example-site.com')));
      expect(result.length, lessThanOrEqualTo(35));
    });
  });

  group('StreamCleaner.sanitizeDefaultQuality', () {
    test('returns sanitized quality string', () {
      expect(StreamCleaner.sanitizeDefaultQuality('1080p'), equals('1080p'));
      expect(StreamCleaner.sanitizeDefaultQuality('720p'), equals('720p'));
      expect(StreamCleaner.sanitizeDefaultQuality('4K'), equals('4K'));
      expect(StreamCleaner.sanitizeDefaultQuality('auto'), equals('Auto'));
      expect(StreamCleaner.sanitizeDefaultQuality(null), equals('Auto'));
    });

    test('passes through short custom labels', () {
      expect(StreamCleaner.sanitizeDefaultQuality('Unknown'), equals('Unknown'));
      expect(StreamCleaner.sanitizeDefaultQuality('Source'), equals('Source'));
    });

    test('returns Auto for unknown long labels', () {
      expect(
        StreamCleaner.sanitizeDefaultQuality('This is not a quality'),
        equals('Auto'),
      );
    });
  });
}
