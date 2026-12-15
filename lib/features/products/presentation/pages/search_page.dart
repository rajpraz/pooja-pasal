import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/core/widgets/plain_ui.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/categories/presentation/providers/category_providers.dart';
import 'package:pooja_pasal/features/products/presentation/providers/search_providers.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/product_card.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';
import 'package:speech_to_text/speech_to_text.dart';

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

enum _Sort { relevance, priceLow, priceHigh }

class _SearchPageState extends ConsumerState<SearchPage> {
  _Sort _sort = _Sort.relevance;
  bool _inStockOnly = false;

  final _controller = TextEditingController();
  final _speech = SpeechToText();
  bool _listening = false;

  @override
  void dispose() {
    _controller.dispose();
    unawaited(_speech.cancel());
    super.dispose();
  }

  /// Speak instead of typing: Nepali when the app is in Nepali. The
  /// search API understands Devanagari and English names alike.
  Future<void> _voiceSearch() async {
    if (_listening) {
      await _speech.stop();
      return;
    }
    final ready = await _speech.initialize(
      onStatus: (status) {
        if (mounted && (status == 'done' || status == 'notListening')) {
          setState(() => _listening = false);
        }
      },
      onError: (_) {
        if (mounted) setState(() => _listening = false);
      },
    );
    if (!mounted) return;
    if (!ready) {
      showMessage(context,
          tr('Voice search needs microphone access. You can allow it in Settings.'));
      return;
    }
    setState(() => _listening = true);
    await _speech.listen(
      listenOptions:
          SpeechListenOptions(localeId: L10n.nepali ? 'ne_NP' : 'en_US'),
      onResult: (result) {
        final words = result.recognizedWords.trim();
        if (words.isEmpty || !mounted) return;
        _controller.text = words;
        _controller.selection = TextSelection.collapsed(offset: words.length);
        ref.read(searchQueryProvider.notifier).update(words);
        if (result.finalResult) {
          ref.read(searchHistoryProvider.notifier).record(words);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final rawQuery = ref.watch(searchQueryProvider);
    final debouncedQuery = ref.watch(debouncedSearchQueryProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.border),
          ),
          child: TextField(
            controller: _controller,
            autofocus: true,
            onChanged: (value) =>
                ref.read(searchQueryProvider.notifier).update(value),
            onSubmitted: (value) {
              if (value.trim().isNotEmpty) {
                ref.read(searchHistoryProvider.notifier).record(value.trim());
              }
            },
            decoration: InputDecoration(
              hintText: _listening
                  ? tr('Listening…')
                  : tr('Search for pooja items, brands...'),
              border: InputBorder.none,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              suffixIcon: rawQuery.isEmpty || _listening
                  ? IconButton(
                      key: const ValueKey('voice-search'),
                      tooltip: _listening
                          ? tr('Stop listening')
                          : tr('Search by voice'),
                      icon: Icon(
                          _listening
                              ? Icons.graphic_eq_rounded
                              : Icons.mic_none_rounded,
                          color: _listening ? AppColors.primary : null),
                      onPressed: _voiceSearch,
                    )
                  : IconButton(
                      tooltip: tr('Clear search'),
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _controller.clear();
                        ref.read(searchQueryProvider.notifier).clear();
                      },
                    ),
            ),
          ),
        ),
      ),
      body: debouncedQuery.isEmpty
          ? _buildHistory(context)
          : _buildResults(context, debouncedQuery),
    );
  }

  void _searchFor(String term) {
    _controller.text = term;
    _controller.selection = TextSelection.collapsed(offset: term.length);
    ref.read(searchQueryProvider.notifier).update(term);
    ref.read(searchHistoryProvider.notifier).record(term);
  }

  /// Before typing: recent searches, what people often look for, and the
  /// categories, so the screen always offers a next step.
  Widget _buildHistory(BuildContext context) {
    final recent = ref.watch(searchHistoryProvider).value ?? const <String>[];
    final categories = ref.watch(categoriesProvider).value ?? const [];
    const popular = [
      'Diyo',
      'Agarbatti',
      'Dashain kit',
      'Ganesh murti',
      'Rudraksha',
      'Kalash',
      'Marigold',
      'Tika',
    ];

    Widget heading(String text, {Widget? action}) => Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(text,
                    style: AppText.heading(AppText.subtitle,
                        color: AppColors.text)),
              ),
              if (action != null) action,
            ],
          ),
        );
    Widget chip(String label, {IconData? icon}) => ActionChip(
          avatar: icon == null
              ? null
              : Icon(icon, size: 16, color: AppColors.muted),
          label: Text(label),
          // The rows' own spacing is enough; no extra invisible padding.
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          onPressed: () => _searchFor(label),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        if (recent.isNotEmpty) ...[
          heading(tr('Recent searches'),
              action: TextButton(
                onPressed: () =>
                    ref.read(searchHistoryProvider.notifier).clear(),
                child: Text(tr('Clear')),
              )),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final term in recent)
                chip(term, icon: Icons.history_rounded),
            ],
          ),
        ],
        heading(tr('Popular searches')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final term in popular)
              chip(tr(term), icon: Icons.trending_up_rounded),
          ],
        ),
        if (categories.isNotEmpty) ...[
          heading(tr('Browse categories')),
          plainRows(indent: 62, [
            for (final c in categories)
              PlainRow(
                leading: CategoryBadge(category: c.name, size: 36),
                title: tr(c.name),
                subtitle: switch (c.productCount) {
                  null => null,
                  1 => tr('1 item'),
                  final n => tr('{0} items', [n]),
                },
                onTap: () =>
                    context.push(RouteNames.categoryProductsPath(c.name)),
              ),
          ]),
        ],
      ],
    );
  }

  Widget _buildResults(BuildContext context, String query) {
    final resultsAsync = ref.watch(searchResultsProvider);
    return resultsAsync.when(
      loading: () => const LoadingView(),
      error: (err, st) => ErrorView(
          title: tr('Could not search'),
          error: err,
          onRetry: () => ref.invalidate(searchResultsProvider)),
      data: (all) {
        if (all.isEmpty) {
          // Nothing matched: offer the categories instead of a dead end.
          final categories = ref.watch(categoriesProvider).value ?? const [];
          return ListView(
            padding: const EdgeInsets.all(AppSpace.xxl),
            children: [
              const SizedBox(height: AppSpace.xxl),
              EmptyView(
                icon: Icons.search_off_rounded,
                title: tr('No results for "{0}"', [query]),
                subtitle: tr('Try a different keyword, or browse a category.'),
              ),
              const SizedBox(height: AppSpace.lg),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: AppSpace.sm,
                runSpacing: AppSpace.sm,
                children: [
                  for (final c in categories)
                    ActionChip(
                      label: Text(tr(c.name)),
                      onPressed: () =>
                          context.push(RouteNames.categoryProductsPath(c.name)),
                    ),
                ],
              ),
            ],
          );
        }
        final results = [
          for (final p in all)
            if (!_inStockOnly || !p.isOutOfStock) p,
        ];
        switch (_sort) {
          case _Sort.priceLow:
            results.sort((a, b) => a.price.compareTo(b.price));
          case _Sort.priceHigh:
            results.sort((a, b) => b.price.compareTo(a.price));
          case _Sort.relevance:
            break;
        }
        Widget sortChip(_Sort value, String label) => ChoiceChip(
              key: ValueKey('sort-${value.name}'),
              label: Text(label),
              selected: _sort == value,
              showCheckmark: false,
              onSelected: (_) => setState(() => _sort = value),
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Sort and filter, one swipeable row.
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.page, AppSpace.sm, AppSpace.page, 0),
                children: [
                  sortChip(_Sort.relevance, tr('Best match')),
                  const SizedBox(width: AppSpace.sm),
                  sortChip(_Sort.priceLow, tr('Price: low to high')),
                  const SizedBox(width: AppSpace.sm),
                  sortChip(_Sort.priceHigh, tr('Price: high to low')),
                  const SizedBox(width: AppSpace.sm),
                  FilterChip(
                    key: const ValueKey('filter-in-stock'),
                    label: Text(tr('In stock')),
                    selected: _inStockOnly,
                    onSelected: (v) => setState(() => _inStockOnly = v),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.page, AppSpace.sm, AppSpace.page, 0),
              child: Text(
                  results.length == 1
                      ? tr('1 result')
                      : tr('{0} results', [results.length]),
                  style: TextStyle(
                      fontSize: AppText.small, color: AppColors.muted)),
            ),
            Expanded(
              child: results.isEmpty
                  ? EmptyView(
                      icon: Icons.inventory_2_outlined,
                      title: tr('Nothing in stock for this search'),
                      action: TextButton(
                          onPressed: () => setState(() => _inStockOnly = false),
                          child: Text(tr('Show all results'))),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.all(AppSpace.page),
                      itemCount: results.length,
                      gridDelegate: ProductGridDelegate.of(context),
                      itemBuilder: (context, index) =>
                          ProductCard(product: results[index]),
                    ),
            ),
          ],
        );
      },
    );
  }
}
