import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/features/business/domain/settlement.dart';

String rupees(double v) => tr('Rs.{0}', [amount(v)]);

/// A shop's statement: who owes whom, how that was reached, and every
/// order and payment behind it. Shared by the seller and admin screens.
class StatementView extends StatelessWidget {
  final SettlementStatement statement;

  /// Whether the reader is the shop itself ("you") or the admin.
  final bool forSeller;

  const StatementView(
      {super.key, required this.statement, required this.forSeller});

  @override
  Widget build(BuildContext context) {
    final s = statement.summary;
    // Whole sentences: word order differs between the languages.
    final headline = s.balance > 0
        ? (forSeller
            ? tr('Platform owes you')
            : tr('Platform owes {0}', [statement.shopName]))
        : s.balance < 0
            ? (forSeller
                ? tr('You owe the platform')
                : tr('{0} owes the platform', [statement.shopName]))
            : tr('All settled');
    final color = s.balance == 0
        ? AppColors.success
        : (s.balance > 0) == forSeller
            ? AppColors.success
            : AppColors.error;
    final dates = S.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(children: [
              Text(headline, style: TextStyle(color: AppColors.muted)),
              Text(rupees(s.balance.abs()),
                  key: const ValueKey('settlement-balance'),
                  style: TextStyle(
                      fontSize: AppText.brand,
                      fontWeight: FontWeight.bold,
                      color: color)),
              if (s.pendingEarnings > 0)
                Text(
                    tr('{0} more once open orders are delivered',
                        [rupees(s.pendingEarnings)]),
                    style: TextStyle(
                        fontSize: AppText.small, color: AppColors.muted)),
            ]),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              _row(tr('Items sold ({0} orders)', [s.settledOrders]),
                  rupees(s.grossSales)),
              _row(tr('Shop discounts'), '- ${rupees(s.sellerDiscounts)}'),
              _row(
                  tr('Commission ({0}%)',
                      [s.commissionRate.toStringAsFixed(0)]),
                  '- ${rupees(s.commission)}'),
              _row(tr('Delivery fees'), rupees(s.deliveryFees)),
              const Divider(),
              _row(tr('Earned'), rupees(s.earnings), bold: true),
              _row(tr('Cash already collected on delivery'),
                  '- ${rupees(s.collectedBySeller)}'),
              _row(tr('Paid to shop'), '- ${rupees(s.paidToSeller)}'),
              _row(tr('Received from shop'), rupees(s.receivedFromSeller)),
            ]),
          ),
        ),
        if (statement.payouts.isNotEmpty) ...[
          _heading(tr('Payments')),
          for (final p in statement.payouts)
            Card(
              margin: const EdgeInsets.only(bottom: AppSpace.sm),
              child: ListTile(
                dense: true,
                leading: Icon(p.toSeller
                    ? Icons.north_east_outlined
                    : Icons.south_west_outlined),
                title: Text(
                    '${p.toSeller ? tr('Paid to shop') : tr('Received from shop')} · ${tr(payoutMethods[p.method] ?? p.method)}'),
                subtitle: Text([
                  if (p.createdAt != null) dates.day(p.createdAt!.toLocal()),
                  if (p.reference.isNotEmpty) p.reference,
                ].join(' · ')),
                trailing: Text(rupees(p.amount.abs())),
              ),
            ),
        ],
        _heading(tr('Delivered orders')),
        if (statement.entries.isEmpty)
          Text(tr('Nothing yet. Orders appear once delivered and paid.'),
              style: TextStyle(color: AppColors.muted)),
        for (final e in statement.entries)
          Card(
            margin: const EdgeInsets.only(bottom: AppSpace.sm),
            child: ListTile(
              dense: true,
              title: Text(tr('Order {0}', [shortOrderId(e.orderId)])),
              subtitle: Text([
                tr('Earned {0}', [rupees(e.earning)]),
                e.collectedBySeller ? tr('cash with shop') : tr('paid online'),
                if (e.settledAt != null) dates.day(e.settledAt!.toLocal()),
              ].join(' · ')),
              trailing: Text(
                  '${e.balanceChange >= 0 ? '+' : '-'}${rupees(e.balanceChange.abs())}',
                  style: TextStyle(
                      color: e.balanceChange >= 0
                          ? AppColors.success
                          : AppColors.error)),
            ),
          ),
      ],
    );
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
        child: Text(text,
            style: const TextStyle(
                fontFamily: AppText.headingFamily,
                fontFamilyFallback: AppText.headingFallback,
                fontSize: AppText.subtitle,
                fontWeight: FontWeight.bold)),
      );

  Widget _row(String label, String value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
                child: Text(label,
                    style:
                        TextStyle(fontWeight: bold ? FontWeight.bold : null))),
            Text(value,
                style: TextStyle(fontWeight: bold ? FontWeight.bold : null)),
          ],
        ),
      );
}
