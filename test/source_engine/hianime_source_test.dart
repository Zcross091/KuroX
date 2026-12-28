import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/source_engine/inbuilt_sources/hianime_source.dart';

void main() {
  group('HiAnimeSource.normalizeSlug', () {
    test('keeps a bare slug unchanged', () {
      expect(HiAnimeSource.normalizeSlug('naruto-1335'), 'naruto-1335');
    });

    test('extracts the slug from a full mirror URL', () {
      expect(
        HiAnimeSource.normalizeSlug('https://hianime.fm/naruto-1335'),
        'naruto-1335',
      );
      expect(
        HiAnimeSource.normalizeSlug('https://hianime.at/naruto-1335'),
        'naruto-1335',
      );
      expect(
        HiAnimeSource.normalizeSlug('https://hianime.to/watch/naruto-1335?ep=22676'),
        'naruto-1335',
      );
    });

    test('extracts the slug from relative and watch paths', () {
      expect(HiAnimeSource.normalizeSlug('/naruto-1335'), 'naruto-1335');
      expect(
        HiAnimeSource.normalizeSlug('/watch/naruto-1335?ep=22676'),
        'naruto-1335',
      );
      expect(
        HiAnimeSource.normalizeSlug('watch/naruto-1335?ep=22676#player'),
        'naruto-1335',
      );
    });

    test('strips pipe suffixes from provider ids', () {
      expect(HiAnimeSource.normalizeSlug('naruto-1335|extra'), 'naruto-1335');
    });
  });

  group('HiAnimeSource.slugTrailingId', () {
    test('reads trailing numeric ids', () {
      expect(HiAnimeSource.slugTrailingId('naruto-1335'), '1335');
      expect(HiAnimeSource.slugTrailingId('1335'), '1335');
    });

    test('returns null when there is no numeric suffix', () {
      expect(HiAnimeSource.slugTrailingId('naruto'), isNull);
      expect(HiAnimeSource.slugTrailingId('naruto-1335?ep=22676'), '1335');
    });
  });

  group('HiAnimeSource.extractRawIdFromHtml', () {
    test('reads the hianime.fm meta tag id', () {
      const body =
          '<html><head><meta name="hi-anime-id" content="1335"></head>'
          '<body><div id="ani_detail"></div></body></html>';
      expect(HiAnimeSource.extractRawIdFromHtml(body), '1335');
    });

    test('reads data-animeid attributes (hianime.fm watchlist links)', () {
      const body =
          '<html><body><a class="wl-item" data-animeid="650" '
          'href="javascript:;">Watching</a></body></html>';
      expect(HiAnimeSource.extractRawIdFromHtml(body), '650');
    });

    test('still reads legacy data-anime-id attributes', () {
      const body =
          '<html><body><div class="anis-content" data-anime-id="886">'
          '</div></body></html>';
      expect(HiAnimeSource.extractRawIdFromHtml(body), '886');
    });

    test('falls back to the canonical URL slug id', () {
      const body =
          '<html><head><link rel="canonical" '
          'href="https://hianime.fm/naruto-shippuden-83"></head></html>';
      expect(HiAnimeSource.extractRawIdFromHtml(body), '83');
    });

    test('returns null when no id markers are present', () {
      const body = '<html><body><p>nothing here</p></body></html>';
      expect(HiAnimeSource.extractRawIdFromHtml(body), isNull);
    });
  });
}
