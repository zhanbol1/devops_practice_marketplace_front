import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

/// Backend base URLs and app-wide constants.
///
/// Override at build/run time with:
///   flutter run --dart-define=API_BASE_URL=https://api.example.com
class AppConfig {
  AppConfig._();

  static const _apiBaseUrlOverride = String.fromEnvironment('API_BASE_URL');
  static const _cloudFunctionsBaseUrlOverride = String.fromEnvironment(
    'CLOUD_FUNCTIONS_BASE_URL',
  );

  /// FastAPI backend base URL (no trailing slash, no /api/v1 suffix).
  static String get apiBaseUrl {
    if (_apiBaseUrlOverride.isNotEmpty) return _apiBaseUrlOverride;
    // 10.0.2.2 is the Android emulator's alias for the host machine's localhost.
    if (!kIsWeb && Platform.isAndroid) return 'http://10.0.2.2:8000';
    return 'http://localhost:8000';
  }

  static String get apiV1BaseUrl => '$apiBaseUrl/api/v1';

  /// Region used by the deployed Cloud Functions (send_email_otp, verify_email_otp).
  static const cloudFunctionsRegion = 'us-central1';

  static String get cloudFunctionsBaseUrl =>
      _cloudFunctionsBaseUrlOverride.isNotEmpty
      ? _cloudFunctionsBaseUrlOverride
      : '';

  /// Whether to point the Firebase Functions client at the local emulator.
  static const useFunctionsEmulator = bool.fromEnvironment(
    'USE_FUNCTIONS_EMULATOR',
  );

  static const functionsEmulatorHost = String.fromEnvironment(
    'FUNCTIONS_EMULATOR_HOST',
    defaultValue: '10.0.2.2',
  );
  static const functionsEmulatorPort = int.fromEnvironment(
    'FUNCTIONS_EMULATOR_PORT',
    defaultValue: 5001,
  );
}
