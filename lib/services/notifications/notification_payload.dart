/// The four kinds of notification. [key] is what the payload starts with.
enum NotificationType {
  challengeReceived('challenge_received'),
  resultReady('result_ready'),
  dailyReminder('daily_reminder'),
  streakWarning('streak_warning');

  const NotificationType(this.key);

  final String key;

  bool get needsChallenge =>
      this == NotificationType.challengeReceived ||
      this == NotificationType.resultReady;
}

/// What a notification carries, so a tap can open the right screen.
/// Owner: Member D.
///
/// Encoded as `type` or `type:challengeId`, for example
/// `challenge_received:5d0c…`.
class NotificationPayload {
  const NotificationPayload._(this.type, [this.challengeId]);

  const NotificationPayload.challengeReceived(String challengeId)
    : this._(NotificationType.challengeReceived, challengeId);

  const NotificationPayload.resultReady(String challengeId)
    : this._(NotificationType.resultReady, challengeId);

  const NotificationPayload.dailyReminder()
    : this._(NotificationType.dailyReminder);

  const NotificationPayload.streakWarning()
    : this._(NotificationType.streakWarning);

  final NotificationType type;

  /// Set for the two challenge notifications.
  final String? challengeId;

  String encode() =>
      challengeId == null ? type.key : '${type.key}:$challengeId';

  /// The payload in [raw], or null when it is missing or not one of ours.
  static NotificationPayload? decode(String? raw) {
    if (raw == null) return null;
    final text = raw.trim();
    final colon = text.indexOf(':');
    final key = colon == -1 ? text : text.substring(0, colon);
    final id = colon == -1 ? null : text.substring(colon + 1).trim();

    for (final type in NotificationType.values) {
      if (type.key != key) continue;
      if (type.needsChallenge) {
        return id == null || id.isEmpty
            ? null
            : NotificationPayload._(type, id);
      }
      return NotificationPayload._(type);
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is NotificationPayload &&
      other.type == type &&
      other.challengeId == challengeId;

  @override
  int get hashCode => Object.hash(type, challengeId);

  @override
  String toString() => 'NotificationPayload(${encode()})';
}

/// Notification ids. A new notification with the same id replaces the
/// old one, so each challenge has one per kind.
abstract final class NotificationIds {
  static const int dailyReminder = 1;
  static const int streakWarning = 2;

  /// Stable across app runs (Dart's `String.hashCode` is not).
  static int forChallenge(NotificationType type, String challengeId) {
    var hash = 0x811c9dc5; // FNV-1a
    for (final unit in '${type.key}:$challengeId'.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0x7fffffff;
    }
    // 1 and 2 are the reminders.
    return hash < 16 ? hash + 16 : hash;
  }
}
