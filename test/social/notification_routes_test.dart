import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/app/router/route_names.dart';
import 'package:quiz_arena/services/notifications/notification_payload.dart';
import 'package:quiz_arena/services/notifications/notification_routes.dart';

void main() {
  group('routeForNotification', () {
    test('challenge received opens that challenge', () {
      final payload = const NotificationPayload.challengeReceived('abc-123')
          .encode();

      expect(payload, 'challenge_received:abc-123');
      expect(routeForNotification(payload), '/challenges/abc-123');
    });

    test('result ready opens that challenge', () {
      final payload = const NotificationPayload.resultReady('abc-123').encode();

      expect(payload, 'result_ready:abc-123');
      expect(routeForNotification(payload), '/challenges/abc-123');
    });

    test('daily reminder opens the daily challenge', () {
      final payload = const NotificationPayload.dailyReminder().encode();

      expect(payload, 'daily_reminder');
      expect(routeForNotification(payload), RouteNames.dailyChallenge);
    });

    test('streak warning opens game setup', () {
      final payload = const NotificationPayload.streakWarning().encode();

      expect(payload, 'streak_warning');
      expect(routeForNotification(payload), RouteNames.gameSetup);
    });

    test('a challenge id is encoded for the path', () {
      expect(
        routeForNotification('result_ready:a/b c'),
        RouteNames.challengeDetailPath('a/b c'),
      );
    });

    test('a missing, unknown or broken payload opens nothing', () {
      for (final payload in <String?>[
        null,
        '',
        'nonsense',
        'challenge_received',
        'challenge_received:',
        'result_ready:  ',
      ]) {
        expect(routeForNotification(payload), isNull, reason: '$payload');
      }
    });
  });

  group('NotificationPayload', () {
    test('every payload survives encode and decode', () {
      const payloads = <NotificationPayload>[
        NotificationPayload.challengeReceived('c1'),
        NotificationPayload.resultReady('c2'),
        NotificationPayload.dailyReminder(),
        NotificationPayload.streakWarning(),
      ];
      for (final payload in payloads) {
        expect(NotificationPayload.decode(payload.encode()), payload);
      }
    });

    test('challenge notification ids are stable and avoid the reminders', () {
      final a = NotificationIds.forChallenge(
        NotificationType.challengeReceived,
        'c1',
      );
      expect(
        NotificationIds.forChallenge(NotificationType.challengeReceived, 'c1'),
        a,
      );
      expect(
        NotificationIds.forChallenge(NotificationType.resultReady, 'c1'),
        isNot(a),
      );
      expect(a, greaterThan(NotificationIds.streakWarning));
    });
  });
}
