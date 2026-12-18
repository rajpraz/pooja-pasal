import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/open_link.dart';
import 'package:pooja_pasal/features/business/domain/sales_report.dart';
import 'package:pooja_pasal/features/business/presentation/business_providers.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Monthly sales, online and at the counter, by Nepali or English month.
class SalesReportPage extends ConsumerStatefulWidget {
  /// Fixed in tests.
  final DateTime? today;

  const SalesReportPage({super.key, this.today});

  @override
  ConsumerState<SalesReportPage> createState() => _SalesReportPageState();
}

class _SalesReportPageState extends ConsumerState<SalesReportPage> {
  bool _bs = true;
  int _index = 0;
  late Future<SalesReport> _report = _load();

  List<ReportMonth> get _months =>
      ReportMonth.recent(widget.today ?? DateTime.now(), bikramSambat: _bs);

  Future<SalesReport> _load() {
    final month = _months[_index];
    return ref
        .read(businessDataSourceProvider)
        .report(from: month.from, to: month.to, label: month.label);
  }

  void _show({bool? bs, int? index}) => setState(() {
        _bs = bs ?? _bs;
        _index = index ?? _index;
        _report = _load();
      });

  /// Links are short-lived, so a fresh one is fetched when tapped.
  void _open(String Function(SalesReport) link) =>
      openPrintable(context, ref, () async => link(await _load()));

  @override
  Widget build(BuildContext context) {
    final months = _months;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Sales report'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(spacing: 8, children: [
            ChoiceChip(
                label: Text(tr('Nepali month')),
                selected: _bs,
                onSelected: (_) => _show(bs: true, index: 0)),
            ChoiceChip(
                label: Text(tr('English month')),
                selected: !_bs,
                onSelected: (_) => _show(bs: false, index: 0)),
          ]),
          const SizedBox(height: AppSpace.md),
          DropdownButtonFormField<int>(
            key: ValueKey('month-$_bs'),
            initialValue: _index,
            decoration: InputDecoration(labelText: tr('Month')),
            items: [
              for (var i = 0; i < months.length; i++)
                DropdownMenuItem(value: i, child: Text(months[i].label)),
            ],
            onChanged: (i) => _show(index: i),
          ),
          const SizedBox(height: AppSpace.lg),
          FutureBuilder<SalesReport>(
            future: _report,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Column(children: [
                  Text(friendlyErrorMessage(snapshot.error!)),
                  TextButton(onPressed: _show, child: Text(tr('Retry'))),
                ]);
              }
              if (snapshot.connectionState != ConnectionState.done) {
                return const LoadingView();
              }
              return _body(snapshot.requireData);
            },
          ),
        ],
      ),
    );
  }

  Widget _body(SalesReport report) {
    String rs(double v) => tr('Rs.{0}', [amount(v)]);
    TableRow row(String label, String Function(SalesTotals) value,
            {bool bold = false}) =>
        TableRow(children: [
          for (final (i, text) in [
            label,
            value(report.online),
            value(report.counter),
            value(report.total)
          ].indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(text,
                  textAlign: i == 0 ? TextAlign.start : TextAlign.end,
                  style: TextStyle(fontWeight: bold ? FontWeight.bold : null)),
            ),
        ]);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.lg),
            child: Table(
              columnWidths: const {0: FlexColumnWidth(1.4)},
              children: [
                TableRow(children: [
                  const SizedBox(),
                  for (final heading in [
                    tr('Online'),
                    tr('Counter'),
                    tr('Total')
                  ])
                    Text(heading,
                        textAlign: TextAlign.end,
                        style: TextStyle(color: AppColors.muted)),
                ]),
                row(tr('Sales'), (t) => tr('{0}', [t.count])),
                row(tr('Items sold'), (t) => rs(t.gross)),
                row(tr('Discount'), (t) => rs(t.discount)),
                row(tr('Commission'), (t) => rs(t.commission)),
                row(tr('Delivery'), (t) => rs(t.delivery)),
                row(tr('You keep'), (t) => rs(t.net), bold: true),
              ],
            ),
          ),
        ),
        if (report.topProducts.isNotEmpty) ...[
          const SizedBox(height: AppSpace.md),
          Text(tr('Best sellers'),
              style: const TextStyle(
                  fontFamily: AppText.headingFamily,
                  fontFamilyFallback: AppText.headingFallback,
                  fontSize: AppText.subtitle,
                  fontWeight: FontWeight.bold)),
          for (final (name, qty, amount) in report.topProducts)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(name),
              subtitle: Text(tr('{0} sold', [qty])),
              trailing: Text(rs(amount)),
            ),
        ],
        const SizedBox(height: AppSpace.md),
        ElevatedButton.icon(
          onPressed: () => _open((r) => r.printUrl),
          icon: const Icon(Icons.print_outlined),
          label: Text(tr('Print or save as PDF')),
        ),
        const SizedBox(height: AppSpace.sm),
        OutlinedButton.icon(
          onPressed: () => _open((r) => r.csvUrl),
          icon: const Icon(Icons.table_view_outlined),
          label: Text(tr('Download for Excel (CSV)')),
        ),
      ],
    );
  }
}
