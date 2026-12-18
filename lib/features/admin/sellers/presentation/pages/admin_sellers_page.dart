import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/admin/sellers/domain/entities/seller_application.dart';
import 'package:pooja_pasal/features/admin/sellers/presentation/providers/admin_seller_providers.dart';
import 'package:pooja_pasal/features/admin/shared/admin_bottom_nav.dart';
import 'package:pooja_pasal/features/admin/shared/admin_ui.dart';
import 'package:pooja_pasal/features/auth/domain/entities/app_user.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Two tabs: pending seller-application review (approve/reject via the
/// existing `approveSellerApplication`/`rejectSellerApplication` Cloud
/// Functions) and the full seller directory (tap through to
/// `AdminSellerDetailPage` for demote/restore).
class AdminSellersPage extends StatelessWidget {
  const AdminSellersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.background,
        extendBody: true,
        bottomNavigationBar: BottomNavShellScope.hasShell(context)
            ? null
            : const AdminBottomNav(currentIndex: 3),
        appBar: AppBar(
          title: Text(tr('Sellers')),
          bottom: TabBar(tabs: [
            Tab(text: tr('Applications')),
            Tab(text: tr('All Sellers'))
          ]),
        ),
        body: const TabBarView(
          children: [_PendingApplicationsTab(), _AllSellersTab()],
        ),
      ),
    );
  }
}

class _AllSellersTab extends ConsumerWidget {
  const _AllSellersTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sellersAsync = ref.watch(allSellersProvider);
    return Refreshable(
        onRefresh: () => ref.refresh(allSellersProvider.future),
        child: sellersAsync.when(
          loading: () => const LoadingView(),
          error: (err, st) => ErrorView(
              title: tr('Could not load sellers'),
              error: err,
              onRetry: () => ref.invalidate(allSellersProvider)),
          data: (sellers) {
            if (sellers.isEmpty) {
              return EmptyView(
                icon: Icons.storefront_outlined,
                title: tr('No sellers yet'),
                subtitle: tr('Approved sellers will show up here.'),
              );
            }
            return ListView.builder(
              padding: EdgeInsets.fromLTRB(
                  16, 16, 16, 16 + CurvyNavBar.clearance(context)),
              itemCount: sellers.length,
              itemBuilder: (context, index) {
                final AppUser seller = sellers[index];
                final name = seller.name.isEmpty ? seller.email : seller.name;
                return AdminCard(
                  onTap: () => context
                      .push(RouteNames.adminSellerDetailPath(seller.uid)),
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      InitialAvatar(name: name, imageUrl: seller.photoUrl),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.text)),
                            const SizedBox(height: AppSpace.xxs),
                            Text(seller.email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: AppColors.muted,
                                    fontSize: AppText.small)),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: AppColors.muted),
                    ],
                  ),
                );
              },
            );
          },
        ));
  }
}

class _PendingApplicationsTab extends ConsumerWidget {
  const _PendingApplicationsTab();

  Future<void> _approve(
      BuildContext context, WidgetRef ref, SellerApplication app) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Approve seller?')),
        content: Text(tr('"{0}" will be granted seller access immediately.',
            [app.shopName])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child:
                Text(tr('Approve'), style: TextStyle(color: AppColors.success)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(adminSellerControllerProvider.notifier).approve(app.uid);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('{0} approved as seller.', [app.shopName]))));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    }
  }

  Future<void> _reject(
      BuildContext context, WidgetRef ref, SellerApplication app) async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Reject application?')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                tr('"{0}" will not be granted seller access.', [app.shopName])),
            const SizedBox(height: AppSpace.md),
            TextField(
              controller: reasonController,
              decoration: InputDecoration(labelText: tr('Reason (optional)')),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('Reject'), style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref
          .read(adminSellerControllerProvider.notifier)
          .reject(app.uid, reason: reasonController.text.trim());
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('{0} rejected.', [app.shopName]))));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final applicationsAsync = ref.watch(pendingSellerApplicationsProvider);
    final isBusy = ref.watch(adminSellerControllerProvider).isLoading;

    return Refreshable(
        onRefresh: () => ref.refresh(pendingSellerApplicationsProvider.future),
        child: applicationsAsync.when(
          loading: () => const LoadingView(),
          error: (err, st) => ErrorView(
              title: tr('Could not load applications'),
              error: err,
              onRetry: () => ref.invalidate(pendingSellerApplicationsProvider)),
          data: (applications) {
            if (applications.isEmpty) {
              return EmptyView(
                icon: Icons.storefront_outlined,
                title: tr('No pending applications'),
                subtitle: tr('New seller upgrade requests will show up here.'),
              );
            }
            return ListView.builder(
              padding: EdgeInsets.fromLTRB(
                  16, 16, 16, 16 + CurvyNavBar.clearance(context)),
              itemCount: applications.length,
              itemBuilder: (context, index) {
                final app = applications[index];
                return AdminCard(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          InitialAvatar(name: app.shopName, size: 46),
                          const SizedBox(width: AppSpace.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(app.shopName,
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: AppText.subtitle,
                                        color: AppColors.text)),
                                if (app.createdAt != null)
                                  Text(
                                      tr('Applied {0}',
                                          [timeAgo(app.createdAt)]),
                                      style: TextStyle(
                                          color: AppColors.muted,
                                          fontSize: AppText.small)),
                              ],
                            ),
                          ),
                          StatusPill(label: tr('NEW'), color: AppColors.accent),
                        ],
                      ),
                      const SizedBox(height: AppSpace.md),
                      if (app.name.isNotEmpty)
                        _InfoLine(icon: Icons.person_outline, text: app.name),
                      if (app.email.isNotEmpty)
                        _InfoLine(icon: Icons.mail_outline, text: app.email),
                      if (app.phone.isNotEmpty)
                        _InfoLine(icon: Icons.call_outlined, text: app.phone),
                      if (app.reason.isNotEmpty) ...[
                        const SizedBox(height: AppSpace.sm),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: Text('"${app.reason}"',
                              style: TextStyle(
                                  color: AppColors.text,
                                  fontSize: AppText.bodySmall,
                                  height: 1.4,
                                  fontStyle: FontStyle.italic)),
                        ),
                      ],
                      const SizedBox(height: AppSpace.md),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: isBusy
                                  ? null
                                  : () => _reject(context, ref, app),
                              icon: const Icon(Icons.close_rounded, size: 18),
                              style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.error,
                                  side: BorderSide(
                                      color: AppColors.error
                                          .withValues(alpha: 0.5))),
                              label: Text(tr('Reject')),
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: isBusy
                                  ? null
                                  : () => _approve(context, ref, app),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.success),
                              label: Text(tr('Approve')),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ));
  }
}

class _InfoLine extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.muted),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text(text,
                style: TextStyle(
                    color: AppColors.text, fontSize: AppText.bodySmall)),
          ),
        ],
      ),
    );
  }
}
