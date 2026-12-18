import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/services/push_notification_service.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/notifications/domain/entities/app_notification.dart';
import 'package:pooja_pasal/features/notifications/presentation/providers/notification_providers.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/skeleton.dart';

class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  /// Covers every notification `type` the API emits (`NotificationService`:
  /// order_placed, order_<status>, payment_success/failure/refunded,
  /// seller_new_order, low_stock/out_of_stock, seller_application,
  /// refund_needed) — the map is shared since sellers and admins use this
  /// same page.
  IconData _iconFor(String type) {
    switch (type) {
      case 'order_placed':
        return Icons.receipt_long_outlined;
      case 'order_confirmed':
        return Icons.check_circle_outline;
      case 'order_processing':
        return Icons.settings_outlined;
      case 'order_shipped':
        return Icons.local_shipping_outlined;
      case 'order_delivered':
        return Icons.task_alt_outlined;
      case 'order_cancelled':
        return Icons.cancel_outlined;
      case 'order_returned':
        return Icons.assignment_return_outlined;
      case 'order_refunded':
        return Icons.currency_exchange_outlined;
      case 'payment_success':
        return Icons.check_circle_outline;
      case 'payment_failure':
        return Icons.error_outline;
      case 'payment_refunded':
      case 'refund_needed':
        return Icons.currency_exchange_outlined;
      case 'seller_application':
        return Icons.how_to_reg_outlined;
      case 'seller_new_order':
        return Icons.storefront_outlined;
      case 'low_stock':
        return Icons.warning_amber_outlined;
      case 'out_of_stock':
        return Icons.remove_shopping_cart_outlined;
      case 'offer':
        return Icons.local_offer_outlined;
      default:
        return Icons.notifications_none;
    }
  }

  Color _colorFor(String type) {
    switch (type) {
      case 'order_cancelled':
      case 'payment_failure':
      case 'out_of_stock':
        return AppColors.error;
      case 'low_stock':
        return AppColors.accent;
      case 'order_delivered':
      case 'payment_success':
      case 'payment_refunded':
        return AppColors.success;
      case 'refund_needed':
        return AppColors.error;
      default:
        return AppColors.accent;
    }
  }

  /// Opens the order (when there is one) and marks every notification in
  /// the group read.
  void _onTap(BuildContext context, WidgetRef ref, String uid,
      List<AppNotification> group) {
    for (final n in group) {
      if (!n.read) {
        ref.read(notificationRepositoryProvider).markRead(uid, n.id);
      }
    }
    final first = group.first;
    final orderId = first.orderId;
    if (orderId != null && orderId.isNotEmpty) {
      context.push(RouteNames.orderTrackingPath(orderId));
      return;
    }
    final route =
        routeForPush(first.type, '', productId: first.productId ?? '');
    if (route != RouteNames.notifications) context.push(route);
  }

  /// One group per order (newest update first), in the order of each
  /// order's latest update; notifications without an order stand alone.
  static List<List<AppNotification>> _group(List<AppNotification> all) {
    final sorted = [...all]..sort((a, b) =>
        (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
    final groups = <List<AppNotification>>[];
    final byOrder = <String, List<AppNotification>>{};
    for (final n in sorted) {
      final id = n.orderId;
      if (id == null || id.isEmpty) {
        groups.add([n]);
      } else if (byOrder[id] case final group?) {
        group.add(n);
      } else {
        final group = [n];
        byOrder[id] = group;
        groups.add(group);
      }
    }
    return groups;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(tr('Notifications')),
        actions: [
          if (uid != null &&
              (ref.watch(notificationsProvider(uid)).value ??
                      const <AppNotification>[])
                  .any((n) => !n.read))
            TextButton(
              onPressed: () {
                final repo = ref.read(notificationRepositoryProvider);
                for (final n in ref.read(notificationsProvider(uid)).value ??
                    const <AppNotification>[]) {
                  if (!n.read) repo.markRead(uid, n.id);
                }
              },
              child: Text(tr('Mark all as read')),
            ),
        ],
      ),
      body: uid == null
          ? Center(child: Text(tr('Please log in to view notifications')))
          : Refreshable(
              onRefresh: () async {
                ref.invalidate(notificationsProvider(uid));
              },
              child: ref.watch(notificationsProvider(uid)).when(
                    loading: () => const SingleChildScrollView(
                        padding: EdgeInsets.all(AppSpace.page),
                        child: SkeletonList()),
                    error: (err, st) => ErrorView(
                        title: tr('Could not load notifications'),
                        error: err,
                        onRetry: () =>
                            ref.invalidate(notificationsProvider(uid))),
                    data: (notifications) {
                      if (notifications.isEmpty) {
                        return EmptyView(
                          icon: Icons.notifications_none_rounded,
                          title: tr('No notifications yet'),
                          subtitle:
                              tr('Order updates and offers will show up here.'),
                        );
                      }

                      final groups = _group(notifications);
                      return ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: groups.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpace.sm),
                        itemBuilder: (context, index) {
                          final group = groups[index];
                          return _NotificationCard(
                            group: group,
                            icon: _iconFor(group.first.type),
                            color: _colorFor(group.first.type),
                            onTap: () => _onTap(context, ref, uid, group),
                          );
                        },
                      );
                    },
                  )),
    );
  }
}

/// One card per order: its latest update in full, then the earlier steps
/// as a short timeline. Unread shows as a dot and a bolder title, not a
/// tinted card, so a busy list stays calm.
class _NotificationCard extends StatelessWidget {
  final List<AppNotification> group;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _NotificationCard({
    required this.group,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final latest = group.first;
    final unread = group.any((n) => !n.read);
    final earlier = group.skip(1).take(3).toList();
    final orderId = latest.orderId;

    return Material(
      color: AppColors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(latest.title,
                              style: TextStyle(
                                  fontSize: AppText.body,
                                  color: AppColors.text,
                                  fontWeight: unread
                                      ? FontWeight.w700
                                      : FontWeight.w500)),
                        ),
                        Text(timeAgo(latest.createdAt),
                            style: TextStyle(
                                color: AppColors.muted,
                                fontSize: AppText.caption)),
                        if (unread)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(left: 8),
                            decoration: BoxDecoration(
                                color: AppColors.accent,
                                shape: BoxShape.circle),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Text(latest.body,
                        style: TextStyle(
                            color: AppColors.muted,
                            fontSize: AppText.bodySmall)),
                    if (earlier.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.sm),
                      for (final n in earlier)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                    color: AppColors.border,
                                    shape: BoxShape.circle),
                              ),
                              Expanded(
                                child: Text(n.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: AppColors.muted,
                                        fontSize: AppText.small)),
                              ),
                              Text(timeAgo(n.createdAt),
                                  style: TextStyle(
                                      color: AppColors.muted,
                                      fontSize: AppText.caption)),
                            ],
                          ),
                        ),
                      if (group.length > 4)
                        Text(tr('+{0} earlier updates', [group.length - 4]),
                            style: TextStyle(
                                color: AppColors.muted,
                                fontSize: AppText.small)),
                    ],
                    if (orderId != null && orderId.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.sm),
                      Text(tr('View order'),
                          style: TextStyle(
                              color: AppColors.accent,
                              fontSize: AppText.small,
                              fontWeight: FontWeight.w600)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
