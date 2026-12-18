import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nepali_utils/nepali_utils.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/core/widgets/puja_glyph.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/puja_dates/puja_date.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

final pujaDatesProvider = FutureProvider.autoDispose<List<PujaDate>>(
    (ref) async =>
        asJsonList(await ref.watch(apiClientProvider).get('/puja-dates'))
            .map(PujaDate.fromJson)
            .toList());

String pujaKindLabel(String kind) => switch (kind) {
      'shraddha' => tr('Shraddha'),
      'barsik' => tr('Barsik'),
      'birthday' => tr('Birthday puja'),
      'anniversary' => tr('Anniversary'),
      _ => tr('Other puja'),
    };

/// Nepali month name in the app's language.
String bsMonthName(int month) => NepaliDateTime(2083, month)
    .format('MMMM', L10n.nepali ? Language.nepali : Language.english);

/// Yearly family puja days, with a reminder a week and a day before and a
/// shortcut to the matching puja list.
class PujaDatesPage extends ConsumerWidget {
  const PujaDatesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dates = ref.watch(pujaDatesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Family puja dates'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('puja-date-add'),
        onPressed: () => showPujaDateSheet(context, ref),
        icon: const Icon(Icons.add),
        label: Text(tr('Add a date')),
      ),
      body: Refreshable(
          onRefresh: () => ref.refresh(pujaDatesProvider.future),
          child: dates.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(
                title: tr('Could not load your dates'),
                error: e,
                onRetry: () => ref.invalidate(pujaDatesProvider)),
            data: (list) => list.isEmpty
                ? EmptyView(
                    icon: Icons.event_note_outlined,
                    title: tr('Never miss a family puja'),
                    subtitle: tr(
                        "Add a parent's shraddha, a barsik or a birthday puja. We'll remind you a week before, with the puja list ready."),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpace.page, AppSpace.md, AppSpace.page, 96),
                    children: [for (final d in list) _DateCard(d)],
                  ),
          )),
    );
  }
}

class _DateCard extends ConsumerWidget {
  final PujaDate date;
  const _DateCard(this.date);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final next = date.nextDate;
    final today = DateTime.now();
    final days = next == null
        ? null
        : DateTime(next.year, next.month, next.day)
            .difference(DateTime(today.year, today.month, today.day))
            .inDays;
    final soon = days != null && days <= 14;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: soon ? colors.primary : colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('puja-date-${date.id}'),
          onTap: () => showPujaDateSheet(context, ref, existing: date),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                PujaGlyphView(
                    date.kind == 'birthday' || date.kind == 'anniversary'
                        ? PujaGlyph.diya
                        : PujaGlyph.lotus,
                    size: 36,
                    color: colors.primary,
                    accent: colors.accent),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(date.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 16)),
                        Text(
                            '${pujaKindLabel(date.kind)} · ${date.bsDay} ${bsMonthName(date.bsMonth)}',
                            style: TextStyle(color: colors.muted)),
                      ]),
                ),
              ]),
              if (next != null) ...[
                const SizedBox(height: AppSpace.sm),
                Text(
                  days == 0
                      ? tr('Today')
                      : days == 1
                          ? tr('Tomorrow')
                          : tr('In {0} days · {1}',
                              [days, S.of(context).day(next)]),
                  style: TextStyle(
                      color: soon ? colors.primary : colors.text,
                      fontWeight: soon ? FontWeight.w700 : null),
                ),
              ],
              const SizedBox(height: AppSpace.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: ValueKey('puja-date-plan-${date.id}'),
                  onPressed: () => context
                      .push(RouteNames.plannerPath(date.plannerOccasion)),
                  icon: const Icon(Icons.checklist_rounded, size: 18),
                  label: Text(tr('Get the puja list')),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Add or edit a date; [existing] also offers delete.
Future<void> showPujaDateSheet(BuildContext context, WidgetRef ref,
    {PujaDate? existing}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _PujaDateForm(existing: existing),
  );
}

class _PujaDateForm extends ConsumerStatefulWidget {
  final PujaDate? existing;
  const _PujaDateForm({this.existing});

  @override
  ConsumerState<_PujaDateForm> createState() => _PujaDateFormState();
}

class _PujaDateFormState extends ConsumerState<_PujaDateForm> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late String _kind = widget.existing?.kind ?? 'shraddha';
  late int _month =
      widget.existing?.bsMonth ?? DateTime.now().toNepaliDateTime().month;
  late int _day = widget.existing?.bsDay ?? 1;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      showMessage(context, tr('Add a name first.'));
      return;
    }
    setState(() => _saving = true);
    final body = {
      'name': name,
      'kind': _kind,
      'bsMonth': _month,
      'bsDay': _day,
      'nextDates': nextOccurrences(_month, _day).map(ymd).toList(),
    };
    try {
      final api = ref.read(apiClientProvider);
      final id = widget.existing?.id;
      if (id == null) {
        await api.post('/puja-dates', body);
      } else {
        await api.put('/puja-dates/$id', body);
      }
      ref.invalidate(pujaDatesProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(context, friendlyErrorMessage(e));
    }
  }

  Future<void> _delete() async {
    try {
      await ref
          .read(apiClientProvider)
          .delete('/puja-dates/${widget.existing!.id}');
      ref.invalidate(pujaDatesProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          AppSpace.page, 0, AppSpace.page, AppSpace.page + inset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
                widget.existing == null
                    ? tr('Add a family puja date')
                    : tr('Edit date'),
                style: AppText.heading(20, color: AppColors.of(context).text)),
            const SizedBox(height: AppSpace.md),
            TextField(
              key: const ValueKey('puja-date-name'),
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                  labelText: tr('Name'), hintText: tr("e.g. Ba's shraddha")),
            ),
            const SizedBox(height: AppSpace.md),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final k in PujaDate.kinds)
                ChoiceChip(
                  key: ValueKey('puja-kind-$k'),
                  label: Text(pujaKindLabel(k)),
                  selected: _kind == k,
                  onSelected: (_) => setState(() => _kind = k),
                ),
            ]),
            const SizedBox(height: AppSpace.md),
            Text(tr('Day on the Nepali calendar'),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: AppSpace.sm),
            Row(children: [
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<int>(
                  key: const ValueKey('puja-date-month'),
                  initialValue: _month,
                  isExpanded: true,
                  items: [
                    for (var m = 1; m <= 12; m++)
                      DropdownMenuItem(value: m, child: Text(bsMonthName(m))),
                  ],
                  onChanged: (v) => setState(() => _month = v ?? _month),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<int>(
                  key: const ValueKey('puja-date-day'),
                  initialValue: _day,
                  isExpanded: true,
                  items: [
                    for (var d = 1; d <= 32; d++)
                      DropdownMenuItem(value: d, child: Text('$d')),
                  ],
                  onChanged: (v) => setState(() => _day = v ?? _day),
                ),
              ),
            ]),
            const SizedBox(height: AppSpace.sm),
            Text(
              tr('Next: {0}', [
                S.of(context).day(nextOccurrences(_month, _day, count: 1).first)
              ]),
              style: TextStyle(
                  color: AppColors.of(context).muted, fontSize: AppText.small),
            ),
            const SizedBox(height: AppSpace.lg),
            ElevatedButton(
              key: const ValueKey('puja-date-save'),
              onPressed: _saving ? null : _save,
              child: Text(tr('Save')),
            ),
            if (widget.existing != null)
              TextButton(
                key: const ValueKey('puja-date-delete'),
                onPressed: _saving ? null : _delete,
                child: Text(tr('Delete'),
                    style: TextStyle(color: AppColors.of(context).error)),
              ),
          ],
        ),
      ),
    );
  }
}
