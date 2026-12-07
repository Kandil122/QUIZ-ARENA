import 'dart:async';

/// Helper for Member D's in-memory fakes.
///
/// Returns a stream that emits `read()` as soon as it is listened to, then
/// again every time [changes] fires. This mirrors a Firestore snapshot
/// listener, which also sends the current data first.
Stream<T> watchValue<T>(Stream<void> changes, T Function() read) {
  StreamSubscription<void>? subscription;
  late final StreamController<T> controller;
  controller = StreamController<T>(
    onListen: () {
      controller.add(read());
      subscription = changes.listen((_) => controller.add(read()));
    },
    onCancel: () async {
      await subscription?.cancel();
      await controller.close();
    },
  );
  return controller.stream;
}
