import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/features/admin/shared/admin_ui.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/orders/domain/order_labels.dart';

/// An order as a row: buyer, when, items and amount, and its status.
/// Shared by the dashboard and the orders list.
class AdminOrderRow extends StatelessWidget {
  final PoojaOrder order;
  final bool dense;

  const AdminOrderRow({super.key, required this.order, this.dense = false});

  @override
  Widget build(BuildContext context) {
    final buyer = order.customerName.trim().isEmpty
        ? tr('Guest buyer')
        : order.customerName.trim();
    final shortId = shortOrderId(order.id);
    final color = orderStatusColor(order.status);
    return InkWell(
      onTap: () => context.push(RouteNames.adminOrderDetailPath(order.id)),
      child: Padding(
        padding:
            EdgeInsets.symmetric(horizontal: 14, vertical: dense ? 11 : 14),
        child: Row(
          children: [
            InitialAvatar(name: buyer, size: 40),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(buyer,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontWeight: FontWeight.w600, color: AppColors.text)),
                  const SizedBox(height: AppSpace.xxs),
                  Text(
                      [
                        '#$shortId',
                        order.items.length == 1
                            ? tr('1 item')
                            : tr('{0} items', [order.items.length]),
                        if (order.createdAt != null) timeAgo(order.createdAt),
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: AppColors.muted, fontSize: AppText.small)),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(formatRs(order.totalAmount),
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: AppColors.text)),
                const SizedBox(height: AppSpace.xs),
                StatusPill(
                    label:
                        orderStatusLabel(order.status, pickup: order.isPickup),
                    color: color),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
