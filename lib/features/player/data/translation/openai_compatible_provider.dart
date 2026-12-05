import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:shonenx/core/network/cancellation_token.dart';
import 'package:shonenx/core/network/http_client.dart';
import 'package:shonenx/core/utils/app_logger.dart';
import 'package:shonenx/features/player/data/translation/base_translation_provider.dart';
import 'package:shonenx/features/player/domain/subtitle_translation_models.dart';

class OpenAICompatibleProvider implements BaseTranslationProvider {
  static final _log = AppLogger.scope('OpenAICompatibleProvider');
  final HTTP _httpClient;

  OpenAICompatibleProvider(this._httpClient);

  @override
  TranslationProviderType get type => TranslationProviderType.openai;

  @override
  Future<List<String>> translateBatch({
    required List<String> texts,
    required String targetLanguage,
    String sourceLanguage = 'auto',
    required SubtitleTranslationConfig config,
    CancellationToken? cancellationToken,
  }) async {
    if (texts.isEmpty) return [];
    if (config.openaiApiKey.trim().isEmpty) {
      throw Exception('API key is missing');
    }

    var baseUrl = config.openaiBaseUrl.trim();
    if (baseUrl.endsWith('/')) {
      baseUrl = baseUrl.substring(0, baseUrl.length - 1);
    }
    final url = '$baseUrl/chat/completions';
    final model = config.openaiModel.isNotEmpty
        ? config.openaiModel
        : 'gpt-4o-mini';

    final results = <String>[];
    const chunkSize = 35;

    for (int i = 0; i < texts.length; i += chunkSize) {
      cancellationToken?.throwIfCancelled();
      final end = (i + chunkSize < texts.length) ? i + chunkSize : texts.length;
      final chunk = texts.sublist(i, end);

      final prompt =
          'Translate each item in the following JSON array of subtitle dialogue lines into "$targetLanguage". '
          'Maintain the exact item count (${chunk.length}) and sequence. '
          'Return a JSON object with a "translations" key containing the array of translated strings: {"translations": ["...", "..."]}. '
          'Original lines:\n${jsonEncode(chunk)}';

      final body = jsonEncode({
        'model': model,
        'messages': [
          {
            'role': 'system',
            'content':
                'You are a subtitle translator. You only reply with valid JSON containing the "translations" key with translated strings.',
          },
          {'role': 'user', 'content': prompt},
        ],
        'temperature': 0.2,
      });

      final chunkResults = await _retryWithBackoff(() async {
        cancellationToken?.throwIfCancelled();
        final response = await _httpClient.post(
          url,
          headers: {
            'Authorization': 'Bearer ${config.openaiApiKey.trim()}',
            'Content-Type': 'application/json',
          },
          body: body,
        );

        if (response.statusCode == 429 || (response.statusCode >= 500 && response.statusCode < 600)) {
          throw _RetryableException(
            'OpenAI compatible API error ${response.statusCode}: ${response.body}',
            statusCode: response.statusCode,
            retryAfter: _parseRetryAfter(response.headers),
          );
        }

        if (response.statusCode != 200) {
          throw Exception(
            'OpenAI compatible API error ${response.statusCode}: ${response.body}',
          );
        }

        final dynamic data = jsonDecode(response.body);
        final choices = data['choices'] as List?;
        if (choices == null || choices.isEmpty) {
          throw Exception('No choices in response');
        }

        final message = choices[0]['message'];
        final content = message?['content'] as String?;
        if (content == null || content.isEmpty) {
          throw Exception('Empty content returned');
        }

        return _extractTranslations(content, chunk.length);
      }, cancellationToken: cancellationToken);

      results.addAll(chunkResults);
    }

    return results;
  }

  List<String> _extractTranslations(String content, int expectedLength) {
    var raw = content.trim();
    if (raw.startsWith('```json')) {
      raw = raw.replaceFirst('```json', '').trim();
    }
    if (raw.startsWith('```')) {
      raw = raw.replaceFirst('```', '').trim();
    }
    if (raw.endsWith('```')) {
      raw = raw.substring(0, raw.length - 3).trim();
    }

    final dynamic decoded = jsonDecode(raw);
    List? list;
    if (decoded is List) {
      list = decoded;
    } else if (decoded is Map && decoded['translations'] is List) {
      list = decoded['translations'] as List;
    }

    if (list != null) {
      final res = list.map((e) => e.toString()).toList();
      if (res.length >= expectedLength) {
        return res.sublist(0, expectedLength);
      }
      return res;
    }

    throw Exception('Could not parse translation list from LLM output');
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

        _log.d('Retry attempt $attempt for OpenAI after ${backoffDelay.inMilliseconds}ms (status: ${e.statusCode})');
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

