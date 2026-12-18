import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/orders/presentation/widgets/delivery_tracking_card.dart';

/// The shop says who carries its part (Pathao, Upaya, its own rider…) and
/// how the buyer can follow it; the buyer is told and sees Track / Call.
Future<void> showDeliveryDetailsSheet(BuildContext context, WidgetRef ref,
    PoojaOrder order, OrderShopShare? part) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _DeliveryDetailsSheet(order: order, part: part),
  );
}

class _DeliveryDetailsSheet extends ConsumerStatefulWidget {
  final PoojaOrder order;
  final OrderShopShare? part;
  const _DeliveryDetailsSheet({required this.order, this.part});

  @override
  ConsumerState<_DeliveryDetailsSheet> createState() =>
      _DeliveryDetailsSheetState();
}

class _DeliveryDetailsSheetState extends ConsumerState<_DeliveryDetailsSheet> {
  late String _courier = widget.part?.courier ?? 'own_rider';
  late final _code = TextEditingController(text: widget.part?.trackingCode);
  late final _url = TextEditingController(text: widget.part?.trackingUrl);
  late final _rider = TextEditingController(text: widget.part?.riderName);
  late final _phone = TextEditingController(text: widget.part?.riderPhone);
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_code, _url, _rider, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  String? get _urlProblem {
    final url = _url.text.trim();
    if (url.isEmpty) return null;
    final uri = Uri.tryParse(url);
    return uri == null || uri.scheme != 'https' || uri.host.isEmpty
        ? tr('Use a full link starting with https://')
        : null;
  }

  Future<void> _save() async {
    if (_urlProblem != null) return;
    setState(() => _busy = true);
    final api = ref.read(apiClientProvider);
    String? clean(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    try {
      await api.post('/seller/orders/${widget.order.id}/tracking', {
        'courier': _courier,
        'trackingCode': clean(_code),
        'trackingUrl': clean(_url),
        'riderName': clean(_rider),
        'riderPhone': clean(_phone),
      });
      api.notifyChanged(const [ApiTopics.orders]);
      if (!mounted) return;
      Navigator.pop(context);
      showMessage(context, tr('Delivery details shared with the buyer'));
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final ownRider = _courier == 'own_rider';
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page,
          MediaQuery.viewInsetsOf(context).bottom + AppSpace.lg),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tr('Delivery details'),
                style: AppText.heading(20, color: colors.text)),
            const SizedBox(height: AppSpace.md),
            Wrap(
              spacing: AppSpace.sm,
              runSpacing: AppSpace.sm,
              children: [
                for (final id in courierIds)
                  ChoiceChip(
                    key: ValueKey('courier-$id'),
                    label: Text(courierLabel(id)),
                    selected: _courier == id,
                    onSelected: (_) => setState(() => _courier = id),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            if (!ownRider) ...[
              TextField(
                textInputAction: TextInputAction.next,
                key: const ValueKey('tracking-code'),
                controller: _code,
                decoration: InputDecoration(labelText: tr('Tracking number')),
              ),
              const SizedBox(height: AppSpace.sm),
              TextField(
                textInputAction: TextInputAction.next,
                key: const ValueKey('tracking-url'),
                controller: _url,
                keyboardType: TextInputType.url,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                    labelText: tr('Tracking link (optional)'),
                    errorText: _urlProblem),
              ),
              const SizedBox(height: AppSpace.sm),
            ],
            TextField(
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              key: const ValueKey('rider-name'),
              controller: _rider,
              decoration: InputDecoration(labelText: tr('Rider name')),
            ),
            const SizedBox(height: AppSpace.sm),
            TextField(
              textInputAction: TextInputAction.done,
              key: const ValueKey('rider-phone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: tr('Rider phone')),
            ),
            const SizedBox(height: AppSpace.lg),
            FilledButton(
              key: const ValueKey('tracking-save'),
              onPressed: _busy || _urlProblem != null ? null : _save,
              child: Text(tr('Share with buyer')),
            ),
          ],
        ),
      ),
    );
  }
}
