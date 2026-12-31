import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shonenx/core/router/app_navigator.dart';
import 'package:shonenx/core/router/notification_destination.dart';
import 'package:shonenx/features/notifications/domain/models/app_notification_item.dart';
import 'package:shonenx/features/notifications/providers/notification_center_provider.dart';
import 'package:shonenx/shared/models/unified_media.dart';

Future<void> openNotificationPayload(
  BuildContext context,
  WidgetRef ref,
  String? payload,
) async {
  if (payload == null || payload.isEmpty) return;
  final download = downloadNotificationRoute(payload);
  if (download != null) {
    context.go(download);
    return;
  }
  // Legacy payloads that carry a direct route.
  if (payload.startsWith('/')) {
    context.push(payload);
    return;
  }
  final item = await ref
      .read(notificationCenterProvider.notifier)
      .openNotification(payload);
  if (!context.mounted) return;
  if (item == null) {
    context.pushSettingsNotifications();
    return;
  }
  openNotificationItem(context, item);
}

void openNotificationItem(BuildContext context, AppNotificationItem item) {
  if (item.category == AppNotificationCategory.download) {
    context.go('/downloads');
    return;
  }
  final route = item.route;
  if (route != null && route.startsWith('/')) {
    context.push(route);
    return;
  }
  if (item.category == AppNotificationCategory.airing ||
      item.category == AppNotificationCategory.manga) {
    context.pushDiscover(
      query: item.title,
      type: item.category == AppNotificationCategory.manga
          ? MediaType.MANGA
          : MediaType.ANIME,
    );
    return;
  }
  context.pushSettingsNotifications();
}
