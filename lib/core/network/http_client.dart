import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rhttp/rhttp.dart' as rhttp;
import 'package:shonenx/core/caching/cache_manager.dart';
import 'package:shonenx/core/caching/domain/cache_entry.dart';
import 'package:shonenx/core/network/doh/doh_resolver.dart';

class HttpResponse {
  final int statusCode;
  final Map<String, String>? headers;
  final Uint8List bodyBytes;

  HttpResponse(this.statusCode, this.bodyBytes, {this.headers});

  String get body {
    try {
      return utf8.decode(bodyBytes);
    } catch (_) {
      return String.fromCharCodes(bodyBytes);
    }
  }

  dynamic get json {
    if (statusCode < 200 || statusCode >= 300) {
      throw HttpException('HTTP $statusCode: $body');
    }
    if (body.trimLeft().startsWith('<')) {
      throw Exception(
        'Expected JSON but received HTML (status $statusCode). '
        'The server may be behind a Cloudflare challenge.',
      );
    }
    return jsonDecode(body);
  }
}

class HTTP {
  HTTP._internal({CacheManager? cacheManager, DohResolver? dohResolver})
    : _dohResolver = dohResolver ?? DohResolver.instance,
      _client = rhttp.RhttpClient.createSync(
        settings: rhttp.ClientSettings(
          throwOnStatusCode: false,
          userAgent:
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
          timeoutSettings: const rhttp.TimeoutSettings(
            timeout: Duration(seconds: 30),
            connectTimeout: Duration(seconds: 30),
          ),
          dnsSettings: rhttp.DnsSettings.dynamic(
            resolver: (host) =>
                (dohResolver ?? DohResolver.instance).resolve(host),
          ),
        ),
      ),
      _cache = cacheManager;

  static HTTP? _instance;

  factory HTTP({CacheManager? cacheManager, DohResolver? dohResolver}) {
    return _instance ??= HTTP._internal(
      cacheManager: cacheManager,
      dohResolver: dohResolver,
    );
  }

  final DohResolver _dohResolver;
  DohResolver get dohResolver => _dohResolver;
  final rhttp.RhttpClient _client;
  final CacheManager? _cache;

  String _normalizeBody(String input) {
    return input.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Deterministic 64-bit FNV-1a hash of [value] as hex, used to scope cache
  /// entries to an auth identity without persisting raw tokens in cache keys.
  static String _stableHash(String value) {
    // FNV-1a 64-bit using two 32-bit halves for platforms without 64-bit ints.
    var hi = 0xcbf29ce4;
    var lo = 0x84222325;
    for (final unit in value.codeUnits) {
      lo ^= unit & 0xff;
      lo = (lo * 0x01000193) & 0xffffffff;
      hi ^= (unit >> 8) & 0xff;
      hi = (hi * 0x01000193) & 0xffffffff;
    }
    return '${hi.toRadixString(16).padLeft(8, '0')}'
        '${lo.toRadixString(16).padLeft(8, '0')}';
  }

  String? _headerValue(Map<String, String>? headers, String name) {
    if (headers == null) return null;
    final target = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == target) return entry.value;
    }
    return null;
  }

  /// Builds the cache key. Auth-bearing requests (Authorization / Cookie
  /// headers) are scoped by a hash of those headers so different accounts
  /// never read each other's cached responses.
  String _buildKey(
    String url,
    Map<String, String>? query,
    Object? body,
    Map<String, String>? headers,
  ) {
    final buffer = StringBuffer(url);

    if (query != null && query.isNotEmpty) {
      buffer.write('?');

      final keys = query.keys.toList()..sort();
      for (var i = 0; i < keys.length; i++) {
        if (i > 0) buffer.write('&');
        final key = keys[i];
        buffer
          ..write(key)
          ..write('=')
          ..write(query[key]);
      }
    }

    if (body != null) {
      buffer.write(query == null || query.isEmpty ? '?' : '&');
      buffer.write('body=');

      if (body is String) {
        buffer.write(_normalizeBody(body));
      } else {
        buffer.write(_normalizeBody(jsonEncode(body)));
      }
    }

    final auth = _headerValue(headers, 'authorization');
    final cookie = _headerValue(headers, 'cookie');
    if (auth != null && auth.isNotEmpty) {
      buffer
        ..write(query == null || query.isEmpty ? '?' : '&')
        ..write('auth=')
        ..write(_stableHash(auth));
    } else if (cookie != null && cookie.isNotEmpty) {
      buffer
        ..write(query == null || query.isEmpty ? '?' : '&')
        ..write('auth=')
        ..write(_stableHash(cookie));
    }

    return buffer.toString();
  }

  Duration _getEffectiveCacheDuration(
    Map<String, String> lowerHeaders,
    Duration? cacheDuration,
  ) {
    if (cacheDuration != null && cacheDuration > Duration.zero) {
      return cacheDuration;
    }

    final cacheControl = lowerHeaders[HttpHeaders.cacheControlHeader];
    if (cacheControl != null) {
      final match = RegExp(r'max-age=(\d+)').firstMatch(cacheControl);
      if (match != null) {
        final seconds = int.tryParse(match.group(1) ?? '');
        if (seconds != null && seconds > 0) {
          return Duration(seconds: seconds);
        }
      }
    }

    return Duration.zero;
  }

  Future<HttpResponse> _request(
    String method,
    String url, {
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
    Object? body,
    Duration? cacheDuration,
    bool forceRefresh = false,
  }) async {
    final key = _buildKey(url, queryParameters, body, headers);

    final bool isCacheable =
        method == 'GET' ||
        (method == 'POST' &&
            cacheDuration != null &&
            cacheDuration > Duration.zero);

    if (!forceRefresh &&
        _cache != null &&
        _cache.cacheConfig.enableCaching &&
        !_cache.cacheConfig.bypassCache &&
        isCacheable) {
      final cached = await _cache.get(key);
      if (cached != null) {
        return HttpResponse(200, Uint8List.fromList(cached.bodyBytes));
      }
    }

    final requestHeaders = Map<String, String>.from(headers ?? {});
    rhttp.HttpBody? rBody;

    if (body != null) {
      final hasContentType = requestHeaders.keys.any(
        (k) => k.toLowerCase() == 'content-type',
      );
      if (!hasContentType) {
        requestHeaders['content-type'] = 'application/json';
      }
      rBody = rhttp.HttpBody.text(body is String ? body : jsonEncode(body));
    }

    rhttp.HttpMethod rMethod;
    switch (method.toUpperCase()) {
      case 'GET':
        rMethod = rhttp.HttpMethod.get;
        break;
      case 'POST':
        rMethod = rhttp.HttpMethod.post;
        break;
      case 'PUT':
        rMethod = rhttp.HttpMethod.put;
        break;
      case 'PATCH':
        rMethod = rhttp.HttpMethod.patch;
        break;
      case 'DELETE':
        rMethod = rhttp.HttpMethod.delete;
        break;
      case 'HEAD':
        rMethod = rhttp.HttpMethod.head;
        break;
      default:
        rMethod = rhttp.HttpMethod.get;
    }

    rhttp.HttpBytesResponse? res;
    int maxRetries = 3;
    int attempt = 0;
    
    while (attempt < maxRetries) {
      attempt++;
      try {
        res = await _client.requestBytes(
          method: rMethod,
          url: url,
          headers: requestHeaders.isNotEmpty
              ? rhttp.HttpHeaders.rawMap(requestHeaders)
              : null,
          query: queryParameters,
          body: rBody,
        );
        // Retry on server errors, rate limits (429) and request timeouts.
        final isRetryable =
            res.statusCode >= 500 ||
            res.statusCode == 429 ||
            res.statusCode == 408;
        if (!isRetryable) {
          break;
        }
        if (attempt < maxRetries) {
          var delay = Duration(milliseconds: 500 * (1 << (attempt - 1)));
          if (res.statusCode == 429) {
            String? retryAfter;
            for (final entry in res.headerMap.entries) {
              if (entry.key.toLowerCase() == 'retry-after') {
                retryAfter = entry.value;
                break;
              }
            }
            final seconds = int.tryParse(retryAfter?.trim() ?? '');
            delay = seconds != null && seconds > 0
                ? Duration(seconds: seconds.clamp(1, 5))
                : const Duration(seconds: 1);
          }
          await Future.delayed(delay);
        }
      } catch (e) {
        if (attempt >= maxRetries) {
          if (e is rhttp.RhttpTimeoutException) {
            throw HttpException('Request timeout after $maxRetries attempts');
          }
          rethrow;
        }
        // Exponential backoff before retry
        await Future.delayed(Duration(milliseconds: 500 * (1 << (attempt - 1))));
      }
    }

    if (res == null) {
      throw HttpException('Request failed after $maxRetries attempts');
    }

    final bodyBytes = res.body;
    final lowerHeaders = res.headerMap.map(
      (k, v) => MapEntry(k.toLowerCase(), v),
    );

    final contentType = lowerHeaders['content-type'];
    final responseHeaders = contentType == null
        ? <String, String>{}
        : {'content-type': contentType};

    final response = HttpResponse(
      res.statusCode,
      bodyBytes,
      headers: responseHeaders,
    );

    final effectiveTtl = _getEffectiveCacheDuration(
      lowerHeaders,
      cacheDuration,
    );

    if (effectiveTtl > Duration.zero &&
        _cache != null &&
        _cache.cacheConfig.enableCaching &&
        isCacheable &&
        res.statusCode >= 200 &&
        res.statusCode < 300 &&
        bodyBytes.isNotEmpty) {
      await _cache.put(
        key,
        CacheEntry()
          ..key = key
          ..bodyBytes = bodyBytes
          ..etag = lowerHeaders[HttpHeaders.etagHeader]
          ..lastModified = lowerHeaders[HttpHeaders.lastModifiedHeader],
        effectiveTtl,
      );
    }
    return response;
  }

  Future<HttpResponse> get(
    String url, {
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
    Duration? cacheDuration = Duration.zero,
    bool suppressLogs = false,
    bool forceRefresh = false,
  }) {
    return _request(
      'GET',
      url,
      headers: headers,
      queryParameters: queryParameters,
      cacheDuration: cacheDuration,
      forceRefresh: forceRefresh,
    );
  }

  Future<HttpResponse> post(
    String url, {
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
    Object? body,
    Duration? cacheDuration,
  }) {
    return _request(
      'POST',
      url,
      headers: headers,
      body: body,
      queryParameters: queryParameters,
      cacheDuration: cacheDuration,
    );
  }

  Future<HttpResponse> put(
    String url, {
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
    Object? body,
  }) {
    return _request(
      'PUT',
      url,
      headers: headers,
      body: body,
      queryParameters: queryParameters,
    );
  }

  Future<HttpResponse> patch(
    String url, {
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
    Object? body,
  }) {
    return _request(
      'PATCH',
      url,
      headers: headers,
      body: body,
      queryParameters: queryParameters,
    );
  }

  Future<HttpResponse> delete(
    String url, {
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
  }) {
    return _request(
      'DELETE',
      url,
      headers: headers,
      queryParameters: queryParameters,
    );
  }

  Future<HttpResponse> head(
    String url, {
    Map<String, String>? headers,
    Map<String, String>? queryParameters,
  }) {
    return _request(
      'HEAD',
      url,
      headers: headers,
      queryParameters: queryParameters,
    );
  }
}

final httpClientProvider = Provider<HTTP>((ref) {
  final cacheManager = ref.watch(cacheManagerProvider);
  return HTTP(cacheManager: cacheManager);
});
