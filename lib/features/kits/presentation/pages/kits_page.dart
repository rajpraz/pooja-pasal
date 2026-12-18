import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/kits/presentation/kit_providers.dart';
import 'package:pooja_pasal/features/kits/presentation/widgets/kit_card.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Every shop's pooja kits.
class KitsPage extends ConsumerWidget {
  const KitsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kitsAsync = ref.watch(kitsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Pooja Kits'))),
      body: Refreshable(
          onRefresh: () => ref.refresh(kitsProvider.future),
          child: kitsAsync.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(
                title: tr('Could not load kits'),
                error: e,
                onRetry: () => ref.invalidate(kitsProvider)),
            data: (kits) => kits.isEmpty
                ? EmptyView(
                    icon: Icons.checklist_outlined,
                    title: tr('No pooja kits yet'),
                    subtitle:
                        tr('Shops will add ritual samagri lists here soon.'))
                : GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 260,
                      mainAxisExtent: 240,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: kits.length,
                    itemBuilder: (context, i) =>
                        KitCard(kit: kits[i], width: double.infinity),
                  ),
          )),
    );
  }
}
