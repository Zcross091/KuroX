import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/features/extensions/providers/runtime_update_check.dart';

void main() {
  group('normaliseRuntimeTag', () {
    test('strips a leading v and surrounding whitespace', () {
      expect(normaliseRuntimeTag('  V2.7.8  '), '2.7.8');
      expect(normaliseRuntimeTag('2.7.8'), '2.7.8');
    });

    test('handles a missing tag', () {
      expect(normaliseRuntimeTag(null), isEmpty);
      expect(normaliseRuntimeTag('  '), isEmpty);
    });
  });

  group('runtimeUpdateTag', () {
    test('does not prompt when the installed version is unknown', () {
      // The reported bug: a system-Java runtime is ready but has no bundled
      // JRE, so metadata used to be read as '' and every launch looked like an
      // update from '' to 2.7.8.
      expect(runtimeUpdateTag('', 'v2.7.8'), isNull);
      expect(runtimeUpdateTag('   ', 'v2.7.8'), isNull);
    });

    test('does not prompt when installed and latest versions match', () {
      expect(runtimeUpdateTag('2.7.8', 'v2.7.8'), isNull);
      expect(runtimeUpdateTag('v2.7.8', '  V2.7.8 '), isNull);
    });

    test('returns the bare latest version when an update is available', () {
      expect(runtimeUpdateTag('2.7.7', 'v2.7.8'), '2.7.8');
      expect(runtimeUpdateTag('2.7', 'v2.7.8'), '2.7.8');
    });

    test('does not prompt to downgrade from a newer installed version', () {
      expect(runtimeUpdateTag('2.7.10', 'v2.7.8'), isNull);
      expect(runtimeUpdateTag('2.8.0', 'v2.7.8'), isNull);
    });

    test('does not prompt when no latest tag is published', () {
      expect(runtimeUpdateTag('2.7.7', null), isNull);
      expect(runtimeUpdateTag('2.7.7', ''), isNull);
    });
  });
}
