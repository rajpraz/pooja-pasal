import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/features/storefront/domain/entities/support_info.dart';
import 'package:pooja_pasal/features/storefront/presentation/providers/storefront_providers.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';
import 'package:url_launcher/url_launcher.dart';

/// FAQs and contact details, all edited by admins (Admin → Home & Support).
class HelpSupportPage extends ConsumerStatefulWidget {
  const HelpSupportPage({super.key});

  @override
  ConsumerState<HelpSupportPage> createState() => _HelpSupportPageState();
}

class _HelpSupportPageState extends ConsumerState<HelpSupportPage> {
  String _filter = '';

  /// Opens the dialer / mail app; says so when the device has none.
  Future<void> _open(Uri uri) async {
    final opened = await launchUrl(uri).catchError((_) => false);
    if (!opened && mounted) {
      showMessage(context, tr('No app available to open {0}.', [uri.path]));
    }
  }

  @override
  Widget build(BuildContext context) {
    final infoAsync = ref.watch(supportInfoProvider);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(tr('Help & Support'))),
      body: infoAsync.when(
        loading: () => const LoadingView(),
        error: (err, st) => ErrorView(
            title: tr('Could not load help'),
            error: err,
            onRetry: () => ref.invalidate(supportInfoProvider)),
        data: (info) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(supportInfoProvider),
          child: _buildContent(info),
        ),
      ),
    );
  }

  Widget _buildContent(SupportInfo info) {
    final query = _filter.trim().toLowerCase();
    final faqs = query.isEmpty
        ? info.faqs
        : info.faqs
            .where((f) =>
                f.question.toLowerCase().contains(query) ||
                f.answer.toLowerCase().contains(query))
            .toList();
    final hasContact = info.phone.isNotEmpty || info.email.isNotEmpty;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        if (info.faqs.isNotEmpty) ...[
          Text(tr('Frequently Asked Questions'),
              style: const TextStyle(
                  fontFamily: AppText.headingFamily,
                  fontFamilyFallback: AppText.headingFallback,
                  fontSize: AppText.subtitle,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: AppSpace.md),
          if (info.faqs.length > 4) ...[
            TextField(
              onChanged: (v) => setState(() => _filter = v),
              decoration: InputDecoration(
                hintText: tr('Search help topics'),
                prefixIcon: const Icon(Icons.search),
                isDense: true,
              ),
            ),
            const SizedBox(height: AppSpace.md),
          ],
          if (faqs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('No help topics match "$_filter".',
                  style: TextStyle(color: AppColors.muted)),
            ),
          ...faqs.map((faq) => Theme(
                data: Theme.of(context)
                    .copyWith(dividerColor: Colors.transparent),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: AppColors.surface,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      side: BorderSide(color: AppColors.border),
                    ),
                    child: ExpansionTile(
                      title: Text(faq.question,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: AppText.body)),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectableText(faq.answer,
                            style: TextStyle(color: AppColors.muted)),
                      ],
                    ),
                  ),
                ),
              )),
          const SizedBox(height: AppSpace.xl),
        ],
        if (hasContact) ...[
          Text(tr('Contact Us'),
              style: const TextStyle(
                  fontFamily: AppText.headingFamily,
                  fontFamilyFallback: AppText.headingFallback,
                  fontSize: AppText.subtitle,
                  fontWeight: FontWeight.bold)),
          if (info.hours.isNotEmpty) ...[
            const SizedBox(height: AppSpace.xs),
            Text(info.hours,
                style:
                    TextStyle(color: AppColors.muted, fontSize: AppText.small)),
          ],
          const SizedBox(height: AppSpace.md),
          Material(
            color: AppColors.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              side: BorderSide(color: AppColors.border),
            ),
            child: Column(
              children: [
                if (info.phone.isNotEmpty)
                  ListTile(
                    leading:
                        Icon(Icons.phone_outlined, color: AppColors.accent),
                    title: Text(tr('Call us')),
                    subtitle: Text(info.phone),
                    onTap: () => _open(Uri(
                        scheme: 'tel',
                        path: info.phone.replaceAll(RegExp(r'[^0-9+]'), ''))),
                  ),
                if (info.phone.isNotEmpty && info.email.isNotEmpty)
                  Divider(height: 1, color: AppColors.border),
                if (info.email.isNotEmpty)
                  ListTile(
                    leading:
                        Icon(Icons.email_outlined, color: AppColors.accent),
                    title: Text(tr('Email us')),
                    subtitle: Text(info.email),
                    onTap: () => _open(Uri(
                      scheme: 'mailto',
                      path: info.email,
                      query:
                          'subject=${Uri.encodeComponent('Support request')}',
                    )),
                  ),
              ],
            ),
          ),
        ],
        if (info.faqs.isEmpty && !hasContact)
          EmptyView(
            icon: Icons.support_agent,
            title: tr('Help is on the way'),
            subtitle:
                'Support details haven\'t been published yet. Please check back soon.',
          ),
      ],
    );
  }
}
