import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/features/business/presentation/business_providers.dart';
import 'package:pooja_pasal/features/business/presentation/widgets/statement_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// The shop's own money statement.
class SellerSettlementPage extends ConsumerWidget {
  const SellerSettlementPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statement = ref.watch(myStatementProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Payouts'))),
      body: statement.when(
        loading: () => const LoadingView(),
        error: (e, _) => Center(child: Text(friendlyErrorMessage(e))),
        data: (data) => StatementView(statement: data, forSeller: true),
      ),
    );
  }
}
