import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/network/json_reader.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

class PointEntryRow {
  final String kind;
  final int points;
  final String note;
  final DateTime? createdAt;
  const PointEntryRow(
      {required this.kind,
      required this.points,
      this.note = '',
      this.createdAt});
}

class PointsSummary {
  final int balance;
  final int earnPerRupees;
  final int maxPercent;
  final List<PointEntryRow> entries;
  const PointsSummary(
      {required this.balance,
      this.earnPerRupees = 100,
      this.maxPercent = 20,
      this.entries = const []});

  factory PointsSummary.fromJson(Map<String, dynamic> m) => PointsSummary(
        balance: m.integer('balance'),
        earnPerRupees: m.integer('earnPerRupees', 100),
        maxPercent: m.integer('maxPercent', 20),
        entries: m
            .objects('entries')
            .map((e) => PointEntryRow(
                kind: e.str('kind'),
                points: e.integer('points'),
                note: e.str('note'),
                createdAt: e.date('createdAt')))
            .toList(),
      );
}

final pointsProvider = FutureProvider.autoDispose<PointsSummary>((ref) async =>
    PointsSummary.fromJson(
        asJsonMap(await ref.watch(apiClientProvider).get('/points'))));

/// Punya points: the balance, how they work, and what changed them.
class PointsPage extends ConsumerWidget {
  const PointsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final points = ref.watch(pointsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Punya points'))),
      body: Refreshable(
          onRefresh: () => ref.refresh(pointsProvider.future),
          child: points.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(
                title: tr('Could not load your points'),
                error: e,
                onRetry: () => ref.invalidate(pointsProvider)),
            data: (p) => ListView(
              padding: const EdgeInsets.all(AppSpace.page),
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  decoration: BoxDecoration(
                      color: colors.primary,
                      borderRadius: BorderRadius.circular(AppRadius.lg)),
                  child: Column(children: [
                    const Icon(Icons.stars_rounded,
                        color: Colors.white, size: 36),
                    const SizedBox(height: AppSpace.sm),
                    Text('${p.balance}',
                        key: const ValueKey('points-balance'),
                        style: AppText.heading(40, color: Colors.white)),
                    Text(
                        tr('points · worth Rs.{0}',
                            [p.balance < 0 ? 0 : p.balance]),
                        style: const TextStyle(color: Colors.white)),
                  ]),
                ),
                const SizedBox(height: AppSpace.lg),
                Text(tr('How it works'),
                    style: AppText.heading(16, color: colors.text)),
                const SizedBox(height: AppSpace.sm),
                for (final line in [
                  tr('Earn 1 point for every Rs.{0} once your order is delivered.',
                      [p.earnPerRupees]),
                  tr('Each point is Rs.1 off at checkout, up to {0}% of the items.',
                      [p.maxPercent]),
                  tr('Points from a returned order are taken back; points used on a cancelled order come back.'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.xs),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.check_circle_outline,
                              size: 18, color: colors.success),
                          const SizedBox(width: AppSpace.sm),
                          Expanded(
                              child: Text(line,
                                  style: TextStyle(color: colors.text))),
                        ]),
                  ),
                const SizedBox(height: AppSpace.lg),
                Text(tr('History'),
                    style: AppText.heading(16, color: colors.text)),
                if (p.entries.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.sm),
                    child: Text(tr('Your first delivered order earns points.'),
                        style: TextStyle(color: colors.muted)),
                  ),
                for (final e in p.entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(e.note.isEmpty ? e.kind : e.note),
                    subtitle: e.createdAt == null
                        ? null
                        : Text(MaterialLocalizations.of(context)
                            .formatMediumDate(e.createdAt!.toLocal())),
                    trailing: Text(
                        e.points > 0 ? '+${e.points}' : '${e.points}',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color:
                                e.points > 0 ? colors.success : colors.error)),
                  ),
              ],
            ),
          )),
    );
  }
}
