// Seller dashboard: the weekly sales bars and the restock sheet.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';

/// The last 7 days' sales as small bars on the sales card (today brightest),
/// so a seller sees at a glance whether the week is up or down.
class WeekBars extends StatelessWidget {
  final List<double> sales;
  const WeekBars({super.key, required this.sales});

  @override
  Widget build(BuildContext context) {
    final peak = sales.fold<double>(0, (a, b) => b > a ? b : a);
    return Semantics(
      label: tr('Sales over the last 7 days'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            key: const ValueKey('week-bars'),
            height: 36,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < sales.length; i++) ...[
                  Expanded(
                    child: Container(
                      // Days with no sales still show a stub.
                      height: peak == 0 ? 3 : 3 + 33 * (sales[i] / peak),
                      decoration: BoxDecoration(
                        color: Colors.white
                            .withValues(alpha: i == sales.length - 1 ? 1 : 0.4),
                        borderRadius: BorderRadius.circular(AppRadius.xs / 2),
                      ),
                    ),
                  ),
                  if (i < sales.length - 1) const SizedBox(width: AppSpace.xs),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          Row(
            children: [
              Text(tr('Last 7 days'),
                  style: const TextStyle(
                      color: Colors.white70, fontSize: AppText.caption)),
              const Spacer(),
              Text(tr('Today'),
                  style: const TextStyle(
                      color: Colors.white70, fontSize: AppText.caption)),
            ],
          ),
        ],
      ),
    );
  }
}

/// "How many did you get?": quick amounts or any number.
class RestockSheet extends StatefulWidget {
  final Product product;
  const RestockSheet({super.key, required this.product});

  @override
  State<RestockSheet> createState() => RestockSheetState();
}

class RestockSheetState extends State<RestockSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final typed = int.tryParse(_controller.text.trim()) ?? 0;
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpace.xxl, 0, AppSpace.xxl,
          AppSpace.xxl + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('Add stock'),
              style: TextStyle(
                  fontFamily: AppText.headingFamily,
                  fontFamilyFallback: AppText.headingFallback,
                  fontSize: AppText.title,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text)),
          const SizedBox(height: AppSpace.xs),
          Text(
              tr('{0} · {1} in stock now',
                  [widget.product.name, widget.product.stock]),
              style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: AppSpace.lg),
          Row(
            children: [
              for (final n in const [5, 10, 25]) ...[
                Expanded(
                  child: OutlinedButton(
                    key: ValueKey('restock-add-$n'),
                    onPressed: () => Navigator.pop(context, n),
                    child: Text('+$n'),
                  ),
                ),
                if (n != 25) const SizedBox(width: AppSpace.sm),
              ],
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(hintText: tr('Other amount')),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              ElevatedButton(
                onPressed:
                    typed > 0 ? () => Navigator.pop(context, typed) : null,
                style:
                    ElevatedButton.styleFrom(minimumSize: const Size(88, 52)),
                child: Text(tr('Add')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
