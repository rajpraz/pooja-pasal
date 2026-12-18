import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/orders/domain/order_labels.dart';
import 'package:pooja_pasal/features/orders/presentation/providers/order_providers.dart';
import 'package:pooja_pasal/features/orders/presentation/widgets/delivery_tracking_card.dart';
import 'package:pooja_pasal/features/orders/presentation/widgets/puja_date_info.dart';
import 'package:pooja_pasal/features/orders/presentation/widgets/reorder_action.dart';
import 'package:pooja_pasal/features/orders/presentation/widgets/retry_payment_action.dart';
import 'package:pooja_pasal/features/orders/presentation/widgets/shop_parts_card.dart';
import 'package:pooja_pasal/features/reviews/presentation/widgets/review_dialog.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

class TrackOrderStep {
  final String title;
  final bool done;
  final bool isCurrent;
  final DateTime? timestamp;

  const TrackOrderStep(
      {required this.title,
      this.done = false,
      this.isCurrent = false,
      this.timestamp});
}

/// The API's state machine (`Order::TRANSITIONS`) only supports these
/// statuses — deliberately does NOT include an "out for delivery" step,
/// since the backend has no such status and inventing one client-side
/// would show a step that never really completes.
const _forwardStatuses = [
  'pending',
  'confirmed',
  'processing',
  'shipped',
  'delivered'
];
Map<String, String> _forwardTitles(bool pickup) => {
      'pending': tr('Order Placed'),
      'confirmed': tr('Order Confirmed'),
      'processing': tr('Preparing'),
      'shipped': pickup ? tr('Ready for Pickup') : tr('Order Shipped'),
      'delivered': pickup ? tr('Collected') : tr('Delivered'),
    };

List<TrackOrderStep> _stepsForOrder(PoojaOrder order) {
  DateTime? timestampFor(String status) {
    for (final entry in order.statusHistory) {
      if (entry.status == status) return entry.timestamp;
    }
    return null;
  }

  if (order.status == 'cancelled') {
    return [
      TrackOrderStep(
          title: tr('Order Placed'), done: true, timestamp: order.createdAt),
      TrackOrderStep(
          title: tr('Cancelled'),
          done: true,
          isCurrent: true,
          timestamp: timestampFor('cancelled')),
    ];
  }
  if (order.status == 'returned' || order.status == 'refunded') {
    return [
      TrackOrderStep(
          title: tr('Delivered'),
          done: true,
          timestamp: timestampFor('delivered')),
      TrackOrderStep(
          title: order.status == 'refunded'
              ? tr('Refunded')
              : tr('Return Requested'),
          done: true,
          isCurrent: true,
          timestamp: timestampFor(order.status)),
    ];
  }

  final currentIndex = _forwardStatuses
      .indexOf(order.status)
      .clamp(0, _forwardStatuses.length - 1);
  return [
    for (int i = 0; i < _forwardStatuses.length; i++)
      TrackOrderStep(
        title: _forwardTitles(order.isPickup)[_forwardStatuses[i]]!,
        done: i <= currentIndex,
        isCurrent: i == currentIndex,
        timestamp: i == 0
            ? (timestampFor(_forwardStatuses[i]) ?? order.createdAt)
            : timestampFor(_forwardStatuses[i]),
      ),
  ];
}

class TrackOrderPage extends ConsumerWidget {
  final String orderId;

  const TrackOrderPage({super.key, required this.orderId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orderAsync = ref.watch(orderProvider(orderId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(tr('Order Tracking'))),
      body: Refreshable(
          onRefresh: () async {
            ref.invalidate(orderProvider(orderId));
          },
          child: orderAsync.when(
            loading: () => const LoadingView(),
            error: (err, st) => ErrorView(
                title: tr('Could not load order'),
                error: err,
                onRetry: () => ref.invalidate(orderProvider(orderId))),
            data: (order) {
              if (order == null) {
                return Center(child: Text(tr('Order not found')));
              }
              return _OrderTrackBody(order: order);
            },
          )),
    );
  }
}

class _OrderTrackBody extends ConsumerWidget {
  final PoojaOrder order;
  const _OrderTrackBody({required this.order});

  Future<void> _confirmCancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Cancel this order?')),
        content: Text(tr(
            'This can\'t be undone. Any stock reserved for it will be released.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Keep Order'))),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('Cancel Order'),
                style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(orderControllerProvider.notifier).cancelOrder(order.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('Order cancelled.'))));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    }
  }

  /// Asks why, then moves the delivered order to `returned` (the API
  /// restocks it and lets the seller and admin know).
  Future<void> _requestReturn(BuildContext context, WidgetRef ref) async {
    final reason = TextEditingController();
    final reasons = returnReasons;
    String? picked;
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setState) => AlertDialog(
          title: Text(tr('Request a return?')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('What went wrong?')),
                const SizedBox(height: AppSpace.sm),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final r in reasons)
                      ChoiceChip(
                        key: ValueKey('return-reason-${reasons.indexOf(r)}'),
                        label: Text(r),
                        selected: picked == r,
                        onSelected: (_) => setState(() => picked = r),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpace.sm),
                TextField(
                  key: const ValueKey('return-details'),
                  controller: reason,
                  maxLines: 3,
                  maxLength: 400,
                  decoration:
                      InputDecoration(hintText: tr('Tell us more (optional)')),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(tr('Not now'))),
            TextButton(
                key: const ValueKey('return-submit'),
                onPressed: picked == null
                    ? null
                    : () => Navigator.pop(dialogContext, true),
                child: Text(tr('Request Return'))),
          ],
        ),
      ),
    );
    final details = reason.text.trim();
    final note = picked == null
        ? details
        : details.isEmpty
            ? picked!
            : '${picked!}: $details';
    reason.dispose();
    if (submitted != true || !context.mounted) return;
    try {
      await ref.read(orderControllerProvider.notifier).updateStatus(
            orderId: order.id,
            status: 'returned',
            note: note.isEmpty ? tr('Return requested by buyer') : note,
          );
      if (context.mounted) {
        showMessage(
            context, tr('Return requested. The seller will be in touch.'));
      }
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyErrorMessage(e));
    }
  }

  /// A product can be reviewed once the shop that sold it delivered.
  bool _delivered(OrderItem item) =>
      (order.shops
              .where((shop) => shop.sellerId == item.sellerId)
              .firstOrNull
              ?.status ??
          order.status) ==
      'delivered';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final steps = _stepsForOrder(order);
    final placedOn = order.createdAt == null
        ? ''
        : tr('Placed on {0}', [formatMoment(order.createdAt)]);
    // Matches the API's OrderService: a buyer may only cancel while the
    // order is still pending (before a seller starts fulfilling it) — the
    // backend rejects any other attempt, so the button is hidden rather
    // than offered and failed.
    final canCancel = order.status == 'pending' &&
        order.shops.every(
            (shop) => const {'pending', 'cancelled'}.contains(shop.status));
    // Returns open once the order is delivered (OrderService allows the
    // buyer `delivered → returned` only).
    final canReturn = order.status == 'delivered';

    Widget detail(String label, String value, {bool strong = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 96,
                child: Text(label,
                    style: TextStyle(
                        fontSize: AppText.bodySmall, color: AppColors.muted)),
              ),
              Expanded(
                child: Text(value,
                    style: TextStyle(
                        fontSize: AppText.bodySmall,
                        fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
                        color: AppColors.text)),
              ),
            ],
          ),
        );
    final tone = orderStatusTone(order.status);
    final timeline = Container(
      padding: const EdgeInsets.fromLTRB(
          AppSpace.lg, AppSpace.xl, AppSpace.lg, AppSpace.xs),
      decoration: AppCard.decoration(),
      child: Column(
        children: [
          for (int i = 0; i < steps.length; i++)
            _buildStep(steps[i], i == steps.length - 1),
        ],
      ),
    );
    final money = Container(
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: AppCard.decoration(),
      child: Column(
        children: [
          detail(tr('Total'), tr('Rs.{0}', [amount(order.amountDue)]),
              strong: true),
          // How the total adds up, so a fee is never a surprise.
          detail(
              tr('Made of'),
              [
                tr('Items Rs.{0}', [amount(order.subtotal)]),
                if (order.bundleDiscount > 0)
                  tr('Kit discount −Rs.{0}', [amount(order.bundleDiscount)]),
                if (order.discount > 0)
                  tr('{0} −Rs.{1}', [
                    order.couponCode == null
                        ? tr('Discount')
                        : tr('Coupon {0}', [order.couponCode]),
                    amount(order.discount)
                  ]),
                if (order.pointsUsed > 0)
                  tr('Punya points −Rs.{0}', [order.pointsUsed]),
                order.isPickup
                    ? tr('Store pickup (free)')
                    : tr('Delivery Rs.{0}', [amount(order.deliveryFee)]),
              ].join(' · ')),
          detail(
              tr('Payment'),
              '${paymentMethodLabel(order.paymentMethod)} · '
              '${paymentStatusLabel(order.paymentMethod, order.paymentStatus)}'),
          detail(order.isPickup ? tr('Pickup') : tr('Deliver to'),
              order.isPickup ? tr('From the shop') : order.shippingAddress),
          if (order.deliverySlot case final slot?)
            detail(tr('Arrives'), deliverySlotLabel(slot)),
          if (order.isGift)
            detail(
                tr('Gift'),
                order.giftMessage.isEmpty
                    ? tr('Sent as a gift, without prices')
                    : '"${order.giftMessage}"'),
        ],
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(
          AppSpace.page, AppSpace.lg, AppSpace.page, AppSpace.xxxl),
      children: [
        // ---- Where it is, in words.
        Container(
          key: const ValueKey('order-status-card'),
          padding: const EdgeInsets.all(AppSpace.lg),
          decoration: AppCard.decoration(
              color: tone.withValues(alpha: 0.08),
              borderColor: tone.withValues(alpha: 0.25)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(tr('Order #{0}', [shortOrderId(order.id)]),
                        style: TextStyle(
                            fontSize: AppText.small,
                            fontWeight: FontWeight.w600,
                            color: AppColors.muted)),
                  ),
                  StatusChip(
                      label: orderStatusLabel(order.status,
                          pickup: order.isPickup),
                      color: tone),
                ],
              ),
              const SizedBox(height: AppSpace.sm),
              Text(orderStatusMessage(order.status, pickup: order.isPickup),
                  style: TextStyle(
                      fontFamily: AppText.headingFamily,
                      fontFamilyFallback: AppText.headingFallback,
                      fontSize: AppText.title,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text)),
              if (placedOn.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xs),
                Text(placedOn,
                    style: TextStyle(
                        color: AppColors.muted, fontSize: AppText.small)),
              ],
            ],
          ),
        ),
        PujaDateInfo(order: order),
        const SizedBox(height: AppSpace.lg),

        // ---- The steps, and the money and address: side by side on a
        // tablet, stacked on a phone.
        if (MediaQuery.sizeOf(context).width >= 600)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: timeline),
              const SizedBox(width: AppSpace.lg),
              Expanded(child: money),
            ],
          )
        else ...[
          timeline,
          const SizedBox(height: AppSpace.lg),
          money,
        ],
        const SizedBox(height: AppSpace.md),
        if (isStuckOnlinePayment(order)) ...[
          RetryPaymentButton(order: order),
          const SizedBox(height: AppSpace.sm),
        ],
        Row(
          children: [
            if (canCancel)
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _confirmCancel(context, ref),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error),
                  child: Text(tr('Cancel Order')),
                ),
              ),
            if (canCancel) const SizedBox(width: AppSpace.sm),
            if (canReturn)
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _requestReturn(context, ref),
                  child: Text(tr('Request Return')),
                ),
              ),
            if (canReturn) const SizedBox(width: AppSpace.sm),
            Expanded(
              child: OutlinedButton(
                onPressed: () => reorder(context, ref, order),
                child: Text(tr('Reorder')),
              ),
            ),
          ],
        ),
        DeliveryTrackingCard(order: order),
        if (order.shops.isNotEmpty) ShopPartsCard(order: order),
        const SizedBox(height: AppSpace.xl),
        Text(tr('Items'),
            style: const TextStyle(
                fontFamily: AppText.headingFamily,
                fontFamilyFallback: AppText.headingFallback,
                fontSize: AppText.subtitle,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: AppSpace.sm),
        for (final item in order.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text('${item.name} × ${item.qty}')),
                Text(tr('Rs.{0}', [amount(item.price * item.qty)])),
                if (_delivered(item)) ...[
                  const SizedBox(width: AppSpace.sm),
                  TextButton(
                    onPressed: () => showReviewDialog(context, ref,
                        orderId: order.id, item: item),
                    child: Text(tr('Review')),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  static Set<String> get _negativeTitles =>
      {tr('Cancelled'), tr('Return Requested'), tr('Refunded')};

  Widget _buildStep(TrackOrderStep step, bool isLast) {
    final isNegative = _negativeTitles.contains(step.title);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: step.done
                      ? (isNegative ? AppColors.error : AppColors.success)
                      : AppColors.border,
                ),
                child: step.done
                    ? Icon(isNegative ? Icons.close : Icons.check,
                        size: 14, color: Colors.white)
                    : null,
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 3,
                    color: step.done ? AppColors.success : AppColors.border,
                  ),
                ),
            ],
          ),
          const SizedBox(width: AppSpace.lg),
          Padding(
            padding: const EdgeInsets.only(bottom: 26.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.title,
                  style: TextStyle(
                    fontSize: AppText.body,
                    fontWeight: FontWeight.w600,
                    color: step.done ? AppColors.text : AppColors.muted,
                  ),
                ),
                if (step.timestamp != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(formatMoment(step.timestamp),
                        style: TextStyle(
                            fontSize: AppText.caption, color: AppColors.muted)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Why a buyer returns an order; the first part of the note the shop and
/// admin see.
List<String> get returnReasons => [
      tr('Damaged'),
      tr('Wrong item'),
      tr('Missing item'),
      tr('Poor quality'),
      tr('Other'),
    ];
