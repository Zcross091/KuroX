import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shonenx/core/updates/models/github_release.dart';
import 'package:shonenx/shared/widgets/app_bottom_sheet.dart';
import 'package:shonenx/core/utils/swallowed_error.dart';

/// Windows focused in-app update sheet.
///
/// Mirrors the flow used on other platforms: detect the Windows installer
/// asset from the GitHub release, download it, then launch the installer.
class WindowsUpdateWidget extends StatefulWidget {
  final GitHubRelease release;
  final VoidCallback? onDownloadStarted;

  const WindowsUpdateWidget({
    super.key,
    required this.release,
    this.onDownloadStarted,
  });

  static Future<void> show(
    BuildContext context, {
    required GitHubRelease release,
    VoidCallback? onDownloadStarted,
  }) async {
    await AppBottomSheet.show(
      context: context,
      title: 'Windows Update',
      useRootNavigator: true,
      child: WindowsUpdateWidget(
        release: release,
        onDownloadStarted: onDownloadStarted,
      ),
    );
  }

  @override
  State<WindowsUpdateWidget> createState() => _WindowsUpdateWidgetState();
}

class _WindowsUpdateWidgetState extends State<WindowsUpdateWidget> {
  ReleaseAsset? _bestAsset;
  bool _isLoadingAsset = true;
  bool _isDownloading = false;
  bool _isCancelled = false;
  bool _installerLaunched = false;
  bool _hasError = false;
  double _progress = 0.0;
  String _statusMessage = 'Checking for Windows installer...';
  String? _errorMessage;
  File? _downloadedFile;
  File? _currentFile;
  IOSink? _currentSink;
  Timer? _previewTimer;
  final http.Client _httpClient = http.Client();

  @override
  void initState() {
    super.initState();
    _detectBestAsset();
  }

  @override
  void dispose() {
    _cancelDownload();
    _httpClient.close();
    super.dispose();
  }

  Future<void> _detectBestAsset() async {
    final asset = await widget.release.getBestAsset();

    if (!mounted) return;

    setState(() {
      _bestAsset = asset;
      _isLoadingAsset = false;
      if (asset != null) {
        final sizeMb = (asset.size / (1024 * 1024)).toStringAsFixed(1);
        _statusMessage = 'Ready to download ($sizeMb MB)';
      } else {
        _statusMessage = 'No compatible Windows installer found.';
        _errorMessage = 'No Windows .exe found in this release.';
      }
    });

    if (asset != null) {
      _startDownloadAndInstall();
    }
  }

  Future<void> _cancelDownload() async {
    _isCancelled = true;
    _previewTimer?.cancel();
    try {
      await _currentSink?.flush();
      await _currentSink?.close();
    } catch (e, st) {
      logSwallowedError(e, st);
    }
    _currentSink = null;

    if (_currentFile != null && await _currentFile!.exists()) {
      try {
        await _currentFile!.delete();
      } catch (e, st) {
        logSwallowedError(e, st);
      }
    }
    _currentFile = null;

    if (!mounted) return;
    if (_isDownloading) {
      setState(() {
        _isDownloading = false;
        _statusMessage = 'Download cancelled.';
      });
    }
  }

  Future<void> _startDownloadAndInstall() async {
    if (_bestAsset == null || _isDownloading) return;
    widget.onDownloadStarted?.call();

    setState(() {
      _isDownloading = true;
      _isCancelled = false;
      _hasError = false;
      _errorMessage = null;
      _progress = 0.0;
      _statusMessage = 'Starting download...';
    });

    try {
      final tempDir = await getTemporaryDirectory();
      final fileName = _bestAsset!.name.isNotEmpty ? _bestAsset!.name : 'KuroX-Setup.exe';
      final file = File('${tempDir.path}/${fileName}');
      _currentFile = file;

      if (await file.exists()) {
        try {
          await file.delete();
        } catch (e, st) {
          logSwallowedError(e, st);
        }
      }

      final request = http.Request('GET', Uri.parse(_bestAsset!.downloadUrl));
      request.headers['User-Agent'] = 'KuroX-App';

      final response = await _httpClient.send(request);
      if (response.statusCode != 200) {
        throw Exception('Server returned HTTP ${response.statusCode}');
      }

      if (_isCancelled) return;

      final totalBytes = response.contentLength ?? _bestAsset!.size;
      int receivedBytes = 0;
      final sink = file.openWrite();
      _currentSink = sink;

      await response.stream.forEach((chunk) {
        if (_isCancelled) return;
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0 && mounted) {
          setState(() {
            _progress = receivedBytes / totalBytes;
            final mbReceived = (receivedBytes / (1024 * 1024)).toStringAsFixed(1);
            final mbTotal = (totalBytes / (1024 * 1024)).toStringAsFixed(1);
            final percent = (_progress * 100).toInt();
            _statusMessage = 'Downloading: $mbReceived MB / $mbTotal MB ($percent%)';
          });
        }
      });

      await sink.flush();
      await sink.close();
      _currentSink = null;

      if (!mounted || _isCancelled) return;

      setState(() {
        _isDownloading = false;
        _progress = 1.0;
        _statusMessage = 'Download complete! Launching installer...';
        _downloadedFile = file;
      });

      await _launchInstaller(file);
    } catch (e) {
      if (!mounted || _isCancelled) return;
      setState(() {
        _isDownloading = false;
        _hasError = true;
        _errorMessage = e.toString();
        _statusMessage = 'Download failed: $e';
      });
    }
  }

  Future<void> _launchInstaller(File file) async {
    try {
      await Process.start(file.path, [], mode: ProcessStartMode.detached);
      if (mounted) {
        setState(() {
          _installerLaunched = true;
          _statusMessage = 'Installer launched! Please exit KuroX to finish installation.';
        });
      }
    } catch (e) {
      final result = await OpenFile.open(file.path);
      if (mounted) {
        setState(() {
          _installerLaunched = result.type == ResultType.done;
          _statusMessage = _installerLaunched
              ? 'Installer launched! Please exit KuroX to finish installation.'
              : 'Failed to launch installer: ${result.message}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    if (_isLoadingAsset) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.desktop_windows_rounded, size: 32, color: Color(0xFF0078D4)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _bestAsset?.name ?? 'Windows Installer',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _bestAsset != null
                          ? '${(_bestAsset!.size / (1024 * 1024)).toStringAsFixed(1)} MB • Windows 64-bit'
                          : 'No compatible installer',
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_isDownloading) ...[
          LinearProgressIndicator(value: _progress, minHeight: 6),
          const SizedBox(height: 8),
        ],
        Text(
          _statusMessage,
          style: TextStyle(fontSize: 13, color: _hasError ? cs.error : cs.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        if (_installerLaunched) ...[
          FilledButton.icon(
            onPressed: () {
              exit(0);
            },
            icon: const Icon(Icons.exit_to_app, size: 18),
            label: const Text('Exit KuroX & Install'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () {
              if (_downloadedFile != null) {
                _launchInstaller(_downloadedFile!);
              }
            },
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Relaunch Installer'),
          ),
        ] else if (_hasError && _errorMessage != null) ...[
          OutlinedButton.icon(
            onPressed: _startDownloadAndInstall,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Retry Download'),
          ),
        ] else if (!_isDownloading && _bestAsset != null) ...[
          FilledButton.icon(
            onPressed: _startDownloadAndInstall,
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('Download & Install'),
          ),
        ] else if (_isDownloading) ...[
          OutlinedButton.icon(
            onPressed: _cancelDownload,
            icon: const Icon(Icons.close, size: 18),
            label: const Text('Cancel'),
          ),
        ],
      ],
    );
  }
}
