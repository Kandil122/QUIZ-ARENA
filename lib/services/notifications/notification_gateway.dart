/// The Android notification channels the app posts to.
enum NotificationChannel {
  /// Challenge received and result ready.
  challenges,

  /// Daily reminder and streak warning.
  reminders,
}

/// Thin wrapper around the local notifications plugin. Owner: Member D.
///
/// [NotificationService] talks only to this, so tests use
/// `FakeNotificationGateway` instead of the platform plugin.
abstract interface class NotificationGateway {
  /// Sets the plugin up. [onTap] gets the payload of a notification the
  /// player taps while the app is running or in the background.
  Future<void> initialize({required void Function(String? payload) onTap});

  /// The payload of the notification that started the app from cold, or
  /// null when it was opened another way.
  Future<String?> launchPayload();

  /// True when the system lets the app post notifications.
  Future<bool> areEnabled();

  /// Asks for the notification permission (Android 13+). Returns true
  /// when it is granted. Older Android versions grant it at install.
  Future<bool> requestPermission();

  Future<void> show({
    required int id,
    required String title,
    required String body,
    required NotificationChannel channel,
    String? payload,
  });

  /// Shows a notification every day at [hour]:[minute] local time.
  Future<void> scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
    required NotificationChannel channel,
    String? payload,
  });

  /// Shows a notification once at [at] (local time).
  Future<void> scheduleOnce({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    required NotificationChannel channel,
    String? payload,
  });

  Future<void> cancel(int id);
}
