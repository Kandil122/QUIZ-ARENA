import 'package:flutter/material.dart';

import '../theme/theme_extensions.dart';
import 'connectivity_service.dart';

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({required this.connectivityService, super.key});

  final ConnectivityService connectivityService;

  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
    stream: connectivityService.onConnectivityChanged,
    builder: (context, snapshot) {
      final message = snapshot.hasError
          ? 'Connection status unavailable.'
          : snapshot.data == false
          ? 'You are offline. Scores will sync when you reconnect.'
          : null;

      return AnimatedSize(
        duration: const Duration(milliseconds: 200),
        alignment: Alignment.topCenter,
        child: message == null
            ? const SizedBox.shrink()
            : _StatusBanner(key: ValueKey<String>(message), message: message),
      );
    },
  );
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spacing = theme.extension<AppSpacing>();

    return Material(
      color: theme.colorScheme.errorContainer,
      child: Semantics(
        liveRegion: true,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: spacing?.md ?? 16,
            vertical: spacing?.sm ?? 8,
          ),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.cloud_off_outlined,
                color: theme.colorScheme.onErrorContainer,
              ),
              SizedBox(width: spacing?.sm ?? 8),
              Expanded(
                child: Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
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
