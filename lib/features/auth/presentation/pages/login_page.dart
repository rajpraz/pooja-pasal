import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/errors/app_exception.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/security/biometric_lock.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/features/auth/presentation/pages/auth_navigation.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/auth/presentation/widgets/auth_decor.dart';

class LoginPage extends ConsumerStatefulWidget {
  final String role;
  const LoginPage({super.key, this.role = 'buyer'});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obsecure = true;
  bool _isloading = false;
  bool _rememberMe = true;

  @override
  void initState() {
    super.initState();
    _prefillRememberedEmail();
    _loadSavedLogin();
  }

  /// Set when fingerprint/face login is on and a login is saved.
  String? _savedEmail;

  /// This phone has a fingerprint/face/screen lock; the button shows even
  /// before anything is saved, so it can be found and explain itself.
  bool _biometricSupported = false;
  bool _enableAfterLogin = false;

  Future<void> _loadSavedLogin() async {
    final auth = ref.read(biometricAuthenticatorProvider);
    final supported = await auth.isAvailable();
    if (!mounted) return;
    if (supported != _biometricSupported) {
      setState(() => _biometricSupported = supported);
    }
    final saved = await SavedLogin.read();
    if (saved == null || !await BiometricSettings.isEnabled() || !supported) {
      return;
    }
    if (!mounted) return;
    setState(() => _savedEmail = saved.email);
  }

  /// API error codes that mean the saved login itself no longer works.
  static const _staleLoginCodes = {
    'invalid-credentials',
    'account-disabled',
    'device-login-revoked',
  };

  Future<void> _biometricLogin() async {
    final saved = await SavedLogin.read();
    if (!mounted) return;
    if (saved == null) {
      await _firstBiometricLogin();
      return;
    }
    final result = await ref
        .read(biometricAuthenticatorProvider)
        .check(tr('Log in to Pooja Pasal'));
    if (!mounted) return;
    if (result != BiometricResult.success) {
      final message = biometricResultMessage(result);
      if (message != null) showMessage(context, tr(message));
      return;
    }
    setState(() => _isloading = true);
    final authRepository = ref.read(authRepositoryProvider);
    try {
      final token = saved.deviceToken;
      if (token != null) {
        await authRepository.signInWithDeviceToken(token);
      } else {
        // Saved by an older build: sign in with that password once, then
        // swap it for a device token so the password leaves the phone.
        await authRepository.signIn(
            email: saved.email, password: saved.legacyPassword!);
        try {
          await SavedLogin.save(
              saved.email, await authRepository.issueDeviceLogin());
        } catch (_) {
          // Try again next time; the old password still works until then.
        }
      }
      final user = authRepository.currentUser;
      final appUser =
          user == null ? null : await authRepository.getUserDoc(user.uid);
      if (!mounted) return; // the router already moved on
      if (appUser == null) {
        showMessage(
            context, tr('Account profile not found. Please sign up again.'));
        return;
      }
      _goHome(appUser.role);
    } on AuthException catch (e) {
      // Only when the server rejects the login itself (password changed,
      // token revoked, account disabled) is the saved one useless. Offline, timeouts and
      // rate limits keep it, so the fingerprint works once they pass.
      if (_staleLoginCodes.contains(e.code)) {
        await SavedLogin.clear();
        if (mounted) {
          setState(() => _savedEmail = null);
          _emailController.text = saved.email;
        }
      }
      if (mounted) showMessage(context, e.message);
    } catch (_) {
      if (mounted) {
        showMessage(context, tr('Something went wrong. Please try again.'));
      }
    } finally {
      if (mounted) setState(() => _isloading = false);
    }
  }

  /// Nothing saved yet: ask for the password once, sign in, then check the
  /// fingerprint and keep the login for next time.
  Future<void> _firstBiometricLogin() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      showMessage(context, tr('Enter your email first'));
      return;
    }
    // Password first: right after the fingerprint sheet closes, Android
    // won't open the keyboard for a dialog.
    final password = await _askPassword();
    if (password == null || password.isEmpty || !mounted) return;
    _passwordController.text = password;
    // Signs in, then checks the fingerprint, saves the login and turns
    // biometric on (_login -> _routeAfterLogin).
    _enableAfterLogin = true;
    await _login();
  }

  Future<String?> _askPassword() {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Enter your password once')),
        content: TextField(
          key: const ValueKey('first-biometric-password'),
          controller: controller,
          obscureText: true,
          autofocus: true,
          decoration: InputDecoration(hintText: tr('Enter your password')),
          onSubmitted: (v) => Navigator.pop(dialogContext, v.trim()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(tr('Cancel'))),
          FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, controller.text.trim()),
              child: Text(tr('Continue'))),
        ],
      ),
    );
  }

  Future<void> _useDifferentAccount() async {
    await BiometricSettings.reset();
    ref.invalidate(biometricEnabledProvider);
    if (mounted) setState(() => _savedEmail = null);
  }

  Future<void> _prefillRememberedEmail() async {
    final email = await ref.read(authRepositoryProvider).rememberedEmail();
    // Don't overwrite anything the user typed while this was loading.
    if (!mounted || email == null || _emailController.text.isNotEmpty) return;
    _emailController.text = email;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _signUp() => context.push(RouteNames.signup);

  void _forgetPassword() => context.push(RouteNames.forgotPassword);

  void _otpLogin() => context.push(RouteNames.otpLogin);

  Future<void> _googleLogin() async {
    setState(() => _isloading = true);
    final authRepository = ref.read(authRepositoryProvider);
    try {
      final signedIn =
          await authRepository.signInWithGoogle(rememberMe: _rememberMe);
      if (signedIn && mounted) await goAfterSignIn(context, authRepository);
    } on AuthException catch (e) {
      if (mounted) showMessage(context, e.message);
    } catch (e) {
      if (mounted) {
        showMessage(context, tr('Something went wrong. Please try again.'));
      }
    } finally {
      if (mounted) setState(() => _isloading = false);
    }
  }

  void _goHome(String role) {
    if (role == 'admin') {
      context.go(RouteNames.adminDashboard);
    } else if (role == 'seller') {
      context.go(RouteNames.sellerDashboard);
    } else {
      context.go(RouteNames.home);
    }
  }

  Future<void> _login() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      showMessage(context, tr('Please enter your email and password'));
      return;
    }

    setState(() => _isloading = true);
    final authRepository = ref.read(authRepositoryProvider);
    // The router moves off this page the moment someone is signed in, so
    // everything below that needs providers or a context takes them now.
    final container = ProviderScope.containerOf(context, listen: false);
    final enableBiometric = _enableAfterLogin;
    _enableAfterLogin = false;

    try {
      await authRepository.signIn(
          email: email, password: password, rememberMe: _rememberMe);

      // Fingerprint login: remember the password (turning it on, if that is
      // what was asked), whether or not this page is still showing.
      if (enableBiometric) {
        final result = await container
            .read(biometricEnabledProvider.notifier)
            .turnOn(tr('Confirm to turn on biometric unlock'), email: email);
        final message = biometricResultMessage(result);
        if (message != null && mounted) showMessage(context, tr(message));
      } else {
        await SavedLogin.refreshIfEnabled(
            email, authRepository.issueDeviceLogin);
      }

      final user = authRepository.currentUser;
      final appUser =
          user == null ? null : await authRepository.getUserDoc(user.uid);
      if (appUser == null) {
        if (mounted) {
          showMessage(
              context, tr('Account profile not found. Please sign up again.'));
        }
        return;
      }

      if (mounted) _goHome(appUser.role);
    } on AuthException catch (e) {
      if (mounted) showMessage(context, e.message);
    } catch (e) {
      if (mounted) {
        showMessage(context, tr('Something went wrong. Please try again.'));
      }
    } finally {
      if (mounted) setState(() => _isloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const AuthBackdrop(),
          SafeArea(
            child: _isloading
                ? const Center(child: CircularProgressIndicator())
                : Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: AuthEntrance(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const DiyaLogo(),
                              const SizedBox(height: AppSpace.lg),
                              Text(
                                tr('Pooja Pasal'),
                                style: TextStyle(
                                  fontFamily: AppText.headingFamily,
                                  fontFamilyFallback: AppText.headingFallback,
                                  fontSize: AppText.brand,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                  color: AppColors.primaryDark,
                                  fontFeatures: const [
                                    FontFeature.enable('smcp')
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppSpace.sm),
                              Text(
                                tr('Pure Puja Essentials Delivered to Your Doorstep'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: AppText.body,
                                    color: AppColors.text),
                              ),
                              const SizedBox(height: AppSpace.xxl),
                              _formCard(),
                              const SizedBox(height: AppSpace.lg),
                              const _TrustRow(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _formCard() {
    return AuthCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AuthModeSwitch(
            loginActive: true,
            onLogin: () {},
            onSignUp: _signUp,
          ),
          const SizedBox(height: AppSpace.xl),
          AuthLabel(tr('EMAIL ADDRESS')),
          const SizedBox(height: AppSpace.sm),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(
              prefixIcon: Icon(Icons.mail_outline, color: AppColors.accent),
              hintText: 'yourname@domain.com',
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              AuthLabel(tr('PASSWORD')),
              GestureDetector(
                onTap: _forgetPassword,
                child: Text(
                  tr('Forgot?'),
                  style: TextStyle(
                      color: AppColors.accentStrong,
                      fontSize: AppText.small,
                      fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          TextFormField(
            controller: _passwordController,
            obscureText: _obsecure,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _login(),
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(
              prefixIcon: Icon(Icons.lock, color: AppColors.accent),
              suffixIcon: IconButton(
                tooltip: _obsecure ? tr('Show password') : tr('Hide password'),
                onPressed: () => setState(() => _obsecure = !_obsecure),
                icon: Icon(_obsecure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined),
              ),
              hintText: tr('Enter your password'),
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          InkWell(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            onTap: () => setState(() => _rememberMe = !_rememberMe),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: 22,
                    child: Checkbox(
                      value: _rememberMe,
                      activeColor: AppColors.accent,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onChanged: (v) => setState(() => _rememberMe = v ?? true),
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Text(tr('Remember me'),
                      style: TextStyle(
                          fontSize: AppText.bodySmall, color: AppColors.text)),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Row(
            children: [
              Expanded(child: AuthButton(label: tr('Log in'), onTap: _login)),
              if (_biometricSupported) ...[
                const SizedBox(width: AppSpace.md),
                Semantics(
                  button: true,
                  label: tr('Log in with fingerprint or face'),
                  child: Tooltip(
                    message: tr('Log in with fingerprint or face'),
                    child: SizedBox.square(
                      dimension: 56,
                      child: OutlinedButton(
                        key: const ValueKey('biometric-login'),
                        onPressed: _biometricLogin,
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          side: BorderSide(color: AppColors.accent, width: 1.5),
                          shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(AppRadius.lg)),
                        ),
                        child: Icon(Icons.fingerprint,
                            size: 32, color: AppColors.accentStrong),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (_biometricSupported && _savedEmail != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(_savedEmail!,
                        style: TextStyle(
                            fontSize: AppText.bodySmall,
                            color: AppColors.muted)),
                    TextButton(
                      key: const ValueKey('different-account'),
                      onPressed: _useDifferentAccount,
                      child: Text(tr('Not you? Use a different account')),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: AppSpace.xl),
          Row(
            children: [
              Expanded(child: Divider(color: AppColors.border)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  tr('OR CONTINUE WITH'),
                  style: TextStyle(
                    fontSize: AppText.caption,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: AppColors.text,
                  ),
                ),
              ),
              Expanded(child: Divider(color: AppColors.border)),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          Row(
            children: [
              Expanded(
                child: _altButton(
                  icon: Text('G',
                      style: TextStyle(
                          fontSize: AppText.subtitle,
                          fontWeight: FontWeight.w800,
                          color: AppColors.error)),
                  label: 'Google',
                  onTap: _googleLogin,
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: _altButton(
                  icon: Icon(Icons.phone_android,
                      size: 18, color: AppColors.accent),
                  label: tr('OTP Login'),
                  onTap: _otpLogin,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _altButton(
      {required Widget icon,
      required String label,
      required VoidCallback onTap}) {
    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Container(
          height: 50,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              icon,
              const SizedBox(width: AppSpace.sm),
              Text(label,
                  style: TextStyle(
                      fontSize: AppText.bodySmall,
                      fontWeight: FontWeight.w600,
                      color: AppColors.text)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Why to trust the shop, in one quiet line under the form (icons and
/// short labels, no cards) so it never pushes the form off screen.
class _TrustRow extends StatelessWidget {
  const _TrustRow();

  @override
  Widget build(BuildContext context) {
    Widget item(IconData icon, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: AppColors.accent),
            const SizedBox(width: AppSpace.xs),
            Text(label,
                style: TextStyle(
                    fontSize: AppText.caption,
                    fontWeight: FontWeight.w600,
                    color: AppColors.muted)),
          ],
        );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 6,
      children: [
        item(Icons.verified_outlined, tr('100% Authentic')),
        item(Icons.local_shipping_outlined, tr('Home delivery')),
        item(Icons.lock_outline_rounded, tr('Secure payments')),
      ],
    );
  }
}
