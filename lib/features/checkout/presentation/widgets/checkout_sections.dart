import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/cart/domain/entities/cart_item.dart';
import 'package:pooja_pasal/features/checkout/domain/checkout_quote.dart';
import 'package:pooja_pasal/features/checkout/domain/checkout_totals.dart';
import 'package:pooja_pasal/features/payments/domain/entities/payment_method.dart';

/// The building blocks of the checkout page. All presentational: the page
/// owns the state and passes values and callbacks down.

/// A titled checkout section.
class CheckoutSection extends StatelessWidget {
  final String title;
  final Widget child;

  const CheckoutSection({super.key, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontFamily: AppText.headingFamily,
                  fontFamilyFallback: AppText.headingFallback,
                  fontSize: AppText.subtitle,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

/// Bordered surface every checkout card sits on.
class _CheckoutCard extends StatelessWidget {
  final Widget child;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;

  const _CheckoutCard({
    required this.child,
    this.borderColor,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: borderColor ?? AppColors.border),
      ),
      child: child,
    );
  }
}

/// Where the order goes: the chosen address, a detecting spinner, or why
/// detection failed (with a retry).
class DeliveryAddressCard extends StatelessWidget {
  final String address;
  final String? label;
  final bool locating;
  final String? error;
  final VoidCallback onChange;
  final VoidCallback onRetry;

  const DeliveryAddressCard({
    super.key,
    required this.address,
    required this.locating,
    required this.onChange,
    required this.onRetry,
    this.label,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = error != null;
    return _CheckoutCard(
      borderColor: hasError ? AppColors.error : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                  hasError
                      ? Icons.location_off_outlined
                      : Icons.location_on_outlined,
                  color: hasError ? AppColors.error : AppColors.accent),
              const SizedBox(width: 10),
              Expanded(
                child: locating
                    ? Row(
                        children: [
                          const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2)),
                          const SizedBox(width: 10),
                          // Shrinks on narrow phones next to "Change".
                          Flexible(
                            child: Text(tr('Detecting your location...'),
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (label != null && label!.isNotEmpty)
                            Text(tr(label!),
                                style: TextStyle(
                                    fontSize: AppText.caption,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.accentStrong)),
                          Text(
                            address.isEmpty
                                ? (error ?? tr('No address set'))
                                : address,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: hasError
                                    ? AppColors.error
                                    : AppColors.text),
                          ),
                        ],
                      ),
              ),
              TextButton(onPressed: onChange, child: Text(tr('Change'))),
            ],
          ),
          if (hasError && !locating)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 34),
              child: TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 16),
                label: Text(tr('Retry detection')),
                style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    alignment: Alignment.centerLeft),
              ),
            ),
        ],
      ),
    );
  }
}

/// Home delivery or pickup from the shop. Pickup is free and only offered
/// when every shop in the order allows it (the API decides).
class FulfilmentSelector extends StatelessWidget {
  final String value;
  final CheckoutQuote? quote;
  final ValueChanged<String> onChanged;

  /// Show only the chosen option on one line, with a Change button.
  final bool collapsed;
  final VoidCallback? onExpand;

  const FulfilmentSelector(
      {super.key,
      required this.value,
      required this.quote,
      required this.onChanged,
      this.collapsed = false,
      this.onExpand});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final shops = quote?.shops ?? const <QuoteShop>[];
    final pickupOk = quote?.pickupAvailable ?? false;
    final deliveryDetail = shops.length > 1
        ? shops
            .map((shop) => s.deliveryFromShop(
                shop.shopName,
                shop.deliveryFee == 0
                    ? s.deliveryFree
                    : s.money(shop.deliveryFee)))
            .join(' · ')
        : [
            if (quote != null)
              quote!.deliveryFee == 0 && value == 'delivery'
                  ? s.deliveryFree
                  : s.money(
                      shops.firstOrNull?.deliveryFee ?? quote!.deliveryFee),
            if (shops.length == 1 && shops.first.freeDeliveryThreshold > 0)
              s.freeDeliveryAbove(s.money(shops.first.freeDeliveryThreshold)),
          ].join(' · ');

    Widget option(String key, IconData icon, String title, String subtitle,
        {bool enabled = true}) {
      final selected = value == key;
      return Opacity(
        opacity: enabled ? 1 : 0.5,
        child: _CheckoutCard(
          borderColor: selected ? AppColors.accent : null,
          padding: EdgeInsets.zero,
          child: Material(
            type: MaterialType.transparency,
            child: ListTile(
              key: ValueKey('fulfilment-$key'),
              enabled: enabled,
              onTap: enabled ? () => onChanged(key) : null,
              leading: Icon(icon, color: AppColors.accent),
              title: Text(title,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: subtitle.isEmpty ? null : Text(subtitle),
              trailing: Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: selected ? AppColors.accent : AppColors.muted),
            ),
          ),
        ),
      );
    }

    if (collapsed) {
      final pickup = value == 'pickup';
      return _CheckoutCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          key: const ValueKey('fulfilment-summary'),
          leading: Icon(
              pickup
                  ? Icons.storefront_outlined
                  : Icons.local_shipping_outlined,
              color: AppColors.accent),
          title: Text(pickup ? s.storePickup : s.homeDelivery,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(pickup
              ? s.pickupFrom(shops.map((shop) => shop.pickupLabel).join(', '))
              : deliveryDetail),
          trailing: TextButton(onPressed: onExpand, child: Text(s.change)),
        ),
      );
    }
    return Column(
      children: [
        option('delivery', Icons.local_shipping_outlined, s.homeDelivery,
            deliveryDetail),
        const SizedBox(height: 8),
        option(
          'pickup',
          Icons.storefront_outlined,
          s.storePickup,
          pickupOk
              ? s.pickupFrom(shops.map((shop) => shop.pickupLabel).join(', '))
              : s.pickupNotOffered,
          enabled: pickupOk,
        ),
      ],
    );
  }
}

/// Warns, before the order is refused, about shops that don't deliver to
/// [city] — or that a city is needed to know.
class DeliveryAreaNotice extends StatelessWidget {
  final CheckoutQuote? quote;
  final String? city;

  const DeliveryAreaNotice(
      {super.key, required this.quote, required this.city});

  @override
  Widget build(BuildContext context) {
    final refusing = [
      for (final shop in quote?.shops ?? const <QuoteShop>[])
        if (!shop.deliversHere) shop.shopName
    ];
    final String? text = refusing.isNotEmpty
        ? tr('{0} does not deliver to {1}. Remove its items or choose pickup.',
            [refusing.join(', '), tr(city ?? '')])
        : (quote?.needsCity ?? false)
            ? tr('Choose your delivery city.')
            : null;
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(text, style: TextStyle(color: AppColors.error)),
    );
  }
}

/// "When is your puja?": an optional date the shop must deliver by, plus a
/// note to the shop. Warns when the date is sooner than normal delivery.
class PujaDateCard extends StatelessWidget {
  final DateTime? date;
  final DateTime today;
  final TextEditingController noteController;
  final VoidCallback onPick;
  final VoidCallback onClear;

  const PujaDateCard({
    super.key,
    required this.date,
    required this.today,
    required this.noteController,
    required this.onPick,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final picked = date;
    final daysAway = picked == null
        ? null
        : DateTime(picked.year, picked.month, picked.day)
            .difference(DateTime(today.year, today.month, today.day))
            .inDays;
    return _CheckoutCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.event_outlined, color: AppColors.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  picked == null ? s.noSpecificDate : s.neededBy(s.day(picked)),
                  key: const Key('puja-date-label'),
                  style: TextStyle(
                      fontWeight:
                          picked == null ? FontWeight.normal : FontWeight.w600,
                      color: picked == null ? AppColors.muted : AppColors.text),
                ),
              ),
              if (picked != null)
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: s.clearDate,
                  onPressed: onClear,
                ),
              TextButton(
                onPressed: onPick,
                child: Text(picked == null ? s.setDate : s.change),
              ),
            ],
          ),
          if (daysAway != null && daysAway <= 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                daysAway == 0 ? s.pujaToday : s.pujaTomorrow,
                style:
                    TextStyle(fontSize: AppText.small, color: AppColors.error),
              ),
            ),
          TextField(
            controller: noteController,
            maxLength: 500,
            maxLines: 2,
            minLines: 1,
            decoration: InputDecoration(
              isDense: true,
              labelText: s.noteToShop,
              hintText: s.noteHint,
              counterText: '',
            ),
          ),
        ],
      ),
    );
  }
}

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
        const SizedBox(width: 10),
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
                  const SizedBox(width: 12),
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
    return _CheckoutCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.orderSummary,
              style: const TextStyle(
                  fontFamily: AppText.headingFamily,
                  fontFamilyFallback: AppText.headingFallback,
                  fontSize: AppText.subtitle,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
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

/// A short problem message under the field it is about.
class FieldError extends StatelessWidget {
  final String? message;

  const FieldError(this.message, {super.key});

  @override
  Widget build(BuildContext context) {
    final text = message;
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 4),
      child: Row(children: [
        Icon(Icons.error_outline, size: 16, color: AppColors.error),
        const SizedBox(width: 6),
        Expanded(
            child: Text(text,
                style: TextStyle(
                    color: AppColors.error, fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

/// The part of the day the order should come: any time, or one slot.
class DeliverySlotPicker extends StatelessWidget {
  final String? value;
  final ValueChanged<String?> onChanged;

  const DeliverySlotPicker(
      {super.key, required this.value, required this.onChanged});

  static Map<String?, String> get labels => {
        null: tr('Any time'),
        'morning': tr('Morning 7–11'),
        'afternoon': tr('Afternoon 11–3'),
        'evening': tr('Evening 3–7'),
      };

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpace.sm,
      runSpacing: AppSpace.sm,
      children: [
        for (final MapEntry(key: slot, value: label) in labels.entries)
          ChoiceChip(
            key: ValueKey('slot-${slot ?? 'any'}'),
            label: Text(label),
            selected: value == slot,
            showCheckmark: false,
            onSelected: (_) => onChanged(slot),
          ),
      ],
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
