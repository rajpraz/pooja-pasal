import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/app/theme/appearance_sheet.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/features/admin/dashboard/presentation/providers/admin_dashboard_providers.dart';
import 'package:pooja_pasal/features/admin/shared/admin_bottom_nav.dart';
import 'package:pooja_pasal/features/admin/shared/admin_ui.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';

/// The admin's "More" tab: who's signed in, store totals, and every admin
/// tool that doesn't have its own tab, grouped like a settings screen.
class AdminMorePage extends ConsumerWidget {
  const AdminMorePage({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Log out?')),
        content: Text(tr('You can sign back in at any time.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child:
                  Text(tr('Logout'), style: TextStyle(color: AppColors.error))),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(signOutActionProvider)();
    if (!context.mounted) return;
    context.go(RouteNames.login);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserDocProvider).value;
    final stats = ref.watch(adminDashboardStatsProvider).value;
    final name = (user?.name.trim().isNotEmpty ?? false)
        ? user!.name.trim()
        : tr('Admin');

    return Scaffold(
      backgroundColor: AppColors.background,
      extendBody: true,
      appBar: AppBar(title: Text(tr('More'))),
      bottomNavigationBar: BottomNavShellScope.hasShell(context)
          ? null
          : const AdminBottomNav(currentIndex: 4),
      body: ListView(
        padding:
            EdgeInsets.fromLTRB(16, 8, 16, 24 + CurvyNavBar.clearance(context)),
        children: [
          AdminCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                InitialAvatar(
                    name: name, size: 52, imageUrl: user?.photoUrl ?? ''),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: TextStyle(
                              fontSize: AppText.subtitle,
                              fontWeight: FontWeight.w700,
                              color: AppColors.text)),
                      const SizedBox(height: AppSpace.xxs),
                      Text(user?.email ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: AppText.bodySmall,
                              color: AppColors.muted)),
                    ],
                  ),
                ),
                StatusPill(label: tr('ADMIN'), color: AppColors.primary),
              ],
            ),
          ),
          if (stats != null) ...[
            const SizedBox(height: AppSpace.xxs),
            Row(
              children: [
                _Total(
                    value: formatCount(stats.totalUsers),
                    label: tr('Users'),
                    onTap: () => context.push(RouteNames.adminUsers)),
                const SizedBox(width: AppSpace.sm),
                _Total(
                    value: formatCount(stats.totalSellers),
                    label: tr('Sellers'),
                    onTap: () => context.go(RouteNames.adminSellers)),
                const SizedBox(width: AppSpace.sm),
                _Total(
                    value:
                        '${formatCount(stats.activeProducts)}/${formatCount(stats.totalProducts)}',
                    label: tr('Live products'),
                    onTap: () => context.go(RouteNames.adminProducts)),
              ],
            ),
          ],
          _Group(title: tr('Catalogue'), items: [
            _Item(Icons.category_outlined, tr('Categories'),
                tr('Create, edit, show or hide'), RouteNames.adminCategories),
            _Item(
                Icons.celebration_outlined,
                tr('Festivals'),
                tr('Collections on the home screen'),
                RouteNames.adminFestivals),
            _Item(
                Icons.campaign_outlined,
                tr('Festival offer'),
                tr('Coupon, banner and notification in one go'),
                RouteNames.adminCampaign),
            _Item(
                Icons.web_outlined,
                tr('Home & Support'),
                tr('Home banners, support contact and FAQs'),
                RouteNames.adminStorefront),
            _Item(Icons.event_outlined, tr('Festival calendar'),
                tr('Festival and Ekadashi dates'), RouteNames.adminCalendar),
          ]),
          _Group(title: tr('People'), items: [
            _Item(Icons.people_outline, tr('Users'),
                tr('View accounts, grant admin access'), RouteNames.adminUsers),
            _Item(Icons.rate_review_outlined, tr('Reviews'),
                tr('Moderate buyer reviews'), RouteNames.adminReviews),
            _Item(
                Icons.inventory_outlined,
                tr('Bulk requests'),
                tr('Temple and group quotes to follow up'),
                RouteNames.adminBulkRequests),
          ]),
          _Group(title: tr('Money'), items: [
            _Item(
                Icons.account_balance_wallet_outlined,
                tr('Seller payouts'),
                tr('Who owes whom, record payments'),
                RouteNames.adminSettlements),
            _Item(
                Icons.filter_alt_outlined,
                tr('Shopping funnel'),
                tr('Where buyers drop off before ordering'),
                RouteNames.adminFunnel),
          ]),
          _Group(title: tr('App'), items: [
            _Item(Icons.palette_outlined, tr('Appearance & language'),
                tr('Light or dark, English or Nepali'), null,
                onTap: () => showAppearanceSheet(context, ref)),
            _Item(Icons.logout_rounded, tr('Logout'), null, null,
                color: AppColors.error, onTap: () => _logout(context, ref)),
          ]),
        ],
      ),
    );
  }
}

class _Total extends StatelessWidget {
  final String value;
  final String label;
  final VoidCallback onTap;

  const _Total({required this.value, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AdminCard(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        onTap: onTap,
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: TextStyle(
                      fontSize: AppText.title,
                      fontWeight: FontWeight.w800,
                      color: AppColors.text)),
            ),
            const SizedBox(height: AppSpace.xxs),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: AppText.caption, color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}

class _Item {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? route;
  final Color? color;
  final VoidCallback? onTap;

  const _Item(this.icon, this.title, this.subtitle, this.route,
      {this.color, this.onTap});
}

class _Group extends StatelessWidget {
  final String title;
  final List<_Item> items;

  const _Group({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
          child: Text(title.toUpperCase(),
              style: TextStyle(
                  fontSize: AppText.caption,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w700,
                  color: AppColors.muted)),
        ),
        AdminCard(
          margin: EdgeInsets.zero,
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0)
                  Divider(height: 1, indent: 62, color: AppColors.border),
                _row(context, items[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, _Item item) {
    final color = item.color ?? AppColors.accent;
    return InkWell(
      onTap: item.onTap ?? () => context.push(item.route!),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(item.icon, size: 19, color: color),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title,
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: item.color ?? AppColors.text)),
                  if (item.subtitle != null)
                    Text(item.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: AppText.small, color: AppColors.muted)),
                ],
              ),
            ),
            if (item.route != null || item.color == null)
              Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}
