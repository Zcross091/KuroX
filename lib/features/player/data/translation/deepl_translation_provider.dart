import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:shonenx/core/network/cancellation_token.dart';
import 'package:shonenx/core/network/http_client.dart';
import 'package:shonenx/core/utils/app_logger.dart';
import 'package:shonenx/features/player/data/translation/base_translation_provider.dart';
import 'package:shonenx/features/player/domain/subtitle_translation_models.dart';

class DeepLTranslationProvider implements BaseTranslationProvider {
  static final _log = AppLogger.scope('DeepLTranslationProvider');
  final HTTP _httpClient;

  DeepLTranslationProvider(this._httpClient);

  @override
  TranslationProviderType get type => TranslationProviderType.deepl;

  @override
  Future<List<String>> translateBatch({
    required List<String> texts,
    required String targetLanguage,
    String sourceLanguage = 'auto',
    required SubtitleTranslationConfig config,
    CancellationToken? cancellationToken,
  }) async {
    if (texts.isEmpty) return [];
    if (config.deeplApiKey.trim().isEmpty) {
      throw Exception('DeepL API key is missing');
    }

    final key = config.deeplApiKey.trim();
    final isFreeKey = key.endsWith(':fx') || !config.deeplUsePro;
    final host = isFreeKey ? 'api-free.deepl.com' : 'api.deepl.com';
    final url = 'https://$host/v2/translate';

    final targetLang = _mapToDeepLLang(targetLanguage);
    final results = <String>[];
    const chunkSize = 50;

    for (int i = 0; i < texts.length; i += chunkSize) {
      cancellationToken?.throwIfCancelled();
      final end = (i + chunkSize < texts.length) ? i + chunkSize : texts.length;
      final chunk = texts.sublist(i, end);

      final body = jsonEncode({'text': chunk, 'target_lang': targetLang});

      final chunkResults = await _retryWithBackoff(() async {
        cancellationToken?.throwIfCancelled();
        final response = await _httpClient.post(
          url,
          headers: {
            'Authorization': 'DeepL-Auth-Key $key',
            'Content-Type': 'application/json',
          },
          body: body,
        );

        if (response.statusCode == 429 || (response.statusCode >= 500 && response.statusCode < 600)) {
          throw _RetryableException(
            'DeepL API error ${response.statusCode}: ${response.body}',
            statusCode: response.statusCode,
            retryAfter: _parseRetryAfter(response.headers),
          );
        }

        if (response.statusCode != 200) {
          throw Exception(
            'DeepL API error ${response.statusCode}: ${response.body}',
          );
        }

        final dynamic data = jsonDecode(response.body);
        final translations = data['translations'] as List?;
        if (translations == null) {
          throw Exception('DeepL returned null translations list');
        }

        return translations
            .map((item) => (item['text'] ?? '').toString())
            .toList();
      }, cancellationToken: cancellationToken);

      results.addAll(chunkResults);
    }

    return results;
  }

  String _mapToDeepLLang(String lang) {
    final lower = lang.toLowerCase().trim();
    const deepLMap = {
      'en': 'EN-US',
      'eng': 'EN-US',
      'es': 'ES',
      'spa': 'ES',
      'de': 'DE',
      'ger': 'DE',
      'fr': 'FR',
      'fre': 'FR',
      'it': 'IT',
      'ita': 'IT',
      'ja': 'JA',
      'jpn': 'JA',
      'pl': 'PL',
      'pol': 'PL',
      'pt': 'PT-BR',
      'por': 'PT-BR',
      'ru': 'RU',
      'rus': 'RU',
      'zh': 'ZH',
      'chi': 'ZH',
      'nl': 'NL',
      'dut': 'NL',
      'ko': 'KO',
      'kor': 'KO',
      'id': 'ID',
      'ind': 'ID',
      'uk': 'UK',
      'ukr': 'UK',
      'tr': 'TR',
      'tur': 'TR',
      'ar': 'AR',
      'ara': 'AR',
      'sv': 'SV',
      'swe': 'SV',
      'da': 'DA',
      'dan': 'DA',
      'fi': 'FI',
      'fin': 'FI',
      'el': 'EL',
      'gre': 'EL',
      'hu': 'HU',
      'hun': 'HU',
      'cs': 'CS',
      'cze': 'CS',
      'ro': 'RO',
      'rum': 'RO',
    };
    return deepLMap[lower] ?? lower.toUpperCase();
  }

  /// Parses the Retry-After header value (seconds or HTTP-date).
  int? _parseRetryAfter(Map<String, String>? headers) {
    if (headers == null) return null;
    final retryAfter = headers['retry-after'] ?? headers['Retry-After'];
    if (retryAfter == null) return null;
    // Try parsing as seconds
    final seconds = int.tryParse(retryAfter.trim());
    if (seconds != null) return seconds;
    // Try parsing as HTTP-date
    try {
      final date = DateTime.parse(retryAfter);
      return date.difference(DateTime.now()).inSeconds.clamp(1, 300);
    } catch (_) {
      return null;
    }
  }

  /// Executes [fn] with exponential backoff and jitter for retryable errors.
  /// Max 3 attempts, base delay 1 second, max delay 30 seconds.
  Future<T> _retryWithBackoff<T>(
    Future<T> Function() fn, {
    CancellationToken? cancellationToken,
  }) async {
    const maxAttempts = 3;
    const baseDelay = Duration(seconds: 1);
    const maxDelay = Duration(seconds: 30);
    int attempt = 0;

    while (true) {
      cancellationToken?.throwIfCancelled();
      try {
        return await fn();
      } on _RetryableException catch (e) {
        attempt++;
        if (attempt >= maxAttempts) rethrow;
        cancellationToken?.throwIfCancelled();

        // Use Retry-After header if available, otherwise exponential backoff with jitter
        final retryAfterSeconds = e.retryAfter ?? 0;
        final backoffDelay = retryAfterSeconds > 0
            ? Duration(seconds: retryAfterSeconds.clamp(1, maxDelay.inSeconds))
            : _calculateBackoff(attempt, baseDelay, maxDelay);

        _log.d('Retry attempt $attempt for DeepL after ${backoffDelay.inMilliseconds}ms (status: ${e.statusCode})');
        await _sleep(backoffDelay, cancellationToken);
      }
    }
  }

  Duration _calculateBackoff(int attempt, Duration baseDelay, Duration maxDelay) {
    // Exponential backoff: base * 2^attempt + jitter
    final expDelay = baseDelay.inMilliseconds * (1 << attempt);
    final jitter = Random().nextInt(1000); // 0-1000ms jitter
    final delay = min(expDelay + jitter, maxDelay.inMilliseconds);
    return Duration(milliseconds: delay);
  }

  Future<void> _sleep(Duration duration, CancellationToken? cancellationToken) async {
    final completer = Completer<void>();
    final timer = Timer(duration, () => completer.complete());
    cancellationToken?.onCancel(() {
      timer.cancel();
      completer.completeError(CancelledException('Sleep cancelled'));
    });
    await completer.future;
  }
}

class _RetryableException implements Exception {
  final String message;
  final int statusCode;
  final int? retryAfter;

  const _RetryableException(this.message, {required this.statusCode, this.retryAfter});

  @override
  String toString() => '_RetryableException: $message (status: $statusCode)';
}

