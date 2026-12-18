import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/kits/domain/pooja_kit.dart';
import 'package:pooja_pasal/features/kits/presentation/kit_providers.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// The seller's pooja kits: build ritual checklists from their products.
class SellerKitsPage extends ConsumerWidget {
  const SellerKitsPage({super.key});

  Future<void> _run(
      BuildContext context, Future<void> Function() action, String done) async {
    try {
      await action();
      if (context.mounted) showMessage(context, done);
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyErrorMessage(e));
    }
  }

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, PoojaKit kit) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Delete this kit?')),
        content: Text(tr(
            '"{0}" will be removed. Your products and past orders are not affected.',
            [kit.name])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(tr('Keep'))),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child:
                  Text(tr('Delete'), style: TextStyle(color: AppColors.error))),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _run(context, () => ref.read(kitDataSourceProvider).delete(kit.id),
        tr('Kit deleted'));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kitsAsync = ref.watch(myKitsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('My Pooja Kits'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(RouteNames.sellerKitNew),
        icon: const Icon(Icons.add),
        label: Text(tr('New kit')),
      ),
      body: Refreshable(
          onRefresh: () => ref.refresh(myKitsProvider.future),
          child: kitsAsync.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(
                title: tr('Could not load kits'),
                error: e,
                onRetry: () => ref.invalidate(myKitsProvider)),
            data: (kits) => kits.isEmpty
                ? EmptyView(
                    icon: Icons.checklist_outlined,
                    title: tr('No kits yet'),
                    subtitle: tr(
                        'Bundle your products into a ritual checklist — e.g. "Satyanarayan Puja" — so buyers can add everything they need in one tap.'),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    itemCount: kits.length,
                    itemBuilder: (context, i) {
                      final kit = kits[i];
                      final unavailable =
                          kit.items.length - kit.availableItems.length;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Opacity(
                          opacity: kit.isActive ? 1 : 0.6,
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(12),
                            leading: ProductImage(
                                url: kit.coverImage,
                                category: 'Pooja Kits',
                                name: kit.name,
                                width: 48,
                                height: 48,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.sm)),
                            title: Text(kit.name),
                            subtitle: Text([
                              tr('{0} items', [kit.items.length]),
                              tr('Rs.{0}', [amount(kit.availablePrice)]),
                              if (!kit.isActive) tr('Hidden'),
                              if (unavailable > 0)
                                tr('{0} out of stock', [unavailable]),
                            ].join(' · ')),
                            onTap: () => context
                                .push(RouteNames.sellerKitEditPath(kit.id)),
                            trailing: PopupMenuButton<String>(
                              tooltip: tr('Kit actions'),
                              onSelected: (v) => switch (v) {
                                'toggle' => _run(
                                    context,
                                    () => ref
                                        .read(kitDataSourceProvider)
                                        .setActive(kit.id, !kit.isActive),
                                    kit.isActive
                                        ? tr('Kit hidden')
                                        : tr('Kit visible')),
                                'view' => context
                                    .push(RouteNames.kitDetailPath(kit.id)),
                                _ => _confirmDelete(context, ref, kit),
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                    value: 'view', child: Text(tr('Preview'))),
                                PopupMenuItem(
                                    value: 'toggle',
                                    child: Text(kit.isActive
                                        ? tr('Hide from buyers')
                                        : tr('Show to buyers'))),
                                PopupMenuItem(
                                    value: 'delete', child: Text(tr('Delete'))),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          )),
    );
  }
}
