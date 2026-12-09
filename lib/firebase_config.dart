import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

// Public client configuration for the university's CS310 Watchlist project.
// Service account keys and test account credentials do not belong here.
FirebaseOptions? get configuredFirebaseOptions {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  return const FirebaseOptions(
    apiKey: 'AIzaSyA_OvOUpiH8hf5ulY_XE6uI9RpaO88TysU',
    appId: '1:734468388687:android:cde93512aa5df5ec3fb73a',
    messagingSenderId: '734468388687',
    projectId: 'cs310-watchlist-group-15',
  );
}
