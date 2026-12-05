import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/features/player/utils/parsers/srt_parser.dart';
import 'package:shonenx/features/player/utils/parsers/ass_parser.dart';
import 'package:shonenx/features/player/utils/subtitle_parser.dart';

void main() {
  group('SubtitleParser.cleanSubtitleText', () {
    test('removes ASS override tags', () {
      const input = '{\\an8}Hello {\\b1}World{\\b0}';
      final result = SubtitleParser.cleanSubtitleText(input);
      expect(result, equals('Hello World'));
    });

    test('removes WebVTT tags', () {
      const input = '<b>Bold</b> <i>Italic</i> <u>Underline</u>';
      final result = SubtitleParser.cleanSubtitleText(input);
      expect(result, equals('Bold Italic Underline'));
    });

    test('removes timestamp lines', () {
      const input = '00:00:01,000 --> 00:00:04,000\nHello World';
      final result = SubtitleParser.cleanSubtitleText(input);
      expect(result, equals('Hello World'));
    });

    test('decodes HTML entities', () {
      const input = '&amp; &lt; &gt; &quot; &#39;';
      final result = SubtitleParser.cleanSubtitleText(input);
      expect(result, equals('& < > " \''));
    });

    test('normalizes line breaks \\N and \\h', () {
      const input = 'Line 1\\NLine 2\\hLine 3';
      final result = SubtitleParser.cleanSubtitleText(input);
      expect(result, equals('Line 1\nLine 2 Line 3'));
    });

    test('splits, trims, and joins non-empty lines', () {
      const input = '  Line 1  \n\n  Line 2  \n  \nLine 3  ';
      final result = SubtitleParser.cleanSubtitleText(input);
      expect(result, equals('Line 1\nLine 2\nLine 3'));
    });

    test('handles empty string', () {
      final result = SubtitleParser.cleanSubtitleText('');
      expect(result, equals(''));
    });
  });

  group('SubtitleParser.parseString', () {
    test('parses SRT format correctly', () {
      const srt = '''
1
00:00:01,000 --> 00:00:04,000
Hello World

2
00:00:05,500 --> 00:00:08,000
Second line
''';
      final cues = SubtitleParser.parseString(srt);
      expect(cues.length, equals(2));
      expect(cues[0].start.inMilliseconds, equals(1000));
      expect(cues[0].end.inMilliseconds, equals(4000));
      expect(cues[0].text, equals('Hello World'));
      expect(cues[1].start.inMilliseconds, equals(5500));
      expect(cues[1].end.inMilliseconds, equals(8000));
      expect(cues[1].text, equals('Second line'));
    });

    test('parses ASS format correctly', () {
      const ass = '''[Script Info]
Title: Test
[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Default,Arial,20,&H00FFFFFF,&H000000FF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,2,2,2,10,10,10,1
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:01.00,0:00:04.00,Default,,0,0,0,,Hello World
Dialogue: 0,0:00:05.50,0:00:08.00,Default,,0,0,0,,Second line
''';
      final cues = SubtitleParser.parseString(ass);
      expect(cues.length, equals(2));
      expect(cues[0].start.inMilliseconds, equals(1000));
      expect(cues[0].end.inMilliseconds, equals(4000));
      expect(cues[0].text, equals('Hello World'));
      expect(cues[1].start.inMilliseconds, equals(5500));
      expect(cues[1].end.inMilliseconds, equals(8000));
      expect(cues[1].text, equals('Second line'));
    });

    test('returns empty list for empty string', () {
      final cues = SubtitleParser.parseString('');
      expect(cues, isEmpty);
    });

    test('detects ASS by [Script Info] or [V4+ Styles]', () {
      const ass1 = '[Script Info]\nTitle: Test\n[Events]\nDialogue: 0,0:00:01.00,0:00:04.00,Default,,0,0,0,,Hello';
      const ass2 = '[V4+ Styles]\nFormat: Name\nStyle: Default\n[Events]\nDialogue: 0,0:00:01.00,0:00:04.00,Default,,0,0,0,,Hello';

      expect(SubtitleParser.parseString(ass1).length, equals(1));
      expect(SubtitleParser.parseString(ass2).length, equals(1));
    });
  });

  group('SrtParser', () {
    test('parses duration with 1-digit milliseconds (pads to 100)', () {
      // 00:00:01,1 -> 1100ms
      final duration = const SrtParser().parseDuration('0', '0', '1', '1');
      expect(duration.inMilliseconds, equals(1100));
    });

    test('parses duration with 2-digit milliseconds (pads to 10)', () {
      // 00:00:01,12 -> 1120ms
      final duration = const SrtParser().parseDuration('0', '0', '1', '12');
      expect(duration.inMilliseconds, equals(1120));
    });

    test('parses duration with 3-digit milliseconds', () {
      // 00:00:01,123 -> 1123ms
      final duration = const SrtParser().parseDuration('0', '0', '1', '123');
      expect(duration.inMilliseconds, equals(1123));
    });

    test('parses multiple cues', () {
      const srt = '''
1
00:00:01,000 --> 00:00:04,000
Hello

2
00:00:05,500 --> 00:00:08,000
World
''';
      final cues = const SrtParser().parse(srt);
      expect(cues.length, equals(2));
      expect(cues[0].text, equals('Hello'));
      expect(cues[1].text, equals('World'));
    });
  });

  group('AssParser', () {
    test('parses ASS dialogue with alignment', () {
      const ass = '''[Script Info]
Title: Test
[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Default,Arial,20,&H00FFFFFF,&H000000FF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,2,2,2,10,10,10,1
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:01.00,0:00:04.00,Default,,0,0,0,,{\\an8}Top Center
Dialogue: 0,0:00:05.00,0:00:08.00,Default,,0,0,0,,{\\an2}Bottom Center
Dialogue: 0,0:00:09.00,0:00:12.00,Default,,0,0,0,,{\\an4}Middle Left
Dialogue: 0,0:00:13.00,0:00:16.00,Default,,0,0,0,,{\\an6}Middle Right
''';
      final cues = const AssParser().parse(ass);
      expect(cues.length, equals(4));
      expect(cues[0].alignment, equals(Alignment.topCenter));
      expect(cues[1].alignment, equals(Alignment.bottomCenter));
      expect(cues[2].alignment, equals(Alignment.centerLeft));
      expect(cues[3].alignment, equals(Alignment.centerRight));
    });

    test('parses ASS time format H:MM:SS.cs', () {
      const ass = '''[Script Info]
Title: Test
[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Default,Arial,20,&H00FFFFFF,&H000000FF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,2,2,2,10,10,10,1
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:01:30.50,0:02:00.25,Default,,0,0,0,,Test
''';
      final cues = const AssParser().parse(ass);
      expect(cues.length, equals(1));
      // 0:01:30.50 = 1*60 + 30.50 = 90.50s = 90500ms
      expect(cues[0].start.inMilliseconds, equals(90500));
      // 0:02:00.25 = 120.25s = 120250ms
      expect(cues[0].end.inMilliseconds, equals(120250));
    });

    test('sorts cues by start time', () {
      const ass = '''[Script Info]
Title: Test
[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Default,Arial,20,&H00FFFFFF,&H000000FF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,2,2,2,10,10,10,1
[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:10.00,0:00:15.00,Default,,0,0,0,,Later
Dialogue: 0,0:00:01.00,0:00:05.00,Default,,0,0,0,,First
Dialogue: 0,0:00:05.00,0:00:10.00,Default,,0,0,0,,Middle
''';
      final cues = const AssParser().parse(ass);
      expect(cues.length, equals(3));
      expect(cues[0].text, equals('First'));
      expect(cues[1].text, equals('Middle'));
      expect(cues[2].text, equals('Later'));
    });
  });
}