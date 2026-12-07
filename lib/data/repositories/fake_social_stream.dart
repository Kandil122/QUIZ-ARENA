import 'dart:async';

/// Helper for Member D's in-memory fakes.
///
/// Returns a stream that emits `read()` as soon as it is listened to, then
/// again every time [changes] fires. This mirrors a Firestore snapshot
/// listener, which also sends the current data first. Every listener gets
/// its own subscription, which is cancelled when the listener cancels.
Stream<T> watchValue<T>(Stream<void> changes, T Function() read) {
  return Stream<T>.multi((controller) {
    controller.add(read());
    final subscription = changes.listen((_) => controller.add(read()));
    controller.onCancel = subscription.cancel;
  });
}
