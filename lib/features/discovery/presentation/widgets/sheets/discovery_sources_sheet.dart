import 'package:flutter/material.dart';
import 'package:shonenx/features/discovery/presentation/widgets/sheets/discovery_mode_sheet.dart';
import 'package:shonenx/shared/models/unified_media.dart';

class DiscoverySourcesSheet extends StatelessWidget {
  final MediaType? mediaType;

  const DiscoverySourcesSheet({super.key, this.mediaType});

  static Future<T?> show<T>(BuildContext context, {MediaType? mediaType}) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      builder: (_) => const DiscoveryModeSheet(),
    );
  }

  @override
  Widget build(BuildContext context) => const DiscoveryModeSheet();
}
