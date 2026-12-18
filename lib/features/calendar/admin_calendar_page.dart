import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/features/admin/shared/admin_ui.dart';
import 'package:pooja_pasal/features/calendar/calendar_data.dart';
import 'package:pooja_pasal/features/calendar/calendar_event.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Admins keep the calendar from the official patro.
class AdminCalendarPage extends ConsumerWidget {
  const AdminCalendarPage({super.key});

  Future<void> _edit(BuildContext context, [CalendarEvent? event]) =>
      showDialog<void>(
          context: context, builder: (_) => _EventDialog(existing: event));

  Future<void> _delete(
      BuildContext context, WidgetRef ref, CalendarEvent event) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Delete {0}?', [event.name])),
        content: Text(tr('Buyers will no longer be reminded about this date.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child:
                  Text(tr('Delete'), style: TextStyle(color: AppColors.error))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(calendarDataSourceProvider).delete(event.id);
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(calendarProvider);
    final s = S.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(tr('Festival calendar'))),
      floatingActionButton: (events.value?.isEmpty ?? true)
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _edit(context),
              icon: const Icon(Icons.add),
              label: Text(tr('Add date')),
            ),
      body: events.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
            title: tr('Could not load the calendar'),
            error: e,
            onRetry: () => ref.invalidate(calendarProvider)),
        data: (list) {
          if (list.isEmpty) {
            return EmptyView(
              icon: Icons.event_outlined,
              title: tr('No dates yet'),
              subtitle: tr(
                  'Add Dashain, Teej, Tihar and Ekadashi dates from the official patro. Buyers are reminded before festivals.'),
              action: FilledButton.icon(
                onPressed: () => _edit(context),
                icon: const Icon(Icons.add),
                label: Text(tr('Add the first date')),
              ),
            );
          }
          final sorted = [...list]..sort((a, b) => a.date.compareTo(b.date));
          final upcoming =
              sorted.where((e) => !e.date.isBefore(today)).toList();
          final past =
              sorted.where((e) => e.date.isBefore(today)).toList().reversed;
          Widget row(CalendarEvent event, {bool isPast = false}) {
            final days =
                DateTime(event.date.year, event.date.month, event.date.day)
                    .difference(today)
                    .inDays;
            final color =
                event.isFestival ? AppColors.accent : AppColors.khaltiPurple;
            return Opacity(
              opacity: isPast ? 0.55 : 1,
              child: AdminCard(
                onTap: () => _edit(context, event),
                padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 56,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(formatCount(event.date.day),
                              style: TextStyle(
                                  color: color,
                                  fontSize: AppText.number,
                                  fontWeight: FontWeight.w800,
                                  height: 1)),
                          const SizedBox(height: AppSpace.xs),
                          Text(
                              const [
                                'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', //
                                'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
                              ][event.date.month - 1],
                              style: TextStyle(
                                  color: color,
                                  fontSize: AppText.micro,
                                  fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              L10n.nepali && event.nameNe.isNotEmpty
                                  ? event.nameNe
                                  : event.name,
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.text)),
                          const SizedBox(height: AppSpace.xxs),
                          Text(s.day(event.date),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: AppColors.muted,
                                  fontSize: AppText.small)),
                          const SizedBox(height: AppSpace.xs),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              StatusPill(
                                  label: event.isFestival
                                      ? tr('Festival')
                                      : tr('Ekadashi'),
                                  color: color),
                              if (!isPast)
                                StatusPill(
                                  label: days == 0
                                      ? tr('Today')
                                      : days == 1
                                          ? tr('Tomorrow')
                                          : tr('In {0} days', [days]),
                                  color: days <= 7
                                      ? AppColors.success
                                      : AppColors.muted,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: tr('Delete'),
                      icon: Icon(Icons.delete_outline, color: AppColors.muted),
                      onPressed: () => _delete(context, ref, event),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView(
            padding: EdgeInsets.fromLTRB(
                16, 4, 16, fabClearance + MediaQuery.paddingOf(context).bottom),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                child: Text(
                    tr(
                        'Add Dashain, Teej, Tihar and Ekadashi dates from the official patro. Buyers are reminded before festivals.'),
                    style: TextStyle(
                        color: AppColors.muted, fontSize: AppText.small)),
              ),
              if (upcoming.isNotEmpty) ...[
                SectionHeader(title: tr('Upcoming')),
                for (final e in upcoming) row(e),
              ],
              if (past.isNotEmpty) ...[
                SectionHeader(title: tr('Past')),
                for (final e in past) row(e, isPast: true),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _EventDialog extends ConsumerStatefulWidget {
  final CalendarEvent? existing;

  const _EventDialog({this.existing});

  @override
  ConsumerState<_EventDialog> createState() => _EventDialogState();
}

class _EventDialogState extends ConsumerState<_EventDialog> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _nameNe =
      TextEditingController(text: widget.existing?.nameNe ?? '');
  late final _tag =
      TextEditingController(text: widget.existing?.festivalTag ?? '');
  late String _kind = widget.existing?.kind ?? 'festival';
  late DateTime? _date = widget.existing?.date;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _nameNe, _tag]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? today,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: DateTime(today.year + 2, 12, 31),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final date = _date;
    if (_name.text.trim().isEmpty || date == null) {
      setState(() => _error = tr('Enter a name and choose a date'));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(calendarDataSourceProvider).save(CalendarEvent(
            id: widget.existing?.id ?? '',
            name: _name.text.trim(),
            nameNe: _nameNe.text.trim(),
            date: date,
            kind: _kind,
            festivalTag: _tag.text.trim(),
            reminderDays: widget.existing?.reminderDays ?? 10,
          ));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final date = _date;
    return AlertDialog(
      title: Text(widget.existing == null ? tr('Add date') : tr('Edit date')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            initialValue: _kind,
            decoration: InputDecoration(labelText: tr('Type')),
            items: [
              DropdownMenuItem(value: 'festival', child: Text(tr('Festival'))),
              DropdownMenuItem(value: 'ekadashi', child: Text(tr('Ekadashi'))),
            ],
            onChanged: (v) => setState(() => _kind = v ?? 'festival'),
          ),
          TextField(
              textCapitalization: TextCapitalization.words,
              controller: _name,
              decoration: InputDecoration(labelText: tr('Name (English)'))),
          TextField(
              textCapitalization: TextCapitalization.words,
              controller: _nameNe,
              decoration: InputDecoration(labelText: tr('Name (Nepali)'))),
          TextField(
              controller: _tag,
              decoration: InputDecoration(
                  labelText: tr('Festival tag on products (optional)'),
                  hintText: 'Tihar')),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
                date == null ? tr('Choose a date') : S.of(context).day(date)),
            trailing: const Icon(Icons.calendar_today),
            onTap: _pickDate,
          ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: AppColors.error)),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
        FilledButton(
            onPressed: _saving ? null : _save, child: Text(tr('Save'))),
      ],
    );
  }
}
