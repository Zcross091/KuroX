import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:shonenx/features/downloads/domain/models/download_task.dart';
import 'package:shonenx/features/downloads/engine/download_engine.dart';
import 'package:shonenx/core/utils/hls_playlist.dart';
import 'package:shonenx/features/downloads/providers/download_prefs_provider.dart';
import 'package:shonenx/core/utils/swallowed_error.dart';

class M3U8DownloadEngine implements DownloadEngine {
  final DownloadTask task;
  final OnProgressCallback onProgress;
  final OnStatusCallback onStatus;

  Isolate? _isolate;
  SendPort? _commandPort;
  final ReceivePort _receivePort = ReceivePort();

  bool _cancelled = false;
  bool _paused = false;
  bool _isRunning = false;

  final int concurrentSegments;
  final RemuxerPreference remuxerPreference;

  M3U8DownloadEngine({
    required this.task,
    this.concurrentSegments = 4,
    this.remuxerPreference = RemuxerPreference.auto,
    required this.onProgress,
    required this.onStatus,
  });

  @override
  Future<void> start() async {
    _isRunning = true;
    _paused = false;
    _cancelled = false;

    onStatus(DownloadStatus.downloading);

    try {
      final config = _M3U8TaskConfig(
        id: task.id,
        url: task.url,
        savePath: task.savePath,
        headers: task.headersMap,
        concurrentSegments: concurrentSegments,
        remuxerPreference: remuxerPreference.name,
        sendPort: _receivePort.sendPort,
      );

      _isolate = await Isolate.spawn(_m3u8Worker, config);

      _receivePort.listen((msg) async {
        if (_cancelled || _paused) return;
        if (msg is SendPort) {
          _commandPort = msg;
        } else if (msg is Map<String, dynamic>) {
          final type = msg['type'];
          if (type == 'progress') {
            final downloaded = msg['downloadedBytes'] as int;
            final total = msg['totalBytes'] as int;
            final downloadedSegs = msg['downloadedSegments'] as int? ?? 0;
            final totalSegs = msg['totalSegments'] as int? ?? 0;
            onProgress(
              downloadedBytes: downloaded,
              totalBytes: total,
              downloadedSegments: downloadedSegs,
              totalSegments: totalSegs,
              progress: total > 0
                  ? downloaded / total
                  : (totalSegs > 0 ? downloadedSegs / totalSegs : 0.0),
            );
          } else if (type == 'status') {
            final statusStr = msg['status'] as String;
            if (statusStr == 'completed') {
              // The worker may rename a raw MPEG-TS output to `.ts`; keep the
              // task metadata in sync with the real file on disk.
              final finalPath = msg['finalPath'] as String?;
              if (finalPath != null && finalPath.isNotEmpty) {
                task.savePath = finalPath;
                task.fileName = p.basename(finalPath);
              }
              onStatus(DownloadStatus.completed);
              _cleanup();
            } else if (statusStr == 'failed') {
              onStatus(DownloadStatus.failed);
              _cleanup();
            }
          }
        } else if (msg is String) {
          if (msg.startsWith('err:')) {
            if (!_cancelled && !_paused) {
              onStatus(DownloadStatus.failed);
            }
            _cleanup();
          }
        }
      });
    } catch (e) {
      if (!_cancelled && !_paused) {
        onStatus(DownloadStatus.failed);
      }
      _cleanup();
    }
  }

  @override
  Future<void> pause() async {
    _paused = true;
    _commandPort?.send('cancel');
    // Let the worker finish its current write and exit cleanly; segments are
    // written atomically via .part + rename, so even a hard kill is safe.
    final isolate = _isolate;
    if (isolate != null) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    _cleanup();
    onStatus(DownloadStatus.paused);
  }

  @override
  Future<void> cancel() async {
    _cancelled = true;
    _commandPort?.send('cancel');
    _cleanup();

    final file = File(task.savePath);
    if (await file.exists()) {
      try {
        await file.delete();
      } catch (e, st) {
        logSwallowedError(e, st);
      }
    }

    final tempDir = Directory('${p.dirname(task.savePath)}/.temp_${task.id}');
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } catch (e, st) {
        logSwallowedError(e, st);
      }
    }

    onStatus(DownloadStatus.canceled);
  }

  void _cleanup() {
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _commandPort = null;
    _isRunning = false;
    _receivePort.close();
  }
}

class _M3U8TaskConfig {
  final int id;
  final String url;
  final String savePath;
  final Map<String, String> headers;
  final int concurrentSegments;
  final String remuxerPreference;
  final SendPort sendPort;

  _M3U8TaskConfig({
    required this.id,
    required this.url,
    required this.savePath,
    required this.headers,
    this.concurrentSegments = 4,
    this.remuxerPreference = 'auto',
    required this.sendPort,
  });
}

Future<void> _m3u8Worker(_M3U8TaskConfig task) async {
  final cmdPort = ReceivePort();
  task.sendPort.send(cmdPort.sendPort);

  bool isCancelled = false;
  cmdPort.listen((msg) {
    if (msg == 'cancel') isCancelled = true;
  });

  final client = http.Client();

  try {
    final tempDir = Directory('${p.dirname(task.savePath)}/.temp_${task.id}');
    await tempDir.create(recursive: true);

    final selection = await _parsePlaylist(
      task.url,
      task.headers,
      client,
    );

    if (selection.videoSegments.isEmpty) {
      throw Exception("Empty playlist");
    }

    final audioSegments = selection.audioSegments ?? const <_Segment>[];
    final allSegments = <_Segment>[
      ...selection.videoSegments,
      ...audioSegments,
    ];

    final batchSize = task.concurrentSegments > 0 ? task.concurrentSegments : 4;
    int completedSegments = 0;
    int totalSegments = allSegments.length;
    int totalDownloadedBytes = 0;
    DateTime lastLog = DateTime.now();

    for (var s in allSegments) {
      final f = File(p.join(tempDir.path, s.fileName));
      // Only trust fully written segments. A partial .part file left behind
      // by an interrupted write is discarded and re-downloaded.
      if (f.existsSync() && f.lengthSync() > 0) {
        completedSegments++;
        totalDownloadedBytes += f.lengthSync();
      } else if (f.existsSync()) {
        try {
          f.deleteSync();
        } catch (_) {}
      }
    }

    for (var i = 0; i < allSegments.length; i += batchSize) {
      if (isCancelled) break;

      final end = (i + batchSize < allSegments.length)
          ? i + batchSize
          : allSegments.length;
      final batch = allSegments.sublist(i, end);

      await Future.wait(
        batch.map((seg) async {
          if (isCancelled) return;
          final file = File(p.join(tempDir.path, seg.fileName));

          if (file.existsSync() && file.lengthSync() > 0) return;

          final bytes = await _fetch(seg.url, task.headers, client);
          if (bytes == null) {
            throw Exception("Failed to download segment ${seg.fileName}");
          }

          final data = seg.key != null
              ? _decrypt(bytes, seg.key!, seg.iv, seg.seq)
              : bytes;
          final partFile = File('${file.path}.part');
          await partFile.writeAsBytes(data, flush: true);
          if (await file.exists()) {
            await file.delete();
          }
          await partFile.rename(file.path);
          completedSegments++;
          totalDownloadedBytes += data.length;
        }),
      );

      if (DateTime.now().difference(lastLog).inMilliseconds > 1000) {
        final estTotal = completedSegments > 0
            ? (totalDownloadedBytes ~/ completedSegments) * totalSegments
            : 0;
        task.sendPort.send({
          'type': 'progress',
          'downloadedBytes': totalDownloadedBytes,
          'totalBytes': estTotal,
          'downloadedSegments': completedSegments,
          'totalSegments': totalSegments,
        });
        lastLog = DateTime.now();
      }
    }

    if (isCancelled) throw Exception("Cancelled");

    final videoStitchedPath = p.join(tempDir.path, 'video_stitched.ts');
    await _stitchSegments(selection.videoSegments, tempDir, videoStitchedPath);

    String? audioStitchedPath;
    if (audioSegments.isNotEmpty) {
      audioStitchedPath = p.join(tempDir.path, 'audio_stitched.ts');
      await _stitchSegments(audioSegments, tempDir, audioStitchedPath);
    }

    bool wroteOutput = false;
    bool remuxedToMp4 = false;
    var outputPath = task.savePath;

    if (audioStitchedPath != null) {
      // The variant keeps its audio in a separate playlist. Interleaving the
      // two elementary streams requires a real muxer; simple concatenation
      // would produce a silent file.
      var muxed = await _muxWithFfmpeg(
        videoStitchedPath,
        audioStitchedPath,
        outputPath,
      );
      remuxedToMp4 = muxed;
      if (!muxed) {
        // Pure-Dart fallback so separate-audio HLS works on Android/iOS too:
        // both renditions are MPEG-TS, which is a packet stream that players
        // can read with video and audio packets interleaved back-to-back.
        muxed = await _interleaveTs(
          videoStitchedPath,
          audioStitchedPath,
          outputPath,
        );
      }
      if (!muxed) {
        throw Exception(
          "This stream stores audio in a separate HLS playlist and could not "
          "be muxed on this device. Choose a source with muxed audio.",
        );
      }
      wroteOutput = true;
    } else if (task.remuxerPreference == 'auto' &&
        (Platform.isLinux || Platform.isWindows || Platform.isMacOS)) {
      try {
        final check = await Process.run('ffmpeg', ['-version']);
        if (check.exitCode == 0) {
          final res = await Process.run('ffmpeg', [
            '-y',
            '-i',
            videoStitchedPath,
            '-c',
            'copy',
            outputPath,
          ]);
          if (res.exitCode == 0 &&
              File(outputPath).existsSync() &&
              File(outputPath).lengthSync() > 0) {
            wroteOutput = true;
            remuxedToMp4 = true;
          }
        }
      } catch (_) {
        wroteOutput = false;
      }
    }

    if (!wroteOutput) {
      await File(videoStitchedPath).copy(outputPath);
    }

    // Plain HLS TS segments copied (or TS-interleaved) into a `.mp4` name are
    // still MPEG-TS. Rename to `.ts` so players and the offline tab see the
    // true container; only ffmpeg's remux produces a real MP4.
    if (!remuxedToMp4 && outputPath.toLowerCase().endsWith('.mp4')) {
      final outFile = File(outputPath);
      if (await outFile.exists() && await outFile.length() >= 188) {
        try {
          final first = await outFile.openRead(0, 1).first;
          if (first.isNotEmpty && first.first == 0x47) {
            final tsPath =
                '${outputPath.substring(0, outputPath.length - 4)}.ts';
            await outFile.rename(tsPath);
            outputPath = tsPath;
          }
        } catch (_) {
          // Keep the requested path when the probe/rename fails.
        }
      }
    }

    await tempDir.delete(recursive: true);

    task.sendPort.send({
      'type': 'progress',
      'downloadedBytes': totalDownloadedBytes,
      'totalBytes': totalDownloadedBytes,
      'downloadedSegments': totalSegments,
      'totalSegments': totalSegments,
    });
    task.sendPort.send({
      'type': 'status',
      'status': 'completed',
      'finalPath': outputPath,
    });
  } catch (e) {
    if (!isCancelled) {
      // Keep already-completed segments in tempDir so a retry or the user's
      // resume does not throw away downloaded progress. Temp data is removed
      // when the task is cancelled or after a successful stitch.
      task.sendPort.send('err:$e');
    }
  } finally {
    client.close();
    Isolate.exit();
  }
}

class _PlaylistSelection {
  final List<_Segment> videoSegments;

  /// Audio segments from an `#EXT-X-MEDIA` rendition, or `null` when the
  /// selected variant carries its own audio.
  final List<_Segment>? audioSegments;

  const _PlaylistSelection({
    required this.videoSegments,
    this.audioSegments,
  });
}

Future<_PlaylistSelection> _parsePlaylist(
  String url,
  Map<String, String> headers,
  http.Client client,
) async {
  final bytes = await _fetch(url, headers, client);
  if (bytes == null) throw Exception("Failed to load m3u8");

  final content = utf8.decode(bytes, allowMalformed: true);
  final master = parseHlsMasterPlaylist(content, Uri.parse(url));

  if (master != null) {
    final variant = master.selectBestVariant();
    if (variant == null) {
      throw Exception("Master playlist has no playable variants");
    }

    final videoSegments = await _parseMediaPlaylist(
      variant.uri,
      headers,
      client,
      namePrefix: 'v',
    );

    // Only download audio separately when the chosen variant does not mux it.
    final rendition = master.audioRenditionFor(variant);
    final audioUri = rendition?.uri;
    final audioSegments = audioUri == null
        ? null
        : await _parseMediaPlaylist(
            audioUri,
            headers,
            client,
            namePrefix: 'a',
          );

    return _PlaylistSelection(
      videoSegments: videoSegments,
      audioSegments: audioSegments,
    );
  }

  return _PlaylistSelection(
    videoSegments: await _parseMediaPlaylist(
      url,
      headers,
      client,
      namePrefix: 'v',
      content: content,
    ),
  );
}

Future<List<_Segment>> _parseMediaPlaylist(
  String url,
  Map<String, String> headers,
  http.Client client, {
  required String namePrefix,
  String? content,
}) async {
  String text;
  if (content != null) {
    text = content;
  } else {
    final bytes = await _fetch(url, headers, client);
    if (bytes == null) throw Exception("Failed to load m3u8");
    text = utf8.decode(bytes, allowMalformed: true);
  }

  final baseUri = Uri.parse(url);
  final segments = <_Segment>[];

  Uint8List? key, iv;
  int mediaSeq = 0;
  int fileIndex = 0;
  int segmentCount = 0;

  for (final line in LineSplitter.split(text)) {
    final trim = line.trim();
    if (trim.isEmpty) continue;

    if (trim.startsWith('#EXT-X-MEDIA-SEQUENCE:')) {
      mediaSeq = int.tryParse(trim.split(':').last) ?? 0;
    } else if (trim.startsWith('#EXT-X-MAP')) {
      final mapUri = RegExp(r'URI="([^"]+)"').firstMatch(trim)?.group(1);
      if (mapUri != null) {
        segments.add(
          _Segment(
            resolveHlsUri(baseUri, mapUri).toString(),
            key,
            iv,
            -1,
            '${namePrefix}_init.mp4',
          ),
        );
      }
    } else if (trim.startsWith('#EXT-X-KEY')) {
      final keyUri = RegExp(r'URI="([^"]+)"').firstMatch(trim)?.group(1);
      final ivHex = RegExp(
        r'IV=(?:0x)?([0-9A-Fa-f]+)',
        caseSensitive: false,
      ).firstMatch(trim)?.group(1);
      final method = RegExp(
        r'METHOD=([^,\s]+)',
        caseSensitive: false,
      ).firstMatch(trim)?.group(1)?.toUpperCase();

      if (method == 'NONE') {
        key = null;
        iv = null;
      } else if (method == null || method == 'AES-128') {
        if (keyUri != null) {
          key = await _fetch(
            resolveHlsUri(baseUri, keyUri).toString(),
            headers,
            client,
          );
          if (key == null) throw Exception("Failed to fetch decryption key");
        }
        if (ivHex != null) {
          iv = _hexToBytes(ivHex);
        } else if (keyUri != null) {
          // A new key without an explicit IV resets to the media sequence IV.
          iv = null;
        }
      } else {
        throw Exception("Unsupported HLS encryption method: $method");
      }
    } else if (!trim.startsWith('#')) {
      segments.add(
        _Segment(
          resolveHlsUri(baseUri, trim).toString(),
          key,
          iv,
          mediaSeq + segmentCount,
          '${namePrefix}_${fileIndex}.ts',
        ),
      );
      segmentCount++;
      fileIndex++;
    }
  }

  return segments;
}

Future<void> _stitchSegments(
  List<_Segment> segments,
  Directory tempDir,
  String outputPath,
) async {
  final sink = File(outputPath).openWrite();
  try {
    for (final segment in segments) {
      final file = File(p.join(tempDir.path, segment.fileName));
      if (file.existsSync() && file.lengthSync() > 0) {
        await sink.addStream(file.openRead());
      } else {
        throw Exception(
          "Missing or corrupted segment ${segment.fileName} during stitching",
        );
      }
    }
  } finally {
    await sink.close();
  }
}

/// Interleaves two MPEG-TS streams into one playable transport stream.
///
/// Each MPEG-TS packet is 188 bytes starting with sync byte 0x47. Writing
/// chunks of packets from the video and audio files in alternation produces a
/// valid single TS file without needing an external muxer.
Future<bool> _interleaveTs(
  String videoPath,
  String audioPath,
  String outputPath,
) async {
  const packetSize = 188;
  const packetsPerChunk = 16;
  final chunkSize = packetSize * packetsPerChunk;
  try {
    final videoFile = File(videoPath);
    final audioFile = File(audioPath);
    if (!await videoFile.exists() || !await audioFile.exists()) return false;
    final videoLength = await videoFile.length();
    final audioLength = await audioFile.length();
    if (videoLength == 0 || audioLength == 0) return false;
    if (videoLength % packetSize != 0 || audioLength % packetSize != 0) {
      return false;
    }
    final vSync = (await videoFile.openRead(0, 1).first).first;
    final aSync = (await audioFile.openRead(0, 1).first).first;
    if (vSync != 0x47 || aSync != 0x47) {
      return false;
    }

    final vRaf = await videoFile.open();
    final aRaf = await audioFile.open();
    final out = await File(outputPath).open(mode: FileMode.write);
    try {
      var vPos = 0;
      var aPos = 0;
      while (vPos < videoLength || aPos < audioLength) {
        if (vPos < videoLength) {
          final len = (videoLength - vPos) < chunkSize
              ? (videoLength - vPos)
              : chunkSize;
          await vRaf.setPosition(vPos);
          final data = await vRaf.read(len);
          await out.writeFrom(data);
          vPos += data.length;
        }
        if (aPos < audioLength) {
          final len = (audioLength - aPos) < chunkSize
              ? (audioLength - aPos)
              : chunkSize;
          await aRaf.setPosition(aPos);
          final data = await aRaf.read(len);
          await out.writeFrom(data);
          aPos += data.length;
        }
      }
      await out.flush();
    } finally {
      await vRaf.close();
      await aRaf.close();
      await out.close();
    }
    return await File(outputPath).length() > 0;
  } catch (_) {
    return false;
  }
}

/// Interleaves the video and audio elementary streams with ffmpeg.
///
/// Returns `false` when ffmpeg is not available or fails, so callers can fail
/// loudly instead of writing a silent video file.
Future<bool> _muxWithFfmpeg(
  String videoPath,
  String audioPath,
  String outputPath,
) async {
  try {
    final check = await Process.run('ffmpeg', ['-version']);
    if (check.exitCode != 0) return false;

    final result = await Process.run('ffmpeg', [
      '-y',
      '-i',
      videoPath,
      '-i',
      audioPath,
      '-map',
      '0:v:0',
      '-map',
      '1:a:0',
      '-c',
      'copy',
      outputPath,
    ]);
    return result.exitCode == 0 &&
        File(outputPath).existsSync() &&
        File(outputPath).lengthSync() > 0;
  } catch (_) {
    return false;
  }
}

Future<Uint8List?> _fetch(
  String url,
  Map<String, String> headers,
  http.Client client,
) async {
  for (int i = 0; i < 3; i++) {
    try {
      final res = await client.get(Uri.parse(url), headers: headers);
      if (res.statusCode == 200) return res.bodyBytes;
    } catch (_) {
      await Future.delayed(const Duration(seconds: 1));
    }
  }
  return null;
}

Uint8List _decrypt(Uint8List bytes, Uint8List key, Uint8List? iv, int seq) {
  final effectiveIV = iv ?? _seqToIV(seq);
  try {
    final encrypter = Encrypter(
      AES(Key(key), mode: AESMode.cbc, padding: 'PKCS7'),
    );
    return Uint8List.fromList(
      encrypter.decryptBytes(Encrypted(bytes), iv: IV(effectiveIV)),
    );
  } catch (e) {
    final fallbackEncrypter = Encrypter(
      AES(Key(key), mode: AESMode.cbc, padding: null),
    );
    return Uint8List.fromList(
      fallbackEncrypter.decryptBytes(Encrypted(bytes), iv: IV(effectiveIV)),
    );
  }
}

Uint8List _seqToIV(int seq) {
  final iv = Uint8List(16);
  int s = seq < 0 ? 0 : seq;
  for (int i = 15; i >= 0; i--) {
    iv[i] = (s >> (8 * (15 - i))) & 0xFF;
  }
  return iv;
}

Uint8List _hexToBytes(String hex) {
  hex = hex.padLeft(32, '0');
  return Uint8List.fromList(
    List.generate(
      16,
      (i) => int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16),
    ),
  );
}

class _Segment {
  final String url;
  final Uint8List? key;
  final Uint8List? iv;
  final int seq;

  /// Name of the downloaded file inside the task's temp directory.
  final String fileName;
  _Segment(this.url, this.key, this.iv, this.seq, this.fileName);
}
