import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/stock_alerts/data/stock_alert_remote_data_source.dart';

final stockAlertDataSourceProvider = Provider<StockAlertRemoteDataSource>(
    (ref) => StockAlertRemoteDataSource(ref.watch(apiClientProvider)));

/// Product ids the signed-in buyer asked to be notified about.
final stockAlertsProvider = StreamProvider<Set<String>>((ref) {
  if (!watchSignedIn(ref)) return Stream.value(const <String>{});
  return ref.watch(stockAlertDataSourceProvider).streamSubscribed();
});

/// Shown instead of "Add to cart" on a sold-out product: subscribes the
/// buyer to a back-in-stock notification, or cancels it.
class NotifyMeButton extends ConsumerStatefulWidget {
  final String productId;

  const NotifyMeButton({super.key, required this.productId});

  @override
  ConsumerState<NotifyMeButton> createState() => _NotifyMeButtonState();
}

class _NotifyMeButtonState extends ConsumerState<NotifyMeButton> {
  bool _busy = false;

  Future<void> _toggle(bool subscribed) async {
    if (ref.read(authRepositoryProvider).currentUser == null) {
      showMessage(context, tr('Please sign in to get restock alerts.'));
      return;
    }
    setState(() => _busy = true);
    final source = ref.read(stockAlertDataSourceProvider);
    try {
      if (subscribed) {
        await source.unsubscribe(widget.productId);
        if (mounted) {
          showMessage(context, S.of(context).notifyMeRemoved);
        }
      } else {
        await source.subscribe(widget.productId);
        if (mounted) {
          showMessage(context, S.of(context).notifyMeAdded);
        }
      }
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final subscribed = ref.watch(stockAlertsProvider
        .select((s) => s.value?.contains(widget.productId) ?? false));
    return SizedBox(
      width: double.infinity,
      child: subscribed
          ? OutlinedButton.icon(
              onPressed: _busy ? null : () => _toggle(true),
              icon: Icon(Icons.notifications_active, color: AppColors.success),
              label: Text(S.of(context).notifyMeOn),
            )
          : ElevatedButton.icon(
              onPressed: _busy ? null : () => _toggle(false),
              icon: const Icon(Icons.notifications_none),
              label: Text(S.of(context).notifyMe),
            ),
    );
  }
}
