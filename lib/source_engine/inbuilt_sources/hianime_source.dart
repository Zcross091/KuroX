import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:shonenx/core/network/cf_client.dart';
import 'package:shonenx/core/utils/app_logger.dart';
import 'package:shonenx/shared/models/unified_episode.dart';
import 'package:shonenx/shared/models/unified_media.dart';
import 'package:shonenx/shared/models/video_server.dart';
import 'package:shonenx/shared/models/video_stream.dart';
import 'package:shonenx/source_engine/models/source_info.dart';
import 'package:shonenx/source_engine/models/source_setting.dart';
import 'package:shonenx/source_engine/providers/anime_source.dart';
import 'package:shonenx/core/utils/swallowed_error.dart';

class HiAnimeSource implements AnimeSource, SourceConfigurable {
  static const String defaultBaseUrl = 'https://hianime.fm';
  String _baseUrl = defaultBaseUrl;

  /// Alternate hosts tried when the primary endpoint times out or errors.
  static const List<String> _mirrors = [
    'https://hianime.fm',
    'https://hianime.to',
    'https://aniwatchtv.to',
  ];

  List<String> _candidateBases() {
    final base =
        _baseUrl.endsWith('/') ? _baseUrl.substring(0, _baseUrl.length - 1) : _baseUrl;
    return [base, ..._mirrors.where((mirror) => mirror != base)];
  }

  /// Normalizes any cached/provider id (full mirror URL, `/watch/<slug>?ep=…`
  /// path, or bare slug) down to the plain anime slug, e.g. `naruto-1335`.
  static String normalizeSlug(String id) {
    var value = id.trim();
    final pipe = value.indexOf('|');
    if (pipe >= 0) value = value.substring(0, pipe);
    value = value.split('?').first.split('#').first.trim();
    if (value.contains('://')) {
      final uri = Uri.tryParse(value);
      if (uri != null && uri.pathSegments.isNotEmpty) {
        value = uri.pathSegments.last;
      }
    } else if (value.contains('/')) {
      final segments = value.split('/').where((s) => s.isNotEmpty).toList();
      if (segments.isNotEmpty) value = segments.last;
    }
    return value.trim();
  }

  /// Trailing numeric id of a slug (`naruto-1335` → `1335`), if present.
  static String? slugTrailingId(String slug) {
    final normalized = normalizeSlug(slug);
    if (RegExp(r'^\d+$').hasMatch(normalized)) return normalized;
    return RegExp(r'-(\d+)$').firstMatch(normalized)?.group(1);
  }

  /// Extracts the raw numeric anime id from a detail page body.
  /// hianime.fm exposes it via `<meta name="hi-anime-id">` / `data-animeid`;
  /// older mirrors used `data-anime-id` attributes instead.
  static String? extractRawIdFromHtml(String body) {
    final doc = html_parser.parse(body);
    final metaId =
        doc.querySelector('meta[name="hi-anime-id"]')?.attributes['content']?.trim();
    if (metaId != null && metaId.isNotEmpty) return metaId;
    final dataAnimeId =
        doc.querySelector('[data-animeid]')?.attributes['data-animeid']?.trim();
    if (dataAnimeId != null && dataAnimeId.isNotEmpty) return dataAnimeId;
    final legacy = doc.querySelector('#ani_detail')?.attributes['data-anime-id'] ??
        doc.querySelector('.anis-content')?.attributes['data-anime-id'] ??
        doc.querySelector('.anisc-detail')?.attributes['data-id'];
    if (legacy != null && legacy.isNotEmpty) return legacy;
    final canonical = doc.querySelector('link[rel="canonical"]')?.attributes['href'] ??
        doc.querySelector('meta[property="og:url"]')?.attributes['content'];
    if (canonical != null) {
      final id = slugTrailingId(canonical);
      if (id != null) return id;
    }
    return null;
  }

  final http.Client _client = http.Client();
  final ScopedLogger _log = AppLogger.scope('HiAnimeSource');

  static const Map<String, String> _defaultHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36',
    'Accept':
        'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8',
    'Accept-Language': 'en-US,en;q=0.9',
  };

  String get _effectiveUserAgent {
    final ua = CFClient.instance.currentUserAgent;
    return ua.isNotEmpty ? ua : _defaultHeaders['User-Agent']!;
  }

  /// GET with Cloudflare clearance (cookies + the UA they were solved with)
  /// from the in-app WebView solver, when available. Callers pass only their
  /// extra headers (e.g. Referer); defaults are merged here.
  Future<http.Response> _get(
    Uri uri, {
    Map<String, String>? headers,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final merged = <String, String>{..._defaultHeaders};
    try {
      await CFClient.instance.init();
      final cfUserAgent = CFClient.instance.currentUserAgent;
      if (cfUserAgent.isNotEmpty) merged['User-Agent'] = cfUserAgent;
      final cfCookies = CFClient.instance.getCookiesForHost(uri.host);
      if (cfCookies != null && cfCookies.isNotEmpty) {
        merged['Cookie'] = cfCookies;
      }
    } catch (_) {
      // Cloudflare clearance is optional; fall back to plain requests.
    }
    if (headers != null) merged.addAll(headers);
    return _client.get(uri, headers: merged).timeout(timeout);
  }

  @override
  SourceInfo get sourceInfo => SourceInfo(
        id: 'inbuilt_hianime',
        name: 'Public API',
        type: SourceType.inbuilt,
        mediaType: MediaType.ANIME,
        iconUrl: null,
        baseUrl: _baseUrl,
        lang: 'en',
      );

  // In-memory response caches for instant (<100ms) re-queries
  final Map<String, List<UnifiedMedia>> _searchCache = {};
  final Map<String, List<UnifiedEpisode>> _episodesCache = {};
  final Map<String, List<VideoServer>> _serversCache = {};

  @override
  Future<List<SourceSetting>> getSettingsSchema() async {
    return [
      SourceSetting(
        id: 'base_url',
        name: 'API Endpoint',
        description: 'Primary endpoint for Public API streams',
        type: SettingType.select,
        defaultValue: 'https://hianime.fm',
        options: const [
          'https://hianime.fm',
          'https://hianime.to',
          'https://aniwatchtv.to',
        ],
      ),
    ];
  }

  @override
  Future<bool> saveSetting(String settingId, dynamic value) async {
    if (settingId == 'base_url' && value is String && value.isNotEmpty) {
      _baseUrl = value.endsWith('/') ? value.substring(0, value.length - 1) : value;
      _searchCache.clear();
      _episodesCache.clear();
      _serversCache.clear();
      return true;
    }
    return false;
  }

  @override
  void applySettings(Map<String, dynamic> settings) {
    final value = settings['base_url'];
    if (value is String && value.isNotEmpty) {
      saveSetting('base_url', value);
    }
  }

  @override
  Future<List<String>> getFilterGenres() async => const [
        'Action',
        'Adventure',
        'Comedy',
        'Drama',
        'Fantasy',
        'Horror',
        'Mystery',
        'Romance',
        'Sci-Fi',
        'Slice of Life',
        'Sports',
        'Supernatural',
        'Thriller',
      ];

  @override
  Future<List<String>> getFilterTags() async => const [];

  @override
  Future<List<UnifiedMedia>> search(
    String query,
    MediaType type, {
    int page = 1,
    bool isAdult = false,
    List<String> sort = const ['SEARCH_MATCH'],
    List<String> genres = const [],
    List<String> tags = const [],
  }) async {
    final cacheKey = '$query|$page';
    if (_searchCache.containsKey(cacheKey)) {
      return _searchCache[cacheKey]!;
    }

    final methodLog = _log.child('search');
    try {
      final cleanQuery = query.trim();
      if (cleanQuery.isEmpty) {
        return _executeSearch('', page);
      }

      // Sanitize colons, hyphens, and multiple spaces into clean keywords
      final sanitizedQuery = cleanQuery
          .replaceAll(RegExp(r'[:\-_/]+'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      // Query HiAnime with original keyword first
      List<UnifiedMedia> results = await _executeSearch(cleanQuery, page);

      // If no results and query contains punctuation, fallback to sanitized query
      if (results.isEmpty &&
          sanitizedQuery != cleanQuery &&
          sanitizedQuery.isNotEmpty) {
        results = await _executeSearch(sanitizedQuery, page);
      }

      if (results.isNotEmpty) {
        _searchCache[cacheKey] = results;
      }
      return results;
    } catch (e, st) {
      methodLog.e('Search failed for "$query"', [e, st]);
      return [];
    }
  }

  Future<List<UnifiedMedia>> _executeSearch(String cleanQuery, int page) async {
    for (final base in _candidateBases()) {
      final url = cleanQuery.isEmpty
          ? '$base/top-airing?page=$page'
          : '$base/search?keyword=${Uri.encodeQueryComponent(cleanQuery)}&page=$page';
      try {
        final response = await _get(Uri.parse(url));
        if (response.statusCode != 200) continue;

        final results = _parseSearchResults(response.body);
        if (results.isNotEmpty) return results;
      } catch (_) {
        // Try the next mirror if this domain failed
      }
    }
    return [];
  }

  List<UnifiedMedia> _parseSearchResults(String body) {
    final document = html_parser.parse(body);
    final items = document.querySelectorAll('.film_list-wrap .flw-item');

    final results = <UnifiedMedia>[];

    for (final item in items) {
      final titleEl = item.querySelector('.film-detail .film-name a') ??
          item.querySelector('.film-name a');
      final posterEl = item.querySelector('.film-poster img');

      if (titleEl == null) continue;

      final title = titleEl.text.trim();
      final href = titleEl.attributes['href'] ?? '';
      final poster = posterEl?.attributes['data-src'] ??
          posterEl?.attributes['src'] ??
          '';

      final cleanSlug = normalizeSlug(href);

      if (cleanSlug.isEmpty) continue;

      results.add(
        UnifiedMedia(
          id: cleanSlug,
          type: MediaType.ANIME,
          sourceId: sourceInfo.id,
          sourceName: sourceInfo.name,
          providerId: cleanSlug,
          title: MediaTitle(english: title),
          cover: poster,
        ),
      );
    }
    return results;
  }

  @override
  Future<List<UnifiedMedia>> getTrending({int page = 1}) async {
    return search('', MediaType.ANIME, page: page);
  }

  @override
  Future<UnifiedMedia> getDetails(String providerId, MediaType type) async {
    final methodLog = _log.child('getDetails');
    try {
      final slug = normalizeSlug(providerId);

      final response = await _get(
        Uri.parse('$_baseUrl/$slug'),
        timeout: const Duration(seconds: 12),
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to fetch details (HTTP ${response.statusCode})');
      }

      final document = html_parser.parse(response.body);
      final title = document.querySelector('.anisc-detail .film-name')?.text.trim() ??
          document.querySelector('h2.film-name')?.text.trim() ??
          slug;

      final poster = document.querySelector('.anisc-poster img')?.attributes['src'] ??
          document.querySelector('.film-poster img')?.attributes['src'];

      final desc = document.querySelector('.anisc-detail .text')?.text.trim() ??
          document.querySelector('.film-description')?.text.trim();

      final genres = document
          .querySelectorAll('.item-list a')
          .map((e) => e.text.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      return UnifiedMedia(
        id: providerId,
        type: MediaType.ANIME,
        sourceId: sourceInfo.id,
        sourceName: sourceInfo.name,
        providerId: slug,
        title: MediaTitle(english: title),
        cover: poster,
        description: desc,
        genres: genres,
      );
    } catch (e, st) {
      methodLog.e('getDetails failed for $providerId', [e, st]);
      return UnifiedMedia(
        id: providerId,
        type: MediaType.ANIME,
        sourceId: sourceInfo.id,
        sourceName: sourceInfo.name,
        providerId: providerId,
        title: MediaTitle(english: providerId),
      );
    }
  }

  @override
  Future<List<UnifiedEpisode>> getEpisodes(String animeId) async {
    final cleanId = normalizeSlug(animeId);
    if (cleanId.isEmpty) return [];
    if (_episodesCache.containsKey(cleanId)) {
      return _episodesCache[cleanId]!;
    }

    final methodLog = _log.child('getEpisodes');
    try {
      // 1. Resolve raw anime numeric id (handles slugs without a numeric
      // suffix and stale cached ids from older mirrors)
      final rawId = await _resolveRawId(cleanId);
      if (rawId == null) {
        methodLog.w('Could not resolve raw numeric ID for $animeId');
        return [];
      }

      // 2. Fetch episodes list AJAX (primary domain plus mirror hosts)
      final referer = cleanId == rawId ? '$_baseUrl/' : '$_baseUrl/$cleanId';
      final epEndpoints = [
        '$_baseUrl/api/theme/episode/list/$rawId',
        '$_baseUrl/ajax/v2/episode/list/$rawId',
        'https://hianime.fm/api/theme/episode/list/$rawId',
        'https://hianime.to/api/theme/episode/list/$rawId',
      ];

      for (final endpoint in epEndpoints) {
        try {
          final res = await _get(
            Uri.parse(endpoint),
            headers: {
              'X-Requested-With': 'XMLHttpRequest',
              'Referer': referer,
            },
            timeout: Duration(
              seconds: endpoint.startsWith(_baseUrl) ? 12 : 6,
            ),
          );

          if (res.statusCode != 200 || !res.body.contains('ep-item')) continue;

          final episodes = _parseEpisodes(res.body);
          if (episodes.isEmpty) continue;

          episodes.sort((a, b) => a.number.compareTo(b.number));
          _episodesCache[cleanId] = episodes;
          return episodes;
        } catch (e, st) {
          logSwallowedError(e, st);
        }
      }

      return [];
    } catch (e, st) {
      methodLog.e('getEpisodes failed for $animeId', [e, st]);
      return [];
    }
  }

  Future<String?> _resolveRawId(String cleanId) async {
    final direct = slugTrailingId(cleanId);
    if (direct != null) return direct;

    // Slug without a numeric suffix: resolve via the detail page
    // (hianime.fm exposes `<meta name="hi-anime-id">`; older mirrors
    // used `data-anime-id` attributes).
    try {
      final res = await _get(
        Uri.parse('$_baseUrl/$cleanId'),
        timeout: const Duration(seconds: 12),
      );
      if (res.statusCode == 200) {
        final fromPage = extractRawIdFromHtml(res.body);
        if (fromPage != null) return fromPage;
      }
    } catch (e, st) {
      logSwallowedError(e, st);
    }

    // Last resort: search by the slug words and reuse the matched slug's id.
    final titleGuess = cleanId.replaceAll('-', ' ').trim();
    if (titleGuess.isNotEmpty) {
      try {
        final results = await _executeSearch(titleGuess, 1);
        for (final result in results) {
          final id = slugTrailingId(result.id);
          if (id != null) return id;
        }
      } catch (e, st) {
        logSwallowedError(e, st);
      }
    }
    return null;
  }

  List<UnifiedEpisode> _parseEpisodes(String body) {
    final data = jsonDecode(body);
    final html = data['html'] as String? ?? '';
    if (html.isEmpty) return [];

    final doc = html_parser.parse(html);
    final epItems = doc.querySelectorAll('.ep-item');

    final episodes = <UnifiedEpisode>[];

    for (final item in epItems) {
      final id = item.attributes['data-id'];
      final numberStr = item.attributes['data-number'];
      final title = item.attributes['title']?.trim() ??
          item.querySelector('.ep-name')?.text.trim() ??
          'Episode $numberStr';

      if (id == null || numberStr == null) continue;

      final epNum = double.tryParse(numberStr) ?? 0.0;

      episodes.add(
        UnifiedEpisode(
          id: '$id|$numberStr|$title',
          title: title,
          number: epNum,
        ),
      );
    }
    return episodes;
  }

  @override
  Future<List<VideoServer>> getServers(String episodeId) async {
    final epId = episodeId.contains('|') ? episodeId.split('|')[0] : episodeId;
    if (_serversCache.containsKey(epId)) {
      return _serversCache[epId]!;
    }

    final methodLog = _log.child('getServers');
    try {
      final srvEndpoints = [
        '$_baseUrl/api/theme/episode/servers?episodeId=$epId',
        '$_baseUrl/ajax/v2/episode/servers?episodeId=$epId',
        'https://hianime.fm/api/theme/episode/servers?episodeId=$epId',
        'https://hianime.to/api/theme/episode/servers?episodeId=$epId',
      ];

      http.Response? response;
      String? responseBase;
      for (final endpoint in srvEndpoints) {
        final endpointUri = Uri.parse(endpoint);
        final endpointBase =
            '${endpointUri.scheme}://${endpointUri.host}';
        try {
          final res = await _get(
            endpointUri,
            headers: {
              'X-Requested-With': 'XMLHttpRequest',
              // The Referer must match the host that actually served the
              // request, not always the configured primary host.
              'Referer': '$endpointBase/',
            },
            timeout: Duration(
              seconds: endpoint.startsWith(_baseUrl) ? 10 : 6,
            ),
          );

          if (res.statusCode == 200 && res.body.contains('server-item')) {
            response = res;
            responseBase = endpointBase;
            break;
          }
        } catch (e, st) {
          logSwallowedError(e, st);
        }
      }

      if (response == null || response.statusCode != 200) return [];
      final servingBase = responseBase ?? _baseUrl;
      final configuredBase = _baseUrl.endsWith('/')
          ? _baseUrl.substring(0, _baseUrl.length - 1)
          : _baseUrl;
      final serverIdPrefix = servingBase == configuredBase
          ? ''
          : '$servingBase|';

      final data = jsonDecode(response.body);
      final html = data['html'] as String? ?? '';
      if (html.isEmpty) return [];

      final doc = html_parser.parse(html);
      final serverItems = doc.querySelectorAll('.server-item');

      final servers = <VideoServer>[];

      for (final item in serverItems) {
        final serverHash = item.attributes['data-hash'];
        final serverId = item.attributes['data-id'];
        final serverTypeStr = item.attributes['data-type']?.toLowerCase() ?? 'sub';
        final serverName = item.attributes['data-server-name'] ?? item.text.trim();

        final isDub = serverTypeStr == 'dub';
        final serverType = isDub ? ServerType.dub : ServerType.sub;

        if (serverHash != null && serverHash.isNotEmpty) {
          // Direct embed hash
          servers.add(
            VideoServer(
              id: 'hash:$serverHash',
              name: '$serverName (${isDub ? 'Dub' : 'Sub'})',
              type: serverType,
            ),
          );
        } else if (serverId != null && serverId.isNotEmpty) {
          // Server id is only valid on the host that served the list; keep
          // the host alongside it so getSources queries the same mirror.
          servers.add(
            VideoServer(
              id: '$serverIdPrefix$serverId',
              name: '$serverName (${isDub ? 'Dub' : 'Sub'})',
              type: serverType,
            ),
          );
        }
      }

      if (servers.isNotEmpty) {
        _serversCache[epId] = servers;
      }
      return servers;
    } catch (e, st) {
      methodLog.e('getServers failed for $episodeId', [e, st]);
      return [];
    }
  }

  @override
  Future<List<VideoStream>> getSources(
    String episodeId,
    VideoServer server, {
    bool sequentialDownload = false,
  }) async {
    final methodLog = _log.child('getSources');
    try {
      // 1. Direct embed resolution (e.g. zokoanime / megaplay embeds)
      if (server.id.startsWith('hash:')) {
        final rawHash = server.id.substring(5);
        final embedUrl = utf8.decode(base64.decode(base64.normalize(rawHash)));

        final embedUri = Uri.parse(embedUrl);
        final embedHost = '${embedUri.scheme}://${embedUri.host}';

        final embedRes = await _get(
          embedUri,
          headers: {
            'Referer': '$_baseUrl/',
          },
          timeout: const Duration(seconds: 10),
        );

        if (embedRes.statusCode != 200) return [];

        final pMatch = RegExp(r'window\.__P\s*=\s*"([^"]+)"').firstMatch(embedRes.body);
        if (pMatch != null) {
          try {
            final blob = pMatch.group(1)!;
            final bytes = base64.decode(base64.normalize(blob));
            final xored = Uint8List(bytes.length);
            const key = 'otaku-embed-v1';
            for (int i = 0; i < bytes.length; i++) {
              xored[i] = bytes[i] ^ key.codeUnitAt(i % key.length);
            }

            final jsonStr = utf8.decode(xored);
            final streamData = jsonDecode(jsonStr);
            final m3u8Url = streamData['src']?.toString();

            if (m3u8Url != null && m3u8Url.isNotEmpty) {
              final subtitles = <SubtitleTrack>[];
              if (streamData['subtitles'] is List) {
                for (final sub in streamData['subtitles']) {
                  if (sub is Map && sub['src'] != null) {
                    final label = sub['label']?.toString() ?? sub['lang']?.toString() ?? 'English';
                    subtitles.add(SubtitleTrack(
                      url: sub['src'].toString(),
                      language: label,
                    ));
                  }
                }
              }

              final isDub = server.type == ServerType.dub;
              final defaultQuality = isDub ? 'Auto (Dub)' : 'Auto';

              return [
                VideoStream(
                  url: m3u8Url,
                  quality: defaultQuality,
                  headers: {
                    'Referer': '$embedHost/',
                    'User-Agent': _effectiveUserAgent,
                  },
                  subtitles: subtitles,
                ),
              ];
            }
          } catch (e, st) {
            methodLog.w('Failed to decode embed hash: $e', [st]);
          }
        }
        // A hash embed can only be resolved from its embed page; never fall
        // through to the ajax endpoint with a literal `hash:` id.
        return [];
      }

      // 2. Fallback to Zorotheme / MegaCloud resolution
      var serverHost = _baseUrl;
      var rawServerId = server.id;
      final separator = server.id.indexOf('|');
      if (separator > 0) {
        serverHost = server.id.substring(0, separator);
        rawServerId = server.id.substring(separator + 1);
      }
      final sourcesUrl =
          '$serverHost/ajax/v2/episode/sources?id=$rawServerId';
      final response = await _get(
        Uri.parse(sourcesUrl),
        headers: {
          'X-Requested-With': 'XMLHttpRequest',
          'Referer': '$serverHost/',
        },
        timeout: const Duration(seconds: 10),
      );

      if (response.statusCode != 200) return [];

      final data = jsonDecode(response.body);
      final link = data['link'] as String?;
      if (link == null || link.isEmpty) return [];

      final embedUri = Uri.parse(link);
      final embedHost = '${embedUri.scheme}://${embedUri.host}';
      final pathSegments = embedUri.pathSegments;
      final sourceId = pathSegments.isNotEmpty ? pathSegments.last : '';

      if (sourceId.isEmpty) return [];

      final embedApiUrl = '$embedHost/embed-2/ajax/e-1/getSources?id=$sourceId';
      final streamResponse = await _get(
        Uri.parse(embedApiUrl),
        headers: {
          'X-Requested-With': 'XMLHttpRequest',
          'Referer': link,
        },
        timeout: const Duration(seconds: 10),
      );

      if (streamResponse.statusCode != 200) return [];

      final streamData = jsonDecode(streamResponse.body);
      final sources = streamData['sources'];
      final tracks = streamData['tracks'] as List<dynamic>? ?? [];

      final subtitles = <SubtitleTrack>[];
      for (final t in tracks) {
        if (t is Map) {
          final file = t['file']?.toString();
          final label = t['label']?.toString() ?? 'English';
          final kind = t['kind']?.toString() ?? 'captions';
          if (file != null && file.isNotEmpty && (kind == 'captions' || kind == 'subtitles')) {
            subtitles.add(SubtitleTrack(url: file, language: label));
          }
        }
      }

      final isDub = server.type == ServerType.dub;
      final defaultQuality = isDub ? 'Auto (Dub)' : 'Auto';
      final headers = <String, String>{
        'Referer': '$embedHost/',
        'User-Agent': _effectiveUserAgent,
      };

      final videoStreams = <VideoStream>[];

      if (sources is List) {
        for (final s in sources) {
          if (s is Map && s['file'] != null) {
            final streamUrl = s['file'].toString();
            videoStreams.add(
              VideoStream(
                url: streamUrl,
                quality: defaultQuality,
                headers: headers,
                subtitles: subtitles,
              ),
            );
          }
        }
      }

      return videoStreams;
    } catch (e, st) {
      methodLog.e('getSources failed for server ${server.id}', [e, st]);
      return [];
    }
  }
}
