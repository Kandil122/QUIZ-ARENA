import 'package:flutter/material.dart';

import '../../../core/theme/theme_extensions.dart';

/// The Quiz Arena logo mark. It pops in and fades in once when it is first
/// built, then calls [onCompleted].
///
/// When the platform asks for reduced motion the logo appears at full size
/// straight away.
class AnimatedLogo extends StatefulWidget {
  const AnimatedLogo({
    required this.size,
    this.duration = const Duration(milliseconds: 1200),
    this.onCompleted,
    super.key,
  });

  final double size;
  final Duration duration;
  final VoidCallback? onCompleted;

  @override
  State<AnimatedLogo> createState() => _AnimatedLogoState();
}

class _AnimatedLogoState extends State<AnimatedLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  late final Animation<double> _scale = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0, 0.8, curve: Curves.elasticOut),
  );

  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0, 0.4, curve: Curves.easeOut),
  );

  late final Animation<double> _turn = Tween<double>(begin: -0.08, end: 0)
      .animate(
        CurvedAnimation(
          parent: _controller,
          curve: const Interval(0, 0.7, curve: Curves.easeOutBack),
        ),
      );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onCompleted?.call();
      });
    } else {
      _controller
        ..addStatusListener(_handleStatus)
        ..forward();
    }
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) widget.onCompleted?.call();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radii = Theme.of(context).extension<AppRadii>()!;

    return Semantics(
      label: 'Quiz Arena logo',
      image: true,
      child: FadeTransition(
        opacity: _fade,
        child: RotationTransition(
          turns: _turn,
          child: ScaleTransition(
            scale: _scale,
            child: SizedBox.square(
              dimension: widget.size,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radii.xl),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[colors.primary, colors.tertiary],
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.35),
                      blurRadius: widget.size / 5,
                      offset: Offset(0, widget.size / 16),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.quiz_rounded,
                  size: widget.size * 0.56,
                  color: colors.onPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
