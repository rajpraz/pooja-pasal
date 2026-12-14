import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Asks the phone to check the user's fingerprint or face. An interface so
/// tests don't need a phone.
abstract class BiometricAuthenticator {
  /// Whether this phone has any screen lock (fingerprint, face, PIN or
  /// pattern) the app can ask for.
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
      // True when the phone has a fingerprint/face OR a PIN/pattern/password.
      return await _auth.isDeviceSupported();
    } catch (_) {
      // local_auth 3 throws LocalAuthException, older versions
      // PlatformException; either way: "not available".
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      debugPrint('Biometric prompt requested: "$reason"');
      return await _auth.authenticate(localizedReason: reason);
    } catch (_) {
      // Cancelled, locked out, nothing set up, no activity: all "not
      // unlocked". (local_auth 3 throws LocalAuthException for these.)
      return false;
    }
  }
}

final biometricAuthenticatorProvider =
    Provider<BiometricAuthenticator>((ref) => LocalAuthBiometrics());

/// Whether this device asks for a fingerprint/face to open the app.
///
/// The on/off switch lives in the phone's secure storage (Keychain /
/// Keystore) next to the saved login, not in plain preferences: on a rooted
/// phone, editing a preferences file must not switch the lock off. If secure
/// storage can't be read the app stays locked (fail closed); the lock
/// screen's "use password" button is always the way out.
class BiometricSettings {
  static const _enabledKey = 'biometric_unlock';

  /// Marks this install. The iOS Keychain outlives an uninstall but
  /// preferences don't, so a missing marker means a fresh install: the
  /// switch and saved password a previous install left are dropped.
  static const _installedKey = 'biometric_store_installed';

  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device),
  );

  /// Runs before anything touches the switch or the saved login.
  static Future<void> _forgetPreviousInstall() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_installedKey) == true) return;
    // An earlier build kept the switch in preferences: those survived, so
    // this is an update, not a fresh install, and its login stays.
    if (!prefs.containsKey(_enabledKey)) {
      await _storage.delete(key: _enabledKey);
      await SavedLogin._wipe();
    }
    await prefs.setBool(_installedKey, true);
  }

  /// On only when the setting is set AND the login it unlocks is saved. A
  /// setting without a saved login (an older version, a storage failure)
  /// can't log anyone in, so it is cleared rather than left half-on.
  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      await _forgetPreviousInstall();
      // Older builds kept the switch in preferences: move it over once.
      final legacy = prefs.getBool(_enabledKey);
      if (legacy != null) {
        await prefs.remove(_enabledKey);
        if (legacy) await _storage.write(key: _enabledKey, value: 'true');
      }
      if (await _storage.read(key: _enabledKey) != 'true') return false;
      if (await SavedLogin._readOrThrow() != null) return true;
      await _storage.delete(key: _enabledKey);
      return false;
    } catch (_) {
      // Secure storage unreadable: keep the app locked.
      return true;
    }
  }

  static Future<void> setEnabled(bool value) async {
    await _forgetPreviousInstall();
    if (value) {
      await _storage.write(key: _enabledKey, value: 'true');
    } else {
      await _storage.delete(key: _enabledKey);
    }
  }

  /// Forgets the choice and the saved login (switching account, deleting
  /// the account). Plain signing out keeps both, so the login screen can
  /// offer fingerprint/face.
  static Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_enabledKey);
    try {
      await _storage.delete(key: _enabledKey);
    } catch (_) {}
    await SavedLogin.clear();
  }
}

/// Whether the unlock setting is on; the settings switch watches it.
class BiometricEnabledController extends AsyncNotifier<bool> {
  @override
  Future<bool> build() => BiometricSettings.isEnabled();

  /// Needs someone signed in. Proves the user can pass the phone's check
  /// first (so they can't lock themselves out), then gets this phone a
  /// device token from the server and saves it before the setting is set.
  /// Returns whether it is now on.
  Future<bool> turnOn(String reason, {required String email}) async {
    final auth = ref.read(biometricAuthenticatorProvider);
    if (!await auth.isAvailable() || !await auth.authenticate(reason)) {
      return state.value ?? false;
    }
    try {
      final token = await ref.read(authRepositoryProvider).issueDeviceLogin();
      if (!await SavedLogin.save(email, token)) return false;
    } catch (_) {
      return false;
    }
    await BiometricSettings.setEnabled(true);
    state = const AsyncData(true);
    return true;
  }

  /// Off also forgets the device token, and tells the server (if it can) so
  /// the token can't be used even if it was copied.
  Future<void> turnOff() async {
    final token = (await SavedLogin.read())?.deviceToken;
    await BiometricSettings.setEnabled(false);
    await SavedLogin.clear();
    state = const AsyncData(false);
    if (token != null) {
      try {
        await ref.read(authRepositoryProvider).revokeDeviceLogin(token);
      } catch (_) {
        // Signed out or offline: it stops working when the password changes.
      }
    }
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

/// Whether the start-up check has already run in this launch of the app. The
/// splash screen also appears when the router bounces someone through it right
/// after they sign in; that must not ask for the fingerprint a second time.
final startupCheckedProvider = NotifierProvider<StartupCheckedController, bool>(
    StartupCheckedController.new);

class StartupCheckedController extends Notifier<bool> {
  @override
  bool build() => false;

  void done() => state = true;
}

/// How long the app may be away before it asks again.
const biometricGracePeriod = Duration(minutes: 1);

/// What fingerprint/face login signs in with: the account's email (to show)
/// and this phone's device token from the server, kept in the phone's secure
/// storage (Keychain / Keystore) on this device only. Never the password:
/// the token can be revoked on its own, and changing the password revokes
/// it. Builds before device tokens kept the password; [legacyPassword]
/// carries one until the next fingerprint login swaps it for a token.
class SavedLogin {
  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device),
  );
  static const _emailKey = 'biometric_login_email';
  static const _tokenKey = 'biometric_login_device_token';
  static const _legacyPasswordKey = 'biometric_login_password';

  /// Whether it was stored (read back to be sure). Drops any old password.
  static Future<bool> save(String email, String deviceToken) async {
    try {
      await BiometricSettings._forgetPreviousInstall();
      await _storage.write(key: _emailKey, value: email);
      await _storage.write(key: _tokenKey, value: deviceToken);
      await _storage.delete(key: _legacyPasswordKey);
      return (await read())?.deviceToken == deviceToken;
    } catch (e) {
      debugPrint('SavedLogin: could not save: $e');
      return false;
    }
  }

  /// The saved login, or null when nothing usable is saved.
  static Future<({String email, String? deviceToken, String? legacyPassword})?>
      read() async {
    try {
      await BiometricSettings._forgetPreviousInstall();
      return await _readOrThrow();
    } catch (_) {
      return null;
    }
  }

  static Future<({String email, String? deviceToken, String? legacyPassword})?>
      _readOrThrow() async {
    final email = await _storage.read(key: _emailKey);
    final token = await _storage.read(key: _tokenKey);
    final password =
        token == null ? await _storage.read(key: _legacyPasswordKey) : null;
    if (email == null || (token == null && password == null)) return null;
    return (email: email, deviceToken: token, legacyPassword: password);
  }

  static Future<void> clear() async {
    try {
      await _wipe();
    } catch (_) {}
  }

  static Future<void> _wipe() async {
    await _storage.delete(key: _emailKey);
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _legacyPasswordKey);
  }

  /// After a password sign-in with fingerprint login on: the old token may
  /// have been revoked (password changed), so get a fresh one.
  static Future<void> refreshIfEnabled(
      String email, Future<String> Function() issueDeviceLogin) async {
    if (!await BiometricSettings.isEnabled()) return;
    try {
      await save(email, await issueDeviceLogin());
    } catch (_) {
      // Keeps the old one; a failed fingerprint login asks for the password.
    }
  }
}
