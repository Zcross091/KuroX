import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:shonenx/core/network/cancellation_token.dart';
import 'package:shonenx/core/network/http_client.dart';
import 'package:shonenx/core/utils/app_logger.dart';
import 'package:shonenx/features/player/data/translation/base_translation_provider.dart';
import 'package:shonenx/features/player/domain/subtitle_translation_models.dart';

class GeminiTranslationProvider implements BaseTranslationProvider {
  static final _log = AppLogger.scope('GeminiTranslationProvider');
  final HTTP _httpClient;

  GeminiTranslationProvider(this._httpClient);

  @override
  TranslationProviderType get type => TranslationProviderType.gemini;

  @override
  Future<List<String>> translateBatch({
    required List<String> texts,
    required String targetLanguage,
    String sourceLanguage = 'auto',
    required SubtitleTranslationConfig config,
    CancellationToken? cancellationToken,
  }) async {
    if (texts.isEmpty) return [];
    if (config.geminiApiKey.trim().isEmpty) {
      throw Exception('Gemini API key is missing');
    }

    final results = <String>[];
    const chunkSize = 40;

    for (int i = 0; i < texts.length; i += chunkSize) {
      cancellationToken?.throwIfCancelled();
      final end = (i + chunkSize < texts.length) ? i + chunkSize : texts.length;
      final chunk = texts.sublist(i, end);

      final translatedChunk = await _translateChunk(
        chunk,
        targetLanguage: targetLanguage,
        config: config,
        cancellationToken: cancellationToken,
      );
      results.addAll(translatedChunk);
    }

    return results;
  }

  Future<List<String>> _translateChunk(
    List<String> chunk, {
    required String targetLanguage,
    required SubtitleTranslationConfig config,
    CancellationToken? cancellationToken,
  }) async {
    final model = config.geminiModel.isNotEmpty
        ? config.geminiModel
        : 'gemini-2.5-flash';
    final url =
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=${config.geminiApiKey.trim()}';

    final prompt =
        'You are an expert anime and media subtitle translator. '
        'Translate the following JSON array of subtitle dialogue lines into "$targetLanguage". '
        'Preserve the original dialogue tone, slang, character voice, and timing markers. '
        'Return ONLY a valid JSON array of translated strings with the exact same number of items (${chunk.length}) in identical order. '
        'Source lines:\n${jsonEncode(chunk)}';

    final body = jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': prompt},
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.2,
        'responseMimeType': 'application/json',
      },
    });

    return _retryWithBackoff(() async {
      cancellationToken?.throwIfCancelled();
      final response = await _httpClient.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: body,
      );

      if (response.statusCode == 429 || (response.statusCode >= 500 && response.statusCode < 600)) {
        throw _RetryableException(
          'Gemini API error ${response.statusCode}: ${response.body}',
          statusCode: response.statusCode,
          retryAfter: _parseRetryAfter(response.headers),
        );
      }

      if (response.statusCode != 200) {
        throw Exception(
          'Gemini API error ${response.statusCode}: ${response.body}',
        );
      }

      final dynamic data = jsonDecode(response.body);
      final candidates = data['candidates'] as List?;
      if (candidates == null || candidates.isEmpty) {
        throw Exception('Gemini returned no candidates');
      }

      final content = candidates[0]['content'];
      final parts = content?['parts'] as List?;
      if (parts == null || parts.isEmpty) {
        throw Exception('Gemini returned empty parts');
      }

      final text = parts[0]['text'] as String?;
      if (text == null || text.isEmpty) {
        throw Exception('Gemini returned null text');
      }

      final dynamic parsed = jsonDecode(text.trim());
      if (parsed is List) {
        final list = parsed.map((e) => e.toString()).toList();
        if (list.length == chunk.length) {
          return list;
        } else if (list.length > chunk.length) {
          return list.sublist(0, chunk.length);
        } else {
          // Pad with original lines if short
          while (list.length < chunk.length) {
            list.add(chunk[list.length]);
          }
          return list;
        }
      }

      throw Exception('Gemini did not return a JSON array');
    }, cancellationToken: cancellationToken);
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

        _log.d('Retry attempt $attempt for Gemini after ${backoffDelay.inMilliseconds}ms (status: ${e.statusCode})');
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

