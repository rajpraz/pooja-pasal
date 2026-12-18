import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/features/admin/shared/admin_ui.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/orders/domain/order_labels.dart';
import 'package:pooja_pasal/features/orders/presentation/providers/order_providers.dart';
import 'package:pooja_pasal/features/orders/presentation/widgets/puja_date_info.dart';
import 'package:pooja_pasal/features/orders/presentation/widgets/shop_parts_card.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';
import 'package:url_launcher/url_launcher.dart';

/// Mirrors the API's `Order::TRANSITIONS` exactly — this is a UI hint for
/// which buttons to offer, not the authority; every tap still goes through
/// `OrderController.updateStatus` (`PATCH /orders/{id}/status`), where
/// `OrderService` re-validates the move (admins may make any valid move)
/// and keeps restocking/status history consistent.
const Map<String, List<String>> _adminNextStatuses = {
  'pending': ['confirmed', 'cancelled'],
  'confirmed': ['processing', 'cancelled'],
  'processing': ['shipped', 'cancelled'],
  'shipped': ['delivered', 'returned'],
  'delivered': ['returned'],
  'cancelled': [],
  'returned': ['refunded'],
  'refunded': [],
};

class AdminOrderDetailPage extends ConsumerWidget {
  final String orderId;

  const AdminOrderDetailPage({super.key, required this.orderId});

  Future<void> _changeStatus(
      BuildContext context, WidgetRef ref, String orderId, String to) async {
    // A refund needs a record of how the money went back (shown to the
    // buyer in the order history).
    final refund = to == 'refunded';
    final noteController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setState) => AlertDialog(
          title: Text(tr('Mark order as {0}?', [to])),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(to == 'cancelled' || to == 'returned' || refund
                  ? tr('This may restore reserved stock and cannot be undone.')
                  : tr('The buyer will be notified of this change.')),
              if (refund) ...[
                const SizedBox(height: AppSpace.md),
                TextField(
                  key: const ValueKey('refund-note'),
                  controller: noteController,
                  maxLength: 300,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                      labelText: tr('How was it refunded?'),
                      hintText: tr('e.g. Rs. 850 to eSewa, ref 12345')),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(tr('Cancel'))),
            TextButton(
              key: const ValueKey('status-confirm'),
              onPressed: refund && noteController.text.trim().length < 3
                  ? null
                  : () => Navigator.pop(dialogContext, true),
              child: Text(tr('Confirm'),
                  style: TextStyle(color: orderStatusColor(to))),
            ),
          ],
        ),
      ),
    );
    final note = noteController.text.trim();
    noteController.dispose();
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(orderControllerProvider.notifier).updateStatus(
          orderId: orderId,
          status: to,
          note: refund ? tr('Refunded: {0}', [note]) : tr('Updated by admin'));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Order marked as {0}.', [to]))));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    }
  }

  /// Paid, but the order won't be fulfilled: the money has to go back.
  static bool _needsRefundRecord(PoojaOrder order) =>
      order.paymentStatus == 'paid' &&
      (order.status == 'cancelled' || order.status == 'returned');

  Future<void> _markRefunded(
      BuildContext context, WidgetRef ref, String orderId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Record refund?')),
        content: Text(tr(
            'Only do this once the money has been sent back to the buyer. The buyer is notified.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(tr('Mark refunded'))),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(orderControllerProvider.notifier)
          .updatePaymentStatus(orderId: orderId, paymentStatus: 'refunded');
      if (context.mounted) showMessage(context, tr('Refund recorded.'));
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orderAsync = ref.watch(orderProvider(orderId));
    final isBusy = ref.watch(orderControllerProvider).isLoading;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(tr('Order Detail'))),
      body: orderAsync.when(
        loading: () => const LoadingView(),
        error: (err, st) => ErrorView(
            title: tr('Could not load order'),
            error: err,
            onRetry: () => ref.invalidate(orderProvider(orderId))),
        data: (order) {
          if (order == null) return Center(child: Text(tr('Order not found')));
          final nextOptions = _adminNextStatuses[order.status] ?? const [];

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(tr('Order #{0}', [shortOrderId(order.id)]),
                      style: const TextStyle(
                          fontSize: AppText.title,
                          fontWeight: FontWeight.bold)),
                  StatusPill(
                      label: orderStatusLabel(order.status,
                          pickup: order.isPickup),
                      color: orderStatusColor(order.status)),
                ],
              ),
              const SizedBox(height: AppSpace.md),
              if (order.customerName.trim().isNotEmpty)
                AdminCard(
                  child: Row(
                    children: [
                      InitialAvatar(name: order.customerName),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(order.customerName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                            if (order.customerPhone.isNotEmpty)
                              Text(order.customerPhone,
                                  style: TextStyle(
                                      color: AppColors.muted,
                                      fontSize: AppText.bodySmall)),
                          ],
                        ),
                      ),
                      if (order.customerPhone.isNotEmpty)
                        IconButton.filledTonal(
                          tooltip: tr('Call buyer'),
                          icon: const Icon(Icons.call_outlined),
                          onPressed: () => launchUrl(
                              Uri(scheme: 'tel', path: order.customerPhone)),
                        ),
                    ],
                  ),
                ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          tr('Rs.{0} • {1} item(s)',
                              [amount(order.totalAmount), order.items.length]),
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: AppSpace.xs),
                      Text(
                          tr('Payment: {0} • {1}', [
                            paymentMethodLabel(order.paymentMethod),
                            paymentStatusLabel(
                                order.paymentMethod, order.paymentStatus)
                          ]),
                          style: TextStyle(color: AppColors.muted)),
                      if (order.buyerRiskLevel != 'ok') ...[
                        const SizedBox(height: AppSpace.xs),
                        Text(
                            key: const ValueKey('admin-buyer-risk'),
                            tr('This buyer refused {0} cash on delivery orders before',
                                [order.buyerRefusedCod]),
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: order.buyerRiskLevel == 'high'
                                    ? AppColors.error
                                    : AppColors.accentStrong)),
                      ],
                      const SizedBox(height: AppSpace.xs),
                      Text(
                          tr('Placed: {0}', [
                            order.createdAt?.toString().substring(0, 16) ?? '—'
                          ]),
                          style: TextStyle(
                              color: AppColors.muted, fontSize: AppText.small)),
                      const SizedBox(height: AppSpace.sm),
                      Text(tr('Shipping to: {0}', [order.shippingAddress]),
                          style: TextStyle(color: AppColors.muted)),
                      PujaDateInfo(order: order),
                    ],
                  ),
                ),
              ),
              if (order.shops.isNotEmpty) ShopPartsCard(order: order),
              const SizedBox(height: AppSpace.lg),
              Text(tr('Items'),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: AppSpace.sm),
              for (final item in order.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('${item.name} × ${item.qty}'
                            '${item.sellerName.isNotEmpty ? ' (${item.sellerName})' : ''}'),
                      ),
                      Text(tr('Rs.{0}', [amount(item.price * item.qty)])),
                    ],
                  ),
                ),
              const SizedBox(height: AppSpace.lg),
              Text(tr('Status history'),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: AppSpace.sm),
              if (order.statusHistory.isEmpty)
                Text(tr('No history recorded.'),
                    style: TextStyle(color: AppColors.muted))
              else
                for (final entry in order.statusHistory)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Icon(Icons.circle,
                            size: 8, color: orderStatusColor(entry.status)),
                        const SizedBox(width: AppSpace.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(orderStatusLabel(entry.status,
                                  pickup: order.isPickup)),
                              // e.g. the buyer's return reason.
                              if (entry.note.isNotEmpty)
                                Text(entry.note,
                                    style: TextStyle(
                                        color: AppColors.muted,
                                        fontSize: AppText.small)),
                            ],
                          ),
                        ),
                        Text(entry.timestamp?.toString().substring(0, 16) ?? '',
                            style: TextStyle(
                                color: AppColors.muted,
                                fontSize: AppText.caption)),
                      ],
                    ),
                  ),
              if (_needsRefundRecord(order)) ...[
                const SizedBox(height: AppSpace.xl),
                Text(tr('Payment'),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: AppSpace.xs),
                Text(
                    tr('This order was paid but is {0}. After refunding it from the {1} dashboard, record it here.',
                        [order.status, paymentMethodLabel(order.paymentMethod)]),
                    style: TextStyle(
                        color: AppColors.muted, fontSize: AppText.small)),
                const SizedBox(height: AppSpace.sm),
                OutlinedButton.icon(
                  onPressed: isBusy
                      ? null
                      : () => _markRefunded(context, ref, order.id),
                  icon: const Icon(Icons.currency_exchange, size: 18),
                  label: Text(tr('Mark payment refunded')),
                ),
              ],
              if (nextOptions.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xl),
                Text(tr('Change status'),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: AppSpace.sm),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final option in nextOptions)
                      OutlinedButton(
                        onPressed: isBusy
                            ? null
                            : () =>
                                _changeStatus(context, ref, order.id, option),
                        style: OutlinedButton.styleFrom(
                            foregroundColor: orderStatusColor(option),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10)),
                        child: Text(tr('Mark as {0}{1}',
                            [option[0].toUpperCase(), option.substring(1)])),
                      ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
