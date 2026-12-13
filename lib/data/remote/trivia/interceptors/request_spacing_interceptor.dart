import 'package:dio/dio.dart';

class RequestSpacingInterceptor extends Interceptor {
  RequestSpacingInterceptor({
    this.minimumInterval = const Duration(seconds: 5),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       assert(!minimumInterval.isNegative);

  final Duration minimumInterval;
  final DateTime Function() _now;
  DateTime? _nextRequestAt;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.uri.host.toLowerCase() != 'opentdb.com') {
      handler.next(options);
      return;
    }

    final now = _now();
    final nextRequestAt = _nextRequestAt;
    final requestAt = nextRequestAt != null && nextRequestAt.isAfter(now)
        ? nextRequestAt
        : now;
    _nextRequestAt = requestAt.add(minimumInterval);

    final delay = requestAt.difference(now);
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    handler.next(options);
  }
}
