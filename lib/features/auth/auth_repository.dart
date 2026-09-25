import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';

/// Thrown for Cloud Function `HttpsError`s, carrying the SDK's error code
/// (e.g. RESOURCE_EXHAUSTED for rate limiting) so screens can react to it.
class AuthException implements Exception {
  final String code;
  final String message;

  const AuthException(this.code, this.message);

  @override
  String toString() => message;
}

class AuthRepository {
  AuthRepository(this._auth, this._functions);

  final FirebaseAuth _auth;
  final FirebaseFunctions _functions;

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<void> sendEmailOtp(String email) async {
    try {
      final callable = _functions.httpsCallable('send_email_otp');
      await callable.call({'email': email});
    } on FirebaseFunctionsException catch (e) {
      throw AuthException(e.code, e.message ?? 'Failed to send code.');
    }
  }

  Future<void> verifyEmailOtpAndSignIn(String email, String otp) async {
    try {
      final callable = _functions.httpsCallable('verify_email_otp');
      final result = await callable.call({'email': email, 'otp': otp});
      final customToken = result.data['customToken'] as String;
      final credential = await _auth.signInWithCustomToken(customToken);
      // Force a refresh: the ID token minted at sign-in time can be cached
      // from before the backend's get-or-create user write is visible,
      // omitting the `email` claim the backend requires on every request.
      await credential.user?.getIdToken(true);
    } on FirebaseFunctionsException catch (e) {
      throw AuthException(e.code, e.message ?? 'Invalid or expired code.');
    }
  }

  Future<void> signOut() => _auth.signOut();
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final functions = FirebaseFunctions.instanceFor(
    region: AppConfig.cloudFunctionsRegion,
  );
  if (AppConfig.useFunctionsEmulator) {
    functions.useFunctionsEmulator(
      AppConfig.functionsEmulatorHost,
      AppConfig.functionsEmulatorPort,
    );
  }
  return AuthRepository(FirebaseAuth.instance, functions);
});

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});
