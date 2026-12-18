import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/business/domain/shop_coupon.dart';
import 'package:pooja_pasal/features/business/presentation/business_providers.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// The shop's own coupons: create, pause, edit and delete.
class SellerCouponsPage extends ConsumerWidget {
  const SellerCouponsPage({super.key});

  Future<void> _edit(BuildContext context, [ShopCoupon? coupon]) =>
      showDialog<void>(
          context: context, builder: (_) => _CouponDialog(existing: coupon));

  Future<void> _run(
      BuildContext context, Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyErrorMessage(e));
    }
  }

  Future<void> _delete(
      BuildContext context, WidgetRef ref, ShopCoupon coupon) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Delete {0}?', [coupon.code])),
        content: Text(tr('Buyers will no longer be able to use it.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(tr('Delete'))),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _run(context,
        () => ref.read(businessDataSourceProvider).deleteCoupon(coupon.id));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coupons = ref.watch(sellerCouponsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('My Coupons'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        icon: const Icon(Icons.add),
        label: Text(tr('New coupon')),
      ),
      body: Refreshable(
          onRefresh: () => ref.refresh(sellerCouponsProvider.future),
          child: coupons.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(
                title: tr('Could not load coupons'),
                error: e,
                onRetry: () => ref.invalidate(sellerCouponsProvider)),
            data: (list) => list.isEmpty
                ? Center(
                    child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                        tr('No coupons yet. A coupon applies only to your products, and your shop pays for the discount.'),
                        textAlign: TextAlign.center),
                  ))
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    children: [
                      for (final coupon in list)
                        Card(
                          child: ListTile(
                            onTap: () => _edit(context, coupon),
                            title: Text(coupon.code,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                            subtitle: Text([
                              coupon.terms,
                              coupon.usageLimit == null
                                  ? tr('Used {0} times', [coupon.usedCount])
                                  : tr('Used {0} of {1}',
                                      [coupon.usedCount, coupon.usageLimit]),
                              if (coupon.isExpiredOn(DateTime.now()))
                                tr('Expired'),
                            ].join('\n')),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Switch(
                                  value: coupon.isActive,
                                  onChanged: (v) => _run(
                                      context,
                                      () => ref
                                          .read(businessDataSourceProvider)
                                          .setCouponActive(coupon.id, v)),
                                ),
                                IconButton(
                                  tooltip: tr('Delete {0}', [coupon.code]),
                                  icon: Icon(Icons.delete_outline,
                                      color: AppColors.error),
                                  onPressed: () =>
                                      _delete(context, ref, coupon),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          )),
    );
  }
}

class _CouponDialog extends ConsumerStatefulWidget {
  final ShopCoupon? existing;

  const _CouponDialog({this.existing});

  @override
  ConsumerState<_CouponDialog> createState() => _CouponDialogState();
}

class _CouponDialogState extends ConsumerState<_CouponDialog> {
  late final _code = TextEditingController(text: widget.existing?.code ?? '');
  late final _value =
      TextEditingController(text: _number(widget.existing?.value));
  late final _minimum =
      TextEditingController(text: _number(widget.existing?.minimumOrderAmount));
  late final _limit = TextEditingController(
      text: widget.existing?.usageLimit?.toString() ?? '');
  late String _type = widget.existing?.type ?? 'percentage';

  /// Days from today the coupon stays valid (new or extended coupons).
  int? _days;
  bool _saving = false;
  String? _error;

  static String _number(double? v) =>
      v == null || v == 0 ? '' : v.toStringAsFixed(0);

  @override
  void initState() {
    super.initState();
    if (widget.existing == null) _days = 30;
  }

  @override
  void dispose() {
    for (final c in [_code, _value, _minimum, _limit]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final value = double.tryParse(_value.text.trim()) ?? 0;
    final code = _code.text.trim().toUpperCase();
    final problem = !RegExp(r'^[A-Z0-9_-]+$').hasMatch(code)
        ? tr('Code can use letters, numbers, - and _ only')
        : value <= 0
            ? tr('Enter how much the coupon takes off')
            : _type == 'percentage' && value > 90
                ? tr('A percentage coupon can be at most 90%')
                : null;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final existing = widget.existing;
    final now = DateTime.now();
    final days = _days;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(businessDataSourceProvider).saveCoupon(ShopCoupon(
            id: existing?.id ?? '',
            code: code,
            type: _type,
            value: value,
            minimumOrderAmount: double.tryParse(_minimum.text.trim()) ?? 0,
            maximumDiscount: existing?.maximumDiscount,
            usageLimit: int.tryParse(_limit.text.trim()),
            startDate: existing?.startDate ?? now,
            expiryDate: days == null
                ? existing?.expiryDate
                : now.add(Duration(days: days)),
            isActive: existing?.isActive ?? true,
          ));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title:
          Text(widget.existing == null ? tr('New coupon') : tr('Edit coupon')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const ValueKey('coupon-code'),
              controller: _code,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: tr('Code')),
            ),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: InputDecoration(labelText: tr('Type')),
              items: [
                DropdownMenuItem(
                    value: 'percentage', child: Text(tr('Percentage off'))),
                DropdownMenuItem(value: 'fixed', child: Text(tr('Rupees off'))),
              ],
              onChanged: (v) => setState(() => _type = v ?? 'percentage'),
            ),
            TextField(
              key: const ValueKey('coupon-value'),
              controller: _value,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                  labelText: _type == 'percentage'
                      ? tr('Percent off')
                      : tr('Rupees off')),
            ),
            TextField(
              controller: _minimum,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                  labelText: tr('Minimum order (Rs., optional)')),
            ),
            TextField(
              controller: _limit,
              keyboardType: TextInputType.number,
              decoration:
                  InputDecoration(labelText: tr('Total uses (optional)')),
            ),
            DropdownButtonFormField<int?>(
              initialValue: _days,
              decoration: InputDecoration(labelText: tr('Valid for')),
              items: [
                if (widget.existing != null)
                  DropdownMenuItem(child: Text(tr('Keep current end date'))),
                for (final d in const [7, 15, 30, 90])
                  DropdownMenuItem(
                      value: d, child: Text(tr('{0} days from now', [d]))),
              ],
              onChanged: (v) => setState(() => _days = v),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_error!, style: TextStyle(color: AppColors.error)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
        FilledButton(
            onPressed: _saving ? null : _save, child: Text(tr('Save'))),
      ],
    );
  }
}
