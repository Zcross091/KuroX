import 'dart:convert';
import 'dart:io';

import 'package:shonenx/core/network/http_client.dart';
import 'package:shonenx/core/utils/app_logger.dart';
import 'package:shonenx/core/utils/hls_playlist.dart' show parseHlsAttributeList;

import 'hls_stream.dart';
import 'package:shonenx/core/utils/swallowed_error.dart';

class HlsPlaylist {
  static final _log = AppLogger.scope(HlsPlaylist);

  static String _encodeParam(String value) =>
      Uri.encodeQueryComponent(base64Url.encode(utf8.encode(value)));

  static String _segmentUrl({
    required int serverPort,
    required String streamId,
    required String absoluteUrl,
    String? keyUrl,
    String? iv,
  }) {
    var localSegmentUrl =
        'http://127.0.0.1:$serverPort/stream/$streamId/segment?url=${_encodeParam(absoluteUrl)}';
    if (keyUrl != null) {
      localSegmentUrl += '&key=${_encodeParam(keyUrl)}';
      if (iv != null && iv.isNotEmpty) {
        localSegmentUrl += '&iv=${Uri.encodeQueryComponent(iv)}';
      }
    }
    return localSegmentUrl;
  }

  static Future<void> processPlaylist(
    HttpRequest request,
    HlsStream stream,
    HTTP httpClient,
    int serverPort,
  ) async {
    final response = request.response;

    // Check if there is an explicit upstream URL (for nested playlists)
    final urlStr = request.uri.queryParameters['url'];
    final upstreamUrl = urlStr != null
        ? utf8.decode(base64Url.decode(urlStr))
        : stream.upstreamUrl;

    try {
      final res = await httpClient.get(
        upstreamUrl,
        headers: stream.headers,
      );

      if (res.statusCode < 200 || res.statusCode >= 300) {
        _log.w('Upstream playlist returned HTTP ${res.statusCode}');
        response.statusCode = res.statusCode;
        await response.close();
        return;
      }

      final body = res.body;
      final lines = LineSplitter.split(body).toList();
      final rewrittenLines = <String>[];

      final baseUri = Uri.parse(upstreamUrl);

      String? currentKeyUrl;
      String? currentIvStr;
      int mediaSequence = 0;

      for (var line in lines) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) {
          rewrittenLines.add(line);
          continue;
        }

        if (trimmed.startsWith('#EXT-X-MEDIA-SEQUENCE:')) {
          rewrittenLines.add(line);
          final match = RegExp(
            r'#EXT-X-MEDIA-SEQUENCE:(\d+)',
          ).firstMatch(trimmed);
          if (match != null) {
            mediaSequence = int.parse(match.group(1)!);
          }
        } else if (trimmed.startsWith('#EXT-X-KEY:')) {
          final attrs = parseHlsAttributeList(
            trimmed.substring('#EXT-X-KEY:'.length),
          );
          final method = (attrs['METHOD'] ?? '').toUpperCase();
          if (method == 'NONE') {
            currentKeyUrl = null;
            currentIvStr = null;
          } else if (method == 'AES-128') {
            final uri = attrs['URI'];
            if (uri != null && uri.isNotEmpty) {
              currentKeyUrl = _resolveUrl(baseUri, uri);
            }
            final iv = attrs['IV'];
            currentIvStr = (iv != null && iv.isNotEmpty) ? iv : null;
          } else {
            // SAMPLE-AES and other methods are handled by the player itself;
            // preserve the tag instead of stripping it.
            currentKeyUrl = null;
            currentIvStr = null;
            rewrittenLines.add(line);
            continue;
          }
          // Do NOT add AES-128/NONE #EXT-X-KEY to the rewritten playlist: the
          // local proxy decrypts segments with the resolved key + IV.
        } else if (trimmed.startsWith('#EXT-X-MAP:')) {
          final attrs = parseHlsAttributeList(
            trimmed.substring('#EXT-X-MAP:'.length),
          );
          final uri = attrs['URI'];
          if (uri == null || uri.isEmpty) {
            rewrittenLines.add(line);
          } else {
            final absoluteUrl = _resolveUrl(baseUri, uri);
            final ivToPass = currentIvStr ?? mediaSequence.toString();
            rewrittenLines.add(
              '#EXT-X-MAP:URI="${_segmentUrl(
                serverPort: serverPort,
                streamId: stream.id,
                absoluteUrl: absoluteUrl,
                keyUrl: currentKeyUrl,
                iv: ivToPass,
              )}"',
            );
          }
        } else if (trimmed.startsWith('#')) {
          // All other tags (including #EXT-X-STREAM-INF) pass through.
          rewrittenLines.add(line);
        } else {
          // It's a URI
          final absoluteUrl = _resolveUrl(baseUri, trimmed);
          final pathLower = absoluteUrl.toLowerCase();

          if (pathLower.contains('.m3u8') || pathLower.contains('.m3u')) {
            rewrittenLines.add(
              'http://127.0.0.1:$serverPort/stream/${stream.id}/playlist.m3u8?url=${_encodeParam(absoluteUrl)}',
            );
          } else {
            final ivToPass = currentIvStr ?? mediaSequence.toString();
            rewrittenLines.add(
              _segmentUrl(
                serverPort: serverPort,
                streamId: stream.id,
                absoluteUrl: absoluteUrl,
                keyUrl: currentKeyUrl,
                iv: ivToPass,
              ),
            );
            mediaSequence++;
          }
        }
      }

      final rewrittenBody = rewrittenLines.join('\n');
      response.headers.contentType = ContentType.parse(
        'application/vnd.apple.mpegurl',
      );
      response.statusCode = HttpStatus.ok;
      response.write(rewrittenBody);
      await response.close();
    } catch (e) {
      _log.e('Failed to process playlist', e);
      try {
        response.statusCode = HttpStatus.internalServerError;
        await response.close();
      } catch (e, st) {
        logSwallowedError(e, st);
      }
    }
  }

  static String _resolveUrl(Uri baseUri, String url) {
    final parsed = Uri.parse(url);
    if (parsed.hasScheme) return url;

    final resolved = baseUri.resolve(url);
    // Inherit the playlist's query string (commonly auth tokens) only when the
    // target stays on the same origin, so keys don't leak tokens or receive
    // unrelated playlist query parameters.
    if (baseUri.hasQuery &&
        !parsed.hasQuery &&
        resolved.scheme == baseUri.scheme &&
        resolved.host == baseUri.host &&
        resolved.port == baseUri.port) {
      return resolved.replace(query: baseUri.query).toString();
    }
    return resolved.toString();
  }
}
