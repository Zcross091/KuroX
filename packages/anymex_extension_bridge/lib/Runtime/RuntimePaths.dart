import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../anymex_extension_runtime_bridge.dart';
import 'JavaVersion.dart';

/// A Java runtime that can launch the AnymeX sidecar bridge.
class JavaRuntime {
  const JavaRuntime({
    required this.path,
    required this.bundled,
    this.majorVersion,
  });

  /// Absolute path to the `java` / `java.exe` executable.
  final String path;

  /// Whether this runtime lives in the app's own `jre` folder.
  final bool bundled;

  /// Detected major version (8, 17, 21, ...), or `null` when unparseable.
  final int? majorVersion;

  String get versionLabel => majorVersion == null ? 'Java' : 'Java $majorVersion';

  String get sourceLabel => bundled ? 'bundled runtime' : 'system Java';

  @override
  String toString() => '$versionLabel ($sourceLabel): $path';
}

class RuntimePaths {
  static final RuntimePaths _instance = RuntimePaths._internal();
  factory RuntimePaths() => _instance;
  RuntimePaths._internal();

  /// Cache for [javaRuntime]. Resolving Java can spawn a few short-lived
  /// processes (`where java`, `java -version`), so it is done once per setup
  /// attempt and invalidated with [clearJavaCache].
  JavaRuntime? _cachedJava;
  bool _javaResolved = false;
  Future<JavaRuntime?>? _javaResolution;

  Future<Directory> get runtimeDir async {
    final isDocsBased =
        Platform.isWindows || Platform.isAndroid || Platform.isLinux || Platform.isMacOS;
    final baseDir = isDocsBased
        ? await getApplicationDocumentsDirectory()
        : await getApplicationSupportDirectory();

    final dir = Directory(
        p.join(baseDir.path, p.basename(AnymeXExtensionBridge.projectName)));

    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> get toolsDir async {
    final root = await runtimeDir;
    final folderName = Platform.isWindows ? 'Tools' : 'Runtime';
    final dir = Directory(p.join(root.path, folderName));

    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> get extensionsDir async {
    final root = await runtimeDir;
    final dir = Directory(p.join(root.path, 'Extensions'));

    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<String> get bridgePath async {
    final dir = await toolsDir;
    final fileName = Platform.isAndroid
        ? 'anymex_runtime_host.apk'
        : 'anymex_desktop_runtime.jar';
    return p.join(dir.path, fileName);
  }

  Future<Directory> get jreDir async {
    final dir = await toolsDir;
    return Directory(p.join(dir.path, 'jre'));
  }

  Future<String> get dex2jarPath async {
    final dir = await toolsDir;
    final ext = Platform.isWindows ? 'bat' : 'sh';
    return p.join(dir.path, 'dex-tools-v2.4', 'd2j-dex2jar.$ext');
  }

  /// Forgets the resolved Java runtime.
  ///
  /// Call this after installing, repairing or deleting a runtime, otherwise a
  /// previous "not found" result would keep being served from the cache.
  void clearJavaCache() {
    _cachedJava = null;
    _javaResolved = false;
    _javaResolution = null;
  }

  /// The JRE downloaded by the app itself, if it contains a `java` executable.
  Future<String?> get bundledJavaExecutablePath async {
    if (Platform.isAndroid) return null;
    final root = await jreDir;
    if (!await root.exists()) return null;
    return _findJavaInRoot(root.path);
  }

  /// A working Java installed system-wide (JAVA_HOME, PATH or a well-known
  /// install folder), if any.
  Future<String?> get systemJavaExecutablePath async {
    if (Platform.isAndroid) return null;
    for (final candidate in await _systemJavaCandidates()) {
      if (await _probeJavaVersion(candidate) != null) return candidate;
    }
    return null;
  }

  /// The best available Java runtime: the bundled JRE first, then a system
  /// installation. Result is cached until [clearJavaCache] is called.
  Future<JavaRuntime?> get javaRuntime {
    if (_javaResolved) return Future.value(_cachedJava);
    return _javaResolution ??= _resolveJavaSafely();
  }

  /// Convenience accessor for callers that only need the executable path.
  Future<String?> get javaExecutablePath async {
    final runtime = await javaRuntime;
    return runtime?.path;
  }

  Future<JavaRuntime?> _resolveJavaSafely() async {
    try {
      final runtime = await _resolveJava();
      _cachedJava = runtime;
      _javaResolved = true;
      return runtime;
    } catch (e) {
      // Resolution must never crash the caller. A missing runtime is reported
      // with actionable detail through [javaSearchSummary] instead.
      _cachedJava = null;
      _javaResolved = true;
      return null;
    } finally {
      _javaResolution = null;
    }
  }

  Future<JavaRuntime?> _resolveJava() async {
    if (Platform.isAndroid) return null;

    // 1. A runtime downloaded by the app wins: it is the exact version the
    //    bridge JAR was built against.
    final jreRoot = await jreDir;
    if (await jreRoot.exists()) {
      final bundled = await _findJavaInRoot(jreRoot.path);
      if (bundled != null) {
        final major = await _probeJavaVersion(bundled);
        if (major != null) {
          return JavaRuntime(path: bundled, bundled: true, majorVersion: major);
        }
      }
    }

    // 2. Fall back to a system-wide JDK/JRE. Java 17+ is preferred, but an
    //    older working runtime is still better than "not found": the bridge
    //    then fails with a clear UnsupportedClassVersionError instead of a
    //    misleading "install a JRE" message.
    JavaRuntime? fallback;
    for (final candidate in await _systemJavaCandidates()) {
      final major = await _probeJavaVersion(candidate);
      if (major == null) continue;
      final runtime =
          JavaRuntime(path: candidate, bundled: false, majorVersion: major);
      if (major >= 17) return runtime;
      if (fallback == null || major > (fallback.majorVersion ?? 0)) {
        fallback = runtime;
      }
    }
    return fallback;
  }

  /// Human readable description of every place Java was looked for. Used in
  /// the setup error message so a report is diagnosable without a debug build.
  Future<String> javaSearchSummary() async {
    if (Platform.isAndroid) return 'Java is not used on Android.';

    final exe = Platform.isWindows ? 'java.exe' : 'java';
    final jreRoot = await jreDir;
    final jreExists = await jreRoot.exists();
    String? bundled;
    if (jreExists) {
      bundled = await _findJavaInRoot(jreRoot.path);
    }
    final javaHome = _cleanEnvPath(Platform.environment['JAVA_HOME']);
    final onPath = await _javaOnPath(exe);
    final roots = _installRoots().where((r) => Directory(r).existsSync()).toList();

    final bundledState = !jreExists
        ? 'not downloaded'
        : (bundled ?? 'folder exists but no $exe inside');
    final pathState = onPath.isEmpty ? 'not found' : onPath.join(', ');
    final rootsState = roots.isEmpty ? 'none found' : roots.join(', ');

    return <String>[
      'bundled JRE: ${jreRoot.path} ($bundledState)',
      'JAVA_HOME: ${javaHome.isEmpty ? 'not set' : javaHome}',
      'PATH lookup for $exe: $pathState',
      'install folders searched: $rootsState',
    ].join('\n  ');
  }

  Future<String?> get jvmLibPath async {
    if (Platform.isAndroid) return null;

    final jreRoot = await jreDir;
    if (await jreRoot.exists()) {
      final bundledLib = await _jvmLibInRoot(jreRoot.path);
      if (bundledLib != null) return bundledLib;
    }

    // No bundled JRE: derive the library folder from the resolved runtime
    // (e.g. a system JDK used in JNI bridge mode).
    final runtime = await javaRuntime;
    if (runtime == null) return null;
    final home = _javaHomeOf(runtime.path);
    if (home == null) return null;
    return _jvmLibInRoot(home);
  }

  Future<String?> _jvmLibInRoot(String root) async {
    final libName = Platform.isWindows
        ? 'jvm.dll'
        : (Platform.isMacOS ? 'libjvm.dylib' : 'libjvm.so');

    final candidates = <String>[
      if (Platform.isWindows) p.join(root, 'bin', 'server', libName),
      if (Platform.isWindows) p.join(root, 'bin', 'client', libName),
      if (Platform.isMacOS) p.join(root, 'Contents', 'Home', 'lib', 'server', libName),
      if (!Platform.isWindows) p.join(root, 'lib', 'server', libName),
      if (!Platform.isWindows) p.join(root, 'jre', 'lib', 'server', libName),
    ];

    for (final candidate in candidates) {
      if (await File(candidate).exists()) return candidate;
    }

    return _findFileRecursive(Directory(root), libName);
  }

  /// Strips stray quotes / whitespace from an env-var path, which Windows
  /// installers sometimes store around the value (e.g. `"C:\Program Files" `).
  String _cleanEnvPath(String? raw) {
    var value = (raw ?? '').trim();
    if (value.length >= 2 &&
        value.startsWith('"') &&
        value.endsWith('"')) {
      value = value.substring(1, value.length - 1).trim();
    }
    return value;
  }

  /// [cleanEnvPath] with a fallback for unset/empty values.
  String _cleanEnvPathOr(String? raw, String fallback) {
    final value = _cleanEnvPath(raw);
    return value.isEmpty ? fallback : value;
  }

  /// Root of a Java installation given its executable.
  ///
  /// `.../bin/java` -> `...`; on macOS `.../Contents/Home/bin/java` ->
  /// `.../Contents/Home`, which is the JDK home as well.
  String? _javaHomeOf(String javaPath) {
    final binDir = p.dirname(javaPath);
    if (p.basename(binDir) != 'bin') return null;
    return p.dirname(binDir);
  }

  /// Looks for a `java` executable directly in [root] and then, as a safety
  /// net for single-folder archives, anywhere below it.
  Future<String?> _findJavaInRoot(String root) async {
    final exe = Platform.isWindows ? 'java.exe' : 'java';

    final direct = <String>[
      p.join(root, 'bin', exe),
      if (Platform.isMacOS) p.join(root, 'Contents', 'Home', 'bin', exe),
      // Archives sometimes keep an extra nested directory.
      p.join(root, 'jre', 'bin', exe),
    ];

    for (final candidate in direct) {
      if (await File(candidate).exists()) return candidate;
    }

    if (!await Directory(root).exists()) return null;
    return _findFileRecursive(Directory(root), exe);
  }

  Future<List<String>> _systemJavaCandidates() async {
    final exe = Platform.isWindows ? 'java.exe' : 'java';
    final results = <String>[];
    final seen = <String>{};

    void add(String? path) {
      if (path == null) return;
      final value = path.trim();
      if (value.isEmpty) return;
      if (seen.add(value)) results.add(value);
    }

    // 1. JAVA_HOME is the canonical hint and usually points at the right JDK.
    final javaHome = _cleanEnvPath(Platform.environment['JAVA_HOME']);
    if (javaHome.isNotEmpty) {
      add(p.join(javaHome, 'bin', exe));
      if (Platform.isMacOS) {
        add(p.join(javaHome, 'Contents', 'Home', 'bin', exe));
      }
    }

    // 2. Whatever the shell resolves for `java`.
    for (final path in await _javaOnPath(exe)) {
      add(path);
    }

    // 3. macOS keeps the registered JDKs in a plist.
    if (Platform.isMacOS) {
      add(await _macJavaHome());
    }

    // 4. Well-known installation folders, newest looking entries first.
    for (final root in _installRoots()) {
      final dir = Directory(root);
      if (!await dir.exists()) continue;

      // The root may itself be a JDK home (e.g. Android Studio's jbr).
      add(p.join(root, 'bin', exe));
      if (Platform.isMacOS) {
        add(p.join(root, 'Contents', 'Home', 'bin', exe));
      }

      List<FileSystemEntity> entries;
      try {
        entries = await dir.list().toList();
      } catch (e) {
        continue;
      }

      entries.sort((a, b) => b.path.compareTo(a.path));
      for (final entry in entries) {
        if (entry is! Directory) continue;
        add(p.join(entry.path, 'bin', exe));
        if (Platform.isMacOS) {
          add(p.join(entry.path, 'Contents', 'Home', 'bin', exe));
        }
      }
    }

    return results;
  }

  List<String> _installRoots() {
    final env = Platform.environment;

    if (Platform.isWindows) {
      final programFiles =
          _cleanEnvPathOr(Platform.environment['ProgramFiles'], r'C:\Program Files');
      final programFilesX86 = _cleanEnvPathOr(
        Platform.environment['ProgramFiles(x86)'],
        r'C:\Program Files (x86)',
      );
      final localAppData = _cleanEnvPathOr(
        Platform.environment['LOCALAPPDATA'],
        '',
      );

      final roots = <String>[];
      for (final base in <String>[programFiles, programFilesX86]) {
        roots
          ..add(p.join(base, 'Java'))
          ..add(p.join(base, 'Eclipse Adoptium'))
          ..add(p.join(base, 'Eclipse Foundation'))
          ..add(p.join(base, 'Microsoft'))
          ..add(p.join(base, 'Zulu'))
          ..add(p.join(base, 'BellSoft'))
          ..add(p.join(base, 'Amazon Corretto'))
          ..add(p.join(base, 'Semeru'))
          ..add(p.join(base, 'Android', 'Android Studio', 'jbr'));
      }
      if (localAppData.isNotEmpty) {
        roots
          ..add(p.join(localAppData, 'Programs', 'Eclipse Adoptium'))
          ..add(p.join(localAppData, 'Programs', 'Microsoft'))
          ..add(p.join(localAppData, 'JetBrains', 'Toolbox', 'apps'));
      }
      return roots;
    }

    if (Platform.isMacOS) {
      final home = (env['HOME'] ?? '').trim();
      return <String>[
        '/Library/Java/JavaVirtualMachines',
        if (home.isNotEmpty)
          p.join(home, 'Library', 'Java', 'JavaVirtualMachines'),
      ];
    }

    final home = (env['HOME'] ?? '').trim();
    return <String>[
      '/usr/lib/jvm',
      '/usr/java',
      '/opt/java',
      '/opt/jdk',
      if (home.isNotEmpty) p.join(home, '.sdkman', 'candidates', 'java'),
    ];
  }

  Future<List<String>> _javaOnPath(String exe) async {
    try {
      final result = await Process.run(
        Platform.isWindows ? 'where' : 'which',
        <String>[exe],
      ).timeout(const Duration(seconds: 5));

      if (result.exitCode != 0) return const <String>[];

      return (result.stdout as String)
          .split(RegExp(r'\r?\n'))
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .toList();
    } catch (e) {
      return const <String>[];
    }
  }

  Future<String?> _macJavaHome() async {
    try {
      final result = await Process.run('/usr/libexec/java_home', const <String>[])
          .timeout(const Duration(seconds: 5));
      if (result.exitCode != 0) return null;
      final home = (result.stdout as String).trim();
      if (home.isEmpty) return null;
      return p.join(home, 'bin', 'java');
    } catch (e) {
      return null;
    }
  }

  /// Runs `java -version` and returns the major version, or `null` when the
  /// executable does not work (missing DLLs, a store stub, wrong arch, ...).
  Future<int?> _probeJavaVersion(String javaPath) async {
    try {
      final result = await Process.run(
        javaPath,
        const <String>['-version'],
      ).timeout(const Duration(seconds: 8));

      // `java -version` prints to stderr and exits 0. The Microsoft Store
      // alias and broken installs exit non-zero, so this doubles as a health
      // check.
      if (result.exitCode != 0) return null;

      final output = '${result.stderr}\n${result.stdout}';
      return parseJavaMajorVersion(output);
    } catch (e) {
      return null;
    }
  }

  /// Finds [fileName] below [dir], preferring a copy inside a `bin` folder so
  /// a nested `bin/java.exe` wins over unrelated files with the same name.
  Future<String?> _findFileRecursive(Directory dir, String fileName) async {
    final matches = <String>[];
    try {
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is File && p.basename(entity.path) == fileName) {
          matches.add(entity.path);
        }
      }
    } catch (e) {
      // The directory may be unreadable or disappear mid-scan. Keep whatever
      // was found before the failure.
      if (matches.isEmpty) return null;
    }

    if (matches.isEmpty) return null;
    matches.sort((a, b) {
      final aInBin = p.basename(p.dirname(a)) == 'bin' ? 0 : 1;
      final bInBin = p.basename(p.dirname(b)) == 'bin' ? 0 : 1;
      if (aInBin != bInBin) return aInBin - bInBin;
      return a.length.compareTo(b.length);
    });
    return matches.first;
  }
}
