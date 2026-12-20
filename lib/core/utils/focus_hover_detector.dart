import 'package:flutter/material.dart';

typedef InteractionStateBuilder =
    Widget Function(BuildContext context, bool isFocused, bool isHovered);

class FocusHoverDetector extends StatefulWidget {
  final Widget Function(BuildContext context, bool isFocused, bool isHovered)
  builder;

  final VoidCallback? onTap;
  final VoidCallback? onSecondaryTap;
  final VoidCallback? onLongPress;

  final Map<Type, Action<Intent>>? actions;

  final MouseCursor cursor;

  /// Optional accessibility label announced for the interactive area.
  final String? semanticLabel;

  /// Whether to expose the area as a button to accessibility services.
  /// Defaults to true when a tap or long-press handler is provided.
  final bool? isButton;

  const FocusHoverDetector({
    super.key,
    required this.builder,
    this.onTap,
    this.onSecondaryTap,
    this.onLongPress,
    this.actions,
    this.cursor = SystemMouseCursors.click,
    this.semanticLabel,
    this.isButton,
  });

  @override
  State<FocusHoverDetector> createState() => _FocusHoverDetectorState();
}

class _FocusHoverDetectorState extends State<FocusHoverDetector> {
  bool _isFocused = false;
  bool _isHovered = false;

  void _setFocused(bool value) {
    if (_isFocused == value) return;
    setState(() {
      _isFocused = value;
      if (value) {
        _isHovered = false;
      }
    });
  }

  void _setHovered(bool value) {
    if (_isHovered == value) return;
    setState(() {
      _isHovered = value;
      if (value) {
        _isFocused = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    final actions =
        widget.actions ??
        (onTap == null
            ? null
            : <Type, Action<Intent>>{
                ActivateIntent: CallbackAction<ActivateIntent>(
                  onInvoke: (_) {
                    onTap();
                    return null;
                  },
                ),
                ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
                  onInvoke: (_) {
                    onTap();
                    return null;
                  },
                ),
              });
    final isButton =
        widget.isButton ?? (onTap != null || widget.onLongPress != null);

    return Semantics(
      button: isButton,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      child: FocusableActionDetector(
        onShowFocusHighlight: _setFocused,
        onShowHoverHighlight: _setHovered,
        mouseCursor: widget.cursor,
        actions: actions,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          onSecondaryTap: widget.onSecondaryTap,
          onLongPress: widget.onLongPress,
          child: widget.builder(context, _isFocused, _isHovered),
        ),
      ),
    );
  }
}
