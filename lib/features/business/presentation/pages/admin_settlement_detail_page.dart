import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/core/widgets/open_link.dart';
import 'package:pooja_pasal/features/business/domain/settlement.dart';
import 'package:pooja_pasal/features/business/presentation/business_providers.dart';
import 'package:pooja_pasal/features/business/presentation/widgets/statement_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// One shop's statement, where the admin records money that was moved
/// outside the app.
class AdminSettlementDetailPage extends ConsumerWidget {
  final String sellerId;

  const AdminSettlementDetailPage({super.key, required this.sellerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statement = ref.watch(shopStatementProvider(sellerId));
    return Scaffold(
      appBar: AppBar(
          title: Text(statement.value?.shopName ?? tr('Settlement')),
          actions: [
            IconButton(
              key: const ValueKey('statement-export'),
              tooltip: tr('Download spreadsheet'),
              icon: const Icon(Icons.download_rounded),
              onPressed: () => openPrintable(
                  context,
                  ref,
                  () => ref
                      .read(businessDataSourceProvider)
                      .settlementsCsvUrl(sellerId: sellerId)),
            ),
          ]),
      floatingActionButton: statement.value == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => _PayoutDialog(statement: statement.value!)),
              icon: const Icon(Icons.payments_outlined),
              label: Text(tr('Record payment')),
            ),
      body: statement.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
            title: tr('Could not load payouts'),
            error: e,
            onRetry: () => ref.invalidate(shopStatementProvider(sellerId))),
        data: (data) => StatementView(statement: data, forSeller: false),
      ),
    );
  }
}

class _PayoutDialog extends ConsumerStatefulWidget {
  final SettlementStatement statement;

  const _PayoutDialog({required this.statement});

  @override
  ConsumerState<_PayoutDialog> createState() => _PayoutDialogState();
}

class _PayoutDialogState extends ConsumerState<_PayoutDialog> {
  late final double _balance = widget.statement.summary.balance;

  /// Starts as whatever would settle the balance.
  late bool _toSeller = _balance >= 0;
  late final _amount = TextEditingController(
      text: _balance == 0 ? '' : _balance.abs().toStringAsFixed(2));
  final _reference = TextEditingController();
  String _method = 'bank';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    if (amount <= 0) {
      setState(() => _error = tr('Enter the amount that was paid'));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(businessDataSourceProvider).recordPayout(
            widget.statement.sellerId,
            toSeller: _toSeller,
            amount: amount,
            method: _method,
            reference: _reference.text.trim(),
          );
      if (!mounted) return;
      showMessage(context, tr('Payment recorded; the shop was notified'));
      Navigator.pop(context);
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
      title: Text(tr('Record payment')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<bool>(
            initialValue: _toSeller,
            decoration: InputDecoration(labelText: tr('Direction')),
            items: [
              DropdownMenuItem(
                  value: true, child: Text(tr('We paid the shop'))),
              DropdownMenuItem(
                  value: false, child: Text(tr('The shop paid us'))),
            ],
            onChanged: (v) => setState(() => _toSeller = v ?? true),
          ),
          TextField(
            key: const ValueKey('payout-amount'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: tr('Amount (Rs.)')),
          ),
          DropdownButtonFormField<String>(
            initialValue: _method,
            decoration: InputDecoration(labelText: tr('Method')),
            items: [
              for (final m in payoutMethods.entries)
                DropdownMenuItem(value: m.key, child: Text(tr(m.value))),
            ],
            onChanged: (v) => setState(() => _method = v ?? 'bank'),
          ),
          TextField(
            controller: _reference,
            decoration: InputDecoration(
                labelText: tr('Transaction reference (optional)')),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_error!, style: TextStyle(color: AppColors.error)),
            ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
        FilledButton(
            onPressed: _saving ? null : _save, child: Text(tr('Record'))),
      ],
    );
  }
}
