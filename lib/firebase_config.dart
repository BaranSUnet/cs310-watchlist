import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

// Public client configuration for the university's CS310 Watchlist project.
// Service account keys and test account credentials do not belong here.
FirebaseOptions? get configuredFirebaseOptions {
  if (kIsWeb) return null;
  final isIOS = defaultTargetPlatform == TargetPlatform.iOS;
  if (!isIOS && defaultTargetPlatform != TargetPlatform.android) return null;
  return FirebaseOptions(
    apiKey: 'AIzaSyA_OvOUpiH8hf5ulY_XE6uI9RpaO88TysU',
    appId: isIOS
        ? '1:734468388687:ios:8b058883478a789e3fb73a'
        : '1:734468388687:android:cde93512aa5df5ec3fb73a',
    iosBundleId: isIOS ? 'edu.sabanci.cs310.cs310Watchlist' : null,
    messagingSenderId: '734468388687',
    projectId: 'cs310-watchlist-group-15',
  );
}
