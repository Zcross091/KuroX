import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/core/utils/app_logger.dart';
import 'package:shonenx/features/player/domain/subtitle_prefs.dart';
import 'package:shonenx/features/player/providers/subtitle_prefs_provider.dart';
import 'package:shonenx/features/player/utils/subtitle_parser.dart';
import 'package:shonenx/features/settings/presentation/widgets/settings_ui_components.dart';
import 'package:shonenx/shared/widgets/app_scaffold.dart';

/// Debug screen for testing subtitle parsing, engine modes, and rendering.
///
/// Allows loading sample SRT/ASS content, viewing parsed cues, testing
/// engine mode behavior, and previewing subtitle appearance with current prefs.
class SubtitleDebugScreen extends ConsumerStatefulWidget {
  const SubtitleDebugScreen({super.key});

  @override
  ConsumerState<SubtitleDebugScreen> createState() =>
      _SubtitleDebugScreenState();
}

class _SubtitleDebugScreenState extends ConsumerState<SubtitleDebugScreen> {
  static final _log = AppLogger.scope('SubtitleDebugScreen');

  final _contentController = TextEditingController();
  final _urlController = TextEditingController();
  String _format = 'SRT';
  List<SubtitleCue> _cues = [];
  bool _isParsing = false;
  String? _error;
  bool _showRawCues = false;

  static const _sampleSrt = '''1
00:00:01,000 --> 00:00:04,000
Nothing... happened.

2
00:00:05,000 --> 00:00:09,000
What is this place?

3
00:00:10,000 --> 00:00:13,500
I don't know, but it feels familiar.
''';

  static const _sampleAss = '''[Script Info]
Title: Debug Test
ScriptType: v4.00+

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Default,Arial,20,&H00FFFFFF,&H000000FF,&H00000000,&H80000000,-1,0,0,0,100,100,0,0,1,1,0,2,10,10,10,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:01.00,0:00:04.00,Default,,0,0,0,,{\\an2}Nothing... happened.
Dialogue: 0,0:00:05.00,0:00:09.00,Default,,0,0,0,,What is this place?
Dialogue: 0,0:00:10.00,0:00:13.50,Default,,0,0,0,,I don't know, but it feels familiar.
''';

  @override
  void initState() {
    super.initState();
    _contentController.text = _sampleSrt;
    _parseContent();
  }

  void _parseContent() {
    setState(() {
      _isParsing = true;
      _error = null;
    });

    try {
      final cues = SubtitleParser.parseString(_contentController.text);
      setState(() {
        _cues = cues;
        _isParsing = false;
      });
    } catch (e, st) {
      _log.e('Failed to parse subtitle content', e, st);
      setState(() {
        _error = e.toString();
        _isParsing = false;
      });
    }
  }

  Future<void> _fetchFromUrl() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) return;

    setState(() {
      _isParsing = true;
      _error = null;
    });

    try {
      final cues = await SubtitleParser.parseFromUrl(url);
      if (mounted) {
        setState(() {
          _cues = cues;
          _isParsing = false;
        });
      }
    } catch (e, st) {
      _log.e('Failed to fetch subtitle from URL', e, st);
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isParsing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final prefs = ref.watch(subtitlePrefsProvider);

    return AppScaffold(
      title: 'Subtitle Debug',
      body: ListView(
        padding: const EdgeInsets.only(bottom: 50),
        children: [
          // ── Content Input ──
          SettingsSection(
            title: 'Subtitle Content',
            children: [
              TextField(
                controller: _contentController,
                maxLines: 8,
                decoration: InputDecoration(
                  labelText: 'SRT / ASS Content',
                  border: const OutlineInputBorder(),
                  contentPadding: const EdgeInsets.all(12),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _format,
                      items: const [
                        DropdownMenuItem(value: 'SRT', child: Text('SRT')),
                        DropdownMenuItem(value: 'ASS', child: Text('ASS')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() => _format = v);
                          _contentController.text =
                              v == 'SRT' ? _sampleSrt : _sampleAss;
                          _parseContent();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.tonal(
                    onPressed: _parseContent,
                    child: const Text('Parse'),
                  ),
                ],
              ),
            ],
          ),

          // ── URL Fetch ──
          SettingsSection(
            title: 'Fetch from URL',
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _urlController,
                      decoration: InputDecoration(
                        labelText: 'Subtitle URL',
                        hintText: 'https://example.com/subtitles.srt',
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.all(12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: _isParsing ? null : _fetchFromUrl,
                    child: const Text('Fetch'),
                  ),
                ],
              ),
            ],
          ),

          // ── Parse Results ──
          SettingsSection(
            title: 'Parse Results',
            children: [
              if (_isParsing)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  ),
                ),
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cs.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Error: $_error',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: cs.onErrorContainer,
                    ),
                  ),
                ),
              ],
              if (_cues.isNotEmpty) ...[
                ...List.generate(_cues.length, (i) {
                  final cue = _cues[i];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 2,
                    ),
                    title: Text(
                      cue.text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${_formatDuration(cue.start)} → ${_formatDuration(cue.end)}  •  ${cue.text.length} chars',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    trailing: Text(
                      '#${i + 1}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  );
                }),
                if (_showRawCues)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _cues.map((c) =>
                          '${_formatDuration(c.start)} → ${_formatDuration(c.end)}: ${c.text}').join('\n'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () =>
                        setState(() => _showRawCues = !_showRawCues),
                    child: Text(_showRawCues
                        ? 'Hide raw cues'
                        : 'Show raw cues'),
                  ),
                ),
              ] else if (!_isParsing && _error == null)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No cues parsed. Enter content above.'),
                  ),
                ),
            ],
          ),

          // ── Engine Mode Test ──
          SettingsSection(
            title: 'Engine Mode Test',
            children: [
              SettingsSegmentedTile<SubtitleEngineMode>(
                title: 'Current Engine Mode',
                segments: const [
                  ButtonSegment(
                    value: SubtitleEngineMode.auto,
                    label: Text('Auto'),
                    icon: Icon(Icons.auto_awesome_rounded),
                  ),
                  ButtonSegment(
                    value: SubtitleEngineMode.customOverlay,
                    label: Text('Overlay'),
                    icon: Icon(Icons.layers_outlined),
                  ),
                  ButtonSegment(
                    value: SubtitleEngineMode.nativePlayer,
                    label: Text('Internal'),
                    icon: Icon(Icons.subtitles_outlined),
                  ),
                ],
                selected: {prefs.engineMode},
                onSelectionChanged: (selection) {
                  if (selection.isEmpty) return;
                  ref
                      .read(subtitlePrefsProvider.notifier)
                      .updatePrefs(
                        prefs.copyWith(engineMode: selection.first),
                      );
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  prefs.engineMode.description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      prefs.useCustomSubtitle
                          ? Icons.layers_outlined
                          : Icons.subtitles_outlined,
                      size: 18,
                      color: cs.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Custom Flutter overlay: '
                        '${prefs.useCustomSubtitle ? "ENABLED" : "DISABLED"}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // ── Preview ──
          SettingsSection(
            title: 'Rendering Preview',
            children: [
              Text(
                'Preview with current subtitle preferences:',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  image: const DecorationImage(
                    image: NetworkImage(
                      'https://i.pinimg.com/736x/90/64/ee/9064eed5aabcfc7a30e8af33d040b565.jpg',
                    ),
                    fit: BoxFit.cover,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: _cues.take(2).map((cue) {
                    final screenWidth = MediaQuery.of(context).size.width;
                    final responsiveSize =
                        getResponsiveSubtitleSize(screenWidth, prefs.fontSize);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        cue.text,
                        textAlign: TextAlign.center,
                        style: getSubtitleTextStyle(prefs, responsiveSize),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    final ms = d.inMilliseconds.remainder(1000);
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')},${ms.toString().padLeft(3, '0')}';
  }

  @override
  void dispose() {
    _contentController.dispose();
    _urlController.dispose();
    super.dispose();
  }
}
