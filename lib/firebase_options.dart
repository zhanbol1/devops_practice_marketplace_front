// Generated manually from google-services.json / GoogleService-Info.plist.
// Regenerate with `flutterfire configure` if the Firebase project changes.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError('Web is not configured for this project.');
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCSapdXha1xjqzSmeWMCNnmzth3zGKXPRg',
    appId: '1:523905812635:android:4308ebe930142252a41e3e',
    messagingSenderId: '523905812635',
    projectId: 'marketplace-auth-a9e6b',
    storageBucket: 'marketplace-auth-a9e6b.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyBH84XA2rOwpZKdZNwVfByq_JgTyRJWnmE',
    appId: '1:523905812635:ios:6c3ba7360137c481a41e3e',
    messagingSenderId: '523905812635',
    projectId: 'marketplace-auth-a9e6b',
    storageBucket: 'marketplace-auth-a9e6b.firebasestorage.app',
    iosBundleId: 'com.android.marketplace',
  );
}
