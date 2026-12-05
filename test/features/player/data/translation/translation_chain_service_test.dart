import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shonenx/core/network/cancellation_token.dart';
import 'package:shonenx/core/network/http_client.dart';
import 'package:shonenx/features/player/data/translation/translation_chain_service.dart';
import 'package:shonenx/features/player/data/translation/subtitle_cache_service.dart';
import 'package:shonenx/features/player/domain/subtitle_translation_models.dart';
import 'package:shonenx/features/player/utils/subtitle_parser.dart';

/// Fake path provider for testing using MockPlatformInterfaceMixin
class FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  final String path;

  FakePathProvider(this.path);

  @override
  Future<String?> getApplicationDocumentsPath() async => path;

  @override
  Future<String?> getTemporaryPath() async => path;

  @override
  Future<String?> getApplicationSupportPath() async => path;

  @override
  Future<String?> getLibraryPath() async => path;

  @override
  Future<String?> getApplicationCachePath() async => path;

  @override
  Future<String?> getExternalStoragePath() async => null;

  @override
  Future<List<String>?> getExternalCachePaths() async => null;

  @override
  Future<List<String>?> getExternalStoragePaths({StorageDirectory? type}) async => null;

  @override
  Future<String?> getDownloadsPath() async => null;
}

/// Mock HTTP client
class MockHTTP extends Mock implements HTTP {}

/// Mock for testing cancellation token propagation
class MockCancellationToken extends Mock implements CancellationToken {}

void main() {
  late Directory tempDir;
  late String tempPath;
  late FakePathProvider fakePathProvider;
  late MockHTTP mockHttp;
  late TranslationChainService chainService;
  late SubtitleTranslationConfig testConfig;

  // Helper to build Google Translate response body (single segment with delimiter-joined translations)
  String googleBody(List<String> parts) {
    const delimiter = ' \n[[---§---]]\n ';
    final joined = parts.join(delimiter);
    return jsonEncode([
      [
        [joined]
      ]
    ]);
  }

  // Helper to build Google Translate individual GET response body
  String googleBodySingle(String text) {
    return jsonEncode([
      [
        [text]
      ]
    ]);
  }

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('translation_chain_test_');
    tempPath = tempDir.path;
    fakePathProvider = FakePathProvider(tempPath);
    PathProviderPlatform.instance = fakePathProvider;
  });

  setUp(() async {
    await SubtitleCacheService.clearAllCache();

    mockHttp = MockHTTP();
    chainService = TranslationChainService(mockHttp);

    testConfig = const SubtitleTranslationConfig(
      enabled: true,
      defaultTargetLanguage: 'es',
      providerPriority: [
        TranslationProviderType.google,
        TranslationProviderType.gemini,
        TranslationProviderType.deepl,
        TranslationProviderType.openai,
      ],
      providerEnabled: {
        TranslationProviderType.google: true,
        TranslationProviderType.gemini: false,
        TranslationProviderType.deepl: false,
        TranslationProviderType.openai: false,
      },
      geminiApiKey: '',
      deeplApiKey: '',
      openaiApiKey: '',
    );
  });

  tearDownAll(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  final testCues = [
    SubtitleCue(
      start: Duration(milliseconds: 1000),
      end: Duration(milliseconds: 2000),
      text: 'Hello World',
    ),
    SubtitleCue(
      start: Duration(milliseconds: 3000),
      end: Duration(milliseconds: 4000),
      text: 'How are you?',
    ),
    SubtitleCue(
      start: Duration(milliseconds: 5000),
      end: Duration(milliseconds: 6000),
      text: 'Goodbye',
    ),
  ];

  const testSourceUrl = 'http://example.com/subtitle.vtt';
  const testTargetLang = 'es';

  group('TranslationChainService.translateCues', () {
    test('returns empty list for empty input', () async {
      final result = await chainService.translateCues(
        cues: [],
        targetLanguage: testTargetLang,
        config: testConfig,
      );
      expect(result, isEmpty);
    });

    test('returns cached translation when available', () async {
      // Pre-populate cache
      final cacheKey = SubtitleCacheService.generateKey(
        sourceUrl: testSourceUrl,
        targetLang: testTargetLang,
        count: testCues.length,
      );

      final cachedCues = [
        SubtitleCue(
          start: Duration(milliseconds: 1000),
          end: Duration(milliseconds: 2000),
          text: 'Hola Mundo',
        ),
        SubtitleCue(
          start: Duration(milliseconds: 3000),
          end: Duration(milliseconds: 4000),
          text: '¿Cómo estás?',
        ),
        SubtitleCue(
          start: Duration(milliseconds: 5000),
          end: Duration(milliseconds: 6000),
          text: 'Adiós',
        ),
      ];

      await SubtitleCacheService.saveCachedCues(cacheKey, cachedCues);

      // Call translate - should use cache and not make HTTP calls
      final result = await chainService.translateCues(
        cues: testCues,
        targetLanguage: testTargetLang,
        config: testConfig,
        sourceUrl: testSourceUrl,
      );

      expect(result.length, equals(3));
      expect(result[0].text, equals('Hola Mundo'));
      expect(result[1].text, equals('¿Cómo estás?'));
      expect(result[2].text, equals('Adiós'));
      // Timing preserved
      expect(result[0].start.inMilliseconds, equals(1000));
      expect(result[2].end.inMilliseconds, equals(6000));
    });

    test('throws CancelledException when token cancelled before start', () async {
      final token = CancellationToken();
      token.cancel('Pre-cancelled');

      expect(
        () => chainService.translateCues(
          cues: testCues,
          targetLanguage: testTargetLang,
          config: testConfig,
          cancellationToken: token,
        ),
        throwsA(isA<CancelledException>()),
      );
    });

    test('propagates cancellation during provider chain execution', () async {
      // Set up mock to throw on first call (simulating slow provider)
      // Then cancel during second provider attempt
      var callCount = 0;
      when(() => mockHttp.post(any(), headers: any(named: 'headers'), body: any(named: 'body')))
          .thenAnswer((_) async {
        callCount++;
        if (callCount == 1) {
          // First call - simulate long delay
          await Future.delayed(const Duration(milliseconds: 100));
        }
        // Return 429 to trigger fallback
        return HttpResponse(
          429,
          Uint8List.fromList(utf8.encode('Too Many Requests')),
          headers: {'retry-after': '1'},
        );
      });

      final token = CancellationToken();

      // Cancel after a short delay
      Future.delayed(const Duration(milliseconds: 10), () => token.cancel('User cancelled'));

      try {
        await chainService.translateCues(
          cues: testCues,
          targetLanguage: testTargetLang,
          config: testConfig,
          cancellationToken: token,
        );
        fail('Expected CancelledException');
      } on CancelledException catch (e) {
        expect(e.message, equals('User cancelled'));
      }
    });

    test('falls back to next provider when first fails', () async {
      // First call fails (429), second succeeds
      var callCount = 0;
      when(() => mockHttp.post(any(), headers: any(named: 'headers'), body: any(named: 'body')))
          .thenAnswer((invocation) async {
        callCount++;
        if (callCount == 1) {
          // First provider attempt fails
          return HttpResponse(
            429,
            Uint8List.fromList(utf8.encode('Rate Limited')),
            headers: {'retry-after': '1'},
          );
        }
        // Second attempt succeeds - Google Translate response
        return HttpResponse(
          200,
          Uint8List.fromList(utf8.encode(googleBody(['Hola Mundo', '¿Cómo estás?', 'Adiós']))),
        );
      });

      final progressCalls = <String>[];
      final result = await chainService.translateCues(
        cues: testCues,
        targetLanguage: testTargetLang,
        config: testConfig,
        onProgress: (progress, providerName) {
          progressCalls.add('$providerName: ${(progress * 100).toInt()}%');
        },
      );

      expect(result.length, equals(3));
      expect(result[0].text, equals('Hola Mundo'));
      expect(result[1].text, equals('¿Cómo estás?'));
      expect(result[2].text, equals('Adiós'));
      // Progress should show fallback provider
      expect(progressCalls.any((c) => c.contains('Google Translate')), isTrue);
    });

    test('always includes Google as ultimate fallback when not in priority', () async {
      final configWithoutGoogle = testConfig.copyWith(
        providerPriority: [
          TranslationProviderType.gemini,
          TranslationProviderType.deepl,
          TranslationProviderType.openai,
        ],
        providerEnabled: {
          TranslationProviderType.google: false,
          TranslationProviderType.gemini: true,
          TranslationProviderType.deepl: true,
          TranslationProviderType.openai: true,
        },
        geminiApiKey: 'test-key',
        deeplApiKey: 'test-key',
        openaiApiKey: 'test-key',
      );

      var callCount = 0;
      when(() => mockHttp.post(any(), headers: any(named: 'headers'), body: any(named: 'body')))
          .thenAnswer((invocation) async {
        callCount++;
        // All configured providers fail with 400 (non-retryable, 1 call each)
        if (callCount <= 3) {
          return HttpResponse(
            400,
            Uint8List.fromList(utf8.encode('Bad Request')),
          );
        }
        // Google fallback succeeds
        return HttpResponse(
          200,
          Uint8List.fromList(utf8.encode(googleBody(['Hola', 'Mundo']))),
        );
      });

      final result = await chainService.translateCues(
        cues: testCues.take(2).toList(),
        targetLanguage: testTargetLang,
        config: configWithoutGoogle,
      );

      expect(result.length, equals(2));
      // Should have tried 4 providers (3 configured + Google fallback)
      expect(callCount, equals(4));
    });

    test('throws when all providers in chain fail', () async {
      when(() => mockHttp.post(any(), headers: any(named: 'headers'), body: any(named: 'body')))
          .thenAnswer((invocation) async {
        // Google fails with 429 (retryable, 3 attempts) to exhaust retries
        return HttpResponse(
          429,
          Uint8List.fromList(utf8.encode('Rate Limited')),
          headers: {'retry-after': '1'},
        );
      });

      expect(
        () => chainService.translateCues(
          cues: testCues,
          targetLanguage: testTargetLang,
          config: testConfig,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('respects providerEnabled config', () async {
      // Only Google enabled, others disabled
      final googleOnlyConfig = testConfig.copyWith(
        providerEnabled: {
          TranslationProviderType.google: true,
          TranslationProviderType.gemini: false,
          TranslationProviderType.deepl: false,
          TranslationProviderType.openai: false,
        },
      );

      when(() => mockHttp.post(any(), headers: any(named: 'headers'), body: any(named: 'body')))
          .thenAnswer((invocation) async {
        // Google response for 1 cue
        return HttpResponse(
          200,
          Uint8List.fromList(utf8.encode(googleBody(['Hola Mundo']))),
        );
      });

      final result = await chainService.translateCues(
        cues: testCues.take(1).toList(),
        targetLanguage: testTargetLang,
        config: googleOnlyConfig,
      );

      expect(result.length, equals(1));
      expect(result[0].text, equals('Hola Mundo'));
    });

    test('skips providers with missing API keys', () async {
      final configWithKeys = testConfig.copyWith(
        providerEnabled: {
          TranslationProviderType.google: false,
          TranslationProviderType.gemini: true,
          TranslationProviderType.deepl: true,
          TranslationProviderType.openai: true,
        },
        // Only provide gemini key
        geminiApiKey: 'gemini-key',
        deeplApiKey: '',
        openaiApiKey: '',
      );

      var callCount = 0;
      when(() => mockHttp.post(any(), headers: any(named: 'headers'), body: any(named: 'body')))
          .thenAnswer((invocation) async {
        callCount++;
        if (callCount == 1) {
          // Gemini attempt fails with 400 (non-retryable, 1 call)
          return HttpResponse(
            400,
            Uint8List.fromList(utf8.encode('Error')),
          );
        }
        // Google fallback (always added) succeeds
        return HttpResponse(
          200,
          Uint8List.fromList(utf8.encode(googleBody(['Hola']))),
        );
      });

      final result = await chainService.translateCues(
        cues: testCues.take(1).toList(),
        targetLanguage: testTargetLang,
        config: configWithKeys,
      );

      expect(result.length, equals(1));
      // Should only try Gemini (has key) then Google fallback
      expect(callCount, equals(2));
    });

    test('invokes onProgress callback with provider names', () async {
      final progressCalls = <(double, String)>[];
      when(() => mockHttp.post(any(), headers: any(named: 'headers'), body: any(named: 'body')))
          .thenAnswer((invocation) async {
        return HttpResponse(
          200,
          Uint8List.fromList(utf8.encode(googleBody(['Hola Mundo']))),
        );
      });

      await chainService.translateCues(
        cues: testCues.take(1).toList(),
        targetLanguage: testTargetLang,
        config: testConfig,
        onProgress: (progress, providerName) {
          progressCalls.add((progress, providerName));
        },
      );

      expect(progressCalls.length, greaterThan(0));
      // First call should be at 0.2 (20%) with provider name
      expect(progressCalls.first.$1, equals(0.2));
      expect(progressCalls.first.$2, equals('Google Translate (Free)'));
      // Final call should be at 1.0
      expect(progressCalls.last.$1, equals(1.0));
    });

    test('caches successful translation for future use', () async {
      when(() => mockHttp.post(any(), headers: any(named: 'headers'), body: any(named: 'body')))
          .thenAnswer((invocation) async {
        return HttpResponse(
          200,
          Uint8List.fromList(utf8.encode(googleBody(['Hola Mundo', '¿Cómo estás?']))),
        );
      });

      // First call - should hit provider and cache
      final result1 = await chainService.translateCues(
        cues: testCues.take(2).toList(),
        targetLanguage: testTargetLang,
        config: testConfig,
        sourceUrl: testSourceUrl,
      );

      // Clear mock to verify no HTTP call on second invocation
      clearInteractions(mockHttp);
      when(() => mockHttp.post(any(), headers: any(named: 'headers'), body: any(named: 'body')))
          .thenAnswer((_) async => HttpResponse(500, Uint8List.fromList([])));

      // Second call - should use cache
      final result2 = await chainService.translateCues(
        cues: testCues.take(2).toList(),
        targetLanguage: testTargetLang,
        config: testConfig,
        sourceUrl: testSourceUrl,
      );

      expect(result1.length, equals(2));
      expect(result2.length, equals(2));
      expect(result1[0].text, equals(result2[0].text));
      expect(result1[1].text, equals(result2[1].text));
    });

    test('handles Retry-After header from 429 responses', () async {
      var callCount = 0;

      when(() => mockHttp.post(any(), headers: any(named: 'headers'), body: any(named: 'body')))
          .thenAnswer((invocation) async {
        callCount++;
        if (callCount == 1) {
          // First attempt: 429 with Retry-After: 2 seconds
          return HttpResponse(
            429,
            Uint8List.fromList(utf8.encode('Rate Limited')),
            headers: {'retry-after': '2'},
          );
        }
        // Second attempt succeeds
        return HttpResponse(
          200,
          Uint8List.fromList(utf8.encode(googleBodySingle('Hola'))),
        );
      });

      // We can't easily test the actual delay in unit test without time manipulation
      // but we verify the chain continues after 429
      final result = await chainService.translateCues(
        cues: testCues.take(1).toList(),
        targetLanguage: testTargetLang,
        config: testConfig,
      );

      expect(result.length, equals(1));
      expect(callCount, equals(2));
    });

    test('handles HTTP-date Retry-After header', () async {
      var callCount = 0;
      when(() => mockHttp.post(any(), headers: any(named: 'headers'), body: any(named: 'body')))
          .thenAnswer((invocation) async {
        callCount++;
        if (callCount == 1) {
          // HTTP-date format Retry-After (~1 second in future)
          final futureDate = DateTime.now().add(const Duration(seconds: 1))
              .toUtc()
              .toString()
              .replaceFirst(' ', ', ');
          return HttpResponse(
            429,
            Uint8List.fromList(utf8.encode('Rate Limited')),
            headers: {'retry-after': futureDate},
          );
        }
        return HttpResponse(
          200,
          Uint8List.fromList(utf8.encode(googleBodySingle('Hola'))),
        );
      });

      final result = await chainService.translateCues(
        cues: testCues.take(1).toList(),
        targetLanguage: testTargetLang,
        config: testConfig,
      );

      expect(result.length, equals(1));
      expect(callCount, equals(2));
    });

    test('preserves cue alignment through translation', () async {
      final cuesWithAlignment = [
        SubtitleCue(
          start: Duration(milliseconds: 1000),
          end: Duration(milliseconds: 2000),
          text: 'Top',
          alignment: Alignment.topCenter,
        ),
        SubtitleCue(
          start: Duration(milliseconds: 3000),
          end: Duration(milliseconds: 4000),
          text: 'Bottom',
          alignment: Alignment.bottomCenter,
        ),
        SubtitleCue(
          start: Duration(milliseconds: 5000),
          end: Duration(milliseconds: 6000),
          text: 'Left',
          alignment: Alignment.centerLeft,
        ),
      ];

      when(() => mockHttp.post(any(), headers: any(named: 'headers'), body: any(named: 'body')))
          .thenAnswer((invocation) async {
        return HttpResponse(
          200,
          Uint8List.fromList(utf8.encode(googleBody(['Arriba', 'Abajo', 'Izquierda']))),
        );
      });

      final result = await chainService.translateCues(
        cues: cuesWithAlignment,
        targetLanguage: testTargetLang,
        config: testConfig,
      );

      expect(result.length, equals(3));
      expect(result[0].alignment, equals(Alignment.topCenter));
      expect(result[1].alignment, equals(Alignment.bottomCenter));
      expect(result[2].alignment, equals(Alignment.centerLeft));
    });

    test('handles partial translation results (fewer than input cues)', () async {
      // Google post returns only 2 translations for 3 cues
      // This triggers individual fallback GET calls
      when(() => mockHttp.post(any(), headers: any(named: 'headers'), body: any(named: 'body')))
          .thenAnswer((invocation) async {
        // Only returns 2 translations for 3 input cues
        return HttpResponse(
          200,
          Uint8List.fromList(utf8.encode(googleBody(['Hola', 'Mundo']))),
        );
      });

      // Stub individual GET calls for fallback
      when(() => mockHttp.get(any()))
          .thenAnswer((invocation) async {
        final url = Uri.parse(invocation.positionalArguments[0] as String);
        // The provider encodes q via Uri.encodeQueryComponent and the client
        // may serialize spaces as '+' — match on the decoded query value.
        final q = url.queryParameters['q'];
        if (q == 'Hello World') {
          return HttpResponse(
            200,
            Uint8List.fromList(utf8.encode(googleBodySingle('Hola'))),
          );
        }
        if (q == 'How are you?') {
          return HttpResponse(
            200,
            Uint8List.fromList(utf8.encode(googleBodySingle('Mundo'))),
          );
        }
        // Goodbye -> 404, keeps original
        return HttpResponse(
          404,
          Uint8List.fromList(utf8.encode('Not Found')),
        );
      });

      final result = await chainService.translateCues(
        cues: testCues,
        targetLanguage: testTargetLang,
        config: testConfig,
      );

      expect(result.length, equals(3));
      expect(result[0].text, equals('Hola'));
      expect(result[1].text, equals('Mundo'));
      // Third cue should keep original text when translation missing
      expect(result[2].text, equals('Goodbye'));
    });
  });
}