import 'dart:async';

import 'package:pooja_pasal/core/errors/app_exception.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/features/auth/domain/entities/app_user.dart';
import 'package:pooja_pasal/features/auth/domain/entities/auth_session.dart';

/// Sanctum token auth against the Laravel API (`/auth/*`). The token lives
/// in [ApiClient.tokenStore]; the session is restored from it on start-up
/// and dropped whenever the API answers 401 (revoked or disabled account).
class AuthRemoteDataSource {
  AuthRemoteDataSource(this._api) {
    _api.onUnauthorized = () {
      if (_session != null) unawaited(_clearSession());
    };
    _restored = _restore();
  }

  final ApiClient _api;
  final _sessions = StreamController<AuthSession?>.broadcast();
  late final Future<void> _restored;
  AuthSession? _session;

  AuthSession? get currentUser => _session;

  Stream<AuthSession?> authStateChanges() async* {
    await _restored;
    yield _session;
    yield* _sessions.stream;
  }

  Future<void> _restore() async {
    if (await _api.tokenStore.read() == null) return;
    try {
      _session = _sessionFrom(AppUser.fromJson(asJsonMap(await _api.get('/auth/me'))));
    } on AppFunctionException catch (e) {
      // Keep the token through a network blip; drop it only if rejected.
      if (e.isAuthError) await _api.tokenStore.clear();
    }
  }

  AuthSession _sessionFrom(AppUser user) => AuthSession(uid: user.uid, email: user.email);

  Future<void> _startSession(dynamic payload) async {
    final map = payload as Map<String, dynamic>;
    await _api.tokenStore.write(map['token'] as String);
    _session = _sessionFrom(AppUser.fromJson(map['user'] as Map<String, dynamic>));
    _sessions.add(_session);
  }

  Future<void> _clearSession() async {
    await _api.tokenStore.clear();
    _session = null;
    _sessions.add(null);
  }

  Stream<AppUser?> userDocStream(String uid) => _api.watch(
        {ApiTopics.profile, ApiTopics.users},
        () => getUserDoc(uid),
        // Picks up an admin approving this account as a seller.
        pollEvery: const Duration(minutes: 1),
      );

  Future<AppUser?> getUserDoc(String uid) async {
    try {
      final path = uid == _session?.uid ? '/auth/me' : '/admin/users/$uid';
      return AppUser.fromJson(asJsonMap(await _api.get(path)));
    } on AppFunctionException catch (e) {
      if (e.code == 'not-found') return null;
      rethrow;
    }
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String name,
    required String phone,
    required String address,
    required String role,
    String? shopName,
  }) async {
    try {
      final wantsToSell = role == 'seller';
      await _startSession(await _api.post('/auth/register', {
        'name': name,
        'email': email,
        'password': password,
        'phone': phone,
        'address': address,
        if (wantsToSell) 'wantsToSell': true,
        if (wantsToSell) 'shopName': shopName,
      }));
    } on AppFunctionException catch (e) {
      throw AuthException(e.code, e.message);
    }
  }

  /// With [asRole], an account of a different role is turned away before
  /// any session starts (admins excepted — they have no login tab of
  /// their own), so the router never sees it signed in.
  Future<void> signIn({required String email, required String password, String? asRole}) async {
    final dynamic payload;
    try {
      payload = await _api.post('/auth/login', {'email': email, 'password': password});
    } on AppFunctionException catch (e) {
      throw AuthException(e.code, e.message);
    }
    final role = ((payload as Map<String, dynamic>)['user'] as Map<String, dynamic>)['role'];
    if (asRole != null && role != 'admin' && role != asRole) {
      // Revoke the token the server just issued instead of leaving it live.
      await _api.tokenStore.write(payload['token'] as String);
      try {
        await _api.post('/auth/logout');
      } on AppFunctionException {
        // The token is dropped locally either way.
      }
      await _api.tokenStore.clear();
      throw AuthException('wrong-role',
          'This is a $role account. Switch to the ${role == 'seller' ? 'Seller' : 'Buyer'} tab to log in.');
    }
    await _startSession(payload);
  }

  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _api.post('/auth/forgot-password', {'email': email});
    } on AppFunctionException catch (e) {
      throw AuthException(e.code, e.message);
    }
  }

  Future<void> updateUserProfile(
      {String? name, String? phone, String? address, String? photoUrl}) async {
    final updates = <String, dynamic>{
      if (name != null) 'name': name,
      if (phone != null) 'phone': phone,
      if (address != null) 'address': address,
      if (photoUrl != null) 'photoUrl': photoUrl,
    };
    if (updates.isEmpty) return;
    await _api.patch('/auth/profile', updates);
    _api.notifyChanged(const [ApiTopics.profile]);
  }

  Future<void> applyToSell(
      {required String shopName, required String phone, String? reason}) async {
    await _api.post('/seller-application', {
      'shopName': shopName,
      'phone': phone,
      if (reason != null && reason.isNotEmpty) 'reason': reason,
    });
    _api.notifyChanged(const [ApiTopics.profile]);
  }

  /// Permanently deletes the signed-in account (the API re-checks
  /// [password]), then ends the session locally.
  Future<void> deleteAccount(String password) async {
    try {
      await _api.delete('/auth/account', {'password': password});
    } on AppFunctionException catch (e) {
      throw AuthException(e.code, e.message);
    }
    await _clearSession();
  }

  Future<void> signOut() async {
    try {
      await _api.post('/auth/logout');
    } on AppFunctionException {
      // Signing out locally still succeeds when the server can't be reached.
    }
    await _clearSession();
  }
}
