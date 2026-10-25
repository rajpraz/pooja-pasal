import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists the Sanctum API token between app launches in the platform's
/// secure storage (Keychain on iOS, Keystore-backed on Android), cached in
/// memory after the first read so requests don't hit platform storage.
class TokenStore {
  static const _key = 'api_token';
  static const _installedKey = 'token_store_installed';

  // Kept on this device only: not synced to iCloud Keychain or restored
  // from a backup onto another phone.
  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );

  String? _cached;
  bool _loaded = false;

  Future<String?> read() async {
    if (_loaded) return _cached;
    final prefs = await SharedPreferences.getInstance();
    // The iOS Keychain outlives an uninstall, but prefs don't: on the first
    // launch of a fresh install, drop any token a previous install left.
    if (prefs.getBool(_installedKey) != true) {
      await _storage.delete(key: _key);
      await prefs.setBool(_installedKey, true);
    }
    _cached = await _storage.read(key: _key) ?? await _migrateFromPrefs(prefs);
    _loaded = true;
    return _cached;
  }

  Future<void> write(String token) async {
    _cached = token;
    _loaded = true;
    await _storage.write(key: _key, value: token);
    await (await SharedPreferences.getInstance()).setBool(_installedKey, true);
  }

  Future<void> clear() async {
    _cached = null;
    _loaded = true;
    await _storage.delete(key: _key);
  }

  /// Older builds kept the token in plain SharedPreferences. Move it over
  /// once so those users stay signed in, and drop the plain copy.
  Future<String?> _migrateFromPrefs(SharedPreferences prefs) async {
    final token = prefs.getString(_key);
    if (token == null) return null;
    await _storage.write(key: _key, value: token);
    await prefs.remove(_key);
    return token;
  }
}
