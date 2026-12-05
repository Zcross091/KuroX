import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anymex_extension_runtime_bridge/anymex_extension_runtime_bridge.dart'
    as bridge;
import 'package:shonenx/core/network/http_client.dart';
import 'package:shonenx/core/utils/swallowed_error.dart';
import 'package:shonenx/features/extensions/providers/runtime_update_check.dart';

/// The latest published runtime version, independent of what is installed.
///
/// Setup uses this to record the version it actually installed; deriving it
/// from [runtimeUpdateProvider] would skip recording anything on a first
/// install (where the installed version is still unknown).
final latestRuntimeVersionProvider = FutureProvider<String?>((ref) async {
  try {
    final http = HTTP();
    final response = await http.get(runtimeLatestReleaseUrl);
    return normaliseRuntimeTag(response.json['tag_name'] as String?);
  } catch (e, st) {
    logSwallowedError(e, st);
    return null;
  }
});

/// Returns the latest version when the installed runtime is behind it.
///
/// Used only by the startup prompt; see [runtimeUpdateTag] for the rules that
/// keep an unknown installed version from triggering a false update.
final runtimeUpdateProvider = FutureProvider.autoDispose<String?>((ref) async {
  if (!bridge.AnymeXRuntimeBridge.controller.isReady.value) return null;

  final latest = await ref.watch(latestRuntimeVersionProvider.future);
  return runtimeUpdateTag(
    bridge.AnymeXRuntimeBridge.installedVersion,
    latest,
  );
});
