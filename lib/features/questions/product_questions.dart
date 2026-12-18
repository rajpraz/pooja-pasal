import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/network/json_reader.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

class ProductQuestion {
  final String id;
  final String productId;
  final String productName;
  final String question;
  final String answer;
  final String askedBy;
  final DateTime? createdAt;

  const ProductQuestion({
    required this.id,
    required this.productId,
    this.productName = '',
    required this.question,
    this.answer = '',
    this.askedBy = '',
    this.createdAt,
  });

  factory ProductQuestion.fromJson(Map<String, dynamic> m) => ProductQuestion(
        id: m.str('id'),
        productId: m.str('productId'),
        productName: m.str('productName'),
        question: m.str('question'),
        answer: m.str('answer'),
        askedBy: m.str('askedBy'),
        createdAt: m.date('createdAt'),
      );
}

/// Answered questions about a product (public).
final productQuestionsProvider = FutureProvider.autoDispose
    .family<List<ProductQuestion>, String>((ref, productId) async => asJsonList(
            await ref
                .watch(apiClientProvider)
                .get('/products/$productId/questions'))
        .map(ProductQuestion.fromJson)
        .toList());

/// Questions waiting for this seller's answer.
final sellerQuestionsProvider =
    FutureProvider.autoDispose<List<ProductQuestion>>((ref) async =>
        asJsonList(await ref.watch(apiClientProvider).get('/seller/questions'))
            .map(ProductQuestion.fromJson)
            .toList());

/// "Questions about this item" on the product page, with an Ask button.
class ProductQuestionsSection extends ConsumerWidget {
  final Product product;
  const ProductQuestionsSection({super.key, required this.product});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final questions = ref.watch(productQuestionsProvider(product.id)).value ??
        const <ProductQuestion>[];
    final canAsk = uid != null && uid != product.sellerId;
    return Column(
      key: const ValueKey('product-questions'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.md,
            children: [
              Text(tr('Questions'),
                  style: TextStyle(
                      fontFamily: AppText.headingFamily,
                      fontFamilyFallback: AppText.headingFallback,
                      fontSize: AppText.subtitle,
                      fontWeight: FontWeight.w700,
                      color: colors.text)),
              if (canAsk)
                TextButton.icon(
                  key: const ValueKey('ask-question'),
                  onPressed: () => _ask(context, ref),
                  icon: const Icon(Icons.help_outline_rounded, size: 18),
                  label: Text(tr('Ask the seller')),
                ),
            ]),
        if (questions.isEmpty)
          Text(
              tr('No questions yet. Ask about size, material or what is in the pack.'),
              style: TextStyle(color: colors.muted, fontSize: AppText.bodySmall))
        else
          for (final q in questions.take(5))
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.sm),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Q: {0}', [q.question]),
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: AppSpace.xxs),
                    Text(tr('A: {0}', [q.answer]),
                        style: TextStyle(color: colors.text)),
                  ]),
            ),
      ],
    );
  }

  Future<void> _ask(BuildContext context, WidgetRef ref) async {
    var text = '';
    final send = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Ask the seller')),
        content: TextField(
          key: const ValueKey('question-text'),
          autofocus: true,
          maxLines: 3,
          maxLength: 500,
          onChanged: (v) => text = v,
          decoration:
              InputDecoration(hintText: tr('e.g. Is this pure copper?')),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Cancel'))),
          FilledButton(
              key: const ValueKey('question-send'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(tr('Send'))),
        ],
      ),
    );
    if (send != true || text.trim().length < 5 || !context.mounted) return;
    try {
      await ref
          .read(apiClientProvider)
          .post('/products/${product.id}/questions', {'question': text.trim()});
      if (context.mounted) {
        showMessage(context,
            tr("Sent to the seller. We'll let you know when they answer."));
      }
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyErrorMessage(e));
    }
  }
}

/// The seller answers (or removes) buyers' questions.
class SellerQuestionsPage extends ConsumerWidget {
  const SellerQuestionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final questions = ref.watch(sellerQuestionsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Buyer questions'))),
      body: questions.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
            title: tr('Could not load questions'),
            error: e,
            onRetry: () => ref.invalidate(sellerQuestionsProvider)),
        data: (list) => list.isEmpty
            ? EmptyView(
                icon: Icons.mark_chat_read_outlined,
                title: tr('No questions waiting'),
                subtitle: tr(
                    'When a buyer asks about one of your products, it shows up here.'))
            : ListView(
                padding: const EdgeInsets.all(AppSpace.page),
                children: [for (final q in list) _AnswerCard(q)],
              ),
      ),
    );
  }
}

class _AnswerCard extends ConsumerStatefulWidget {
  final ProductQuestion question;
  const _AnswerCard(this.question);

  @override
  ConsumerState<_AnswerCard> createState() => _AnswerCardState();
}

class _AnswerCardState extends ConsumerState<_AnswerCard> {
  final _answer = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(sellerQuestionsProvider);
      if (mounted) showMessage(context, done);
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.question;
    final colors = AppColors.of(context);
    final api = ref.read(apiClientProvider);
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpace.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(q.productName,
                style: TextStyle(color: colors.muted, fontSize: AppText.small)),
            const SizedBox(height: AppSpace.xs),
            Text(q.question,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(
                [if (q.askedBy.isNotEmpty) q.askedBy, timeAgo(q.createdAt)]
                    .join(' · '),
                style: TextStyle(color: colors.muted, fontSize: AppText.small)),
            const SizedBox(height: AppSpace.sm),
            TextField(
              key: ValueKey('answer-${q.id}'),
              controller: _answer,
              maxLines: 3,
              minLines: 1,
              maxLength: 1000,
              decoration: InputDecoration(hintText: tr('Your answer')),
            ),
            Row(children: [
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _run(() => api.delete('/seller/questions/${q.id}'),
                        tr('Question removed')),
                child:
                    Text(tr('Remove'), style: TextStyle(color: colors.error)),
              ),
              const Spacer(),
              FilledButton(
                key: ValueKey('answer-send-${q.id}'),
                onPressed: _busy
                    ? null
                    : () {
                        final text = _answer.text.trim();
                        if (text.length < 2) return;
                        _run(
                            () => api.post('/seller/questions/${q.id}/answer',
                                {'answer': text}),
                            tr('Answer sent'));
                      },
                child: Text(tr('Answer')),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
