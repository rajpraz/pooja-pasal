import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';

/// How long a sale can run, as offered in the sheet.
const flashSaleDurations = [
  Duration(hours: 6),
  Duration(days: 1),
  Duration(days: 3),
  Duration(days: 7),
];

String flashSaleDurationLabel(Duration d) => d.inHours < 24
    ? tr('{0} hours', [d.inHours])
    : d.inDays == 1
        ? tr('1 day')
        : tr('{0} days', [d.inDays]);

/// Starts, changes or ends a flash sale on one of the seller's products.
/// Buyers who saved the product hear about a real drop.
Future<void> showFlashSaleSheet(
    BuildContext context, WidgetRef ref, Product product) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _FlashSaleSheet(product: product),
  );
}

class _FlashSaleSheet extends ConsumerStatefulWidget {
  final Product product;
  const _FlashSaleSheet({required this.product});

  @override
  ConsumerState<_FlashSaleSheet> createState() => _FlashSaleSheetState();
}

class _FlashSaleSheetState extends ConsumerState<_FlashSaleSheet> {
  late final TextEditingController _price = TextEditingController(
      text: widget.product.onSale
          ? widget.product.price.toStringAsFixed(0)
          : (widget.product.regularPrice * 0.9)
              .floorToDouble()
              .toStringAsFixed(0));
  Duration _duration = const Duration(days: 1);
  bool _busy = false;

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  double? get _salePrice => double.tryParse(_price.text.trim());

  String? get _problem {
    final price = _salePrice;
    if (price == null || price <= 0) return tr('Enter the sale price');
    if (price >= widget.product.regularPrice) {
      return tr('The sale price must be lower than the regular price.');
    }
    return null;
  }

  Future<void> _run(
      Future<void> Function(ApiClient api) call, String done) async {
    setState(() => _busy = true);
    final api = ref.read(apiClientProvider);
    try {
      await call(api);
      api.notifyChanged(const [ApiTopics.products]);
      if (!mounted) return;
      Navigator.pop(context);
      showMessage(context, done);
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final product = widget.product;
    final price = _salePrice;
    final off = price == null || product.regularPrice <= 0
        ? 0
        : ((1 - price / product.regularPrice) * 100).round();
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page,
          MediaQuery.viewInsetsOf(context).bottom + AppSpace.lg),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tr('Flash sale'),
                style: AppText.heading(20, color: colors.text)),
            const SizedBox(height: AppSpace.xs),
            Text(
                tr('{0} · regular price Rs.{1}',
                    [product.name, amount(product.regularPrice)]),
                style: TextStyle(color: colors.muted)),
            const SizedBox(height: AppSpace.lg),
            TextField(
              key: const ValueKey('sale-price'),
              controller: _price,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: tr('Sale price (Rs.)'),
                helperText:
                    _problem == null && off > 0 ? tr('{0}% off', [off]) : null,
                errorText: _price.text.isEmpty ? null : _problem,
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            Text(tr('Runs for'),
                style:
                    TextStyle(fontWeight: FontWeight.w600, color: colors.text)),
            const SizedBox(height: AppSpace.sm),
            Wrap(
              spacing: AppSpace.sm,
              runSpacing: AppSpace.sm,
              children: [
                for (final d in flashSaleDurations)
                  ChoiceChip(
                    key: ValueKey('sale-for-${d.inHours}'),
                    label: Text(flashSaleDurationLabel(d)),
                    selected: _duration == d,
                    onSelected: (_) => setState(() => _duration = d),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
                tr('Buyers who saved this item are told about the lower price.'),
                style: TextStyle(fontSize: AppText.small, color: colors.muted)),
            const SizedBox(height: AppSpace.lg),
            FilledButton.icon(
              key: const ValueKey('sale-start'),
              onPressed: _busy || _problem != null
                  ? null
                  : () => _run(
                      (api) => api.post('/seller/products/${product.id}/sale', {
                            'salePrice': _salePrice,
                            'endsAt': DateTime.now()
                                .add(_duration)
                                .toUtc()
                                .toIso8601String(),
                          }),
                      tr('Flash sale started')),
              icon: const Icon(Icons.local_fire_department_outlined),
              label:
                  Text(product.onSale ? tr('Update sale') : tr('Start sale')),
            ),
            if (product.onSale)
              TextButton(
                key: const ValueKey('sale-end'),
                onPressed: _busy
                    ? null
                    : () => _run(
                        (api) =>
                            api.delete('/seller/products/${product.id}/sale'),
                        tr('Sale ended')),
                child: Text(tr('End sale now')),
              ),
          ],
        ),
      ),
    );
  }
}
