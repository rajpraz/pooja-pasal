import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/constants/api_config.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/network/json_reader.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';
import 'package:share_plus/share_plus.dart';

class RewardCoupon {
  final String code;
  final double amount;
  final double minimumOrder;
  final DateTime? expiresAt;

  const RewardCoupon(this.code, this.amount, this.minimumOrder, this.expiresAt);
}

/// The buyer's invite code, how it's going, and coupons they've earned.
class ReferralSummary {
  final String code;
  final double reward;
  final double minimumOrder;
  final int invited;
  final int rewarded;
  final bool canClaim;
  final List<RewardCoupon> coupons;

  const ReferralSummary({
    required this.code,
    required this.reward,
    required this.minimumOrder,
    this.invited = 0,
    this.rewarded = 0,
    this.canClaim = false,
    this.coupons = const [],
  });

  factory ReferralSummary.fromJson(Map<String, dynamic> m) => ReferralSummary(
        code: m.str('code'),
        reward: m.dbl('reward'),
        minimumOrder: m.dbl('minimumOrder'),
        invited: m.integer('invited'),
        rewarded: m.integer('rewarded'),
        canClaim: m.flag('canClaim'),
        coupons: [
          for (final c in (m['coupons'] as List? ?? const []))
            if (c is Map<String, dynamic>)
              RewardCoupon(c.str('code'), c.dbl('amount'),
                  c.dbl('minimumOrder'), c.date('expiresAt')),
        ],
      );
}

final referralProvider = FutureProvider.autoDispose<ReferralSummary>(
    (ref) async => ReferralSummary.fromJson(
        asJsonMap(await ref.watch(apiClientProvider).get('/referral'))));

class ReferralPage extends ConsumerStatefulWidget {
  const ReferralPage({super.key});

  @override
  ConsumerState<ReferralPage> createState() => _ReferralPageState();
}

class _ReferralPageState extends ConsumerState<ReferralPage> {
  final _friendCode = TextEditingController();
  bool _claiming = false;

  @override
  void dispose() {
    _friendCode.dispose();
    super.dispose();
  }

  Future<void> _share(ReferralSummary s) async {
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(ShareParams(
      text: tr(
          'I buy my puja samagri on Pooja Pasal. Use my code {0} when you join and we both get Rs. {1} off.\n{2}',
          [s.code, amount(s.reward), ApiConfig.appStoreUrl.toString()]),
      sharePositionOrigin:
          box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  }

  Future<void> _claim() async {
    final code = _friendCode.text.trim();
    if (code.isEmpty) return;
    setState(() => _claiming = true);
    try {
      await ref.read(apiClientProvider).post('/referral/claim', {'code': code});
      if (!mounted) return;
      _friendCode.clear();
      showMessage(context,
          tr('Code added. Your thank-you arrives when your first order is delivered.'));
      ref.invalidate(referralProvider);
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(referralProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Invite friends'))),
      body: summary.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
            title: tr('Could not load your invite code'),
            error: e,
            onRetry: () => ref.invalidate(referralProvider)),
        data: _body,
      ),
    );
  }

  Widget _body(ReferralSummary s) {
    final colors = AppColors.of(context);
    return ListView(
      padding: const EdgeInsets.all(AppSpace.page),
      children: [
        Text(tr('Give Rs. {0}, get Rs. {0}', [amount(s.reward)]),
            style: AppText.heading(24, color: colors.text)),
        const SizedBox(height: AppSpace.sm),
        Text(
            tr('When a friend joins with your code and their first order is delivered, you both get Rs. {0} off an order of Rs. {1} or more.',
                [amount(s.reward), amount(s.minimumOrder)]),
            style: TextStyle(color: colors.muted, height: 1.4)),
        const SizedBox(height: AppSpace.lg),
        Container(
          key: const ValueKey('referral-code'),
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.lg, vertical: AppSpace.md),
          decoration: AppCard.decoration(context: context),
          child: Row(children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Your code'),
                        style: TextStyle(
                            fontSize: AppText.small, color: colors.muted)),
                    const SizedBox(height: AppSpace.xxs),
                    SelectableText(s.code,
                        style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2)),
                  ]),
            ),
            IconButton(
              tooltip: tr('Copy'),
              icon: const Icon(Icons.copy_rounded),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: s.code));
                if (mounted) showMessage(context, tr('Copied'));
              },
            ),
          ]),
        ),
        const SizedBox(height: AppSpace.md),
        ElevatedButton.icon(
          key: const ValueKey('referral-share'),
          onPressed: () => _share(s),
          icon: const Icon(Icons.share_rounded),
          label: Text(tr('Share with friends')),
        ),
        if (s.invited > 0) ...[
          const SizedBox(height: AppSpace.md),
          Text(
              tr('{0} joined with your code · {1} thank-yous earned',
                  [s.invited, s.rewarded]),
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.muted)),
        ],
        if (s.coupons.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xl),
          Text(tr('Your rewards'),
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.sm),
          for (final c in s.coupons)
            Card(
              child: ListTile(
                leading:
                    Icon(Icons.card_giftcard_rounded, color: colors.primary),
                title: Text(c.code,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text([
                  tr('Rs. {0} off orders of Rs. {1}+',
                      [amount(c.amount), amount(c.minimumOrder)]),
                  if (c.expiresAt != null)
                    tr('Use by {0}',
                        [S.of(context).day(c.expiresAt!.toLocal())]),
                ].join(' · ')),
                trailing: IconButton(
                  tooltip: tr('Copy'),
                  icon: const Icon(Icons.copy_rounded),
                  onPressed: () =>
                      Clipboard.setData(ClipboardData(text: c.code)),
                ),
              ),
            ),
          Text(tr('Enter the code at checkout.'),
              style: TextStyle(fontSize: AppText.small, color: colors.muted)),
        ],
        if (s.canClaim) ...[
          const SizedBox(height: AppSpace.xl),
          Text(tr('Did a friend invite you?'),
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.sm),
          Row(children: [
            Expanded(
              child: TextField(
                key: const ValueKey('referral-friend-code'),
                controller: _friendCode,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(hintText: tr("Friend's code")),
                onSubmitted: (_) => _claim(),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            FilledButton(
              key: const ValueKey('referral-claim'),
              onPressed: _claiming ? null : _claim,
              child: Text(tr('Add')),
            ),
          ]),
        ],
      ],
    );
  }
}
