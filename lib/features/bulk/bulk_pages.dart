import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/network/json_reader.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/core/widgets/open_link.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

class BulkRequest {
  final String id;
  final String organisation;
  final String contactName;
  final String phone;
  final String city;
  final String? eventDate;
  final String items;
  final String status;
  final String adminNote;

  const BulkRequest({
    required this.id,
    required this.organisation,
    required this.items,
    required this.status,
    this.contactName = '',
    this.phone = '',
    this.city = '',
    this.eventDate,
    this.adminNote = '',
  });

  factory BulkRequest.fromJson(Map<String, dynamic> m) => BulkRequest(
        id: m.str('id'),
        organisation: m.str('organisation'),
        contactName: m.str('contactName'),
        phone: m.str('phone'),
        city: m.str('city'),
        eventDate: m.strOrNull('eventDate'),
        items: m.str('items'),
        status: m.str('status', 'new'),
        adminNote: m.str('adminNote'),
      );
}

const bulkStatuses = ['new', 'contacted', 'quoted', 'closed'];

String bulkStatusLabel(String s) => switch (s) {
      'new' => tr('Sent'),
      'contacted' => tr('Team contacted you'),
      'quoted' => tr('Quote ready'),
      _ => tr('Closed'),
    };

final myBulkRequestsProvider = FutureProvider.autoDispose<List<BulkRequest>>(
    (ref) async =>
        asJsonList(await ref.watch(apiClientProvider).get('/bulk-requests'))
            .map(BulkRequest.fromJson)
            .toList());

final adminBulkRequestsProvider = FutureProvider.autoDispose<List<BulkRequest>>(
    (ref) async => asJsonList(
            await ref.watch(apiClientProvider).get('/admin/bulk-requests'))
        .map(BulkRequest.fromJson)
        .toList());

/// Temples, schools and groups ask for a quote on a large order.
class BulkOrderPage extends ConsumerStatefulWidget {
  const BulkOrderPage({super.key});

  @override
  ConsumerState<BulkOrderPage> createState() => _BulkOrderPageState();
}

class _BulkOrderPageState extends ConsumerState<BulkOrderPage> {
  final _org = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _items = TextEditingController();
  DateTime? _date;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_org, _name, _phone, _city, _items]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _ready =>
      _org.text.trim().isNotEmpty &&
      _name.text.trim().isNotEmpty &&
      _phone.text.trim().length >= 7 &&
      _items.text.trim().length >= 5;

  Future<void> _send() async {
    setState(() => _busy = true);
    final d = _date;
    try {
      await ref.read(apiClientProvider).post('/bulk-requests', {
        'organisation': _org.text.trim(),
        'contactName': _name.text.trim(),
        'phone': _phone.text.trim(),
        if (_city.text.trim().isNotEmpty) 'city': _city.text.trim(),
        if (d != null)
          'eventDate':
              '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
        'items': _items.text.trim(),
      });
      ref.invalidate(myBulkRequestsProvider);
      for (final c in [_org, _items]) {
        c.clear();
      }
      setState(() => _date = null);
      if (mounted) {
        showMessage(context, tr('Request sent. Our team will call you soon.'));
      }
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final mine = ref.watch(myBulkRequestsProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: Text(tr('Bulk & temple orders'))),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.page),
        children: [
          Text(
              tr('Ordering for a temple, school, bhajan group or a big ceremony? Tell us what you need and we will send a quote with bulk prices.'),
              style: TextStyle(color: colors.muted, height: 1.4)),
          const SizedBox(height: AppSpace.lg),
          for (final (key, controller, label, type) in [
            ('bulk-org', _org, tr('Organisation or event'), TextInputType.text),
            ('bulk-name', _name, tr('Your name'), TextInputType.name),
            ('bulk-phone', _phone, tr('Phone'), TextInputType.phone),
            ('bulk-city', _city, tr('City (optional)'), TextInputType.text),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: TextField(
                textInputAction: TextInputAction.next,
                key: ValueKey(key),
                controller: controller,
                keyboardType: type,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: label),
              ),
            ),
          OutlinedButton.icon(
            key: const ValueKey('bulk-date'),
            onPressed: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                  context: context,
                  firstDate: now.add(const Duration(days: 1)),
                  lastDate: now.add(const Duration(days: 365)));
              if (picked != null) setState(() => _date = picked);
            },
            icon: const Icon(Icons.event_outlined, size: 18),
            label: Text(_date == null
                ? tr('Event date (optional)')
                : MaterialLocalizations.of(context).formatMediumDate(_date!)),
          ),
          const SizedBox(height: AppSpace.sm),
          TextField(
            key: const ValueKey('bulk-items'),
            controller: _items,
            maxLines: 5,
            maxLength: 4000,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
                labelText: tr('What do you need?'),
                hintText: tr('e.g. 500 diyo, 20 kg ghee, 200 incense packs')),
          ),
          FilledButton(
            key: const ValueKey('bulk-send'),
            onPressed: _busy || !_ready ? null : _send,
            child: Text(tr('Ask for a quote')),
          ),
          if (mine.isNotEmpty) ...[
            const SizedBox(height: AppSpace.xl),
            Text(tr('Your requests'),
                style: AppText.heading(16, color: colors.text)),
            for (final r in mine)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(r.organisation),
                subtitle:
                    Text(r.items, maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: Text(bulkStatusLabel(r.status),
                    style: TextStyle(
                        color: colors.primary, fontWeight: FontWeight.w600)),
              ),
          ],
        ],
      ),
    );
  }
}

/// Admin: follow up bulk requests (call, quote, close).
class AdminBulkRequestsPage extends ConsumerWidget {
  const AdminBulkRequestsPage({super.key});

  Future<void> _update(
      BuildContext context, WidgetRef ref, BulkRequest r) async {
    var status = r.status;
    final note = TextEditingController(text: r.adminNote);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setState) => AlertDialog(
          title: Text(r.organisation),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in bulkStatuses)
                ChoiceChip(
                  key: ValueKey('bulk-status-$s'),
                  label: Text(s),
                  selected: status == s,
                  onSelected: (_) => setState(() => status = s),
                ),
            ]),
            const SizedBox(height: AppSpace.md),
            TextField(
                controller: note,
                maxLines: 3,
                decoration: InputDecoration(labelText: tr('Team note'))),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(tr('Cancel'))),
            FilledButton(
                key: const ValueKey('bulk-save'),
                onPressed: () => Navigator.pop(c, true),
                child: Text(tr('Save'))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiClientProvider).patch('/admin/bulk-requests/${r.id}',
          {'status': status, 'adminNote': note.text.trim()});
      ref.invalidate(adminBulkRequestsProvider);
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final rows = ref.watch(adminBulkRequestsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Bulk requests'))),
      body: Refreshable(
          onRefresh: () => ref.refresh(adminBulkRequestsProvider.future),
          child: rows.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(
                title: tr('Could not load requests'),
                error: e,
                onRetry: () => ref.invalidate(adminBulkRequestsProvider)),
            data: (list) => list.isEmpty
                ? EmptyView(
                    icon: Icons.inventory_outlined,
                    title: tr('No bulk requests yet'),
                    subtitle: tr('Temple and group orders will show up here.'))
                : ListView(
                    padding: const EdgeInsets.all(AppSpace.page),
                    children: [
                      for (final r in list)
                        Container(
                          key: ValueKey('bulk-${r.id}'),
                          margin: const EdgeInsets.only(bottom: AppSpace.md),
                          padding: const EdgeInsets.all(AppSpace.md),
                          decoration: AppCard.decoration(context: context),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(
                                    child: Text(r.organisation,
                                        style: AppText.heading(16,
                                            color: colors.text))),
                                Text(r.status,
                                    style: TextStyle(
                                        color: r.status == 'new'
                                            ? colors.accentStrong
                                            : colors.muted,
                                        fontWeight: FontWeight.w600)),
                              ]),
                              Text(
                                  [
                                    r.contactName,
                                    r.phone,
                                    if (r.city.isNotEmpty) r.city,
                                    if (r.eventDate != null) r.eventDate!,
                                  ].join(' · '),
                                  style: TextStyle(color: colors.muted)),
                              const SizedBox(height: AppSpace.xs),
                              Text(r.items,
                                  style: TextStyle(color: colors.text)),
                              if (r.adminNote.isNotEmpty)
                                Text(tr('Note: {0}', [r.adminNote]),
                                    style: TextStyle(color: colors.muted)),
                              Wrap(spacing: AppSpace.sm, children: [
                                TextButton.icon(
                                  onPressed: () => ref.read(linkOpenerProvider)(
                                      Uri(scheme: 'tel', path: r.phone)),
                                  icon:
                                      const Icon(Icons.call_outlined, size: 18),
                                  label: Text(tr('Call')),
                                ),
                                TextButton(
                                  key: ValueKey('bulk-update-${r.id}'),
                                  onPressed: () => _update(context, ref, r),
                                  child: Text(tr('Update')),
                                ),
                              ]),
                            ],
                          ),
                        ),
                    ],
                  ),
          )),
    );
  }
}
