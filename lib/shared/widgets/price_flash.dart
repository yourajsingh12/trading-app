import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';
import '../../features/market/domain/quote.dart';

/// Briefly tints its background green (up) or red (down) whenever [sequence]
/// changes. Isolated in its own [RepaintBoundary] so a flash repaints only
/// this cell, never the surrounding list.
class PriceFlash extends StatefulWidget {
  const PriceFlash({
    super.key,
    required this.sequence,
    required this.direction,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(4)),
    this.padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
  });

  /// Changes on every new quote; used as the "something happened" signal.
  final int sequence;
  final TickDirection direction;
  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsets padding;

  @override
  State<PriceFlash> createState() => _PriceFlashState();
}

class _PriceFlashState extends State<PriceFlash> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
    value: 1, // start "faded out"
  );
  late final Animation<double> _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);

  @override
  void didUpdateWidget(PriceFlash oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.sequence != oldWidget.sequence && widget.direction != TickDirection.unchanged) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trade;
    final flash = widget.direction == TickDirection.up ? colors.flashUp : colors.flashDown;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _fade,
        builder: (context, child) => DecoratedBox(
          decoration: BoxDecoration(
            color: Color.lerp(flash, flash.withValues(alpha: 0), _fade.value),
            borderRadius: widget.borderRadius,
          ),
          child: child,
        ),
        child: Padding(padding: widget.padding, child: widget.child),
      ),
    );
  }
}
