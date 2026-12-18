import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/business/presentation/business_providers.dart';
import 'package:pooja_pasal/features/business/presentation/widgets/statement_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// The shop's own money statement.
class SellerSettlementPage extends ConsumerWidget {
  const SellerSettlementPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statement = ref.watch(myStatementProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Payouts'))),
      body: Refreshable(
          onRefresh: () => ref.refresh(myStatementProvider.future),
          child: statement.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(
                title: tr('Could not load payouts'),
                error: e,
                onRetry: () => ref.invalidate(myStatementProvider)),
            data: (data) => StatementView(statement: data, forSeller: true),
          )),
    );
  }
}
