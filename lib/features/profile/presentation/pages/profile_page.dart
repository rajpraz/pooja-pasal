import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/appearance_sheet.dart';
import 'package:pooja_pasal/app/theme/theme_mode_provider.dart';
import 'package:pooja_pasal/core/l10n/app_language.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/app_bottom_nav.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/core/widgets/privacy_policy_link.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/auth/presentation/widgets/biometric_prompts.dart';
import 'package:pooja_pasal/features/auth/presentation/widgets/confirm_sign_out.dart';
import 'package:pooja_pasal/features/profile/presentation/widgets/delete_account_dialog.dart';
import 'package:pooja_pasal/features/profile/presentation/widgets/seller_application_dialog.dart';

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  void _editProfile() {
    context.push(RouteNames.editProfile);
  }

  void _changeLanguage() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(tr('Choose language')),
        children: [
          for (final option in AppLanguage.values)
            SimpleDialogOption(
              onPressed: () {
                Navigator.pop(dialogContext);
                ref.read(languageProvider.notifier).set(option);
              },
              child: Text(option.nativeName),
            ),
        ],
      ),
    );
  }

  Future<void> _logout() => confirmSignOut(context, ref);

  Future<void> _deleteAccount() async {
    if (!await showDeleteAccountDialog(context, ref) || !mounted) return;
    context.go(RouteNames.login);
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Your account has been deleted.'))));
  }

  Widget _tile(IconData icon, String label, VoidCallback onTap,
      {String? trailingText}) {
    return Column(
      children: [
        ListTile(
          leading: Icon(icon, color: AppColors.accent),
          title: Text(label, style: TextStyle(color: AppColors.text)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (trailingText != null)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(trailingText,
                      style: TextStyle(color: AppColors.muted)),
                ),
              Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.muted),
            ],
          ),
          onTap: onTap,
        ),
        Divider(height: 1, color: AppColors.border),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final userDocAsync = ref.watch(currentUserDocProvider);
    final isLoadingProfile = userDocAsync.isLoading && !userDocAsync.hasValue;
    final userName = userDocAsync.value?.name ?? '';
    final userPhone = userDocAsync.value?.phone ?? '';
    final userPhotoUrl = userDocAsync.value?.photoUrl ?? '';

    return Scaffold(
      backgroundColor: AppColors.background,
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
              16, 16, 16, 16 + CurvyNavBar.clearance(context)),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(
                  colors: [AppColors.accent, AppColors.accentDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: Colors.white,
                    backgroundImage: userPhotoUrl.isNotEmpty
                        ? NetworkImage(userPhotoUrl)
                        : null,
                    child: userPhotoUrl.isEmpty
                        ? Icon(Icons.person, size: 34, color: AppColors.accent)
                        : null,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('Profile'),
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 12)),
                        const SizedBox(height: 4),
                        if (isLoadingProfile)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        else
                          Text(userName.isEmpty ? tr('Your name') : userName,
                              style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white)),
                        const SizedBox(height: 2),
                        if (!isLoadingProfile)
                          Text(
                              userPhone.isEmpty
                                  ? tr('Add a phone number')
                                  : userPhone,
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 13)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings_outlined,
                        color: Colors.white),
                    tooltip: tr('Edit profile'),
                    onPressed: _editProfile,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  _tile(Icons.receipt_long_outlined, tr('My Orders'),
                      () => context.push(RouteNames.orders)),
                  _tile(Icons.event_repeat_outlined, tr('Repeat orders'),
                      () => context.push(RouteNames.repeatOrders)),
                  _tile(Icons.temple_hindu_outlined, tr('Festival calendar'),
                      () => context.push(RouteNames.calendar)),
                  _tile(Icons.favorite_border, tr('Wishlist'),
                      () => context.push(RouteNames.wishlist)),
                  _tile(Icons.location_on_outlined, tr('Addresses'),
                      () => context.push(RouteNames.addresses)),
                  _tile(Icons.notifications_none, tr('Notifications'),
                      () => context.push(RouteNames.notifications)),
                  _tile(Icons.palette_outlined, tr('Appearance'),
                      () => showAppearanceSheet(context, ref),
                      trailingText:
                          themeModeLabel(ref.watch(themeModeProvider))),
                  const BiometricSwitch(),
                  _tile(
                      Icons.language_outlined, tr('Language'), _changeLanguage,
                      trailingText: ref.watch(languageProvider).nativeName),
                  if (userDocAsync.value case final user?
                      when user.role == 'buyer')
                    _tile(
                      Icons.storefront_outlined,
                      tr('Become a Seller'),
                      user.hasPendingSellerApplication
                          ? () => ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                  content: Text(tr(
                                      'Your seller application is waiting for review.'))))
                          : () =>
                              showSellerApplicationDialog(context, ref, user),
                      trailingText: switch (user.sellerStatus) {
                        'pending' => tr('Pending'),
                        'rejected' => tr('Declined'),
                        _ => null,
                      },
                    ),
                  _tile(Icons.help_outline, tr('Help & Support'),
                      () => context.push(RouteNames.helpSupport)),
                  _tile(Icons.privacy_tip_outlined, 'Privacy Policy',
                      () => openPrivacyPolicy(context)),
                  ListTile(
                    leading: Icon(Icons.logout, color: AppColors.accent),
                    title: Text(tr('Logout'),
                        style: TextStyle(color: AppColors.text)),
                    onTap: _logout,
                  ),
                  // Admins are kept out of this so the shop can't lose its last one.
                  if (userDocAsync.value case final user?
                      when user.role != 'admin') ...[
                    Divider(height: 1, color: AppColors.border),
                    ListTile(
                      leading: Icon(Icons.delete_forever_outlined,
                          color: AppColors.error),
                      title: Text(tr('Delete account'),
                          style: TextStyle(color: AppColors.error)),
                      onTap: _deleteAccount,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AppBottomNav(currentIndex: 4),
    );
  }
}
