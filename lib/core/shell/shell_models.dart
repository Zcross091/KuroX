import 'dart:convert';

/// Identifies a navigation shell style preset.
enum ShellStyle {
  classic('Classic', 'Standard bottom bar with pill indicator'),
  minimal('Minimal', 'Compact bar with dot indicator'),
  frosted('Frosted Glass', 'Blurred glass bottom bar'),
  material('Material You', 'Material 3 navigation bar'),
  island('Island', 'Floating pill island'),
  sidebar('Sidebar', 'Collapsible rail for large screens'),
  hidden('Hidden', 'No persistent navigation — swipe or gesture only');

  final String displayName;
  final String description;
  const ShellStyle(this.displayName, this.description);
}

/// Which side-of-screen the floating island bar anchors to on wide screens.
enum IslandAnchor { bottom, left, right }

/// Configuration for the navigation shell.
class ShellPrefsState {
  final ShellStyle style;
  final bool showLabels;
  final bool showDownloadButton;
  final bool enableHaptics;
  final bool blurBackground;
  final double barOpacity;
  final IslandAnchor islandAnchor;
  final List<ShellModuleSlot> modules;

  const ShellPrefsState({
    this.style = ShellStyle.classic,
    this.showLabels = true,
    this.showDownloadButton = true,
    this.enableHaptics = false,
    this.blurBackground = true,
    this.barOpacity = 0.92,
    this.islandAnchor = IslandAnchor.bottom,
    this.modules = const [],
  });

  ShellPrefsState copyWith({
    ShellStyle? style,
    bool? showLabels,
    bool? showDownloadButton,
    bool? enableHaptics,
    bool? blurBackground,
    double? barOpacity,
    IslandAnchor? islandAnchor,
    List<ShellModuleSlot>? modules,
  }) {
    return ShellPrefsState(
      style: style ?? this.style,
      showLabels: showLabels ?? this.showLabels,
      showDownloadButton: showDownloadButton ?? this.showDownloadButton,
      enableHaptics: enableHaptics ?? this.enableHaptics,
      blurBackground: blurBackground ?? this.blurBackground,
      barOpacity: barOpacity ?? this.barOpacity,
      islandAnchor: islandAnchor ?? this.islandAnchor,
      modules: modules ?? this.modules,
    );
  }

  Map<String, dynamic> toMap() => {
    'style': style.name,
    'showLabels': showLabels,
    'showDownloadButton': showDownloadButton,
    'enableHaptics': enableHaptics,
    'blurBackground': blurBackground,
    'barOpacity': barOpacity,
    'islandAnchor': islandAnchor.name,
    'modules': modules.map((m) => m.toMap()).toList(),
  };

  factory ShellPrefsState.fromMap(Map<String, dynamic> map) {
    return ShellPrefsState(
      style: ShellStyle.values.firstWhere(
        (s) => s.name == map['style'],
        orElse: () => ShellStyle.classic,
      ),
      showLabels: map['showLabels'] ?? true,
      showDownloadButton: map['showDownloadButton'] ?? true,
      enableHaptics: map['enableHaptics'] ?? false,
      blurBackground: map['blurBackground'] ?? true,
      barOpacity: (map['barOpacity'] as num?)?.toDouble() ?? 0.92,
      islandAnchor: IslandAnchor.values.firstWhere(
        (a) => a.name == map['islandAnchor'],
        orElse: () => IslandAnchor.bottom,
      ),
      modules: (map['modules'] as List<dynamic>?)
              ?.map((m) => ShellModuleSlot.fromMap(m as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  String toJson() => jsonEncode(toMap());

  factory ShellPrefsState.fromJson(String source) =>
      ShellPrefsState.fromMap(jsonDecode(source));

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ShellPrefsState) return false;
    if (other.style != style ||
        other.showLabels != showLabels ||
        other.showDownloadButton != showDownloadButton ||
        other.enableHaptics != enableHaptics ||
        other.blurBackground != blurBackground ||
        other.barOpacity != barOpacity ||
        other.islandAnchor != islandAnchor ||
        other.modules.length != modules.length) {
      return false;
    }
    for (var i = 0; i < modules.length; i++) {
      if (other.modules[i] != modules[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    style,
    showLabels,
    showDownloadButton,
    enableHaptics,
    blurBackground,
    barOpacity,
    islandAnchor,
    Object.hashAll(modules),
  );
}

// ---------------------------------------------------------------------------
// Shell modules — user-configurable slots in the bar
// ---------------------------------------------------------------------------

enum ShellModuleType {
  home,
  search,
  library,
  downloads,
  calendar,
  notifications,
}

extension ShellModuleTypeX on ShellModuleType {
  String get label => switch (this) {
    ShellModuleType.home => 'Home',
    ShellModuleType.search => 'Search',
    ShellModuleType.library => 'Library',
    ShellModuleType.downloads => 'Downloads',
    ShellModuleType.calendar => 'Calendar',
    ShellModuleType.notifications => 'Notifications',
  };

  String get route => switch (this) {
    ShellModuleType.home => '/home',
    ShellModuleType.search => '/discover',
    ShellModuleType.library => '/library',
    ShellModuleType.downloads => '/downloads',
    ShellModuleType.calendar => '/calendar',
    ShellModuleType.notifications => '/settings/notifications',
  };
}

class ShellModuleSlot {
  final ShellModuleType type;
  final bool visible;

  const ShellModuleSlot({required this.type, this.visible = true});

  ShellModuleSlot copyWith({ShellModuleType? type, bool? visible}) =>
      ShellModuleSlot(type: type ?? this.type, visible: visible ?? this.visible);

  Map<String, dynamic> toMap() => {'type': type.name, 'visible': visible};

  factory ShellModuleSlot.fromMap(Map<String, dynamic> map) => ShellModuleSlot(
    type: ShellModuleType.values.firstWhere(
      (t) => t.name == map['type'],
      orElse: () => ShellModuleType.home,
    ),
    visible: map['visible'] ?? true,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ShellModuleSlot &&
        other.type == type &&
        other.visible == visible;
  }

  @override
  int get hashCode => Object.hash(type, visible);
}

// ---------------------------------------------------------------------------
// Shell style presets
// ---------------------------------------------------------------------------

class ShellStylePreset {
  final String id;
  final String name;
  final String description;
  final ShellPrefsState config;

  const ShellStylePreset({
    required this.id,
    required this.name,
    required this.description,
    required this.config,
  });
}

const kBuiltinShellPresets = [
  ShellStylePreset(
    id: 'classic',
    name: 'Classic',
    description: 'The original KuroX look — pill indicator, clean labels',
    config: ShellPrefsState(
      style: ShellStyle.classic,
      showLabels: true,
      blurBackground: true,
      barOpacity: 0.90,
    ),
  ),
  ShellStylePreset(
    id: 'minimal',
    name: 'Minimal',
    description: 'Icons only with a subtle dot indicator',
    config: ShellPrefsState(
      style: ShellStyle.minimal,
      showLabels: false,
      blurBackground: true,
      barOpacity: 0.95,
    ),
  ),
  ShellStylePreset(
    id: 'frosted',
    name: 'Frosted Glass',
    description: 'High-blur glass bar — works best on dark wallpapers',
    config: ShellPrefsState(
      style: ShellStyle.frosted,
      showLabels: true,
      blurBackground: true,
      barOpacity: 0.75,
    ),
  ),
  ShellStylePreset(
    id: 'material',
    name: 'Material You',
    description: 'Standard Material 3 NavigationBar',
    config: ShellPrefsState(
      style: ShellStyle.material,
      showLabels: true,
      blurBackground: false,
      barOpacity: 1.0,
    ),
  ),
  ShellStylePreset(
    id: 'island',
    name: 'Island',
    description: 'Floating pill, Dynamic Island-inspired',
    config: ShellPrefsState(
      style: ShellStyle.island,
      showLabels: false,
      blurBackground: true,
      barOpacity: 0.88,
    ),
  ),
];
