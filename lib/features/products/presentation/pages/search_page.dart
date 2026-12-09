import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/plain_ui.dart';
import 'package:pooja_pasal/features/categories/presentation/providers/category_providers.dart';
import 'package:pooja_pasal/features/products/presentation/providers/search_providers.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/product_card.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
            borderRadius: BorderRadius.circular(12),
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
              hintText: tr('Search for pooja items, brands...'),
              border: InputBorder.none,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              suffixIcon: rawQuery.isEmpty
                  ? null
                  : IconButton(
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
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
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
          plainRows(indent: 46, [
            for (final c in categories)
              PlainRow(
                leading: Icon(Icons.grid_view_rounded,
                    size: 20, color: AppColors.muted),
                title: tr(c.name),
                subtitle: c.productCount == null
                    ? null
                    : tr('{0} items', [c.productCount]),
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
      data: (results) {
        if (results.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.search_off, size: 56, color: AppColors.muted),
                  const SizedBox(height: 12),
                  Text(tr('No results for "{0}"', [query]),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(tr('Try a different keyword.'),
                      style: TextStyle(color: AppColors.muted)),
                ],
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.all(16),
          child: GridView.builder(
            itemCount: results.length,
            gridDelegate: const ProductGridDelegate(),
            itemBuilder: (context, index) =>
                ProductCard(product: results[index]),
          ),
        );
      },
    );
  }
}
