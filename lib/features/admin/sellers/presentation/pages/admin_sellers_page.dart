import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/features/admin/sellers/domain/entities/seller_application.dart';
import 'package:pooja_pasal/features/admin/sellers/presentation/providers/admin_seller_providers.dart';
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
    return sellersAsync.when(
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
          padding: const EdgeInsets.all(16),
          itemCount: sellers.length,
          itemBuilder: (context, index) {
            final AppUser seller = sellers[index];
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading:
                    Icon(Icons.storefront_outlined, color: AppColors.primary),
                title: Text(seller.name.isEmpty ? seller.email : seller.name,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(seller.email,
                    style: TextStyle(color: AppColors.muted)),
                trailing: Icon(Icons.arrow_forward_ios,
                    size: 14, color: AppColors.muted),
                onTap: () =>
                    context.push(RouteNames.adminSellerDetailPath(seller.uid)),
              ),
            );
          },
        );
      },
    );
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
            const SizedBox(height: 12),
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

    return applicationsAsync.when(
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
          padding: const EdgeInsets.all(16),
          itemCount: applications.length,
          itemBuilder: (context, index) {
            final app = applications[index];
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(app.shopName,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 4),
                    // Who is applying, not just the shop they want to open.
                    if (app.name.isNotEmpty || app.email.isNotEmpty)
                      Text(
                          [app.name, app.email]
                              .where((part) => part.isNotEmpty)
                              .join(' • '),
                          style: TextStyle(color: AppColors.muted)),
                    Text(tr('Phone: {0}', [app.phone]),
                        style: TextStyle(color: AppColors.muted)),
                    if (app.reason.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(app.reason,
                          style:
                              TextStyle(color: AppColors.muted, fontSize: 13)),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: isBusy
                                ? null
                                : () => _reject(context, ref, app),
                            style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.error),
                            child: Text(tr('Reject')),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: isBusy
                                ? null
                                : () => _approve(context, ref, app),
                            style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.success),
                            child: Text(tr('Approve')),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
