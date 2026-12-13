import 'package:connectivity_plus/connectivity_plus.dart';

class ConnectivityService {
  ConnectivityService({Connectivity? connectivity})
    : this._(connectivity ?? Connectivity(), null, null, null);

  ConnectivityService.fakeOnline() : this._(null, true, null, null);

  factory ConnectivityService.withStreams({
    required Future<bool> Function() initialStatus,
    required Stream<bool> Function() statusChanges,
  }) => ConnectivityService._(null, null, initialStatus, statusChanges);

  ConnectivityService._(
    this._connectivity,
    this._forcedOnline,
    this._initialStatus,
    this._statusChanges,
  );

  final Connectivity? _connectivity;
  final bool? _forcedOnline;
  final Future<bool> Function()? _initialStatus;
  final Stream<bool> Function()? _statusChanges;

  /// Emits whether any network transport is available, including the initial
  /// state. Sync services can subscribe to this stream directly.
  late final Stream<bool> onConnectivityChanged = Stream<bool>.multi((
    controller,
  ) {
    final subscription = _watchConnectivity().listen(
      controller.add,
      onError: (Object error, StackTrace stackTrace) {
        controller.addError(error, stackTrace);
      },
      onDone: controller.close,
    );
    controller.onCancel = subscription.cancel;
  }, isBroadcast: true);

  Stream<bool> _watchConnectivity() async* {
    final forcedOnline = _forcedOnline;
    if (forcedOnline != null) {
      yield forcedOnline;
      return;
    }

    final initialStatus = _initialStatus;
    yield initialStatus != null
        ? await initialStatus()
        : _isOnline(await _connectivity!.checkConnectivity());

    final statusChanges = _statusChanges;
    yield* (statusChanges?.call() ??
            _connectivity!.onConnectivityChanged.map(_isOnline))
        .distinct();
  }

  static bool _isOnline(List<ConnectivityResult> results) =>
      results.any((result) => result != ConnectivityResult.none);
}
