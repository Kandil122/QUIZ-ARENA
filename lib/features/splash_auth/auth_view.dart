import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/responsive/breakpoints.dart';
import '../../core/theme/theme_extensions.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/profile_repository.dart';
import 'auth_view_model.dart';
import 'widgets/app_logo.dart';
import 'widgets/auth_form.dart';

/// Log in, register, recover a password or continue as a guest.
/// Owner: Member D.
///
/// [AuthViewModel] does the work; the `/auth` route decides where to go next
/// through [onSignedIn].
class AuthView extends StatefulWidget {
  const AuthView({this.viewModel, this.onSignedIn, super.key});

  /// Pass one in for tests. When null, the screen builds its own from the
  /// [AuthRepository] provider.
  final AuthViewModel? viewModel;

  /// Called after logging in, registering or continuing as a guest.
  final VoidCallback? onSignedIn;

  /// Forms never get wider than this, so they stay readable on tablets.
  static const double maxFormWidth = 440;

  @override
  State<AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<AuthView> {
  late final AuthViewModel _viewModel =
      widget.viewModel ??
      AuthViewModel(
        auth: context.read<AuthRepository>(),
        profiles: context.read<ProfileRepository>(),
      );
  final AuthControllers _controllers = AuthControllers();

  /// Keeps the same form state (field errors, password visibility) when
  /// rotation moves the form between the phone and wide layouts.
  final GlobalKey _formKey = GlobalKey(debugLabel: 'auth-form');

  Future<void> _finish(Future<bool> signIn) async {
    if (await signIn && mounted) widget.onSignedIn?.call();
  }

  @override
  void dispose() {
    _controllers.dispose();
    if (widget.viewModel == null) _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWideLayout(context);
    final spacing = Theme.of(context).extension<AppSpacing>()!;

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final form = ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AuthView.maxFormWidth),
          child: AuthForm(
            key: _formKey,
            viewModel: _viewModel,
            controllers: _controllers,
            onSubmit: (form) => unawaited(_finish(_viewModel.submit(form))),
            onContinueAsGuest: () =>
                unawaited(_finish(_viewModel.continueAsGuest())),
          ),
        );

        return Scaffold(
          body: SafeArea(
            child: wide
                ? Row(
                    key: const Key('auth-wide'),
                    children: <Widget>[
                      const Expanded(child: _BrandPanel()),
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            padding: EdgeInsets.all(spacing.lg),
                            child: form,
                          ),
                        ),
                      ),
                    ],
                  )
                : Center(
                    key: const Key('auth-phone'),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(spacing.lg),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const _CompactHeader(),
                          SizedBox(height: spacing.lg),
                          form,
                        ],
                      ),
                    ),
                  ),
          ),
        );
      },
    );
  }
}

/// Phone layout: small logo and app name above the form.
class _CompactHeader extends StatelessWidget {
  const _CompactHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>()!;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const AppLogo(size: 48),
        SizedBox(width: spacing.md),
        Text(
          'Quiz Arena',
          style: theme.textTheme.headlineSmall?.copyWith(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// Wide layout: the brand side next to the form.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>()!;
    return ColoredBox(
      color: theme.colorScheme.primaryContainer,
      child: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(spacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const AppLogo(size: 112),
              SizedBox(height: spacing.lg),
              Text(
                'Quiz Arena',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineLarge?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: spacing.sm),
              Text(
                'Test your knowledge. Challenge your friends.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
