import 'dart:async';

import 'package:flutter/foundation.dart';

import 'notification_gateway.dart';

/// Whether the app may post notifications.
enum NotificationPermission { unknown, granted, denied }

/// Local notifications for Quiz Arena. Owner: Member D.
///
/// Spark has no Cloud Functions, so nothing is pushed from a server: every
/// notification is posted on the phone, from Firestore listeners or from a
/// schedule. When the player denies the permission the app keeps working
/// and simply posts nothing.
class NotificationService extends ChangeNotifier {
  NotificationService(this._gateway);

  final NotificationGateway _gateway;

  NotificationPermission _permission = NotificationPermission.unknown;
  bool _initialized = false;
  bool _asked = false;
  final StreamController<String?> _taps = StreamController.broadcast();
  String? _launchPayload;

  NotificationPermission get permission => _permission;
  bool get isInitialized => _initialized;

  /// True when notifications can be shown.
  bool get canNotify => _permission == NotificationPermission.granted;

  /// Payloads of notifications tapped while the app is running.
  Stream<String?> get taps => _taps.stream;

  /// Sets the plugin up and reads the current permission. Safe to call
  /// more than once.
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      await _gateway.initialize(onTap: _taps.add);
      _launchPayload = await _gateway.launchPayload();
      _setPermission(
        await _gateway.areEnabled()
            ? NotificationPermission.granted
            : NotificationPermission.unknown,
      );
      _initialized = true;
    } catch (error) {
      // No notifications on this device; the rest of the app still works.
      debugPrint('Notifications: setup failed: $error');
      _setPermission(NotificationPermission.denied);
    }
    notifyListeners();
  }

  /// The payload of the notification that started the app from cold. It is
  /// handed out once.
  String? takeLaunchPayload() {
    final payload = _launchPayload;
    _launchPayload = null;
    return payload;
  }

  String? _pendingRoute;

  /// A tapped notification's route that waits until the player is past
  /// splash and sign-in. Splash and sign-in take it with
  /// [takePendingRoute].
  set pendingRoute(String? route) => _pendingRoute = route;

  /// The waiting route, handed out once.
  String? takePendingRoute() {
    final route = _pendingRoute;
    _pendingRoute = null;
    return route;
  }

  /// Asks for the permission once per app run (Android 13+). A denied
  /// permission is remembered and not asked again in this run.
  Future<bool> requestPermission() async {
    if (!_initialized) await initialize();
    if (canNotify) return true;
    if (_asked || !_initialized) return false;
    _asked = true;
    try {
      final granted = await _gateway.requestPermission();
      _setPermission(
        granted
            ? NotificationPermission.granted
            : NotificationPermission.denied,
      );
    } catch (error) {
      debugPrint('Notifications: permission request failed: $error');
      _setPermission(NotificationPermission.denied);
    }
    return canNotify;
  }

  Future<void> show({
    required int id,
    required String title,
    required String body,
    required NotificationChannel channel,
    String? payload,
  }) => _ifAllowed(
    () => _gateway.show(
      id: id,
      title: title,
      body: body,
      channel: channel,
      payload: payload,
    ),
  );

  Future<void> scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
    required NotificationChannel channel,
    String? payload,
  }) => _ifAllowed(
    () => _gateway.scheduleDaily(
      id: id,
      title: title,
      body: body,
      hour: hour,
      minute: minute,
      channel: channel,
      payload: payload,
    ),
  );

  Future<void> scheduleOnce({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    required NotificationChannel channel,
    String? payload,
  }) => _ifAllowed(
    () => _gateway.scheduleOnce(
      id: id,
      title: title,
      body: body,
      at: at,
      channel: channel,
      payload: payload,
    ),
  );

  Future<void> cancel(int id) async {
    if (!_initialized) return;
    try {
      await _gateway.cancel(id);
    } catch (error) {
      debugPrint('Notifications: cancel failed: $error');
    }
  }

  /// Runs [action] only when notifications are allowed. A failure is
  /// logged, never thrown: a missing notification must not break a game.
  Future<void> _ifAllowed(Future<void> Function() action) async {
    if (!_initialized || !canNotify) return;
    try {
      await action();
    } catch (error) {
      debugPrint('Notifications: could not post: $error');
    }
  }

  void _setPermission(NotificationPermission value) {
    if (_permission == value) return;
    _permission = value;
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_taps.close());
    super.dispose();
  }
}
