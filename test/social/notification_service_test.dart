import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/notifications/fake_notification_gateway.dart';
import 'package:quiz_arena/services/notifications/notification_gateway.dart';
import 'package:quiz_arena/services/notifications/notification_service.dart';

void main() {
  Future<void> showOne(NotificationService service) => service.show(
    id: 1,
    title: 'Title',
    body: 'Body',
    channel: NotificationChannel.challenges,
  );

  test('granted permission: notifications are shown', () async {
    final gateway = FakeNotificationGateway(permissionGranted: false);
    final service = NotificationService(gateway);
    addTearDown(service.dispose);

    await service.initialize();
    expect(service.permission, NotificationPermission.unknown);
    expect(await service.requestPermission(), isTrue);
    await showOne(service);

    expect(service.permission, NotificationPermission.granted);
    expect(gateway.shown, hasLength(1));
  });

  test('denied permission: nothing is posted and nothing throws', () async {
    final gateway = FakeNotificationGateway(
      permissionGranted: false,
      grantsWhenAsked: false,
    );
    final service = NotificationService(gateway);
    addTearDown(service.dispose);

    expect(await service.requestPermission(), isFalse);
    await showOne(service);
    await service.scheduleDaily(
      id: 2,
      title: 'Reminder',
      body: 'Play',
      hour: 9,
      minute: 0,
      channel: NotificationChannel.reminders,
    );

    expect(service.permission, NotificationPermission.denied);
    expect(service.canNotify, isFalse);
    expect(gateway.shown, isEmpty);
    expect(gateway.scheduled, isEmpty);
  });

  test('a denied permission is asked only once per run', () async {
    final gateway = FakeNotificationGateway(
      permissionGranted: false,
      grantsWhenAsked: false,
    );
    final service = NotificationService(gateway);
    addTearDown(service.dispose);

    await service.requestPermission();
    await service.requestPermission();

    expect(gateway.permissionRequests, 1);
  });

  test('an already granted permission is not asked again', () async {
    final gateway = FakeNotificationGateway();
    final service = NotificationService(gateway);
    addTearDown(service.dispose);

    await service.initialize();
    expect(await service.requestPermission(), isTrue);

    expect(gateway.permissionRequests, 0);
  });

  test('a plugin that fails to start leaves the app working', () async {
    final service = NotificationService(_BrokenGateway());
    addTearDown(service.dispose);

    await service.initialize();
    await showOne(service);

    expect(service.permission, NotificationPermission.denied);
    expect(await service.requestPermission(), isFalse);
  });

  test('the launch payload is handed out once', () async {
    final service = NotificationService(
      FakeNotificationGateway(launchPayload: 'daily_reminder'),
    );
    addTearDown(service.dispose);

    await service.initialize();

    expect(service.takeLaunchPayload(), 'daily_reminder');
    expect(service.takeLaunchPayload(), isNull);
  });

  test('taps while running are passed on', () async {
    final gateway = FakeNotificationGateway();
    final service = NotificationService(gateway);
    addTearDown(service.dispose);
    await service.initialize();

    final tapped = service.taps.first;
    gateway.tap('streak_warning');

    expect(await tapped, 'streak_warning');
  });
}

class _BrokenGateway extends FakeNotificationGateway {
  @override
  Future<void> initialize({
    required void Function(String? payload) onTap,
  }) async => throw UnsupportedError('no plugin');
}
