import 'package:flutter_test/flutter_test.dart';
import 'package:anymex_extension_runtime_bridge/Runtime/JavaVersion.dart';

void main() {
  group('parseJavaMajorVersion', () {
    test('parses modern OpenJDK version strings', () {
      expect(parseJavaMajorVersion('openjdk version "17.0.12" 2024-07-16'), 17);
      expect(parseJavaMajorVersion('openjdk version "21.0.4" 2024-07-16'), 21);
      expect(parseJavaMajorVersion('java version "25" 2025-09-16'), 25);
    });

    test('parses the legacy 1.x version format', () {
      expect(parseJavaMajorVersion('java version "1.8.0_411"'), 8);
      expect(parseJavaMajorVersion('java version "1.7.0_80"'), 7);
    });

    test('reads the version out of larger java -version output', () {
      const output = 'Picked up JAVA_TOOL_OPTIONS: -Dfile.encoding=UTF-8\n'
          'openjdk version "17.0.12" 2024-07-16\n'
          'OpenJDK Runtime Environment Temurin-17.0.12+7 (build 17.0.12+7)\n';
      expect(parseJavaMajorVersion(output), 17);
    });

    test('returns null when no version string is present', () {
      expect(parseJavaMajorVersion(''), isNull);
      expect(parseJavaMajorVersion('Unable to find the Java runtime'), isNull);
      expect(parseJavaMajorVersion('Error: could not open jvm.cfg'), isNull);
    });
  });
}
