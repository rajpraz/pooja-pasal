import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/barcode_scan_page.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/core/widgets/open_link.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/business/domain/counter_sale.dart';
import 'package:pooja_pasal/features/business/presentation/business_providers.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

String _rs(double v) => tr('Rs.{0}', [amount(v)]);

/// The counter book: what was sold to walk-in customers. Recording a sale
/// here takes the items out of online stock.
class CounterSalesPage extends ConsumerWidget {
  const CounterSalesPage({super.key});

  Future<void> _void(
      BuildContext context, WidgetRef ref, CounterSale sale) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Void this sale?')),
        content:
            Text(tr('{0}\nThe items go back into stock.', [sale.itemsLabel])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Keep'))),
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(tr('Void sale'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(businessDataSourceProvider).voidSale(sale.id);
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = ref.watch(counterBookProvider);
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Counter Sales'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const NewCounterSalePage())),
        icon: const Icon(Icons.point_of_sale),
        label: Text(tr('New sale')),
      ),
      body: book.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
            title: tr('Could not load counter sales'),
            error: e,
            onRetry: () => ref.invalidate(counterBookProvider)),
        data: (data) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  _total(tr('Today'), data.today),
                  _total(tr('This month'), data.month),
                ]),
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            if (data.sales.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xxxl),
                child: EmptyView(
                  icon: Icons.point_of_sale_outlined,
                  title: tr('No counter sales yet'),
                  subtitle: tr(
                      'Record walk-in sales so your online stock stays correct.'),
                ),
              ),
            for (final sale in data.sales)
              Card(
                child: ListTile(
                  title: Text(sale.itemsLabel,
                      style: TextStyle(
                          decoration:
                              sale.voided ? TextDecoration.lineThrough : null)),
                  subtitle: Text([
                    tr(counterPaymentMethods[sale.paymentMethod] ??
                        sale.paymentMethod),
                    if (sale.customerName.isNotEmpty) sale.customerName,
                    if (sale.createdAt != null)
                      s.day(sale.createdAt!.toLocal()),
                    if (sale.voided) tr('Voided'),
                  ].join(' · ')),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(_rs(sale.total),
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    IconButton(
                      tooltip: tr('Bill'),
                      icon: const Icon(Icons.receipt_outlined),
                      onPressed: () => openPrintable(
                          context,
                          ref,
                          () => ref
                              .read(businessDataSourceProvider)
                              .saleBillUrl(sale.id)),
                    ),
                    if (!sale.voided)
                      IconButton(
                        tooltip: tr('Void sale'),
                        icon: const Icon(Icons.undo),
                        onPressed: () => _void(context, ref, sale),
                      ),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _total(String label, double value) => Expanded(
        child: Column(children: [
          Text(_rs(value),
              style: const TextStyle(
                  fontSize: AppText.number, fontWeight: FontWeight.bold)),
          Text(label, style: TextStyle(color: AppColors.muted)),
        ]),
      );
}

/// Rings up one sale: tap products to add them, adjust quantity or price,
/// pick how the customer paid.
class NewCounterSalePage extends ConsumerStatefulWidget {
  const NewCounterSalePage({super.key});

  @override
  ConsumerState<NewCounterSalePage> createState() => _NewCounterSalePageState();
}

class _NewCounterSalePageState extends ConsumerState<NewCounterSalePage> {
  final _lines = <String, CounterLine>{};
  final _customer = TextEditingController();
  final _search = TextEditingController();
  String _query = '';
  String _payment = 'cash';
  bool _saving = false;

  @override
  void dispose() {
    _customer.dispose();
    _search.dispose();
    super.dispose();
  }

  double get _total => _lines.values.fold(0, (sum, l) => sum + l.total);

  void _setQty(Product product, int qty) {
    if (qty > product.stock) {
      showMessage(context, tr('Only {0} in stock', [product.stock]));
      return;
    }
    setState(() {
      if (qty <= 0) {
        _lines.remove(product.id);
      } else {
        final line = _lines[product.id] ??
            CounterLine(
                productId: product.id,
                name: product.name,
                price: product.price);
        _lines[product.id] = line.copyWith(qty: qty);
      }
    });
  }

  /// Adds one of the product with this barcode, then clears the search so
  /// the next scan starts fresh.
  void _addByBarcode(String code) {
    final wanted = code.trim();
    if (wanted.isEmpty) return;
    final uid = ref.read(authRepositoryProvider).currentUser?.uid ?? '';
    final all = ref.read(sellerProductsProvider(uid)).value ?? const [];
    final product = all.where((p) => p.barcode == wanted).firstOrNull;
    if (product == null) {
      showMessage(context, tr('No product has barcode {0}', [wanted]));
      return;
    }
    if (product.stock <= 0) {
      showMessage(context, tr('{0} is sold out', [product.name]));
      return;
    }
    _setQty(product, (_lines[product.id]?.qty ?? 0) + 1);
    _search.clear();
    setState(() => _query = '');
  }

  /// Bargaining happens: the price of a line can be changed for this sale.
  Future<void> _changePrice(CounterLine line) async {
    var text = line.price.toStringAsFixed(0);
    final price = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Price for {0}', [line.name])),
        content: TextFormField(
          textInputAction: TextInputAction.done,
          initialValue: text,
          autofocus: true,
          keyboardType: TextInputType.number,
          onChanged: (v) => text = v,
          decoration: InputDecoration(prefixText: tr('Rs. ')),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(tr('Cancel'))),
          TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, double.tryParse(text.trim())),
              child: Text(tr('Set price'))),
        ],
      ),
    );
    if (price == null || price < 0 || !mounted) return;
    setState(() => _lines[line.productId] = line.copyWith(price: price));
  }

  Future<void> _record() async {
    setState(() => _saving = true);
    try {
      await ref.read(businessDataSourceProvider).recordSale(
            lines: _lines.values.toList(),
            paymentMethod: _payment,
            customerName: _customer.text.trim(),
          );
      if (!mounted) return;
      showMessage(context, tr('Sale of {0} recorded', [_rs(_total)]));
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(context, friendlyErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid ?? '';
    final products = ref.watch(sellerProductsProvider(uid));
    return Scaffold(
      appBar: AppBar(title: Text(tr('New counter sale'))),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextField(
            key: const ValueKey('pos-search'),
            controller: _search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: tr('Search or scan your products'),
              suffixIcon: IconButton(
                key: const ValueKey('pos-scan'),
                tooltip: tr('Scan barcode'),
                icon: const Icon(Icons.qr_code_scanner_rounded),
                onPressed: () async {
                  final code = await scanBarcode(context);
                  if (code != null) _addByBarcode(code);
                },
              ),
            ),
            onChanged: (v) => setState(() => _query = v.toLowerCase()),
            // A USB/Bluetooth scanner types the code and presses enter.
            onSubmitted: _addByBarcode,
          ),
        ),
        Expanded(
          child: products.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(
                title: tr('Could not load products'),
                error: e,
                onRetry: () => ref.invalidate(sellerProductsProvider(uid)),
                compact: true),
            data: (all) {
              final list = all
                  .where((p) =>
                      p.name.toLowerCase().contains(_query) ||
                      (p.barcode.isNotEmpty &&
                          p.barcode.toLowerCase() == _query.trim()))
                  .toList();
              return ListView.builder(
                padding: const EdgeInsets.all(8),
                itemCount: list.length,
                itemBuilder: (context, i) => _tile(list[i]),
              );
            },
          ),
        ),
        if (_lines.isNotEmpty) _checkoutBar(),
      ]),
    );
  }

  Widget _tile(Product product) {
    final line = _lines[product.id];
    final soldOut = product.stock <= 0;
    return Card(
      child: ListTile(
        key: ValueKey('pos-${product.id}'),
        onTap: soldOut ? null : () => _setQty(product, (line?.qty ?? 0) + 1),
        title: Text(product.name),
        subtitle: line == null
            ? Text(soldOut
                ? tr('Out of stock')
                : tr('{0} · {1} in stock', [_rs(product.price), product.stock]))
            : Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _changePrice(line),
                  icon: const Icon(Icons.edit, size: 14),
                  label: Text(tr('{0} each', [_rs(line.price)])),
                ),
              ),
        trailing: line == null
            ? const Icon(Icons.add_circle_outline)
            : Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                    tooltip: tr('Less {0}', [product.name]),
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () => _setQty(product, line.qty - 1)),
                Text('${line.qty}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                IconButton(
                    tooltip: tr('More {0}', [product.name]),
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: () => _setQty(product, line.qty + 1)),
              ]),
      ),
    );
  }

  Widget _checkoutBar() => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: 8, children: [
              for (final method in counterPaymentMethods.entries)
                ChoiceChip(
                  label: Text(tr(method.value)),
                  selected: _payment == method.key,
                  onSelected: (_) => setState(() => _payment = method.key),
                ),
            ]),
            TextField(
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              controller: _customer,
              decoration: InputDecoration(
                  isDense: true, labelText: tr('Customer name (optional)')),
            ),
            const SizedBox(height: AppSpace.sm),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                key: const ValueKey('record-sale'),
                onPressed: _saving ? null : _record,
                child: Text(tr('Record sale • {0}', [_rs(_total)])),
              ),
            ),
          ]),
        ),
      );
}
