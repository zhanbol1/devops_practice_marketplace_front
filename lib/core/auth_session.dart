import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keeps the backend access token in platform secure storage.
class AuthSession extends ChangeNotifier {
  AuthSession(this._storage);

  final FlutterSecureStorage _storage;
  static const _tokenKey = 'marketplace_access_token';
  String? _accessToken;
  bool _isRestored = false;

  String? get accessToken => _accessToken;
  bool get isSignedIn => _accessToken != null;
  bool get isRestored => _isRestored;

  Future<void> restore() async {
    try {
      final token = await _storage.read(key: _tokenKey);
      _accessToken = token == null || token.isEmpty ? null : token;
    } catch (_) {
      _accessToken = null;
    }
    _isRestored = true;
    notifyListeners();
  }

  Future<void> signIn(String token) async {
    if (token.isEmpty) throw const FormatException('Missing access token.');
    await _storage.write(key: _tokenKey, value: token);
    _accessToken = token;
    _isRestored = true;
    notifyListeners();
  }

  Future<void> signOut() async {
    _accessToken = null;
    notifyListeners();
    await _storage.delete(key: _tokenKey);
  }
}

final authSessionProvider = ChangeNotifierProvider<AuthSession>((ref) {
  return AuthSession(const FlutterSecureStorage());
});
