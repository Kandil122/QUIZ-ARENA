import '../../app/router/route_names.dart';
import 'notification_payload.dart';

/// The screen a tapped notification opens (the payload → route mapper).
/// Owner: Member D.
///
/// - challenge received → that challenge's detail, with its Play button;
/// - result ready → that challenge's detail, with both results;
/// - daily reminder → the daily challenge;
/// - streak warning → game setup, to play a quick game.
///
/// Returns null for a missing or unknown payload: the app then just opens
/// as usual.
String? routeForNotification(String? rawPayload) {
  final payload = NotificationPayload.decode(rawPayload);
  if (payload == null) return null;
  return switch (payload.type) {
    NotificationType.challengeReceived || NotificationType.resultReady =>
      RouteNames.challengeDetailPath(payload.challengeId!),
    NotificationType.dailyReminder => RouteNames.dailyChallenge,
    NotificationType.streakWarning => RouteNames.gameSetupPath(),
  };
}
