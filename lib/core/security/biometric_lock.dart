import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Asks the phone to check the user's fingerprint or face. An interface so
/// tests don't need a phone.
abstract class BiometricAuthenticator {
  /// Whether this phone has fingerprint/face set up.
  Future<bool> isAvailable();

  /// Shows the phone's prompt. False when it fails or is cancelled. The
  /// phone's PIN/pattern is accepted as a fallback after failed attempts.
  Future<bool> authenticate(String reason);
}

class LocalAuthBiometrics implements BiometricAuthenticator {
  final LocalAuthentication _auth = LocalAuthentication();

  @override
  Future<bool> isAvailable() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      return (await _auth.getAvailableBiometrics()).isNotEmpty;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(localizedReason: reason);
    } on PlatformException {
      // Locked out, nothing enrolled, no activity: treated as "not unlocked".
      return false;
    }
  }
}

final biometricAuthenticatorProvider =
    Provider<BiometricAuthenticator>((ref) => LocalAuthBiometrics());

/// Whether this device asks for a fingerprint/face to open the app, and
/// whether we've already offered it.
class BiometricSettings {
  static const _enabledKey = 'biometric_unlock';
  static const _askedKey = 'biometric_offered';

  static Future<bool> isEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(_enabledKey) ?? false;

  static Future<void> setEnabled(bool value) async =>
      (await SharedPreferences.getInstance()).setBool(_enabledKey, value);

  static Future<bool> wasOffered() async =>
      (await SharedPreferences.getInstance()).getBool(_askedKey) ?? false;

  static Future<void> markOffered() async =>
      (await SharedPreferences.getInstance()).setBool(_askedKey, true);

  /// Signing out forgets the choice: the next person to sign in on this
  /// phone decides for themselves.
  static Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_enabledKey);
    await prefs.remove(_askedKey);
  }
}

/// Whether the unlock setting is on; the settings switch watches it.
class BiometricEnabledController extends AsyncNotifier<bool> {
  @override
  Future<bool> build() => BiometricSettings.isEnabled();

  /// Turning it on proves the user can pass the check first, so they can't
  /// lock themselves out. Returns whether it is now on.
  Future<bool> turnOn(String reason) async {
    final auth = ref.read(biometricAuthenticatorProvider);
    if (!await auth.isAvailable() || !await auth.authenticate(reason)) {
      return state.value ?? false;
    }
    await BiometricSettings.setEnabled(true);
    state = const AsyncData(true);
    return true;
  }

  Future<void> turnOff() async {
    await BiometricSettings.setEnabled(false);
    state = const AsyncData(false);
  }
}

final biometricEnabledProvider =
    AsyncNotifierProvider<BiometricEnabledController, bool>(
        BiometricEnabledController.new);

/// True while the app is covered by the lock screen (after it was in the
/// background for a while).
final appLockedProvider =
    NotifierProvider<AppLockController, bool>(AppLockController.new);

class AppLockController extends Notifier<bool> {
  @override
  bool build() => false;

  void lock() => state = true;
  void unlock() => state = false;
}

/// How long the app may be away before it asks again.
const biometricGracePeriod = Duration(minutes: 1);
