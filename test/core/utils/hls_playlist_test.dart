import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/core/utils/hls_playlist.dart';

const _base = 'https://example.test/show/index.m3u8';

String _master(String body) => '#EXTM3U\n$body';

void main() {
  group('parseHlsAttributeList', () {
    test('parses quoted values containing commas', () {
      final attrs = parseHlsAttributeList(
        'BANDWIDTH=1280000,CODECS="avc1.4d401f,mp4a.40.2",RESOLUTION=1280x720',
      );
      expect(attrs['BANDWIDTH'], '1280000');
      expect(attrs['CODECS'], 'avc1.4d401f,mp4a.40.2');
      expect(attrs['RESOLUTION'], '1280x720');
    });

    test('parses single and double quoted attribute values', () {
      final attrs = parseHlsAttributeList(
        "TYPE=AUDIO,GROUP-ID=\"aud\",NAME=\"English\",LANGUAGE=\"en\"",
      );
      expect(attrs['TYPE'], 'AUDIO');
      expect(attrs['GROUP-ID'], 'aud');
      expect(attrs['NAME'], 'English');
      expect(attrs['LANGUAGE'], 'en');
    });
  });

  group('HlsMasterPlaylist.looksLikeMaster', () {
    test('is true for a multivariant playlist', () {
      expect(
        HlsMasterPlaylist.looksLikeMaster(
          _master(
            '#EXT-X-STREAM-INF:BANDWIDTH=1000,RESOLUTION=640x360\n'
            '360.m3u8\n',
          ),
        ),
        isTrue,
      );
    });

    test('is false for a media playlist', () {
      expect(
        HlsMasterPlaylist.looksLikeMaster(
          '#EXTM3U\n#EXTINF:6.0,\nseg0.ts\n#EXTINF:6.0,\nseg1.ts\n',
        ),
        isFalse,
      );
    });
  });

  group('parseHlsMasterPlaylist', () {
    test('returns null for a media playlist', () {
      final playlist = parseHlsMasterPlaylist(
        '#EXTM3U\n#EXTINF:6.0,\nseg0.ts\n',
        Uri.parse(_base),
      );
      expect(playlist, isNull);
    });

    test('parses variants, resolution and audio group', () {
      final playlist = parseHlsMasterPlaylist(
        _master(
          '#EXT-X-STREAM-INF:BANDWIDTH=1280000,RESOLUTION=640x360,AUDIO="aud"\n'
          '360p/index.m3u8\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=2560000,RESOLUTION=1280x720,AUDIO="aud"\n'
          '720p/index.m3u8\n'
          '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aud",NAME="English",'
          'DEFAULT=YES,AUTOSELECT=YES,LANGUAGE="en",URI="audio/en.m3u8"\n',
        ),
        Uri.parse(_base),
      );

      expect(playlist, isNotNull);
      expect(playlist!.variants, hasLength(2));
      expect(playlist.variants.first.width, 640);
      expect(playlist.variants.first.height, 360);
      expect(playlist.variants.first.bandwidth, 1280000);
      expect(playlist.variants.first.audioGroupId, 'aud');
      expect(
        playlist.variants.first.uri,
        'https://example.test/show/360p/index.m3u8',
      );

      expect(playlist.audioRenditions, hasLength(1));
      final rendition = playlist.audioRenditions.single;
      expect(rendition.groupId, 'aud');
      expect(rendition.language, 'en');
      expect(rendition.isDefault, isTrue);
      expect(
        rendition.uri,
        'https://example.test/show/audio/en.m3u8',
      );
    });

    test('ignores subtitle and caption renditions', () {
      final playlist = parseHlsMasterPlaylist(
        _master(
          '#EXT-X-MEDIA:TYPE=SUBTITLES,GROUP-ID="subs",NAME="English",'
          'URI="subs/en.m3u8"\n'
          '#EXT-X-MEDIA:TYPE=CLOSED-CAPTIONS,GROUP-ID="cc",NAME="CC1"\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=1000\n'
          'v.m3u8\n',
        ),
        Uri.parse(_base),
      );
      expect(playlist, isNotNull);
      expect(playlist!.audioRenditions, isEmpty);
    });
  });

  group('selectBestVariant', () {
    test('prefers a muxed variant over a higher-resolution silent one', () {
      final playlist = parseHlsMasterPlaylist(
        _master(
          '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aud",NAME="English",'
          'DEFAULT=YES,URI="audio/en.m3u8"\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=9000000,RESOLUTION=1920x1080,AUDIO="aud"\n'
          '1080.m3u8\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=2500000,RESOLUTION=1280x720\n'
          '720-muxed.m3u8\n',
        ),
        Uri.parse(_base),
      );

      final variant = playlist!.selectBestVariant();
      expect(variant, isNotNull);
      expect(variant!.height, 720);
      expect(variant.audioGroupId, isNull);
      expect(variant.uri, 'https://example.test/show/720-muxed.m3u8');
    });

    test('picks the highest quality when every variant is muxed', () {
      final playlist = parseHlsMasterPlaylist(
        _master(
          '#EXT-X-STREAM-INF:BANDWIDTH=1000000,RESOLUTION=640x360\n'
          '360.m3u8\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=4000000,RESOLUTION=1920x1080\n'
          '1080.m3u8\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=2000000,RESOLUTION=1280x720\n'
          '720.m3u8\n',
        ),
        Uri.parse(_base),
      );

      final variant = playlist!.selectBestVariant();
      expect(variant!.uri, 'https://example.test/show/1080.m3u8');
    });

    test('falls back to the highest quality when audio is always separate',
        () {
      final playlist = parseHlsMasterPlaylist(
        _master(
          '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aud",NAME="English",'
          'DEFAULT=YES,URI="audio/en.m3u8"\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=1000000,RESOLUTION=640x360,AUDIO="aud"\n'
          '360.m3u8\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=4000000,RESOLUTION=1920x1080,AUDIO="aud"\n'
          '1080.m3u8\n',
        ),
        Uri.parse(_base),
      );

      final variant = playlist!.selectBestVariant();
      expect(variant!.uri, 'https://example.test/show/1080.m3u8');
      expect(variant.audioGroupId, 'aud');
    });

    test('treats an audio group without a URI as muxed', () {
      final playlist = parseHlsMasterPlaylist(
        _master(
          '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aud",NAME="English",DEFAULT=YES\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=1000000,RESOLUTION=640x360,AUDIO="aud"\n'
          '360.m3u8\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=2000000,RESOLUTION=1280x720\n'
          '720.m3u8\n',
        ),
        Uri.parse(_base),
      );

      final variant = playlist!.selectBestVariant();
      // Both variants deliver audio in-band, so the higher resolution wins.
      expect(variant!.uri, 'https://example.test/show/720.m3u8');
    });

    test('returns null when no variant has a URI', () {
      final playlist = parseHlsMasterPlaylist(
        _master('#EXT-X-STREAM-INF:BANDWIDTH=1000\n'),
        Uri.parse(_base),
      );
      expect(playlist, isNotNull);
      expect(playlist!.selectBestVariant(), isNull);
    });
  });

  group('audioRenditionFor', () {
    HlsMasterPlaylist parseWithRenditions() {
      return parseHlsMasterPlaylist(
        _master(
          '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aud",NAME="Japanese",'
          'LANGUAGE="ja",URI="audio/ja.m3u8"\n'
          '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aud",NAME="English",'
          'DEFAULT=YES,AUTOSELECT=YES,LANGUAGE="en",URI="audio/en.m3u8"\n'
          '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="other",NAME="Spanish",'
          'DEFAULT=YES,LANGUAGE="es",URI="audio/es.m3u8"\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=1000,RESOLUTION=640x360,AUDIO="aud"\n'
          '360.m3u8\n',
        ),
        Uri.parse(_base),
      )!;
    }

    test('returns the default rendition of the matching group', () {
      final playlist = parseWithRenditions();
      final variant = playlist.selectBestVariant()!;
      final rendition = playlist.audioRenditionFor(variant);
      expect(rendition, isNotNull);
      expect(rendition!.language, 'en');
      expect(
        rendition.uri,
        'https://example.test/show/audio/en.m3u8',
      );
    });

    test('returns null when the variant is muxed', () {
      final playlist = parseWithRenditions();
      const muxed = HlsVariant(uri: 'https://example.test/show/muxed.m3u8');
      expect(playlist.audioRenditionFor(muxed), isNull);
    });
  });

  group('hasSeparateAudio', () {
    test('detects a variant referencing an external audio playlist', () {
      final playlist = parseHlsMasterPlaylist(
        _master(
          '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aud",NAME="English",'
          'DEFAULT=YES,URI="audio/en.m3u8"\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=1000,RESOLUTION=640x360,AUDIO="aud"\n'
          '360.m3u8\n',
        ),
        Uri.parse(_base),
      );

      expect(playlist!.hasSeparateAudio(), isTrue);
    });

    test('ignores an audio group delivered inside the variant', () {
      final playlist = parseHlsMasterPlaylist(
        _master(
          '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aud",NAME="English",DEFAULT=YES\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=1000,RESOLUTION=640x360,AUDIO="aud"\n'
          '360.m3u8\n',
        ),
        Uri.parse(_base),
      );

      expect(playlist!.hasSeparateAudio(), isFalse);
    });

    test('ignores renditions no variant refers to', () {
      final playlist = parseHlsMasterPlaylist(
        _master(
          '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="subs",NAME="English",'
          'DEFAULT=YES,URI="audio/en.m3u8"\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=1000,RESOLUTION=640x360\n'
          '360.m3u8\n',
        ),
        Uri.parse(_base),
      );

      expect(playlist!.hasSeparateAudio(), isFalse);
    });
  });

  group('resolveHlsUri', () {
    test('resolves relative paths against the playlist URL', () {
      expect(
        resolveHlsUri(
          Uri.parse('https://example.test/show/index.m3u8'),
          '720/index.m3u8',
        ).toString(),
        'https://example.test/show/720/index.m3u8',
      );
    });

    test('keeps absolute URLs untouched', () {
      expect(
        resolveHlsUri(
          Uri.parse(_base),
          'https://cdn.test/a/index.m3u8',
        ).toString(),
        'https://cdn.test/a/index.m3u8',
      );
    });

    test('preserves the base query string for signed relative URLs', () {
      expect(
        resolveHlsUri(
          Uri.parse('https://example.test/show/index.m3u8?token=abc123'),
          '720.m3u8',
        ).toString(),
        'https://example.test/show/720.m3u8?token=abc123',
      );
    });
  });
}
