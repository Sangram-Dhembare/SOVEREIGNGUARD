import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Apple-inspired spring scale + haptic press animation that never interferes with child buttons.
class TactilePress extends StatefulWidget {
  const TactilePress({
    super.key,
    required this.child,
    this.onTap,
    this.enabled = true,
    this.pressedScale = 0.97,
    this.enableHaptic = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool enabled;
  final double pressedScale;
  final bool enableHaptic;

  @override
  State<TactilePress> createState() => _TactilePressState();
}

class _TactilePressState extends State<TactilePress> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final isActive = widget.enabled;
    Widget content = AnimatedScale(
      scale: _pressed ? widget.pressedScale : 1.0,
      duration: Duration(milliseconds: _pressed ? 90 : 180),
      curve: _pressed ? Curves.easeOutQuad : Curves.easeOutBack,
      child: widget.child,
    );

    if (widget.onTap != null && isActive) {
      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: content,
      );
    }

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: isActive ? (_) => _setPressed(true) : null,
      onPointerUp: isActive
          ? (_) {
              _setPressed(false);
              if (widget.enableHaptic) {
                HapticFeedback.selectionClick();
              }
            }
          : null,
      onPointerCancel: isActive ? (_) => _setPressed(false) : null,
      child: content,
    );
  }
}
