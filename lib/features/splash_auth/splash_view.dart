import 'package:flutter/material.dart';

import '../../core/theme/theme_extensions.dart';
import 'widgets/animated_logo.dart';

/// First screen of the app: the animated logo, the app name and a loading
/// indicator while start-up work runs.
///
/// Layout only (D-03). Checking the signed-in user and moving on to the
/// auth or home screen is wired in later, through [onAnimationCompleted].
class SplashView extends StatefulWidget {
  const SplashView({this.onAnimationCompleted, super.key});

  /// Called once the logo animation has finished.
  final VoidCallback? onAnimationCompleted;

  /// Width at which the splash switches to the side-by-side layout. Matches
  /// the A-04 rule: 600 dp or wider, or landscape, counts as wide.
  static const double wideBreakpoint = 600;

  static bool isWide(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width >= wideBreakpoint ||
        MediaQuery.orientationOf(context) == Orientation.landscape;
  }

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView> {
  bool _logoDone = false;

  void _handleLogoCompleted() {
    if (!mounted) return;
    setState(() => _logoDone = true);
    widget.onAnimationCompleted?.call();
  }

  @override
  Widget build(BuildContext context) {
    final wide = SplashView.isWide(context);
    final spacing = Theme.of(context).extension<AppSpacing>()!;

    final logo = AnimatedLogo(
      size: wide ? 160 : 128,
      onCompleted: _handleLogoCompleted,
    );
    final details = _SplashDetails(
      visible: _logoDone,
      alignment: wide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
    );

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(spacing.lg),
            child: wide
                ? Row(
                    key: const Key('splash-wide'),
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      logo,
                      SizedBox(width: spacing.xl),
                      Flexible(child: details),
                    ],
                  )
                : Column(
                    key: const Key('splash-phone'),
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      logo,
                      SizedBox(height: spacing.xl),
                      details,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _SplashDetails extends StatelessWidget {
  const _SplashDetails({required this.visible, required this.alignment});

  final bool visible;
  final CrossAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>()!;
    final textAlign = alignment == CrossAxisAlignment.center
        ? TextAlign.center
        : TextAlign.start;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: alignment,
      children: <Widget>[
        Text(
          'Quiz Arena',
          style: theme.textTheme.headlineLarge?.copyWith(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
          textAlign: textAlign,
        ),
        SizedBox(height: spacing.sm),
        AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: const Duration(milliseconds: 400),
          child: Text(
            'Test your knowledge. Challenge your friends.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: textAlign,
          ),
        ),
        SizedBox(height: spacing.lg),
        Semantics(
          label: 'Loading',
          child: SizedBox.square(
            dimension: spacing.lg,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: theme.colorScheme.primary,
            ),
          ),
        ),
      ],
    );
  }
}
