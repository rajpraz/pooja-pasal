import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Sends crashes from release builds to Firebase Crashlytics, so problems
/// real users hit show up in the Firebase console instead of going unseen.
///
/// Off in debug builds (those errors are in the console already) and when
/// Firebase didn't start. Reports carry the signed-in user's id only, never
/// their name, email or phone.
class CrashReporting {
  static bool _active = false;

  /// Call once, after Firebase has started ([firebaseReady]).
  static Future<void> install({required bool firebaseReady}) async {
    if (!firebaseReady) return;
    try {
      final crashlytics = FirebaseCrashlytics.instance;
      await crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);
      if (kDebugMode) return;
      _active = true;

      // Errors while building, laying out or painting widgets.
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        crashlytics.recordFlutterFatalError(details);
        previous?.call(details);
      };
      // Everything else that nothing caught (async errors, platform calls).
      PlatformDispatcher.instance.onError = (error, stack) {
        unawaited(crashlytics.recordError(error, stack, fatal: true));
        return true;
      };
    } catch (e) {
      debugPrint('Crash reporting unavailable: $e');
    }
  }

  /// Ties the next reports to an account (id only), or clears it on sign-out.
  static Future<void> setUser(String? uid) async {
    if (!_active) return;
    try {
      await FirebaseCrashlytics.instance.setUserIdentifier(uid ?? '');
    } catch (_) {}
  }

  /// A handled error worth knowing about (for example a failed payment
  /// confirmation). Never pass personal details in [reason].
  static Future<void> record(Object error, StackTrace? stack,
      {String? reason}) async {
    if (!_active) return;
    try {
      await FirebaseCrashlytics.instance
          .recordError(error, stack, reason: reason);
    } catch (_) {}
  }
}
