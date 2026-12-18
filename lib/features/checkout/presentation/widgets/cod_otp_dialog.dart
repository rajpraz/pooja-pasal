import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';

/// Texts a code to the buyer's phone and asks for it back; returns the
/// code, or null if they cancel. Needed for large cash-on-delivery orders.
Future<String?> showCodOtpDialog(BuildContext context, WidgetRef ref,
    {required String reason}) {
  final phone = ref.read(currentUserDocProvider).value?.phone ?? '';
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _CodOtpDialog(reason: reason, phone: phone),
  );
}

class _CodOtpDialog extends ConsumerStatefulWidget {
  final String reason;
  final String phone;
  const _CodOtpDialog({required this.reason, required this.phone});

  @override
  ConsumerState<_CodOtpDialog> createState() => _CodOtpDialogState();
}

class _CodOtpDialogState extends ConsumerState<_CodOtpDialog> {
  late final _phone = TextEditingController(text: widget.phone);
  final _code = TextEditingController();
  String? _sentTo;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final reply = asJsonMap(await ref
          .read(apiClientProvider)
          .post('/orders/cod-otp', {'phone': _phone.text.trim()}));
      if (mounted) setState(() => _sentTo = reply['sentTo'] as String? ?? '');
    } catch (e) {
      if (mounted) setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sent = _sentTo != null;
    return AlertDialog(
      title: Text(tr('Confirm your phone')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.reason),
          const SizedBox(height: AppSpace.md),
          if (!sent)
            TextField(
              key: const ValueKey('cod-otp-phone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 10,
              decoration: InputDecoration(labelText: tr('Mobile number')),
            )
          else ...[
            Text(tr('We sent a 6-digit code to {0}.', [_sentTo])),
            const SizedBox(height: AppSpace.sm),
            TextField(
              key: const ValueKey('cod-otp-code'),
              controller: _code,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 6,
              decoration: InputDecoration(labelText: tr('Code')),
            ),
          ],
          if (_error != null)
            Text(_error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
        if (sent)
          TextButton(
              onPressed: _busy ? null : _send, child: Text(tr('Send again'))),
        FilledButton(
          key: const ValueKey('cod-otp-next'),
          onPressed: _busy
              ? null
              : sent
                  ? () {
                      if (_code.text.trim().length == 6) {
                        Navigator.pop(context, _code.text.trim());
                      }
                    }
                  : _send,
          child: Text(sent ? tr('Confirm order') : tr('Send code')),
        ),
      ],
    );
  }
}
