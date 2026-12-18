// Checkout: coupon, payment, summary, gift and points sections.
import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/cart/domain/entities/cart_item.dart';
import 'package:pooja_pasal/features/checkout/domain/checkout_totals.dart';
import 'package:pooja_pasal/features/checkout/presentation/widgets/checkout_sections.dart';
import 'package:pooja_pasal/features/payments/domain/entities/payment_method.dart';

/// Coupon code entry: Apply while none is applied, Remove once one is.
class CouponField extends StatelessWidget {
  final TextEditingController controller;
  final String? appliedCode;
  final bool applying;
  final VoidCallback onApply;
  final VoidCallback onRemove;

  const CouponField({
    super.key,
    required this.controller,
    required this.applying,
    required this.onApply,
    required this.onRemove,
    this.appliedCode,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final applied = appliedCode != null;
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            enabled: !applied && !applying,
            textCapitalization: TextCapitalization.characters,
            onSubmitted: (_) => onApply(),
            decoration: InputDecoration(
                prefixIcon: const Icon(Icons.local_offer_outlined),
                hintText: s.couponHint),
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        if (applied)
          TextButton(onPressed: onRemove, child: Text(s.remove))
        else
          OutlinedButton(
            onPressed: applying ? null : onApply,
            child: applying
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text(s.apply),
          ),
      ],
    );
  }
}

/// One payment option; greyed out when the server doesn't offer it.
class PaymentMethodTile extends StatelessWidget {
  final PaymentMethod method;
  final bool selected;
  final bool enabled;
  final ValueChanged<PaymentMethod> onSelected;

  const PaymentMethodTile({
    super.key,
    required this.method,
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  (IconData, Color) get _look => switch (method) {
        PaymentMethod.khalti => (
            Icons.account_balance_wallet,
            AppColors.khaltiPurple
          ),
        PaymentMethod.esewa => (Icons.payments_outlined, AppColors.success),
        PaymentMethod.cod => (Icons.money, AppColors.muted),
      };

  @override
  Widget build(BuildContext context) {
    final (icon, color) = _look;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(
                color: selected ? AppColors.accent : AppColors.border,
                width: 1.4),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? () => onSelected(method) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                        color: color.withAlpha(30),
                        borderRadius: BorderRadius.circular(AppRadius.sm)),
                    child: Icon(icon, color: color, size: 20),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Text(
                        enabled
                            ? tr(method.label)
                            : tr('{0} (Unavailable)', [tr(method.label)]),
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: selected ? AppColors.accent : AppColors.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Subtotal, discounts, delivery and total.
class OrderSummaryCard extends StatelessWidget {
  final CheckoutTotals totals;
  final String? couponCode;
  final bool pickup;

  const OrderSummaryCard(
      {super.key, required this.totals, this.couponCode, this.pickup = false});

  Widget _row(String label, String value, {bool emphasised = false}) {
    final style = emphasised
        ? TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)
        : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(label,
                style: emphasised
                    ? const TextStyle(fontWeight: FontWeight.bold)
                    : null),
          ),
          Text(value, style: style),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    String money2(double v) =>
        s.isNepali ? s.money(v) : tr('Rs.{0}', [amount(v)]);
    return CheckoutCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.orderSummary,
              style: const TextStyle(
                  fontFamily: AppText.headingFamily,
                  fontFamilyFallback: AppText.headingFallback,
                  fontSize: AppText.subtitle,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: AppSpace.sm),
          _row(s.subtotal, money2(totals.subtotal)),
          if (totals.bundleDiscount > 0)
            _row(s.kitDiscount, '- ${money2(totals.bundleDiscount)}'),
          if (totals.discount > 0)
            _row(
                couponCode == null ? s.discount : '${s.discount} ($couponCode)',
                '- ${money2(totals.discount)}'),
          if (totals.pointsDiscount > 0)
            _row(tr('Punya points'), '- ${money2(totals.pointsDiscount)}'),
          _row(
              pickup ? s.storePickup : s.delivery,
              totals.deliveryFee == 0
                  ? s.deliveryFree
                  : s.isNepali
                      ? s.money(totals.deliveryFee)
                      : tr('Rs.{0}', [amount(totals.deliveryFee)])),
          if (totals.tax > 0) _row(tr('Tax'), money2(totals.tax)),
          const Divider(height: 18),
          _row(s.totalPayable, money2(totals.total), emphasised: true),
        ],
      ),
    );
  }
}

/// One line of the order being placed.
class CheckoutItemTile extends StatelessWidget {
  final CartItem item;

  const CheckoutItemTile({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: ProductImage(
            url: item.image,
            name: item.name,
            width: 48,
            height: 48,
            borderRadius: BorderRadius.circular(AppRadius.sm)),
        title: Text(item.name),
        subtitle: Text(tr('Qty: {0}', [item.qty])),
        trailing: Text(tr('Rs.{0}', [amount(item.subtotal)])),
      ),
    );
  }
}

/// "Send as a gift": the shop leaves prices out and adds the buyer's note.
class GiftOption extends StatelessWidget {
  final bool isGift;
  final TextEditingController messageController;
  final ValueChanged<bool> onChanged;

  const GiftOption(
      {super.key,
      required this.isGift,
      required this.messageController,
      required this.onChanged});

  @override
  Widget build(BuildContext context) {
    // A Material, not a coloured box: the switch row paints its tap ripple
    // on the nearest Material.
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
        child: Column(
          children: [
            SwitchListTile(
              key: const ValueKey('gift-switch'),
              contentPadding: EdgeInsets.zero,
              secondary: Icon(Icons.card_giftcard_rounded,
                  color: AppColors.accentStrong),
              title: Text(tr('Send as a gift'),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                  tr(
                      'For family or friends: no prices in the box, and your note inside.'),
                  style: TextStyle(
                      fontSize: AppText.small, color: AppColors.muted)),
              value: isGift,
              onChanged: onChanged,
            ),
            if (isGift)
              Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 10),
                child: TextField(
                  key: const ValueKey('gift-message'),
                  controller: messageController,
                  maxLength: 300,
                  maxLines: 3,
                  minLines: 2,
                  decoration: InputDecoration(
                      hintText: tr('A note for them (optional)')),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Use your Punya points" at checkout: shown once the buyer has some.
class PointsOption extends StatelessWidget {
  final int balance;

  /// The most this order can take (20% of the items, at most the balance).
  final int usable;
  final bool using;
  final ValueChanged<bool> onChanged;

  const PointsOption(
      {super.key,
      required this.balance,
      required this.usable,
      required this.using,
      required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: AppCard.decoration(context: context),
      child: SwitchListTile(
        key: const ValueKey('use-points'),
        secondary: Icon(Icons.stars_rounded, color: colors.accentStrong),
        title: Text(usable > 0
            ? tr('Use {0} Punya points', [usable])
            : tr('Punya points')),
        subtitle: Text(usable > 0
            ? tr('Save Rs.{0} · you have {1}', [usable, balance])
            : tr('You have {0}. Points can pay up to 20% of the items.',
                [balance])),
        value: using && usable > 0,
        onChanged: usable > 0 ? onChanged : null,
      ),
    );
  }
}
