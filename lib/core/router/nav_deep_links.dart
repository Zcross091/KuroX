import 'dart:async';
import 'dart:io';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_single_instance/flutter_single_instance.dart';
import 'package:go_router/go_router.dart';
import 'package:shonenx/app_init.dart';
import 'package:shonenx/core/router/app_navigator.dart';
import 'package:shonenx/core/router/extension_deep_link.dart';
import 'package:shonenx/shared/models/unified_media.dart';

final _windowsDrivePath = RegExp(r'^[a-zA-Z]:[\\/]');

Uri? _findAppLaunchUri(Iterable<String> arguments, {required bool windows}) {
  for (final argument in arguments) {
    if (argument.isEmpty || argument.startsWith('-')) continue;
    final uri = Uri.tryParse(argument);
    final isWindowsPath =
        windows &&
        (_windowsDrivePath.hasMatch(argument) || argument.startsWith(r'\\'));
    if (!isWindowsPath && uri != null && uri.hasScheme) {
      if (!uri.isScheme('file')) return uri;
    }
  }
  return null;
}

mixin NavDeepLinkHandling<T extends StatefulWidget> on State<T> {
  StreamSubscription<Uri>? _linkSubscription;

  void initNavDeepLinks() {
    _linkSubscription = AppLinks().uriLinkStream.listen(handleDeepLink);

    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      FlutterSingleInstance.onFocus = (metadata) {
        final args = metadata['args'];
        if (!mounted || args is! List) return;
        final uri = _findAppLaunchUri(
          args.whereType<String>(),
          windows: Platform.isWindows,
        );
        if (uri != null) handleDeepLink(uri);
      };
    }
  }

  @protected
  void handleDeepLink(Uri uri) {
    if (!mounted) return;
    if (uri.isScheme('file')) return;
    final host = uri.host.toLowerCase();

    if (host == 'anilist.co' ||
        host == 'myanimelist.net' ||
        host == 'kitsu.io' ||
        host == 'kitsu.app') {
      final pathSegments = uri.pathSegments;
      if (pathSegments.length >= 2) {
        final mediaTypeStr = pathSegments[0].toLowerCase();
        final id = pathSegments[1];
        MediaType? mediaType;
        if (mediaTypeStr == 'anime') mediaType = MediaType.ANIME;
        if (mediaTypeStr == 'manga') mediaType = MediaType.MANGA;

        if (mediaType != null) {
          String providerId = 'anilist';
          if (host == 'myanimelist.net') providerId = 'myanimelist';
          if (host == 'kitsu.io' || host == 'kitsu.app') providerId = 'kitsu';

          final media = UnifiedMedia(
            id: id,
            title: MediaTitle(english: 'Loading...'),
            type: mediaType,
            providerId: providerId,
          );

          context.pushDetails(mediaType: mediaType, media: media);
          return;
        }
      }
    }

    final target = parseExtensionDeepLink(uri);
    if (target != null) {
      final parsed = Uri.tryParse(target);
      _openExtensionsDeepLink(target, parsed?.queryParameters['autoAddUrl']);
    }
  }

  void _openExtensionsDeepLink(String target, String? url) {
    try {
      final router = GoRouter.of(context);
      final currentUri = router.routerDelegate.currentConfiguration.uri;
      final currentPath = currentUri.path;

      if (currentPath == '/settings/extensions') {
        if (currentUri.queryParameters['autoAddUrl'] == url) {
          return;
        }
        Navigator.of(
          context,
          rootNavigator: true,
        ).popUntil((route) => route is PageRoute);
        router.pushReplacement(target);
        return;
      }

      if (currentPath.startsWith('/settings')) {
        if (currentPath != '/settings') {
          router.pushReplacement(target);
        } else {
          router.push(target);
        }
        return;
      }
    } catch (_) {}

    context.pushSettings();
    context.pushPendingLink(target);
  }

  void checkPendingDeepLink() {
    final pendingLink = AppInit.pendingDeepLink;
    if (pendingLink != null) {
      AppInit.pendingDeepLink = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final parsed = Uri.tryParse(pendingLink);
          _openExtensionsDeepLink(
            pendingLink,
            parsed?.queryParameters['autoAddUrl'],
          );
        }
      });
    }
  }

  void disposeNavDeepLinks() {
    _linkSubscription?.cancel();
  }
}
