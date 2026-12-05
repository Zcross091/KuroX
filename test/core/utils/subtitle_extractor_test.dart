import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/core/utils/subtitle_extractor.dart';
import 'package:shonenx/shared/models/video_server.dart';
import 'package:shonenx/shared/models/video_stream.dart';

void main() {
  final vcloud = const VideoServer(id: 'vcloud', name: 'V-Cloud');
  final defaultServer = const VideoServer(id: 'default', name: 'default');

  SubtitleTrack sub({
    required String url,
    required String language,
    String? label,
  }) =>
      SubtitleTrack(url: url, language: language, label: label);

  VideoStream stream({
    String quality = 'Auto',
    List<SubtitleTrack> subtitles = const [],
  }) =>
      VideoStream(url: 'http://stream.example/$quality', quality: quality, subtitles: subtitles);

  group('SubtitleExtractor.resolveSubtitleLabel', () {
    test('joins server, quality, and label with bullet separator', () {
      final s = stream(quality: '1080p');
      final label = SubtitleExtractor.resolveSubtitleLabel(
        sub(url: 'u1', language: 'en', label: 'English'),
        s,
        vcloud,
      );
      expect(label, equals('V-Cloud • 1080p • English'));
    });

    test('omits default/auto server and quality', () {
      final label = SubtitleExtractor.resolveSubtitleLabel(
        sub(url: 'u1', language: 'en', label: 'English'),
        stream(quality: 'auto'),
        defaultServer,
      );
      expect(label, equals('English'));
    });

    test('omits labels equal to the language code', () {
      final label = SubtitleExtractor.resolveSubtitleLabel(
        sub(url: 'u1', language: 'en', label: 'en'),
        stream(quality: 'auto'),
        null,
      );
      expect(label, isNull);
    });

    test('omits labels that embed the server name', () {
      final label = SubtitleExtractor.resolveSubtitleLabel(
        sub(url: 'u1', language: 'en', label: 'V-Cloud English'),
        stream(quality: 'auto'),
        vcloud,
      );
      // 'v-cloud english' contains 'v-cloud' → label dropped, server kept
      expect(label, equals('V-Cloud'));
    });

    test('returns null when nothing is left to show', () {
      final label = SubtitleExtractor.resolveSubtitleLabel(
        sub(url: 'u1', language: 'en', label: 'auto'),
        stream(),
        null,
      );
      expect(label, isNull);
    });
  });

  group('SubtitleExtractor.extractFromServers', () {
    test('includes None option when requested', () {
      final result = SubtitleExtractor.extractFromServers(
        {vcloud: [stream(subtitles: [sub(url: 'u1', language: 'en')])]},
        includeNone: true,
      );
      expect(result.first, equals(SubtitleTrack.none));
      expect(result.length, equals(2));
    });

    test('deduplicates by subtitle url', () {
      final result = SubtitleExtractor.extractFromServers({
        vcloud: [
          stream(subtitles: [sub(url: 'u1', language: 'en')]),
          stream(subtitles: [sub(url: 'u1', language: 'en')]),
          stream(subtitles: [sub(url: 'u2', language: 'ja')]),
        ],
      });
      expect(result.length, equals(2));
    });

    test('skips empty urls', () {
      final result = SubtitleExtractor.extractFromServers({
        vcloud: [
          stream(subtitles: [
            sub(url: '', language: 'en'),
            sub(url: 'u1', language: 'ja'),
          ]),
        ],
      });
      expect(result.length, equals(1));
      expect(result.first.url, equals('u1'));
    });

    test('attaches resolved labels to extracted tracks', () {
      final result = SubtitleExtractor.extractFromServers({
        vcloud: [stream(quality: '1080p', subtitles: [sub(url: 'u1', language: 'en')])],
      });
      expect(result.first.label, equals('V-Cloud • 1080p'));
    });

    test('returns empty list for empty input', () {
      final result = SubtitleExtractor.extractFromServers({});
      expect(result, isEmpty);
    });
  });

  group('SubtitleExtractor.formatDisplayTitle', () {
    test('falls back to language when label is missing', () {
      expect(
        SubtitleExtractor.formatDisplayTitle(sub(url: 'u', language: 'en')),
        equals('en'),
      );
    });

    test('returns Unknown when both are empty', () {
      expect(
        SubtitleExtractor.formatDisplayTitle(const SubtitleTrack(url: 'u', language: '')),
        equals('Unknown'),
      );
    });

    test('prefers label when it contains the language', () {
      expect(
        SubtitleExtractor.formatDisplayTitle(sub(url: 'u', language: 'en', label: 'English')),
        equals('English'),
      );
    });

    test('prefixes language when it is not contained in the label', () {
      expect(
        SubtitleExtractor.formatDisplayTitle(sub(url: 'u', language: 'en', label: 'Custom')),
        equals('en • Custom'),
      );
    });
  });

  group('SubtitleExtractor.normalizeLanguageCode', () {
    test('normalizes common aliases', () {
      expect(SubtitleExtractor.normalizeLanguageCode('eng'), equals('en'));
      expect(SubtitleExtractor.normalizeLanguageCode('jpn'), equals('ja'));
      expect(SubtitleExtractor.normalizeLanguageCode('spa'), equals('es'));
      expect(SubtitleExtractor.normalizeLanguageCode('fre'), equals('fr'));
      expect(SubtitleExtractor.normalizeLanguageCode('ger'), equals('de'));
      expect(SubtitleExtractor.normalizeLanguageCode('chi'), equals('zh'));
      expect(SubtitleExtractor.normalizeLanguageCode('kor'), equals('ko'));
      expect(SubtitleExtractor.normalizeLanguageCode('por'), equals('pt'));
      expect(SubtitleExtractor.normalizeLanguageCode('rus'), equals('ru'));
      expect(SubtitleExtractor.normalizeLanguageCode('ita'), equals('it'));
      expect(SubtitleExtractor.normalizeLanguageCode('pol'), equals('pl'));
      expect(SubtitleExtractor.normalizeLanguageCode('dut'), equals('nl'));
      expect(SubtitleExtractor.normalizeLanguageCode('tur'), equals('tr'));
      expect(SubtitleExtractor.normalizeLanguageCode('ind'), equals('id'));
      expect(SubtitleExtractor.normalizeLanguageCode('ukr'), equals('uk'));
      expect(SubtitleExtractor.normalizeLanguageCode('gre'), equals('el'));
      expect(SubtitleExtractor.normalizeLanguageCode('cze'), equals('cs'));
      expect(SubtitleExtractor.normalizeLanguageCode('rum'), equals('ro'));
      expect(SubtitleExtractor.normalizeLanguageCode('swe'), equals('sv'));
      expect(SubtitleExtractor.normalizeLanguageCode('dan'), equals('da'));
      expect(SubtitleExtractor.normalizeLanguageCode('fin'), equals('fi'));
      expect(SubtitleExtractor.normalizeLanguageCode('hun'), equals('hu'));
      expect(SubtitleExtractor.normalizeLanguageCode('tagalog'), equals('fil'));
      expect(SubtitleExtractor.normalizeLanguageCode('mandarin'), equals('zh'));
    });

    test('is case insensitive', () {
      expect(SubtitleExtractor.normalizeLanguageCode('EN'), equals('en'));
      expect(SubtitleExtractor.normalizeLanguageCode('Japanese'), equals('ja'));
    });

    test('returns lowercase first token for unknown codes', () {
      expect(SubtitleExtractor.normalizeLanguageCode('XX'), equals('xx'));
      expect(SubtitleExtractor.normalizeLanguageCode('Unknown'), equals('unknown'));
    });

    test('returns null for empty input', () {
      expect(SubtitleExtractor.normalizeLanguageCode(''), isNull);
      expect(SubtitleExtractor.normalizeLanguageCode('   '), isNull);
    });
  });

  group('SubtitleExtractor.matchesLanguage', () {
    test('matches exact language codes', () {
      expect(SubtitleExtractor.matchesLanguage('en', 'en'), isTrue);
      expect(SubtitleExtractor.matchesLanguage('ja', 'ja'), isTrue);
    });

    test('matches aliases', () {
      expect(SubtitleExtractor.matchesLanguage('eng', 'en'), isTrue);
      expect(SubtitleExtractor.matchesLanguage('en', 'eng'), isTrue);
      expect(SubtitleExtractor.matchesLanguage('jpn', 'ja'), isTrue);
      expect(SubtitleExtractor.matchesLanguage('spa', 'es'), isTrue);
    });

    test('case insensitive', () {
      expect(SubtitleExtractor.matchesLanguage('EN', 'en'), isTrue);
      expect(SubtitleExtractor.matchesLanguage('Japanese', 'ja'), isTrue);
    });

    test('returns false for non-matching', () {
      expect(SubtitleExtractor.matchesLanguage('en', 'ja'), isFalse);
      expect(SubtitleExtractor.matchesLanguage('fr', 'de'), isFalse);
    });

    test('returns false when either side is empty', () {
      expect(SubtitleExtractor.matchesLanguage('', 'en'), isFalse);
      expect(SubtitleExtractor.matchesLanguage('', ''), isFalse);
    });
  });
}
