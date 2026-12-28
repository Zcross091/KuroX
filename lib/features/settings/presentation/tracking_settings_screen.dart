import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shonenx/core/router/app_navigator.dart';
import 'package:shonenx/features/auth/providers/auth_provider.dart';
import 'package:shonenx/features/settings/presentation/widgets/settings_ui_components.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_credentials.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';
import 'package:shonenx/features/tracking/engine/remote_tracker.dart';
import 'package:shonenx/features/tracking/engine/trackers/anilist/anilist_authenticator.dart';
import 'package:shonenx/features/tracking/providers/tracker_registry.dart';
import 'package:shonenx/features/tracking/providers/tracking_prefs_provider.dart';
import 'package:shonenx/features/tracking/presentation/widgets/tracker_profile_sheet.dart';
import 'package:shonenx/shared/widgets/app_bottom_sheet.dart';
import 'package:shonenx/shared/widgets/app_dialog.dart';
import 'package:shonenx/shared/widgets/app_scaffold.dart';
import 'package:shonenx/shared/widgets/tracker_avatar.dart';

class TrackingSettingsScreen extends ConsumerStatefulWidget {
  const TrackingSettingsScreen({super.key});

  @override
  ConsumerState<TrackingSettingsScreen> createState() =>
      _TrackingSettingsScreenState();
}

class _TrackingSettingsScreenState
    extends ConsumerState<TrackingSettingsScreen> {
  final Set<TrackerType> _loggingInTrackers = {};

  Future<void> _handleLogin(RemoteTracker tracker) async {
    if (_loggingInTrackers.contains(tracker.type)) return;
    setState(() {
      _loggingInTrackers.add(tracker.type);
    });
    try {
      await ref.read(authTokensProvider.notifier).login(tracker);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('Successfully logged into ${tracker.type.displayName}!'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Login failed for ${tracker.type.displayName}: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'Token Login',
              textColor: Theme.of(context).colorScheme.onError,
              onPressed: () => _showCredentialsDialog(tracker.type),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loggingInTrackers.remove(tracker.type);
        });
      }
    }
  }

  bool _hasCredentials(TrackerType type) {
    final prefs = ref.read(trackingPrefsProvider);
    final custom = prefs.customCredentials[type];
    if (custom != null && custom.hasClientId) {
      return true;
    }
    switch (type) {
      case TrackerType.anilist:
        return true; // Built-in public credentials bundled (implicit grant)
      case TrackerType.myanimelist:
        return true; // Built-in public credentials bundled
      case TrackerType.simkl:
        // Simkl always remains usable: builds may bundle a client id, or the
        // user can add custom credentials / paste a token from the dialog.
        return true;
      default:
        return true;
    }
  }

  String _requiredRedirectUri(TrackerType type) {
    switch (type) {
      case TrackerType.anilist:
        return 'anilistlogin://callback';
      case TrackerType.myanimelist:
        return 'mallogin://callback';
      case TrackerType.simkl:
      case TrackerType.trakt:
        return 'shonenx://callback';
      default:
        return '';
    }
  }

  void _showCredentialsDialog(TrackerType type) {
    final prefs = ref.read(trackingPrefsProvider);
    final custom = prefs.customCredentials[type];

    final idController = TextEditingController(
      text: custom?.trimmedClientId ?? '',
    );
    final secretController = TextEditingController(
      text: custom?.trimmedClientSecret ?? '',
    );
    final tokenController = TextEditingController();
    bool isSubmittingToken = false;
    bool obscureSecret = true;
    String? credentialsError;
    TrackerCredentials? savedCustom = custom;

    final isAnilist = type == TrackerType.anilist;
    final redirectUri = _requiredRedirectUri(type);

    AppDialog.show(
      context: context,
      title: '${type.displayName} Settings & Token',
      child: StatefulBuilder(
        builder: (context, setDialogState) {
          final messenger = ScaffoldMessenger.of(context);
          final theme = Theme.of(context);

          AnilistAuthenticator buildAnilistAuthenticator() {
            final id = idController.text.trim();
            final secret = secretController.text.trim();
            final credentials = id.isNotEmpty
                ? TrackerCredentials(clientId: id, clientSecret: secret)
                : savedCustom;
            return AnilistAuthenticator(customCredentials: credentials);
          }

          Future<void> openAuthUri(Uri authUri) async {
            if (await canLaunchUrl(authUri)) {
              await launchUrl(authUri, mode: LaunchMode.externalApplication);
              return;
            }
            await Clipboard.setData(ClipboardData(text: authUri.toString()));
            messenger.showSnackBar(
              const SnackBar(
                content: Text(
                  'Could not open browser. AniList auth URL copied to clipboard.',
                ),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }

          void resetToBundledDefaults() {
            ref
                .read(trackingPrefsProvider.notifier)
                .clearCustomCredentials(type);
            idController.clear();
            secretController.clear();
            setDialogState(() {
              savedCustom = null;
              credentialsError = null;
            });
            messenger.showSnackBar(
              SnackBar(
                content: Text(
                  'Reset ${type.displayName} to bundled defaults.',
                ),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }

          void saveCredentials() {
            final trimmedId = idController.text.trim();
            final trimmedSecret = secretController.text.trim();

            if (trimmedId.isEmpty && trimmedSecret.isNotEmpty) {
              setDialogState(() {
                credentialsError =
                    'Enter a Client ID as well, or clear the Client Secret.';
              });
              return;
            }

            if (trimmedId.isEmpty) {
              // A blank Client ID resets to the bundled defaults.
              ref
                  .read(trackingPrefsProvider.notifier)
                  .clearCustomCredentials(type);
              idController.clear();
              secretController.clear();
              setDialogState(() {
                savedCustom = null;
                credentialsError = null;
              });
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    'Custom credentials cleared for ${type.displayName}. Using bundled defaults.',
                  ),
                  behavior: SnackBarBehavior.floating,
                ),
              );
              return;
            }

            ref
                .read(trackingPrefsProvider.notifier)
                .setCustomCredentials(type, trimmedId, trimmedSecret);
            idController.text = trimmedId;
            secretController.text = trimmedSecret;
            setDialogState(() {
              savedCustom = TrackerCredentials(
                clientId: trimmedId,
                clientSecret: trimmedSecret,
              );
              credentialsError = null;
            });
            messenger.showSnackBar(
              SnackBar(
                content: Text(
                  'Custom credentials saved for ${type.displayName}.',
                ),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }

          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Custom API Credentials',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isAnilist
                      ? "Bundled defaults use AniList's public implicit login. "
                            'To use your own AniList API app, create one at '
                            'anilist.co/settings/developer with the Redirect URL '
                            'below, then paste its Client ID (and optional '
                            'Client Secret).'
                      : 'Override bundled credentials if you want to use your own developer registration.',
                  style: theme.textTheme.bodySmall,
                ),
                if (redirectUri.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Required Redirect URI',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: SelectableText(
                                redirectUri,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.copy_rounded, size: 16),
                              tooltip: 'Copy Redirect URI',
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(text: redirectUri),
                                );
                                messenger.showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Redirect URI copied to clipboard.',
                                    ),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        Text(
                          isAnilist
                              ? 'In anilist.co/settings/developer, create or edit an API client and set its Redirect URL to exactly this value.'
                              : 'Register this redirect URI in your developer application settings.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: idController,
                  decoration: const InputDecoration(
                    labelText: 'Client ID',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: secretController,
                  obscureText: obscureSecret,
                  decoration: InputDecoration(
                    labelText: isAnilist
                        ? 'Client Secret (optional)'
                        : 'Client Secret',
                    border: const OutlineInputBorder(),
                    isDense: true,
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscureSecret
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                      tooltip: obscureSecret ? 'Show secret' : 'Hide secret',
                      onPressed: () {
                        setDialogState(() {
                          obscureSecret = !obscureSecret;
                        });
                      },
                    ),
                  ),
                ),
                if (credentialsError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    credentialsError!,
                    style: TextStyle(
                      color: theme.colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (savedCustom != null)
                      TextButton.icon(
                        onPressed: resetToBundledDefaults,
                        icon: const Icon(Icons.restart_alt_rounded, size: 16),
                        label: const Text('Reset to Bundled Defaults'),
                      ),
                    FilledButton.tonal(
                      onPressed: saveCredentials,
                      child: const Text('Save Credentials'),
                    ),
                  ],
                ),
                const Divider(height: 28),
                Text(
                  'Manual Access Token Login',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isAnilist
                      ? 'If the browser redirect does not return to KuroX, open the AniList auth URL in a browser and paste the resulting access token, authorization code, or redirect URL below. For the PIN flow, save custom API credentials for an AniList app whose Redirect URL is ${AnilistAuthenticator.pinRedirectUri}.'
                      : 'If the browser redirect does not return to KuroX, authorize in your browser and paste the resulting token or URL below.',
                  style: theme.textTheme.bodySmall,
                ),
                if (isAnilist) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                          onPressed: () async {
                            final authUri = buildAnilistAuthenticator()
                                .buildManualAuthorizationUri();
                            await openAuthUri(authUri);
                          },
                          icon: const Icon(Icons.open_in_browser, size: 16),
                          label: const Text(
                            'Open Auth in Browser',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.outlined(
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        tooltip: 'Copy Auth URL',
                        onPressed: () {
                          final authUri = buildAnilistAuthenticator()
                              .buildManualAuthorizationUri();
                          Clipboard.setData(
                            ClipboardData(text: authUri.toString()),
                          );
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text(
                                'AniList auth URL copied to clipboard!',
                              ),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (savedCustom != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                        onPressed: () async {
                          final authUri = buildAnilistAuthenticator()
                              .buildPinAuthorizationUri();
                          await openAuthUri(authUri);
                        },
                        icon: const Icon(Icons.push_pin_outlined, size: 16),
                        label: const Text(
                          'Open AniList PIN Flow in Browser',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: tokenController,
                  decoration: InputDecoration(
                    labelText: isAnilist
                        ? 'Access Token, Auth Code, or Redirect URL'
                        : 'Access Token or Redirect URL',
                    hintText: isAnilist
                        ? 'Paste token, code, or full redirect URL'
                        : 'Paste token or full redirect URL',
                    border: const OutlineInputBorder(),
                    isDense: true,
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.paste_rounded, size: 20),
                      tooltip: 'Paste from clipboard',
                      onPressed: () async {
                        final data = await Clipboard.getData('text/plain');
                        if (data?.text != null && data!.text!.isNotEmpty) {
                          tokenController.text = data.text!;
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: isSubmittingToken
                        ? null
                        : () async {
                            final rawToken = tokenController.text.trim();
                            if (rawToken.isEmpty) {
                              messenger.showSnackBar(
                                const SnackBar(
                                  content:
                                      Text('Please enter an access token.'),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                              return;
                            }
                            setDialogState(() {
                              isSubmittingToken = true;
                            });
                            final allTrackers =
                                ref.read(availableTrackersProvider);
                            final tracker = allTrackers
                                .whereType<RemoteTracker>()
                                .cast<RemoteTracker?>()
                                .firstWhere(
                                  (t) => t?.type == type,
                                  orElse: () => null,
                                );
                            if (tracker == null) {
                              setDialogState(() {
                                isSubmittingToken = false;
                              });
                              return;
                            }
                            try {
                              var tokenToStore = rawToken;
                              if (isAnilist) {
                                tokenToStore = await buildAnilistAuthenticator()
                                    .resolveManualInput(rawToken);
                              }
                              await ref
                                  .read(authTokensProvider.notifier)
                                  .setToken(tracker, tokenToStore);
                              if (context.mounted) {
                                Navigator.pop(context);
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Successfully logged into ${type.displayName}!',
                                    ),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                setDialogState(() {
                                  isSubmittingToken = false;
                                });
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text('Token login failed: $e'),
                                    backgroundColor: theme.colorScheme.error,
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            }
                          },
                    child: isSubmittingToken
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Log In with Token'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final prefs = ref.watch(trackingPrefsProvider);
    final authTokens = ref.watch(authTokensProvider).value ?? {};
    final allTrackers = ref.watch(availableTrackersProvider);

    return AppScaffold(
      title: 'Tracking & Sync',
      body: ListView(
        padding: const EdgeInsets.only(bottom: 50),
        children: [
          SettingsSection(
            title: 'General',
            children: [
              SettingsSliderTile(
                icon: Icons.percent,
                title: 'Sync Threshold',
                subtitle:
                    'Mark episode as watched after ${(prefs.syncThreshold * 100).toInt()}% runtime',
                value: prefs.syncThreshold,
                min: 0.1,
                max: 1.0,
                divisions: 9,
                label: '${(prefs.syncThreshold * 100).toInt()}%',
                onChanged: (val) {
                  ref
                      .read(trackingPrefsProvider.notifier)
                      .updateSyncThreshold(val);
                },
              ),
            ],
          ),
          SettingsSection(
            title: 'Privacy & Automation',
            children: [
              SettingsSwitchTile(
                icon: Icons.visibility_off_outlined,
                title: 'Incognito Mode',
                subtitle: 'Pause all cloud syncing temporarily',
                value: prefs.isIncognito,
                onInfoCallback: () {
                  final theme = Theme.of(context);
                  final cs = theme.colorScheme;
                  final textTheme = theme.textTheme;

                  AppBottomSheet.show(
                    context: context,
                    title: 'Incognito Mode',
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainer,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.visibility_off_outlined,
                                color: cs.primary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Temporarily pause cloud tracking',
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),

                          Text(
                            'Incognito Mode temporarily prevents KuroX from updating your connected trackers while you browse, read, or watch.',
                            style: textTheme.bodyMedium,
                          ),

                          const SizedBox(height: 20),

                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: cs.secondaryContainer,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.pause_circle_outline_rounded,
                                  size: 24,
                                  color: cs.onSecondaryContainer,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Progress updates, status changes, and automatic tracking are paused until Incognito Mode is disabled.',
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: cs.onSecondaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 20),

                          RichText(
                            text: TextSpan(
                              style: textTheme.bodyMedium?.copyWith(
                                color: cs.onSurface,
                              ),
                              children: [
                                const TextSpan(
                                  text: 'Good for: ',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                TextSpan(
                                  text:
                                      'previewing content, testing sources, avoiding tracker spoilers, or keeping activity private temporarily.',
                                  style: TextStyle(color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 12),

                          Text(
                            'Your tracker accounts remain connected. Syncing simply resumes when Incognito Mode is turned off.',
                            style: textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                onChanged: (_) {
                  ref.read(trackingPrefsProvider.notifier).toggleIncognito();
                },
              ),
              SettingsSwitchTile(
                icon: Icons.auto_awesome_outlined,
                title: 'Auto Track Primary',
                subtitle:
                    'Automatically link media to your primary tracker if a matching ID is found',
                value: prefs.autoTrackPrimary,
                onInfoCallback: () {
                  final theme = Theme.of(context);
                  final cs = theme.colorScheme;
                  final textTheme = theme.textTheme;

                  AppBottomSheet.show(
                    context: context,
                    title: 'Auto Track Primary',
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainer,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.auto_awesome_outlined,
                                color: cs.primary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Automatically connect tracker entries',
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),

                          Text(
                            'Normally you need to manually link anime and manga to your tracker. '
                            'With Auto Track Primary enabled, KuroX attempts to do that automatically whenever possible.',
                            style: textTheme.bodyMedium,
                          ),

                          const SizedBox(height: 20),

                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: cs.primaryContainer,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.bolt_rounded,
                                  size: 24,
                                  color: cs.onPrimaryContainer,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'If a title already exists on your primary tracker account, '
                                    'its status, progress and other tracking information can appear instantly without manually linking it.',
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: cs.onPrimaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 20),

                          RichText(
                            text: TextSpan(
                              style: textTheme.bodyMedium?.copyWith(
                                color: cs.onSurface,
                              ),
                              children: [
                                const TextSpan(
                                  text: 'Best results: ',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                TextSpan(
                                  text:
                                      'Use the same service for both your Metadata Provider and Primary Tracker (for example, AniList + AniList).',
                                  style: TextStyle(color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 12),

                          Text(
                            'Auto Track Primary does not add titles to your tracker account. '
                            'It only links titles that are already present on your tracker.',
                            style: textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                onChanged: (_) {
                  ref
                      .read(trackingPrefsProvider.notifier)
                      .toggleAutoTrackPrimary();
                },
              ),
            ],
          ),
          SettingsSection(
            title: 'Trackers',
            children: allTrackers.map((tracker) {
              final isRemote = tracker is RemoteTracker;
              final isLoggedIn = isRemote
                  ? authTokens.containsKey(tracker.type)
                  : true;
              final isPrimary =
                  prefs.primaryTracker == tracker.type && !prefs.isIncognito;

              final localProfile = tracker.type.getProfile(ref);
              final profileName = isRemote
                  ? localProfile?.username
                  : (localProfile?.username != null &&
                            localProfile!.username != 'Guest'
                        ? localProfile.username
                        : 'Guest');

              return AbsorbPointer(
                absorbing: prefs.isIncognito,
                child: Opacity(
                  opacity: prefs.isIncognito ? 0.5 : 1.0,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    selected: isPrimary,
                    selectedTileColor: theme.colorScheme.primaryContainer
                        .withValues(alpha: 0.3),
                    selectedColor: theme.colorScheme.primary,
                    leading: isRemote
                        ? isLoggedIn
                              ? Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: theme.colorScheme.primary,
                                      width: 2,
                                    ),
                                  ),
                                  child: ClipOval(
                                    child: CachedNetworkImage(
                                      imageUrl: localProfile?.avatarUrl ?? '',
                                      fit: BoxFit.cover,
                                      placeholder: (context, url) =>
                                          const CircularProgressIndicator(),
                                      errorWidget: (context, url, error) =>
                                          const Icon(Icons.person_outline),
                                    ),
                                  ),
                                )
                              : Padding(
                                  padding: const EdgeInsets.only(left: 5),
                                  child: tracker.type.getIconWidget(
                                    size: 24,
                                    color: isPrimary
                                        ? theme.colorScheme.primary
                                        : theme.colorScheme.onSurface
                                              .withValues(alpha: 0.7),
                                  ),
                                )
                        : (localProfile?.avatarUrl != null
                              ? ClipOval(
                                  child: TrackerAvatarWidget(
                                    imageUrl: localProfile!.avatarUrl,
                                    size: 40,
                                  ),
                                )
                              : Padding(
                                  padding: const EdgeInsets.only(left: 5),
                                  child: Icon(
                                    Icons.cloud_off,
                                    color: isPrimary
                                        ? theme.colorScheme.primary
                                        : null,
                                  ),
                                )),
                    title: Text(
                      '${tracker.type.displayName} ${isPrimary ? '(Primary)' : ''}',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      isRemote
                          ? (isLoggedIn
                                ? 'Logged in as $profileName'
                                : (!_hasCredentials(tracker.type)
                                      ? 'Missing API Credentials'
                                      : 'Not logged in'))
                          : (localProfile != null
                                ? 'Logged in as $profileName'
                                : 'Offline tracking database'),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: !isPrimary
                            ? null
                            : theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    onTap: !prefs.isIncognito
                        ? () {
                            ref
                                .read(trackingPrefsProvider.notifier)
                                .setPrimaryTracker(tracker.type);
                          }
                        : null,
                    trailing: !isRemote || isLoggedIn
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.key_rounded, size: 20),
                                onPressed: () =>
                                    _showCredentialsDialog(tracker.type),
                                tooltip: 'Custom API Credentials',
                              ),
                              FilledButton.icon(
                                style: IconButton.styleFrom(
                                  backgroundColor:
                                      theme.colorScheme.surfaceContainerHighest,
                                  foregroundColor: theme.colorScheme.onSurface,
                                ),
                                onPressed: () => showModalBottomSheet(
                                  context: context,
                                  isScrollControlled: true,
                                  useSafeArea: true,
                                  builder: (_) => TrackerProfileSheet(
                                    trackerType: tracker.type,
                                  ),
                                ),
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                label: const Text('Customize'),
                              ),
                            ],
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!_hasCredentials(tracker.type))
                                FilledButton.icon(
                                  style: IconButton.styleFrom(
                                    backgroundColor: theme.colorScheme.error,
                                    foregroundColor: theme.colorScheme.onError,
                                  ),
                                  onPressed: () =>
                                      _showCredentialsDialog(tracker.type),
                                  icon: const Icon(Icons.key_off),
                                  label: const Text('Add Credentials'),
                                )
                              else ...[
                                IconButton(
                                  icon: const Icon(Icons.key_rounded, size: 20),
                                  onPressed: () =>
                                      _showCredentialsDialog(tracker.type),
                                  tooltip: 'Custom API Credentials & Token',
                                ),
                                Builder(
                                  builder: (context) {
                                    final isLoggingIn =
                                        _loggingInTrackers.contains(tracker.type);
                                    return FilledButton.icon(
                                      style: IconButton.styleFrom(
                                        backgroundColor:
                                            theme.colorScheme.primary,
                                        foregroundColor:
                                            theme.colorScheme.onPrimary,
                                      ),
                                      onPressed: isLoggingIn
                                          ? null
                                          : () => _handleLogin(tracker),
                                      icon: isLoggingIn
                                          ? SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color:
                                                    theme.colorScheme.onPrimary,
                                              ),
                                            )
                                          : const Icon(Icons.login),
                                      label: Text(isLoggingIn
                                          ? 'Logging in...'
                                          : 'Login'),
                                    );
                                  },
                                ),
                              ],
                            ],
                          ),
                  ),
                ),
              );
            }).toList(),
          ),
          SettingsSection(
            title: 'Profiles',
            children: [
              SettingsNavTile(
                icon: Icons.badge_outlined,
                title: 'View Tracker Profiles',
                subtitle: 'Inspect linked tracker stats and manage local profile',
                onTap: () => context.pushSettingsTrackingProfiles(),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: _TrackerAttribution(),
          ),
        ],
      ),
    );
  }
}

class _TrackerAttribution extends StatelessWidget {
  const _TrackerAttribution();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Attribution',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: cs.primary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Tracker data is provided by the services you connect. KuroX uses '
          'the public Trakt API but is not endorsed or certified by Trakt.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 12,
          children: [
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 0),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => launchUrl(
                Uri.parse('https://trakt.tv'),
                mode: LaunchMode.externalApplication,
              ),
              child: const Text('Trakt'),
            ),
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 0),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => launchUrl(
                Uri.parse('https://anilist.co'),
                mode: LaunchMode.externalApplication,
              ),
              child: const Text('AniList'),
            ),
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 0),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => launchUrl(
                Uri.parse('https://myanimelist.net'),
                mode: LaunchMode.externalApplication,
              ),
              child: const Text('MyAnimeList'),
            ),
          ],
        ),
      ],
    );
  }
}
