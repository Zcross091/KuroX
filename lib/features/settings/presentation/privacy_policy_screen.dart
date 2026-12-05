import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shonenx/shared/widgets/app_scaffold.dart';

/// Plain-language privacy policy for KuroX.
///
/// KuroX is a local-first client: it does not run its own backend and does not
/// collect telemetry. This screen documents what is stored on the device and
/// which third-party services the app can talk to.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const _sections = <({String title, String body})>[
    (
      title: 'What stays on your device',
      body:
          'Your library, watch progress, playback settings, downloads, '
          'extensions and credentials are stored locally in the app sandbox. '
          'KuroX does not upload this data to a KuroX server, because it does '
          'not operate one.',
    ),
    (
      title: 'Accounts and tokens',
      body:
          'When you sign in to a tracker or debrid service, the token is kept '
          'on the device and sent only to that service to authenticate your '
          'requests. You can remove an account at any time from Settings → '
          'Tracking or Settings → Debrid, which deletes the stored token.',
    ),
    (
      title: 'Network requests',
      body:
          'KuroX contacts the streaming sources, extensions and metadata '
          'providers you choose to use, plus GitHub for update checks. Those '
          'third parties receive normal request data such as your IP address '
          'and are governed by their own privacy policies. Extension code runs '
          'with the network access granted by that extension.',
    ),
    (
      title: 'Diagnostics and logs',
      body:
          'Debug logs are written locally and are only shared if you export '
          'them yourself. KuroX does not include analytics, advertising or '
          'crash-reporting SDKs that transmit data automatically.',
    ),
    (
      title: 'Backups',
      body:
          'If you enable a backup, the app writes the archive to the location '
          'you pick (including a cloud provider you have configured). The '
          'backup is not routed through KuroX.',
    ),
    (
      title: 'Third-party services',
      body:
          'KuroX can integrate with services such as AniList, MyAnimeList, '
          'Trakt, Simkl, AniSkip, debrid providers and extension repositories. '
          'These integrations are optional and only active after you enable '
          'them. Metadata and images may be loaded from public APIs.',
    ),
    (
      title: 'Children',
      body:
          'KuroX is not directed at children. Content availability and age '
          'ratings depend on the sources and extensions you add.',
    ),
    (
      title: 'Changes',
      body:
          'This policy is shipped with the app. Material changes will appear '
          'in the release notes and on this screen.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return AppScaffold(
      title: 'Privacy Policy',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 48),
        children: [
          Text(
            'KuroX is a local-first client. This page explains what the app '
            'stores and when it talks to the network.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Last updated: November 2026',
            style: theme.textTheme.bodySmall?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          for (final section in _sections) ...[
            Text(
              section.title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: cs.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(section.body, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 20),
          ],
          const Divider(),
          const SizedBox(height: 12),
          Text(
            'Questions or removal requests?',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: () => launchUrl(
              Uri.parse('https://github.com/Zcross091/KuroX/issues'),
              mode: LaunchMode.externalApplication,
            ),
            icon: const Icon(Icons.open_in_new_rounded),
            label: const Text('Open an issue on GitHub'),
          ),
        ],
      ),
    );
  }
}
