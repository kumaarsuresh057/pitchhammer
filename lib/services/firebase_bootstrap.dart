import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class FirebaseBootstrap {
  static bool _initialized = false;
  static bool _available = false;
  static String? _statusMessage;

  static bool get isAvailable => _available;
  static String get statusMessage => _statusMessage ??
      (_available
          ? 'Online Real-Time Sync Active (Firebase)'
          : 'Local Test Mode — add google-services.json for online multi-phone bidding');

  /// Attempts to initialize Firebase cleanly. Never throws when google-services.json
  /// is absent, allowing the app to run seamlessly in Local Test Mode.
  static Future<bool> initializeSafely() async {
    if (_initialized) return _available;
    _initialized = true;
    try {
      await Firebase.initializeApp();
      // Ensure an anonymous user session exists for online rooms.
      final auth = FirebaseAuth.instance;
      if (auth.currentUser == null) {
        await auth.signInAnonymously();
      }
      _available = true;
      _statusMessage = 'Online Real-Time Sync Active (Firebase)';
      return true;
    } catch (e) {
      _available = false;
      _statusMessage = 'Local Test Mode — add google-services.json to enable online bidding';
      if (kDebugMode) {
        debugPrint('PitchHammer: Firebase not configured, using Local Test Mode. ($e)');
      }
      return false;
    }
  }

  static String get currentUid {
    if (_available) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) return user.uid;
    }
    return 'local-host';
  }
}
