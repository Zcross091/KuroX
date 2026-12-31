import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shonenx/shared/widgets/app_button.dart';

class AppSplitButtonItem<T> {
  final T value;
  final String label;
  final String? subtitle;
  final String? trailingText;
  final IconData? icon;
  final String? group;
  final bool enabled;

  const AppSplitButtonItem({
    required this.value,
    required this.label,
    this.subtitle,
    this.trailingText,
    this.icon,
    this.group,
    this.enabled = true,
  });
}

class AppSplitButton<T> extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final List<AppSplitButtonItem<T>> items;
  final ValueChanged<T>? onSelected;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final bool isLoading;
  final String? leadingTooltip;
  final String? trailingTooltip;
  final bool enableHaptics;

  const AppSplitButton({
    super.key,
    required this.label,
    required this.items,
    this.icon,
    this.onPressed,
    this.onLongPress,
    this.onSelected,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.medium,
    this.isLoading = false,
    this.leadingTooltip,
    this.trailingTooltip,
    this.enableHaptics = true,
  });

  double get _height => switch (size) {
    AppButtonSize.small => 36,
    AppButtonSize.medium => 44,
    AppButtonSize.large => 52,
  };

  List<PopupMenuEntry<T>> _buildMenuEntries(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final entries = <PopupMenuEntry<T>>[];
    String? previousGroup;
    for (final item in items) {
      if (previousGroup != null && item.group != previousGroup) {
        entries.add(const PopupMenuDivider());
      }
      previousGroup = item.group;
      entries.add(
        PopupMenuItem<T>(
          value: item.value,
          enabled: item.enabled,
          child: Row(
            children: [
              if (item.icon != null) ...[
                Icon(item.icon, size: 18, color: cs.onSurfaceVariant),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(item.label),
                    if (item.subtitle != null)
                      Text(
                        item.subtitle!,
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              if (item.trailingText != null)
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Text(
                    item.trailingText!,
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final disabled = isLoading || items.isEmpty;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppButton(
          label: isLoading ? 'Loading...' : label,
          icon: isLoading ? Icons.hourglass_top_rounded : icon,
          variant: variant,
          size: size,
          height: _height,
          tooltip: leadingTooltip,
          enableHaptics: enableHaptics,
          onPressed: isLoading || onPressed == null
              ? null
              : () {
                  if (enableHaptics) HapticFeedback.lightImpact();
                  onPressed!();
                },
          onLongPress: isLoading ? null : onLongPress,
        ),
        const SizedBox(width: 2),
        SizedBox(
          height: _height,
          child: PopupMenuButton<T>(
            enabled: !disabled && onSelected != null,
            tooltip: trailingTooltip ?? 'More options',
            onSelected: (value) {
              if (enableHaptics) HapticFeedback.selectionClick();
              onSelected?.call(value);
            },
            itemBuilder: _buildMenuEntries,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: cs.outlineVariant.withValues(alpha: 0.35),
              ),
            ),
            color: cs.surfaceContainerHigh,
            elevation: 0,
            padding: const EdgeInsets.all(6),
            child: Container(
              width: _height,
              height: _height,
              decoration: ShapeDecoration(
                color: variant == AppButtonVariant.tonal
                    ? cs.secondaryContainer
                    : variant == AppButtonVariant.primary ||
                          variant == AppButtonVariant.destructive
                    ? cs.primary
                    : Colors.transparent,
                shape: StadiumBorder(
                  side: variant == AppButtonVariant.outlined
                      ? BorderSide(color: cs.outlineVariant)
                      : BorderSide.none,
                ),
              ),
              child: Icon(
                Icons.arrow_drop_down_rounded,
                color: variant == AppButtonVariant.tonal
                    ? cs.onSecondaryContainer
                    : variant == AppButtonVariant.primary ||
                          variant == AppButtonVariant.destructive
                    ? cs.onPrimary
                    : cs.onSurface,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
