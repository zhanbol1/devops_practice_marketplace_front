import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_repository.dart';

/// Background message handler must be a top-level function (isolate entry point).
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // No-op: FCM displays the system notification automatically for
  // notification-type payloads. Add data-only handling here if needed.
}

class PushService {
  PushService(this._ref);

  final Ref _ref;

  /// Requests notification permission, registers the FCM token with the
  /// backend, and keeps it in sync across refreshes.
  Future<void> initialize() async {
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);

    final token = await messaging.getToken();
    if (token != null) {
      await _registerToken(token);
    }
    messaging.onTokenRefresh.listen(_registerToken);
  }

  Future<void> _registerToken(String token) async {
    try {
      await _ref.read(profileRepositoryProvider).registerFcmToken(token);
    } catch (_) {
      // Best-effort: a failed registration just means missed push
      // notifications until the next successful sync.
    }
  }
}

final pushServiceProvider = Provider<PushService>((ref) => PushService(ref));
