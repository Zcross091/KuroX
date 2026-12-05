import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/core/utils/formatting.dart';

void main() {
  group('trimText', () {
    test('returns an empty string for null or empty input', () {
      expect(trimText(null), '');
      expect(trimText(''), '');
    });

    test('leaves short text untouched', () {
      expect(trimText('KuroX'), 'KuroX');
      expect(trimText('12345', maxLength: 5), '12345');
    });

    test('truncates long text and appends the suffix', () {
      expect(trimText('abcdefghij', maxLength: 5), 'abcde...');
      expect(trimText('abcdefghij', maxLength: 5, suffix: '…'), 'abcde…');
    });
  });

  group('formatEpisodeNumber', () {
    test('returns null for null input', () {
      expect(formatEpisodeNumber(null), isNull);
    });

    test('renders whole numbers without a decimal part', () {
      expect(formatEpisodeNumber(12), '12');
      expect(formatEpisodeNumber(12.0), '12');
    });

    test('renders fractional numbers with one decimal place', () {
      expect(formatEpisodeNumber(12.5), '12.5');
    });
  });

  group('formatDuration', () {
    test('renders minutes and seconds when under an hour', () {
      expect(formatDuration(const Duration(minutes: 5, seconds: 7)), '05:07');
    });

    test('renders hours when the duration is at least an hour', () {
      expect(
        formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)),
        '1:02:03',
      );
    });

    test('pads the hour field when requested', () {
      expect(
        formatDuration(
          const Duration(hours: 1, minutes: 2, seconds: 3),
          padHours: true,
        ),
        '01:02:03',
      );
    });
  });

  group('formatTimeRemaining', () {
    test('reports watched for zero or negative remaining time', () {
      expect(formatTimeRemaining(0), 'Watched');
      expect(formatTimeRemaining(-1000), 'Watched');
    });

    test('rounds up partial minutes', () {
      expect(formatTimeRemaining(60000), '1 min left');
      expect(formatTimeRemaining(61000), '2 min left');
    });

    test('renders hours and minutes above one hour', () {
      expect(formatTimeRemaining(90 * 60000), '1h 30m left');
      expect(formatTimeRemaining(60 * 60000), '1h left');
    });
  });

  group('formatDurationMinutes', () {
    test('returns null for null or non-positive values', () {
      expect(formatDurationMinutes(null), isNull);
      expect(formatDurationMinutes(0), isNull);
      expect(formatDurationMinutes(-5), isNull);
    });

    test('renders minutes below an hour', () {
      expect(formatDurationMinutes(45), '45 mins');
    });

    test('renders whole and partial hours', () {
      expect(formatDurationMinutes(60), '1h');
      expect(formatDurationMinutes(90), '1h 30m');
    });
  });

  group('formatCountdown', () {
    test('returns 0M for a past date', () {
      expect(formatCountdown(DateTime.now().subtract(const Duration(days: 1))), '0M');
    });

    test('includes days for a future date', () {
      // A small buffer avoids a midnight-style boundary where the elapsed
      // microseconds between the two DateTime.now() calls drop the day count.
      final result = formatCountdown(
        DateTime.now().add(const Duration(days: 2, hours: 6)),
      );
      expect(result, startsWith('2D'));
    });
  });
}
