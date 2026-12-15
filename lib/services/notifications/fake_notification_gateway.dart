import 'notification_gateway.dart';

/// One notification the fake has shown or scheduled.
class FakeNotification {
  const FakeNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.channel,
    this.payload,
    this.at,
    this.dailyAt,
  });

  final int id;
  final String title;
  final String body;
  final NotificationChannel channel;
  final String? payload;

  /// Set for a one-off scheduled notification.
  final DateTime? at;

  /// Set for a daily one: (hour, minute).
  final (int, int)? dailyAt;

  @override
  String toString() => 'FakeNotification($id, $title, $payload)';
}

/// In-memory [NotificationGateway] for the fakes mode and tests.
/// Owner: Member D.
class FakeNotificationGateway implements NotificationGateway {
  FakeNotificationGateway({
    this.permissionGranted = true,
    this.grantsWhenAsked = true,
    this._launchPayload,
  });

  /// Whether notifications are allowed right now.
  bool permissionGranted;

  /// What the permission dialog answers.
  bool grantsWhenAsked;

  /// Payload of the notification that "started the app", read once.
  String? _launchPayload;

  void Function(String? payload)? _onTap;
  int permissionRequests = 0;

  /// Shown right away, oldest first.
  final List<FakeNotification> shown = [];

  /// Waiting to fire, by id.
  final Map<int, FakeNotification> scheduled = {};

  bool get isInitialized => _onTap != null;

  /// Simulates the player tapping a notification with [payload].
  void tap(String? payload) => _onTap?.call(payload);

  @override
  Future<void> initialize({
    required void Function(String? payload) onTap,
  }) async {
    _onTap = onTap;
  }

  @override
  Future<String?> launchPayload() async {
    final payload = _launchPayload;
    _launchPayload = null;
    return payload;
  }

  @override
  Future<bool> areEnabled() async => permissionGranted;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    permissionGranted = grantsWhenAsked;
    return permissionGranted;
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    required NotificationChannel channel,
    String? payload,
  }) async {
    shown.add(
      FakeNotification(
        id: id,
        title: title,
        body: body,
        channel: channel,
        payload: payload,
      ),
    );
  }

  @override
  Future<void> scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
    required NotificationChannel channel,
    String? payload,
  }) async {
    scheduled[id] = FakeNotification(
      id: id,
      title: title,
      body: body,
      channel: channel,
      payload: payload,
      dailyAt: (hour, minute),
    );
  }

  @override
  Future<void> scheduleOnce({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    required NotificationChannel channel,
    String? payload,
  }) async {
    scheduled[id] = FakeNotification(
      id: id,
      title: title,
      body: body,
      channel: channel,
      payload: payload,
      at: at,
    );
  }

  @override
  Future<void> cancel(int id) async {
    scheduled.remove(id);
  }
}
