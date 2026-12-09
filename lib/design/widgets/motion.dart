import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../tokens.dart';

/// Brings a new message or card in with a short rise and fade. Shows the child
/// at once when [animate] is false or the platform asks for reduced motion.
class Arrive extends StatelessWidget {
  const Arrive({super.key, this.animate = true, required this.child});
  final bool animate;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (!animate || MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 16),
          child: Transform.scale(
            scale: .97 + .03 * t,
            alignment: Alignment.bottomCenter,
            child: child,
          ),
        ),
      ),
      child: child,
    );
  }
}

/// Three dots that rise in turn while someone is typing. They hold still when
/// the platform asks for reduced motion.
class TypingDots extends StatefulWidget {
  const TypingDots({super.key, this.color = JColors.muted});
  final Color color;
  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dots = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _dots.stop();
    } else if (!_dots.isAnimating) {
      _dots.repeat();
    }
  }

  @override
  void dispose() {
    _dots.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _dots,
    builder: (context, _) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          () {
            final lift = math.max(
              0.0,
              math.sin(_dots.value * 2 * math.pi - i * .9),
            );
            return Transform.translate(
              offset: Offset(0, -3 * lift),
              child: Container(
                width: 6,
                height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: widget.color.withValues(alpha: .45 + .5 * lift),
                  shape: BoxShape.circle,
                ),
              ),
            );
          }(),
      ],
    ),
  );
}
