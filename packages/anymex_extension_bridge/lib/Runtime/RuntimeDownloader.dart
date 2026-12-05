import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:archive/archive_io.dart';
import '../AnymeXBridge.dart';
import 'RuntimePaths.dart';
import 'RuntimeController.dart';

class RuntimeDownloader {
  static final RuntimeDownloader _instance = RuntimeDownloader._internal();
  factory RuntimeDownloader() => _instance;
  RuntimeDownloader._internal();

  final _paths = RuntimePaths();
  final _client = http.Client();

  static const String androidApkUrl =
      "https://github.com/RyanYuuki/AnymeXExtensionRuntimeBridge/releases/latest/download/anymex_runtime_host.apk";
  static const String desktopJarUrl =
      "https://github.com/RyanYuuki/AnymeXExtensionRuntimeBridge/releases/latest/download/anymex_desktop_runtime.jar";
  static const String dex2jarUrl =
      "https://github.com/pxb1988/dex2jar/releases/download/v2.4/dex-tools-v2.4.zip";

  static String get _jreUrl {
    if (Platform.isWindows) {
      return "https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.12+7/OpenJDK17U-jre_x64_windows_hotspot_17.0.12_7.zip";
    } else if (Platform.isMacOS) {
      final arch = _getMacArch();
      if (arch == 'arm64') {
        return "https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.12+7/OpenJDK17U-jre_aarch64_mac_hotspot_17.0.12_7.tar.gz";
      } else {
        return "https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.12+7/OpenJDK17U-jre_x64_mac_hotspot_17.0.12_7.tar.gz";
      }
    } else {
      final arch = _getLinuxArch();
      if (arch == 'aarch64' || arch == 'arm64') {
        return "https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.12+7/OpenJDK17U-jre_aarch64_linux_hotspot_17.0.12_7.tar.gz";
      } else {
        return "https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.12+7/OpenJDK17U-jre_x64_linux_hotspot_17.0.12_7.tar.gz";
      }
    }
  }

  static String _getMacArch() {
    try {
      final result = Process.runSync('uname', ['-m']);
      return result.stdout.toString().trim().toLowerCase();
    } catch (_) {
      return 'x64';
    }
  }

  static String _getLinuxArch() {
    try {
      final result = Process.runSync('uname', ['-m']);
      return result.stdout.toString().trim().toLowerCase();
    } catch (_) {
      return 'x64';
    }
  }

  Future<void> setupRuntime({String? customUrl, bool force = false, String? localApkPath}) async {
    final controller = RuntimeController.it;
    if (controller.isDownloading.value) return;

    controller.isDownloading.value = true;
    controller.updateStatus("Initializing setup...");
    controller.updateProgress(0.0, "");

    try {
      final bridgePath = await _paths.bridgePath;
      final bridgeFile = File(bridgePath);
      final jreDir = await _paths.jreDir;
      final toolsDir = await _paths.toolsDir;
      final dex2jarPath = await _paths.dex2jarPath;

      final bool isDesktop = !Platform.isAndroid;

      bool needsBridge =
          (localApkPath == null) && (force || !await bridgeFile.exists());

      // A `jre` folder can exist and still be unusable: an interrupted download
      // or a failed extraction leaves an empty directory behind. Checking for a
      // working `java` (bundled or system-wide) instead of just the folder means
      // a broken install is repaired on the next attempt instead of blocking
      // every retry, and a machine that already has a JDK does not download
      // ~45 MB it will never use.
      _paths.clearJavaCache();
      bool needsJre = isDesktop && await _paths.javaRuntime == null;

      bool needsDex2jar = isDesktop && !File(dex2jarPath).existsSync();

      int totalFiles =
          (needsBridge ? 1 : 0) + (needsJre ? 1 : 0) + (needsDex2jar ? 1 : 0);
      int currentFileIndex = 0;

      if (needsBridge) {
        currentFileIndex++;
        final downloadUrl = customUrl ?? (Platform.isAndroid ? androidApkUrl : desktopJarUrl);
        final label = Platform.isAndroid ? "Runtime APK" : "Bridge JAR";
        final stepPrefix = totalFiles > 1 ? "($currentFileIndex/$totalFiles) " : "";
        await _downloadFile(downloadUrl, bridgeFile.path, "$stepPrefix$label");
      }

      if (needsJre) {
        currentFileIndex++;
        final ext = Platform.isWindows ? ".zip" : ".tar.gz";
        final jreArchive = File(p.join((await _paths.runtimeDir).path, "jre_archive$ext"));

        // Delete a stale tree first: extracting on top of a half-unpacked
        // folder can leave a merged layout that never yields bin/java.
        if (await jreDir.exists()) {
          controller.updateStatus("Removing incomplete Java Runtime...");
          try {
            await jreDir.delete(recursive: true);
          } catch (e) {
            throw Exception(
                "Could not replace the existing Java Runtime at ${jreDir.path}: $e");
          }
        }

        final stepPrefix = totalFiles > 1 ? "($currentFileIndex/$totalFiles) " : "";
        await _downloadFile(_jreUrl, jreArchive.path, "${stepPrefix}Java Runtime");

        controller.updateStatus("Extracting Java Runtime...");
        await _extractArchive(jreArchive.path, jreDir.path, flattenSingleRoot: true);

        if (await jreArchive.exists()) await jreArchive.delete();

        if (Platform.isMacOS) {
          controller.updateStatus("Applying macOS permissions...");
          await Process.run('xattr', ['-cr', jreDir.path]);
          final jreBinDir = Directory(p.join(jreDir.path, 'Contents', 'Home', 'bin'));
          if (await jreBinDir.exists()) {
            await Process.run('chmod', ['-R', '+x', jreBinDir.path]);
          } else {
            final altBinDir = Directory(p.join(jreDir.path, 'bin'));
            if (await altBinDir.exists()) {
              await Process.run('chmod', ['-R', '+x', altBinDir.path]);
            }
          }
        } else if (Platform.isLinux) {
          controller.updateStatus("Applying Linux permissions...");
          final binDir = Directory(p.join(jreDir.path, 'bin'));
          if (await binDir.exists()) {
            await Process.run('chmod', ['-R', '+x', binDir.path]);
          }
          final libDir = Directory(p.join(jreDir.path, 'lib'));
          if (await libDir.exists()) {
            await Process.run('chmod', ['-R', 'a+r', libDir.path]);
          }
        }

        // Verify the archive actually produced a runnable java before declaring
        // success, so a corrupt download fails here with a useful message
        // instead of later with "Java executable not found".
        _paths.clearJavaCache();
        final jreRoot = await _paths.jreDir;
        final bundledPath = await _paths.bundledJavaExecutablePath;
        if (bundledPath == null) {
          try {
            if (await jreRoot.exists()) await jreRoot.delete(recursive: true);
          } catch (e) {
            // Best effort: the next attempt also clears the folder.
            print('[Runtime] Could not remove broken JRE at ${jreRoot.path}: $e');
          }
          throw Exception(
              "The Java Runtime download finished but no java executable was found. "
              "Expected ${Platform.isWindows ? 'java.exe' : 'java'} under ${jreRoot.path}. "
              "Check your connection and press \"Retry Setup\".");
        }
      }

      if (needsDex2jar) {
        currentFileIndex++;
        final stepPrefix = totalFiles > 1 ? "($currentFileIndex/$totalFiles) " : "";
        final zipPath = p.join(toolsDir.path, 'dex2jar.zip');
        await _downloadFile(dex2jarUrl, zipPath, "${stepPrefix}Dex2Jar");

        controller.updateStatus("Extracting Dex2Jar...");
        await _extractArchive(zipPath, toolsDir.path);
        if (File(zipPath).existsSync()) File(zipPath).deleteSync();

        if (Platform.isLinux || Platform.isMacOS) {
          controller.updateStatus("Applying Dex2Jar permissions...");
          await Process.run('chmod', ['+x', dex2jarPath]);
          final dexBinDir = Directory(p.dirname(dex2jarPath));
          if (await dexBinDir.exists()) {
            await for (final file in dexBinDir.list()) {
              if (file is File && file.path.endsWith('.sh')) {
                await Process.run('chmod', ['+x', file.path]);
              }
            }
          }
        }
      }

      controller.updateStatus("Finalizing bridge...");
      bool isLoaded;

      if (Platform.isAndroid) {
        isLoaded = await AnymeXRuntimeBridge.loadAnymeXRuntimeHost(localApkPath ?? bridgeFile.path);
      } else {
        _paths.clearJavaCache();
        final java = await _paths.javaRuntime;
        if (java == null) {
          final details = await _paths.javaSearchSummary();
          throw Exception(
              "No working Java Runtime was found.\n  $details\n\n"
              "Install Java 17 from https://adoptium.net/temurin/releases/?version=17 "
              "or press \"Retry Setup\" to download one automatically.");
        }
        if (!await bridgeFile.exists()) {
          throw Exception(
              "The runtime bridge JAR is missing at ${bridgeFile.path}. Press \"Retry Setup\".");
        }
        print('[Runtime] Using $java');
        isLoaded = true;
      }

      if (isLoaded) {
        controller.updateStatus("Ready.");
        controller.setReady(true);
      } else {
        throw Exception("Failed to load runtime bridge host.");
      }
    } catch (e) {
      if (e.toString().contains("404")) {
        controller.setError("Runtime not found! The release might not be published yet.");
      } else {
        controller.setError(e.toString());
      }
    } finally {
      controller.isDownloading.value = false;
    }
  }

  Future<void> _downloadFile(String url, String savePath, String label) async {
    final controller = RuntimeController.it;
    controller.updateStatus("Downloading $label...");

    final request = http.Request('GET', Uri.parse(url));
    final response = await _client.send(request);

    if (response.statusCode != 200) {
      throw Exception("Failed to download $label: HTTP ${response.statusCode}");
    }

    final totalSize = response.contentLength ?? 0;
    var downloaded = 0;
    final file = File(savePath);
    await file.parent.create(recursive: true);
    final sink = file.openWrite();

    try {
      try {
        await for (final chunk in response.stream) {
          sink.add(chunk);
          downloaded += chunk.length;

          if (totalSize > 0) {
            final progress = (downloaded / totalSize).clamp(0.0, 1.0);
            final info = "${(downloaded / 1024 / 1024).toStringAsFixed(1)} MB / ${(totalSize / 1024 / 1024).toStringAsFixed(1)} MB";
            controller.updateProgress(progress, info);
          } else {
            controller.updateProgress(0.0, "${(downloaded / 1024 / 1024).toStringAsFixed(1)} MB downloaded");
          }
        }
      } finally {
        await sink.close();
      }
    } catch (e) {
      // Never keep a truncated archive around: a later attempt would extract
      // it and fail with a confusing "no java executable" error.
      if (await file.exists()) {
        try {
          await file.delete();
        } catch (deleteError) {
          print('[Runtime] Could not delete partial download $savePath: $deleteError');
        }
      }
      rethrow;
    }

    if (downloaded == 0) {
      if (await file.exists()) await file.delete();
      throw Exception("The $label download was empty. Check your connection and retry.");
    }
  }

  Future<void> _extractArchive(
    String archivePath,
    String targetDir, {
    bool flattenSingleRoot = false,
  }) async {
    final targetDirObj = Directory(targetDir);
    if (!await targetDirObj.exists()) await targetDirObj.create(recursive: true);

    try {
      if (archivePath.endsWith('.zip')) {
        final bytes = await File(archivePath).readAsBytes();
        final archive = ZipDecoder().decodeBytes(bytes);
        for (final file in archive) {
          final filename = file.name;
          if (file.isFile) {
            final data = file.content as List<int>;
            File(p.join(targetDir, filename))
              ..createSync(recursive: true)
              ..writeAsBytesSync(data);
          } else {
            Directory(p.join(targetDir, filename)).createSync(recursive: true);
          }
        }
      } else if (archivePath.endsWith('.tar.gz')) {
        final bytes = await File(archivePath).readAsBytes();
        final gzipBytes = GZipDecoder().decodeBytes(bytes);
        final archive = TarDecoder().decodeBytes(gzipBytes);
        for (final file in archive) {
          final filename = file.name;
          if (file.isFile) {
            final data = file.content as List<int>;
            File(p.join(targetDir, filename))
              ..createSync(recursive: true)
              ..writeAsBytesSync(data);
          } else {
            Directory(p.join(targetDir, filename)).createSync(recursive: true);
          }
        }
      } else {
        throw Exception("Unsupported archive format: $archivePath");
      }
    } catch (e) {
      throw Exception("Extraction failed: $e");
    }

    // Only JDK archives need this. dex2jar's zip must keep its
    // `dex-tools-v2.4/` wrapper because `dex2jarPath` points inside it.
    if (flattenSingleRoot) {
      await _flattenJreFolder(targetDir);
    }
  }

  /// Removes the single wrapper directory a JDK archive unpacks into, e.g.
  /// `jre/jdk-17.0.12+7-jre/bin/java.exe` becomes `jre/bin/java.exe`.
  Future<void> _flattenJreFolder(String jrePath) async {
    final dir = Directory(jrePath);
    if (!await dir.exists()) return;

    final entities = await dir.list().toList();
    if (entities.length != 1 || entities.first is! Directory) return;

    final innerDir = entities.first as Directory;
    for (final entity in await innerDir.list().toList()) {
      final newPath = p.join(jrePath, p.basename(entity.path));
      if (await FileSystemEntity.type(newPath) != FileSystemEntityType.notFound) {
        // Already flattened (or a name clash): keep the existing entry.
        continue;
      }
      await entity.rename(newPath);
    }

    try {
      await innerDir.delete(recursive: true);
    } catch (e) {
      print('[Runtime] Could not remove archive wrapper ${innerDir.path}: $e');
    }
  }
}
