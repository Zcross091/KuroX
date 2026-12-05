/// Pure helpers for parsing HLS master playlists.
///
/// The downloader needs more than "the first `#EXT-X-STREAM-INF`". Streams
/// that advertise their audio as a separate `#EXT-X-MEDIA` rendition produce
/// video-only files when the audio playlist is ignored, which is the root
/// cause of the "downloaded episode has no audio" reports.
///
/// Keeping the parsing here makes it unit-testable without network access or
/// platform channels.
library;

/// A single video variant advertised in a master playlist.
class HlsVariant {
  /// Absolute URI of the variant's media playlist.
  final String uri;

  final int? bandwidth;
  final int? width;
  final int? height;

  /// `AUDIO` attribute of `#EXT-X-STREAM-INF`.
  ///
  /// A `null` group means the variant already carries its own audio.
  final String? audioGroupId;
  final String? codecs;

  const HlsVariant({
    required this.uri,
    this.bandwidth,
    this.width,
    this.height,
    this.audioGroupId,
    this.codecs,
  });

  /// Whether this variant is expected to contain both video and audio.
  bool get isMuxed => audioGroupId == null;

  int get pixels => (width ?? 0) * (height ?? 0);
}

/// A rendition advertised by `#EXT-X-MEDIA` in a master playlist.
class HlsAudioRendition {
  /// Absolute URI of the audio media playlist, or `null` when the rendition
  /// is delivered in-band by the variant itself.
  final String? uri;

  final String groupId;
  final String? name;
  final String? language;
  final bool isDefault;
  final bool isAutoselect;

  const HlsAudioRendition({
    required this.groupId,
    this.uri,
    this.name,
    this.language,
    this.isDefault = false,
    this.isAutoselect = false,
  });
}

/// Parsed master playlist.
class HlsMasterPlaylist {
  final List<HlsVariant> variants;
  final List<HlsAudioRendition> audioRenditions;

  const HlsMasterPlaylist({
    required this.variants,
    required this.audioRenditions,
  });

  bool get isEmpty => variants.isEmpty;

  /// Returns `true` when [content] looks like a master (multivariant)
  /// playlist rather than a media playlist.
  static bool looksLikeMaster(String content) {
    for (final line in content.split('\n')) {
      if (line.trimLeft().startsWith('#EXT-X-STREAM-INF')) return true;
    }
    return false;
  }

  /// Picks the variant to download.
  ///
  /// Variants that already include audio are preferred over higher-resolution
  /// variants with a separate audio group: a silent 1080p file is worse than a
  /// muxed 720p one, and muxing is not available on every platform. A variant
  /// that references an audio group delivered in-band (`URI` absent) still
  /// counts as muxed.
  HlsVariant? selectBestVariant() {
    final playable = variants.where((v) => v.uri.isNotEmpty).toList();
    if (playable.isEmpty) return null;

    final muxed = playable.where((v) => audioRenditionFor(v) == null).toList();
    final pool = muxed.isNotEmpty ? muxed : playable;

    pool.sort((a, b) {
      final byPixels = b.pixels.compareTo(a.pixels);
      if (byPixels != 0) return byPixels;
      final byBandwidth = (b.bandwidth ?? 0).compareTo(a.bandwidth ?? 0);
      if (byBandwidth != 0) return byBandwidth;
      return 0;
    });
    return pool.first;
  }

  /// Returns the audio rendition that belongs to [variant], if the variant
  /// does not carry its own audio.
  HlsAudioRendition? audioRenditionFor(HlsVariant variant) {
    final groupId = variant.audioGroupId;
    if (groupId == null) return null;

    final candidates = audioRenditions
        .where((r) => r.groupId == groupId && r.uri != null)
        .toList();
    if (candidates.isEmpty) return null;

    // Prefer the declared default, then an autoselectable rendition, then the
    // first one in playlist order.
    for (final rendition in candidates) {
      if (rendition.isDefault) return rendition;
    }
    for (final rendition in candidates) {
      if (rendition.isAutoselect) return rendition;
    }
    return candidates.first;
  }

  /// Whether a selectable variant needs an audio playlist outside the video
  /// stream.
  ///
  /// A `#EXT-X-MEDIA` tag without a `URI` means the rendition is carried in the
  /// variant itself, so it must not be treated as separate audio. This is used
  /// by playback quality extraction: reducing such a master to its video
  /// variants would produce silent playback.
  bool hasSeparateAudio() => variants.any((v) => audioRenditionFor(v) != null);
}

/// Parses [content] as an HLS master playlist.
///
/// [baseUri] is the URL the playlist was fetched from and is used to resolve
/// relative variant/rendition URIs. Returns `null` when [content] is not a
/// master playlist.
HlsMasterPlaylist? parseHlsMasterPlaylist(String content, Uri baseUri) {
  if (!HlsMasterPlaylist.looksLikeMaster(content)) return null;

  final variants = <HlsVariant>[];
  final audioRenditions = <HlsAudioRendition>[];
  final lines = content.split('\n');

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i].trim();
    if (line.isEmpty) continue;

    if (line.startsWith('#EXT-X-MEDIA:')) {
      final attrs = parseHlsAttributeList(
        line.substring('#EXT-X-MEDIA:'.length),
      );
      // Audio renditions are the only ones relevant to downloads. Subtitle and
      // closed-caption renditions do not affect the media file.
      if ((attrs['TYPE'] ?? '').toUpperCase() == 'AUDIO') {
        final groupId = attrs['GROUP-ID'];
        if (groupId == null || groupId.isEmpty) continue;
        final rawUri = attrs['URI'];
        audioRenditions.add(
          HlsAudioRendition(
            groupId: groupId,
            uri: rawUri == null || rawUri.isEmpty
                ? null
                : resolveHlsUri(baseUri, rawUri).toString(),
            name: attrs['NAME'],
            language: attrs['LANGUAGE'],
            isDefault: (attrs['DEFAULT'] ?? '').toUpperCase() == 'YES',
            isAutoselect: (attrs['AUTOSELECT'] ?? '').toUpperCase() == 'YES',
          ),
        );
      }
      continue;
    }

    if (line.startsWith('#EXT-X-STREAM-INF:')) {
      final attrs = parseHlsAttributeList(
        line.substring('#EXT-X-STREAM-INF:'.length),
      );

      // The URI is the next non-comment, non-empty line.
      var uriLine = '';
      for (var j = i + 1; j < lines.length; j++) {
        final next = lines[j].trim();
        if (next.isEmpty) continue;
        if (next.startsWith('#')) break;
        uriLine = next;
        i = j;
        break;
      }
      if (uriLine.isEmpty) continue;

      final resolution = attrs['RESOLUTION'];
      int? width;
      int? height;
      if (resolution != null) {
        final parts = resolution.toLowerCase().split('x');
        if (parts.length == 2) {
          width = int.tryParse(parts[0]);
          height = int.tryParse(parts[1]);
        }
      }

      final audioGroupId = attrs['AUDIO'];
      variants.add(
        HlsVariant(
          uri: resolveHlsUri(baseUri, uriLine).toString(),
          bandwidth: int.tryParse(attrs['BANDWIDTH'] ?? ''),
          width: width,
          height: height,
          audioGroupId: audioGroupId == null || audioGroupId.isEmpty
              ? null
              : audioGroupId,
          codecs: attrs['CODECS'],
        ),
      );
    }
  }

  return HlsMasterPlaylist(
    variants: variants,
    audioRenditions: audioRenditions,
  );
}

/// Parses an HLS attribute list such as
/// `BANDWIDTH=1280000,CODECS="avc1.4d401f,mp4a.40.2",RESOLUTION=1280x720`.
///
/// Commas inside quoted values are preserved.
Map<String, String> parseHlsAttributeList(String input) {
  final result = <String, String>{};
  final buffer = StringBuffer();
  var inQuotes = false;
  var key = '';

  void commit() {
    final entry = buffer.toString().trim();
    buffer.clear();
    if (entry.isEmpty || key.isEmpty) {
      key = '';
      return;
    }
    var value = entry;
    if (value.length >= 2 && value.startsWith('"') && value.endsWith('"')) {
      value = value.substring(1, value.length - 1);
    }
    result[key] = value;
    key = '';
  }

  for (var i = 0; i < input.length; i++) {
    final char = input[i];
    if (char == '"') {
      inQuotes = !inQuotes;
      buffer.write(char);
      continue;
    }
    if (char == '=' && !inQuotes && key.isEmpty) {
      key = buffer.toString().trim();
      buffer.clear();
      continue;
    }
    if (char == ',' && !inQuotes) {
      commit();
      continue;
    }
    buffer.write(char);
  }
  commit();

  return result;
}

/// Resolves a playlist URI against [baseUri].
///
/// When [url] is relative and carries no query string, the base query is
/// preserved. Some sources sign every URL with a token in the query and the
/// variant URIs rely on it.
Uri resolveHlsUri(Uri baseUri, String url) {
  final parsed = Uri.parse(url);
  if (parsed.hasScheme) return parsed;

  final resolved = baseUri.resolve(url);
  if (baseUri.hasQuery && !parsed.hasQuery) {
    return resolved.replace(query: baseUri.query);
  }
  return resolved;
}
