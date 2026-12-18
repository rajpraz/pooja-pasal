import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';

/// An order's puja date (coloured by urgency while the order is open) and
/// the buyer's note to the shop. Renders nothing when neither is set.
class PujaDateInfo extends StatelessWidget {
  final PoojaOrder order;

  /// Injected for tests; defaults to now.
  final DateTime? today;

  const PujaDateInfo({super.key, required this.order, this.today});

  static String urgencyLabel(PujaUrgency urgency, S s) => switch (urgency) {
        PujaUrgency.overdue => s.overdue,
        PujaUrgency.today => s.pujaTodayTag,
        PujaUrgency.dueSoon => s.dueSoon,
        _ => '',
      };

  @override
  Widget build(BuildContext context) {
    final neededBy = order.neededBy;
    if (neededBy == null && order.buyerNote.isEmpty) {
      return const SizedBox.shrink();
    }
    final s = S.of(context);
    final urgency = order.urgencyOn(today ?? DateTime.now());
    final color = urgency.needsAttention ? AppColors.error : AppColors.accent;
    final tag = urgencyLabel(urgency, s);

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (neededBy != null)
            Row(
              children: [
                Icon(Icons.event_outlined, size: 16, color: color),
                const SizedBox(width: AppSpace.sm),
                Flexible(
                  child: Text(s.pujaOn(s.day(neededBy)),
                      style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w600,
                          fontSize: AppText.bodySmall)),
                ),
                if (tag.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                    ),
                    child: Text(tag,
                        style: TextStyle(
                            color: color,
                            fontSize: AppText.micro,
                            fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
          if (order.buyerNote.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.sticky_note_2_outlined,
                      size: 16, color: AppColors.muted),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Text('"${order.buyerNote}"',
                        style: TextStyle(
                            color: AppColors.text,
                            fontSize: AppText.bodySmall,
                            fontStyle: FontStyle.italic)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
