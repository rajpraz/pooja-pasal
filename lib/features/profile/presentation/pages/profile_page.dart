import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/app/theme/appearance_sheet.dart';
import 'package:pooja_pasal/app/theme/theme_mode_provider.dart';
import 'package:pooja_pasal/core/l10n/app_language.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/app_bottom_nav.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/core/widgets/plain_ui.dart';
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

  Widget _shortcut(BuildContext context, String key, IconData icon,
      String label, VoidCallback onTap) {
    final colors = AppColors.of(context);
    return Expanded(
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey(key),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 76),
            padding: const EdgeInsets.symmetric(
                vertical: AppSpace.md, horizontal: AppSpace.xs),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: colors.accentStrong),
                const SizedBox(height: AppSpace.xs),
                Text(label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: AppText.small,
                        fontWeight: FontWeight.w600,
                        color: colors.text)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tile(
      BuildContext context, IconData icon, String label, VoidCallback onTap,
      {String? trailingText}) {
    final colors = AppColors.of(context);
    return Column(
      children: [
        ListTile(
          leading: Icon(icon, color: colors.accent),
          title: Text(label, style: TextStyle(color: colors.text)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (trailingText != null)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child:
                      Text(trailingText, style: TextStyle(color: colors.muted)),
                ),
              Icon(Icons.arrow_forward_ios, size: 14, color: colors.muted),
            ],
          ),
          onTap: onTap,
        ),
        Divider(height: 1, color: colors.border),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final userDocAsync = ref.watch(currentUserDocProvider);
    final isLoadingProfile = userDocAsync.isLoading && !userDocAsync.hasValue;
    final userName = userDocAsync.value?.name ?? '';
    final userPhone = userDocAsync.value?.phone ?? '';
    final userPhotoUrl = userDocAsync.value?.photoUrl ?? '';

    return Scaffold(
      backgroundColor: colors.background,
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
              16, 16, 16, 16 + CurvyNavBar.clearance(context)),
          children: [
            Text(tr('Profile'),
                style: TextStyle(
                    fontFamily: AppText.headingFamily,
                    fontFamilyFallback: AppText.headingFallback,
                    fontSize: AppText.headline,
                    fontWeight: FontWeight.w700,
                    color: colors.text)),
            const SizedBox(height: AppSpace.lg),
            // Who is signed in; tapping it edits the profile.
            PlainCard(
              child: InkWell(
                onTap: _editProfile,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: colors.accent.withValues(alpha: 0.12),
                        backgroundImage: userPhotoUrl.isNotEmpty
                            ? NetworkImage(userPhotoUrl)
                            : null,
                        child: userPhotoUrl.isEmpty
                            ? Icon(Icons.person_rounded,
                                size: 30, color: colors.accentStrong)
                            : null,
                      ),
                      const SizedBox(width: AppSpace.lg),
                      Expanded(
                        child: isLoadingProfile
                            ? const Align(
                                alignment: Alignment.centerLeft,
                                child: SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2)),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                      userName.isEmpty
                                          ? tr('Your name')
                                          : userName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: AppText.title,
                                          fontWeight: FontWeight.w700,
                                          color: colors.text)),
                                  const SizedBox(height: AppSpace.xxs),
                                  Text(
                                      userPhone.isEmpty
                                          ? tr('Add a phone number')
                                          : userPhone,
                                      style: TextStyle(
                                          fontSize: AppText.bodySmall,
                                          color: userPhone.isEmpty
                                              ? colors.accentStrong
                                              : colors.muted)),
                                ],
                              ),
                      ),
                      IconButton(
                        icon: Icon(Icons.edit_outlined,
                            color: colors.accentStrong),
                        tooltip: tr('Edit profile'),
                        onPressed: _editProfile,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // The three things people open most, one tap each; the rest
            // in short groups so the page reads at a glance. PlainCard is
            // a Material, so the rows' tap ripple shows.
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.lg),
              child: Row(children: [
                _shortcut(
                    context,
                    'profile-orders',
                    Icons.receipt_long_outlined,
                    tr('My Orders'),
                    () => context.push(RouteNames.orders)),
                const SizedBox(width: AppSpace.sm),
                _shortcut(context, 'profile-wishlist', Icons.favorite_border,
                    tr('Wishlist'), () => context.push(RouteNames.wishlist)),
                const SizedBox(width: AppSpace.sm),
                _shortcut(context, 'profile-points', Icons.stars_rounded,
                    tr('Punya points'), () => context.push(RouteNames.points)),
              ]),
            ),
            SectionTitle(tr('Shopping')),
            PlainCard(
              child: Column(
                children: [
                  _tile(context, Icons.location_on_outlined, tr('Addresses'),
                      () => context.push(RouteNames.addresses)),
                  _tile(
                      context,
                      Icons.event_repeat_outlined,
                      tr('Repeat orders'),
                      () => context.push(RouteNames.repeatOrders)),
                  _tile(context, Icons.notifications_none, tr('Notifications'),
                      () => context.push(RouteNames.notifications)),
                ],
              ),
            ),
            SectionTitle(tr('Puja & festivals')),
            PlainCard(
              child: Column(
                children: [
                  _tile(context, Icons.auto_awesome_outlined, tr('Plan a puja'),
                      () => context.push(RouteNames.planner)),
                  _tile(
                      context,
                      Icons.temple_hindu_outlined,
                      tr('Festival calendar'),
                      () => context.push(RouteNames.calendar)),
                  _tile(
                      context,
                      Icons.event_note_outlined,
                      tr('Family puja dates'),
                      () => context.push(RouteNames.pujaDates)),
                  _tile(
                      context,
                      Icons.inventory_outlined,
                      tr('Bulk & temple orders'),
                      () => context.push(RouteNames.bulkOrders)),
                ],
              ),
            ),
            SectionTitle(tr('Settings')),
            PlainCard(
              child: Column(
                children: [
                  _tile(context, Icons.palette_outlined, tr('Appearance'),
                      () => showAppearanceSheet(context, ref),
                      trailingText:
                          themeModeLabel(ref.watch(themeModeProvider))),
                  const BiometricSwitch(),
                  _tile(context, Icons.language_outlined, tr('Language'),
                      _changeLanguage,
                      trailingText: ref.watch(languageProvider).nativeName),
                ],
              ),
            ),
            SectionTitle(tr('Help')),
            PlainCard(
              child: Column(
                children: [
                  if (userDocAsync.value case final user?
                      when user.role == 'buyer')
                    _tile(
                      context,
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
                  if (userDocAsync.value?.role == 'buyer')
                    _tile(
                        context,
                        Icons.card_giftcard_outlined,
                        tr('Invite friends'),
                        () => context.push(RouteNames.referral)),
                  _tile(context, Icons.help_outline, tr('Help & Support'),
                      () => context.push(RouteNames.helpSupport)),
                  _tile(context, Icons.privacy_tip_outlined,
                      tr('Privacy Policy'), () => openPrivacyPolicy(context)),
                ],
              ),
            ),
            SectionTitle(tr('Account')),
            PlainCard(
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.logout, color: colors.accent),
                    title: Text(tr('Logout'),
                        style: TextStyle(color: colors.text)),
                    onTap: _logout,
                  ),
                  // Admins are kept out of this so the shop can't lose its last one.
                  if (userDocAsync.value case final user?
                      when user.role != 'admin') ...[
                    Divider(height: 1, color: colors.border),
                    ListTile(
                      leading: Icon(Icons.delete_forever_outlined,
                          color: colors.error),
                      title: Text(tr('Delete account'),
                          style: TextStyle(color: colors.error)),
                      onTap: _deleteAccount,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavShellScope.hasShell(context)
          ? null
          : const AppBottomNav(currentIndex: 4),
    );
  }
}
