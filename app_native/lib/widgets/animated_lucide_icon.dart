import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Animation presets inspired by `@lucide-animated` micro-interactions.
enum LucideAnimationKind {
  ring,
  spin,
  bounceUp,
  nudgeRight,
  tilt,
  pop,
}

/// Drop-in animated wrapper around `LucideIcons` with `@lucide-animated`-style
/// finite micro-interactions (ring, spin, bounce, nudge, tilt, spring pop).
///
/// Animations are strictly bounded (320-480ms) so `pumpAndSettle()` and mobile
/// battery life remain optimal.
class AnimatedLucideIcon extends StatefulWidget {
  const AnimatedLucideIcon(
    this.icon, {
    super.key,
    this.size = 24,
    this.color,
    this.semanticLabel,
    this.kind,
    this.isActive = false,
    this.animateTrigger,
    this.animateOnMount = false,
    this.animateOnHover = true,
  });

  final IconData icon;
  final double size;
  final Color? color;
  final String? semanticLabel;
  final LucideAnimationKind? kind;

  /// When this flips from `false` -> `true` (e.g. active navbar tab), plays once.
  final bool isActive;

  /// Any changing value (e.g. unread count or tap counter) re-triggers the animation.
  final Object? animateTrigger;

  /// Plays once when first mounted.
  final bool animateOnMount;

  /// Plays on mouse hover (desktop / web / tablet pointer).
  final bool animateOnHover;

  static LucideAnimationKind inferKind(IconData icon) {
    if (icon == LucideIcons.bell ||
        icon == LucideIcons.bellRing ||
        icon == LucideIcons.phone ||
        icon == LucideIcons.phoneCall ||
        icon == LucideIcons.headset ||
        icon == LucideIcons.alertTriangle ||
        icon == LucideIcons.alertCircle) {
      return LucideAnimationKind.ring;
    }
    if (icon == LucideIcons.settings ||
        icon == LucideIcons.cog ||
        icon == LucideIcons.refreshCw ||
        icon == LucideIcons.refreshCcw ||
        icon == LucideIcons.rotateCw ||
        icon == LucideIcons.rotateCcw ||
        icon == LucideIcons.slidersHorizontal) {
      return LucideAnimationKind.spin;
    }
    if (icon == LucideIcons.house ||
        icon == LucideIcons.arrowUp ||
        icon == LucideIcons.upload ||
        icon == LucideIcons.plus ||
        icon == LucideIcons.plusCircle) {
      return LucideAnimationKind.bounceUp;
    }
    if (icon == LucideIcons.send ||
        icon == LucideIcons.sendHorizontal ||
        icon == LucideIcons.navigation ||
        icon == LucideIcons.chevronRight ||
        icon == LucideIcons.arrowRight) {
      return LucideAnimationKind.nudgeRight;
    }
    if (icon == LucideIcons.wrench ||
        icon == LucideIcons.clipboardList ||
        icon == LucideIcons.clipboardCheck ||
        icon == LucideIcons.fileCheck2 ||
        icon == LucideIcons.fileText ||
        icon == LucideIcons.search) {
      return LucideAnimationKind.tilt;
    }
    return LucideAnimationKind.pop;
  }

  @override
  State<AnimatedLucideIcon> createState() => _AnimatedLucideIconState();
}

class _AnimatedLucideIconState extends State<AnimatedLucideIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  LucideAnimationKind get _effectiveKind =>
      widget.kind ?? AnimatedLucideIcon.inferKind(widget.icon);

  Duration get _duration {
    return switch (_effectiveKind) {
      LucideAnimationKind.ring => const Duration(milliseconds: 460),
      LucideAnimationKind.spin => const Duration(milliseconds: 440),
      LucideAnimationKind.bounceUp => const Duration(milliseconds: 360),
      LucideAnimationKind.nudgeRight => const Duration(milliseconds: 320),
      LucideAnimationKind.tilt => const Duration(milliseconds: 380),
      LucideAnimationKind.pop => const Duration(milliseconds: 360),
    };
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _duration);
    if (widget.animateOnMount) {
      _play();
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedLucideIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newDuration = _duration;
    if (_controller.duration != newDuration) {
      _controller.duration = newDuration;
    }
    final becameActive = widget.isActive && !oldWidget.isActive;
    final triggerChanged =
        widget.animateTrigger != null &&
        widget.animateTrigger != oldWidget.animateTrigger;
    if (becameActive || triggerChanged) {
      _play();
    }
  }

  void _play() {
    if (!mounted) return;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = Icon(
      widget.icon,
      size: widget.size,
      color: widget.color,
      semanticLabel: widget.semanticLabel,
    );

    final animated = AnimatedBuilder(
      animation: _controller,
      child: child,
      builder: (context, iconChild) {
        final t = _controller.value;
        if (t == 0 || t == 1) {
          return iconChild!;
        }
        return switch (_effectiveKind) {
          LucideAnimationKind.ring => Transform.rotate(
            angle: math.sin(t * math.pi * 4) * 0.22 * (1 - t * 0.35),
            child: iconChild,
          ),
          LucideAnimationKind.spin => Transform.rotate(
            angle: Curves.easeInOutCubic.transform(t) * math.pi,
            child: iconChild,
          ),
          LucideAnimationKind.bounceUp => Transform.translate(
            offset: Offset(0, -math.sin(t * math.pi) * 3.5),
            child: Transform.scale(
              scale: 1 + math.sin(t * math.pi) * 0.12,
              child: iconChild,
            ),
          ),
          LucideAnimationKind.nudgeRight => Transform.translate(
            offset: Offset(math.sin(t * math.pi) * 3.5, 0),
            child: iconChild,
          ),
          LucideAnimationKind.tilt => Transform.rotate(
            angle: math.sin(t * math.pi * 2) * 0.16,
            child: Transform.scale(
              scale: 1 + math.sin(t * math.pi) * 0.09,
              child: iconChild,
            ),
          ),
          LucideAnimationKind.pop => Transform.scale(
            scale: 1 + math.sin(t * math.pi) * 0.16,
            child: iconChild,
          ),
        };
      },
    );

    if (!widget.animateOnHover) {
      return animated;
    }

    return MouseRegion(
      opaque: false,
      onEnter: (_) => _play(),
      child: animated,
    );
  }
}
