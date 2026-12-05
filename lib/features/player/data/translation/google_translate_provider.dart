import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:shonenx/core/network/cancellation_token.dart';
import 'package:shonenx/core/network/http_client.dart';
import 'package:shonenx/core/utils/app_logger.dart';
import 'package:shonenx/features/player/data/translation/base_translation_provider.dart';
import 'package:shonenx/features/player/domain/subtitle_translation_models.dart';

class GoogleTranslateProvider implements BaseTranslationProvider {
  static final _log = AppLogger.scope('GoogleTranslateProvider');
  final HTTP _httpClient;

  GoogleTranslateProvider(this._httpClient);

  @override
  TranslationProviderType get type => TranslationProviderType.google;

  @override
  Future<List<String>> translateBatch({
    required List<String> texts,
    required String targetLanguage,
    String sourceLanguage = 'auto',
    required SubtitleTranslationConfig config,
    CancellationToken? cancellationToken,
  }) async {
    if (texts.isEmpty) return [];

    // Clean target language code e.g. 'eng' -> 'en', 'spa' -> 'es'
    final tl = _mapToGoogleLang(targetLanguage);
    final results = <String>[];

    // Batch in chunks of 20 to ensure reliability with public web RPC
    const chunkSize = 20;
    for (int i = 0; i < texts.length; i += chunkSize) {
      cancellationToken?.throwIfCancelled();
      final end = (i + chunkSize < texts.length) ? i + chunkSize : texts.length;
      final chunk = texts.sublist(i, end);

      final translatedChunk = await _translateChunk(
        chunk,
        targetLanguage: tl,
        sourceLanguage: sourceLanguage,
        cancellationToken: cancellationToken,
      );
      results.addAll(translatedChunk);
    }

    return results;
  }

  Future<List<String>> _translateChunk(
    List<String> chunk, {
    required String targetLanguage,
    required String sourceLanguage,
    CancellationToken? cancellationToken,
  }) async {
    const delimiter = ' \n[[---§---]]\n ';
    final combinedText = chunk.join(delimiter);

    final uri = Uri.parse(
      'https://translate.googleapis.com/translate_a/single?client=gtx&sl=$sourceLanguage&tl=$targetLanguage&dt=t',
    );

    return _retryWithBackoff(() async {
      cancellationToken?.throwIfCancelled();
      final response = await _httpClient.post(
        uri.toString(),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded;charset=utf-8',
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        },
        body: 'q=${Uri.encodeQueryComponent(combinedText)}',
      );

      if (response.statusCode == 429 || (response.statusCode >= 500 && response.statusCode < 600)) {
        throw _RetryableException(
          'Google Translate error: HTTP ${response.statusCode} - ${response.body}',
          statusCode: response.statusCode,
          retryAfter: _parseRetryAfter(response.headers),
        );
      }

      if (response.statusCode != 200) {
        throw Exception(
          'Google Translate error: HTTP ${response.statusCode} - ${response.body}',
        );
      }

      final dynamic data = jsonDecode(response.body);
      if (data is! List || data.isEmpty || data[0] is! List) {
        throw Exception('Unexpected response format from Google Translate');
      }

      final sb = StringBuffer();
      for (final segment in data[0] as List) {
        if (segment is List && segment.isNotEmpty && segment[0] != null) {
          sb.write(segment[0].toString());
        }
      }

      final translatedCombined = sb.toString();
      final parts = translatedCombined.split(RegExp(r'\s*\[\[---§---\]\]\s*'));

      if (parts.length == chunk.length) {
        return parts.map((p) => p.trim()).toList();
      } else {
        // Fallback: translate individually if delimiter was corrupted
        _log.w(
          'Delimiter mismatch (${parts.length} vs ${chunk.length}), translating individually',
        );
        return _translateIndividually(
          chunk,
          targetLanguage: targetLanguage,
          sourceLanguage: sourceLanguage,
          cancellationToken: cancellationToken,
        );
      }
    }, cancellationToken: cancellationToken);
  }

  Future<List<String>> _translateIndividually(
    List<String> chunk, {
    required String targetLanguage,
    required String sourceLanguage,
    CancellationToken? cancellationToken,
  }) async {
    final list = <String>[];
    for (final text in chunk) {
      cancellationToken?.throwIfCancelled();
      if (text.trim().isEmpty) {
        list.add(text);
        continue;
      }
      final uri = Uri.parse(
        'https://translate.googleapis.com/translate_a/single?client=gtx&sl=$sourceLanguage&tl=$targetLanguage&dt=t&q=${Uri.encodeQueryComponent(text)}',
      );
      final response = await _retryWithBackoff(() async {
        cancellationToken?.throwIfCancelled();
        final response = await _httpClient.get(uri.toString());
        if (response.statusCode == 429 || (response.statusCode >= 500 && response.statusCode < 600)) {
          throw _RetryableException(
            'Google Translate error: HTTP ${response.statusCode}',
            statusCode: response.statusCode,
            retryAfter: _parseRetryAfter(response.headers),
          );
        }
        return response;
      }, cancellationToken: cancellationToken);

      if (response.statusCode == 200) {
        final dynamic data = jsonDecode(response.body);
        final sb = StringBuffer();
        if (data is List && data.isNotEmpty && data[0] is List) {
          for (final segment in data[0] as List) {
            if (segment is List && segment.isNotEmpty && segment[0] != null) {
              sb.write(segment[0].toString());
            }
          }
        }
        list.add(sb.toString().trim());
      } else {
        list.add(text);
      }
    }
    return list;
  }

  String _mapToGoogleLang(String lang) {
    final lower = lang.toLowerCase().trim();
    if (lower.length == 2) return lower;
    const map = {
      'eng': 'en',
      'spa': 'es',
      'fre': 'fr',
      'ger': 'de',
      'por': 'pt',
      'ita': 'it',
      'rus': 'ru',
      'ara': 'ar',
      'hin': 'hi',
      'ind': 'id',
      'tur': 'tr',
      'vie': 'vi',
      'tha': 'th',
      'pol': 'pl',
      'chi': 'zh-CN',
      'zho': 'zh-CN',
      'kor': 'ko',
      'jpn': 'ja',
      'dut': 'nl',
      'tgl': 'tl',
      'fil': 'tl',
      'may': 'ms',
      'msa': 'ms',
      'swe': 'sv',
      'ukr': 'uk',
      'rum': 'ro',
      'ron': 'ro',
      'gre': 'el',
      'ell': 'el',
      'hun': 'hu',
      'cze': 'cs',
      'ces': 'cs',
      'dan': 'da',
      'fin': 'fi',
      'nor': 'no',
      'heb': 'iw',
    };
    return map[lower] ?? lower;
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

        _log.d('Retry attempt $attempt for Google Translate after ${backoffDelay.inMilliseconds}ms (status: ${e.statusCode})');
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

