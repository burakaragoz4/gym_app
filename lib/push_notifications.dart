// The server sends with FCM HTTP v1 `message.token`, the documented target;
// the newer installation-ID flow (`register()`/`onRegistered`) needs a
// different server-side target, so the classic token API is kept on purpose.
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'api.dart';

/// Connects this phone to the signed-in account's notifications (new,
/// cancelled and upcoming lessons). Every failure is swallowed: the app works
/// the same without notifications.
class PushRegistration {
  PushRegistration(this._api);

  /// What the last tapped notification was about (`lesson_request`,
  /// `lessons`), until a screen handles it and sets it back to null.
  static final tapped = ValueNotifier<String?>(null);
  static bool _listening = false;

  /// Starts watching for taps on notifications, including the one that
  /// launched the app. Safe to call more than once.
  static void watchTaps() {
    if (_listening) return;
    _listening = true;
    try {
      FirebaseMessaging.onMessageOpenedApp.listen(_onTap);
      FirebaseMessaging.instance.getInitialMessage().then((message) {
        if (message != null) _onTap(message);
      });
    } on Object catch (error) {
      debugPrint('Notification taps unavailable: $error');
    }
  }

  static void _onTap(RemoteMessage message) {
    final kind = message.data['kind'];
    // A new value each time, so the same kind twice still notifies.
    tapped.value = null;
    if (kind is String) tapped.value = kind;
  }

  final HttpGymApi _api;
  StreamSubscription<String>? _refresh;
  String? _token;

  static String get _platform => Platform.isIOS ? 'ios' : 'android';

  /// Asks for permission once (iOS shows its own prompt) and registers.
  Future<void> start() async {
    watchTaps();
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      // Show banners while the app is open too.
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
      if (Platform.isIOS) {
        // The FCM token needs the APNs token, which arrives a moment later.
        for (var i = 0; i < 10 && await messaging.getAPNSToken() == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
      final token = await messaging.getToken();
      if (token != null) await _register(token);
      _refresh ??= messaging.onTokenRefresh.listen(_register);
    } on Object catch (error) {
      debugPrint('Push registration failed: $error');
    }
  }

  Future<void> _register(String token) async {
    try {
      await _api.registerDevice(token, _platform);
      _token = token;
    } on Object catch (error) {
      debugPrint('Push registration failed: $error');
    }
  }

  /// Whether the phone lets the app show notifications; null when unknown
  /// (e.g. in tests or before the first prompt).
  static Future<bool?> systemAllowed() async {
    try {
      final settings = await FirebaseMessaging.instance
          .getNotificationSettings();
      return switch (settings.authorizationStatus) {
        AuthorizationStatus.denied => false,
        AuthorizationStatus.notDetermined => null,
        _ => true,
      };
    } on Object {
      return null;
    }
  }

  /// Before sign-out, so a shared phone stops getting this account's
  /// messages.
  Future<void> stop() async {
    await _refresh?.cancel();
    _refresh = null;
    final token = _token;
    if (token == null) return;
    try {
      await _api.unregisterDevice(token).timeout(const Duration(seconds: 5));
    } on Object catch (error) {
      debugPrint('Push unregistration failed: $error');
    }
  }
}
