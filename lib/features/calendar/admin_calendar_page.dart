import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/features/calendar/calendar_data.dart';
import 'package:pooja_pasal/features/calendar/calendar_event.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Admins keep the calendar from the official patro.
class AdminCalendarPage extends ConsumerWidget {
  const AdminCalendarPage({super.key});

  Future<void> _edit(BuildContext context, [CalendarEvent? event]) =>
      showDialog<void>(
          context: context, builder: (_) => _EventDialog(existing: event));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(calendarProvider);
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Festival calendar'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        icon: const Icon(Icons.add),
        label: Text(tr('Add date')),
      ),
      body: events.when(
        loading: () => const LoadingView(),
        error: (e, _) => Center(child: Text(friendlyErrorMessage(e))),
        data: (list) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            Text(
                tr('Add Dashain, Teej, Tihar and Ekadashi dates from the official patro. Buyers are reminded before festivals.'),
                style: TextStyle(color: AppColors.muted)),
            for (final event in list)
              Card(
                child: ListTile(
                  onTap: () => _edit(context, event),
                  title: Text(event.name),
                  subtitle: Text(
                      '${s.day(event.date)} · ${event.isFestival ? tr('Festival') : tr('Ekadashi')}'),
                  trailing: IconButton(
                    tooltip: tr('Delete'),
                    icon: Icon(Icons.delete_outline, color: AppColors.error),
                    onPressed: () async {
                      try {
                        await ref
                            .read(calendarDataSourceProvider)
                            .delete(event.id);
                      } catch (e) {
                        if (context.mounted) {
                          showMessage(context, friendlyErrorMessage(e));
                        }
                      }
                    },
                  ),
                ),
              ),
          ],
        ),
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
              controller: _name,
              decoration: InputDecoration(labelText: tr('Name (English)'))),
          TextField(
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
