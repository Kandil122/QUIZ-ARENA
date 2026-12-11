import 'package:flutter/material.dart';

import '../../../core/theme/theme_extensions.dart';
import '../../../core/validation/profile_validators.dart';
import '../auth_view_model.dart';

/// The text controllers behind the auth forms. They are owned by
/// [AuthView]'s state, above the phone/wide layout switch, so typed text
/// survives rotation.
class AuthControllers {
  final nickname = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final confirmPassword = TextEditingController();

  void dispose() {
    nickname.dispose();
    email.dispose();
    password.dispose();
    confirmPassword.dispose();
  }
}

/// The login, register and recover-password forms in one card.
class AuthForm extends StatefulWidget {
  const AuthForm({
    required this.viewModel,
    required this.controllers,
    required this.onSubmit,
    required this.onContinueAsGuest,
    super.key,
  });

  final AuthViewModel viewModel;
  final AuthControllers controllers;
  final ValueChanged<AuthFormData> onSubmit;
  final VoidCallback onContinueAsGuest;

  @override
  State<AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends State<AuthForm> {
  /// One form key per mode, so switching forms clears old error messages
  /// without clearing what was typed.
  final Map<AuthMode, GlobalKey<FormState>> _formKeys = {
    for (final mode in AuthMode.values) mode: GlobalKey<FormState>(),
  };

  bool _hidePassword = true;
  bool _hideConfirm = true;

  AuthViewModel get _vm => widget.viewModel;
  AuthControllers get _c => widget.controllers;

  void _submit() {
    if (_vm.busy) return;
    FocusScope.of(context).unfocus();
    if (!(_formKeys[_vm.mode]!.currentState?.validate() ?? false)) return;
    widget.onSubmit(
      AuthFormData(
        mode: _vm.mode,
        email: _c.email.text.trim(),
        password: _vm.mode == AuthMode.recover ? '' : _c.password.text,
        nickname: _vm.mode == AuthMode.register ? _c.nickname.text.trim() : '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>()!;
    final radii = theme.extension<AppRadii>()!;
    final mode = _vm.mode;

    return Card(
      elevation: 0,
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radii.lg),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: EdgeInsets.all(spacing.lg),
        child: AutofillGroup(
          child: Form(
            key: _formKeys[mode],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  _title(mode),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: spacing.xs),
                Text(
                  _subtitle(mode),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                SizedBox(height: spacing.lg),
                if (_vm.errorMessage != null) ...<Widget>[
                  _MessageBanner.error(_vm.errorMessage!),
                  SizedBox(height: spacing.md),
                ],
                if (_vm.noticeMessage != null) ...<Widget>[
                  _MessageBanner.notice(_vm.noticeMessage!),
                  SizedBox(height: spacing.md),
                ],
                ..._fields(mode, spacing),
                if (mode == AuthMode.login)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      key: const Key('auth-forgot-password'),
                      onPressed: _vm.busy
                          ? null
                          : () => _vm.showMode(AuthMode.recover),
                      child: const Text('Forgot password?'),
                    ),
                  )
                else
                  SizedBox(height: spacing.md),
                FilledButton(
                  key: const Key('auth-submit'),
                  onPressed: _vm.busy ? null : _submit,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: _vm.busy
                      ? SizedBox.square(
                          dimension: spacing.md + spacing.xs,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : Text(_submitLabel(mode)),
                ),
                SizedBox(height: spacing.sm),
                _SwitchModeRow(viewModel: _vm),
                if (mode != AuthMode.recover) ...<Widget>[
                  SizedBox(height: spacing.sm),
                  const _OrDivider(),
                  SizedBox(height: spacing.sm),
                  OutlinedButton.icon(
                    key: const Key('auth-guest'),
                    onPressed: _vm.busy ? null : widget.onContinueAsGuest,
                    icon: const Icon(Icons.person_outline),
                    label: const Text('Continue as guest'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _fields(AuthMode mode, AppSpacing spacing) {
    final gap = SizedBox(height: spacing.md);
    final email = TextFormField(
      key: const Key('auth-email'),
      controller: _c.email,
      enabled: !_vm.busy,
      keyboardType: TextInputType.emailAddress,
      autofillHints: const <String>[AutofillHints.email],
      textInputAction: mode == AuthMode.recover
          ? TextInputAction.done
          : TextInputAction.next,
      onFieldSubmitted: mode == AuthMode.recover ? (_) => _submit() : null,
      decoration: const InputDecoration(
        labelText: 'Email',
        prefixIcon: Icon(Icons.email_outlined),
        border: OutlineInputBorder(),
      ),
      validator: ProfileValidators.email,
    );

    switch (mode) {
      case AuthMode.login:
        return <Widget>[
          email,
          gap,
          _passwordField(
            key: const Key('auth-password'),
            label: 'Password',
            controller: _c.password,
            hidden: _hidePassword,
            onToggle: () => setState(() => _hidePassword = !_hidePassword),
            autofill: AutofillHints.password,
            last: true,
            validator: ProfileValidators.requiredPassword,
          ),
        ];
      case AuthMode.register:
        return <Widget>[
          TextFormField(
            key: const Key('auth-nickname'),
            controller: _c.nickname,
            enabled: !_vm.busy,
            autofillHints: const <String>[AutofillHints.nickname],
            textInputAction: TextInputAction.next,
            maxLength: ProfileValidators.nicknameMaxLength,
            decoration: const InputDecoration(
              labelText: 'Nickname',
              helperText: 'Other players see this name.',
              prefixIcon: Icon(Icons.badge_outlined),
              border: OutlineInputBorder(),
            ),
            validator: ProfileValidators.nickname,
          ),
          gap,
          email,
          gap,
          _passwordField(
            key: const Key('auth-password'),
            label: 'Password',
            controller: _c.password,
            hidden: _hidePassword,
            onToggle: () => setState(() => _hidePassword = !_hidePassword),
            autofill: AutofillHints.newPassword,
            last: false,
            validator: ProfileValidators.newPassword,
          ),
          gap,
          _passwordField(
            key: const Key('auth-confirm-password'),
            label: 'Confirm password',
            controller: _c.confirmPassword,
            hidden: _hideConfirm,
            onToggle: () => setState(() => _hideConfirm = !_hideConfirm),
            autofill: AutofillHints.newPassword,
            last: true,
            validator: (value) =>
                ProfileValidators.confirmPassword(value, _c.password.text),
          ),
        ];
      case AuthMode.recover:
        return <Widget>[email];
    }
  }

  Widget _passwordField({
    required Key key,
    required String label,
    required TextEditingController controller,
    required bool hidden,
    required VoidCallback onToggle,
    required String autofill,
    required bool last,
    required FormFieldValidator<String> validator,
  }) {
    return TextFormField(
      key: key,
      controller: controller,
      enabled: !_vm.busy,
      obscureText: hidden,
      autofillHints: <String>[autofill],
      textInputAction: last ? TextInputAction.done : TextInputAction.next,
      onFieldSubmitted: last ? (_) => _submit() : null,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.lock_outline),
        border: const OutlineInputBorder(),
        suffixIcon: IconButton(
          tooltip: hidden ? 'Show password' : 'Hide password',
          icon: Icon(hidden ? Icons.visibility : Icons.visibility_off),
          onPressed: onToggle,
        ),
      ),
      validator: validator,
    );
  }

  static String _title(AuthMode mode) => switch (mode) {
    AuthMode.login => 'Welcome back',
    AuthMode.register => 'Create your account',
    AuthMode.recover => 'Reset your password',
  };

  static String _subtitle(AuthMode mode) => switch (mode) {
    AuthMode.login => 'Log in to keep your scores and challenge friends.',
    AuthMode.register => 'Pick a nickname and start climbing the leaderboard.',
    AuthMode.recover =>
      'Enter your account email and we will send you a reset link.',
  };

  static String _submitLabel(AuthMode mode) => switch (mode) {
    AuthMode.login => 'Log in',
    AuthMode.register => 'Create account',
    AuthMode.recover => 'Send reset link',
  };
}

class _SwitchModeRow extends StatelessWidget {
  const _SwitchModeRow({required this.viewModel});

  final AuthViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (prompt, action, target) = switch (viewModel.mode) {
      AuthMode.login => (
        'New to Quiz Arena?',
        'Create an account',
        AuthMode.register,
      ),
      AuthMode.register => (
        'Already have an account?',
        'Log in',
        AuthMode.login,
      ),
      AuthMode.recover => ('Remembered it?', 'Back to log in', AuthMode.login),
    };

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          prompt,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        TextButton(
          key: const Key('auth-switch-mode'),
          onPressed: viewModel.busy ? null : () => viewModel.showMode(target),
          child: Text(action),
        ),
      ],
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>()!;
    return Row(
      children: <Widget>[
        const Expanded(child: Divider()),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: spacing.md),
          child: Text(
            'or',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

/// An error or a confirmation above the fields, read out by screen readers.
class _MessageBanner extends StatelessWidget {
  const _MessageBanner.error(this.message) : isError = true;

  const _MessageBanner.notice(this.message) : isError = false;

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>()!;
    final radii = theme.extension<AppRadii>()!;
    final colors = theme.colorScheme;
    final background = isError
        ? colors.errorContainer
        : colors.secondaryContainer;
    final foreground = isError
        ? colors.onErrorContainer
        : colors.onSecondaryContainer;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(radii.md),
        ),
        child: Padding(
          padding: EdgeInsets.all(spacing.md),
          child: Row(
            children: <Widget>[
              Icon(
                isError ? Icons.error_outline : Icons.mark_email_read_outlined,
                color: foreground,
              ),
              SizedBox(width: spacing.sm),
              Expanded(
                child: Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
