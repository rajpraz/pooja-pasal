import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/features/pandit/pandit_models.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

String _ymd(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

// ---- Buyer ----------------------------------------------------------------

/// Pandits and puja services shops offer, by occasion.
class PujaServicesPage extends ConsumerStatefulWidget {
  final String? occasion;
  const PujaServicesPage({super.key, this.occasion});

  @override
  ConsumerState<PujaServicesPage> createState() => _PujaServicesPageState();
}

class _PujaServicesPageState extends ConsumerState<PujaServicesPage> {
  late String? _occasion = widget.occasion;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final services = ref.watch(pujaServicesProvider(_occasion));
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Book a pandit')),
        actions: [
          TextButton(
            key: const ValueKey('my-bookings'),
            onPressed: () => context.push(RouteNames.myBookings),
            child: Text(tr('My bookings')),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.page, vertical: AppSpace.sm),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: AppSpace.sm),
                  child: ChoiceChip(
                    label: Text(tr('All')),
                    selected: _occasion == null,
                    onSelected: (_) => setState(() => _occasion = null),
                  ),
                ),
                for (final o in serviceOccasions)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpace.sm),
                    child: ChoiceChip(
                      key: ValueKey('service-occasion-$o'),
                      label: Text(occasionLabel(o)),
                      selected: _occasion == o,
                      onSelected: (_) => setState(() => _occasion = o),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: services.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(
                  title: tr('Could not load services'),
                  error: e,
                  onRetry: () =>
                      ref.invalidate(pujaServicesProvider(_occasion))),
              data: (list) => list.isEmpty
                  ? EmptyView(
                      icon: Icons.self_improvement_outlined,
                      title: tr('No pandits listed for this yet'),
                      subtitle: tr(
                          'Try another occasion, or check back soon as shops add their services.'),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
                          AppSpace.page, AppSpace.sm, AppSpace.page, 32),
                      children: [
                        for (final s in list)
                          Container(
                            key: ValueKey('service-${s.id}'),
                            margin: const EdgeInsets.only(bottom: AppSpace.md),
                            padding: const EdgeInsets.all(AppSpace.md),
                            decoration: AppCard.decoration(context: context),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.name,
                                    style: AppText.heading(17,
                                        color: colors.text)),
                                const SizedBox(height: 2),
                                Text(
                                    [
                                      s.shopName,
                                      occasionLabel(s.occasion),
                                      tr('about {0} min', [s.durationMinutes]),
                                      if (s.city.isNotEmpty) s.city,
                                    ].join(' · '),
                                    style: TextStyle(color: colors.muted)),
                                if (s.description.isNotEmpty) ...[
                                  const SizedBox(height: AppSpace.sm),
                                  Text(s.description,
                                      style: TextStyle(
                                          color: colors.text, height: 1.4)),
                                ],
                                const SizedBox(height: AppSpace.sm),
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: AppSpace.md,
                                  runSpacing: AppSpace.sm,
                                  children: [
                                    Text(tr('Rs.{0}', [amount(s.price)]),
                                        style: TextStyle(
                                            fontSize: AppText.subtitle,
                                            fontWeight: FontWeight.w700,
                                            color: colors.primary)),
                                    FilledButton(
                                      key: ValueKey('book-${s.id}'),
                                      onPressed: () =>
                                          showBookingSheet(context, ref, s),
                                      child: Text(tr('Book')),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showBookingSheet(
    BuildContext context, WidgetRef ref, PujaServiceOffer service) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _BookingSheet(service: service),
  );
}

class _BookingSheet extends ConsumerStatefulWidget {
  final PujaServiceOffer service;
  const _BookingSheet({required this.service});

  @override
  ConsumerState<_BookingSheet> createState() => _BookingSheetState();
}

class _BookingSheetState extends ConsumerState<_BookingSheet> {
  DateTime? _date;
  TimeOfDay _time = const TimeOfDay(hour: 9, minute: 0);
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _address.dispose();
    _phone.dispose();
    _note.dispose();
    super.dispose();
  }

  bool get _ready =>
      _date != null &&
      _address.text.trim().length >= 5 &&
      _phone.text.trim().length >= 7;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: now.add(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 180)),
      initialDate: _date ?? now.add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked == null || !mounted) return;
    if (picked.hour < 5 || picked.hour > 20) {
      showMessage(context, tr('Choose a time between 5 AM and 9 PM.'));
      return;
    }
    setState(() => _time = picked);
  }

  Future<void> _book() async {
    setState(() => _busy = true);
    final hh = _time.hour.toString().padLeft(2, '0');
    final mm = _time.minute.toString().padLeft(2, '0');
    try {
      await ref
          .read(apiClientProvider)
          .post('/puja-services/${widget.service.id}/book', {
        'date': _ymd(_date!),
        'time': '$hh:$mm',
        'address': _address.text.trim(),
        'phone': _phone.text.trim(),
        if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
      });
      ref.invalidate(myBookingsProvider);
      if (!mounted) return;
      Navigator.pop(context);
      showMessage(context, tr('Booking sent. The shop will confirm soon.'));
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page,
          MediaQuery.viewInsetsOf(context).bottom + AppSpace.lg),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.service.name,
                style: AppText.heading(20, color: colors.text)),
            Text(
                tr('{0} · Rs.{1}, paid to the pandit',
                    [widget.service.shopName, amount(widget.service.price)]),
                style: TextStyle(color: colors.muted)),
            const SizedBox(height: AppSpace.md),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('booking-date'),
                  onPressed: _pickDate,
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(_date == null ? tr('Pick a date') : _ymd(_date!)),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('booking-time'),
                  onPressed: _pickTime,
                  icon: const Icon(Icons.schedule_outlined, size: 18),
                  label: Text(_time.format(context)),
                ),
              ),
            ]),
            const SizedBox(height: AppSpace.sm),
            TextField(
              key: const ValueKey('booking-address'),
              controller: _address,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: tr('Where is the puja?')),
            ),
            const SizedBox(height: AppSpace.sm),
            TextField(
              key: const ValueKey('booking-phone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: tr('Phone')),
            ),
            const SizedBox(height: AppSpace.sm),
            TextField(
              controller: _note,
              maxLength: 500,
              decoration: InputDecoration(
                  labelText: tr('Note for the pandit (optional)')),
            ),
            FilledButton(
              key: const ValueKey('booking-send'),
              onPressed: _busy || !_ready ? null : _book,
              child: Text(tr('Send booking')),
            ),
          ],
        ),
      ),
    );
  }
}

class MyBookingsPage extends ConsumerWidget {
  const MyBookingsPage({super.key});

  Future<void> _cancel(
      BuildContext context, WidgetRef ref, PujaBooking b) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Cancel this booking?')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(tr('Keep'))),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(tr('Cancel booking'))),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await ref.read(apiClientProvider).post('/bookings/${b.id}/cancel');
      ref.invalidate(myBookingsProvider);
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = ref.watch(myBookingsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('My puja bookings'))),
      body: bookings.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
            title: tr('Could not load your bookings'),
            error: e,
            onRetry: () => ref.invalidate(myBookingsProvider)),
        data: (list) => list.isEmpty
            ? EmptyView(
                icon: Icons.self_improvement_outlined,
                title: tr('No bookings yet'),
                subtitle: tr('Book a pandit for your next puja.'),
                action: FilledButton(
                    onPressed: () => context.push(RouteNames.pandits),
                    child: Text(tr('Book a pandit'))),
              )
            : ListView(
                padding: const EdgeInsets.all(AppSpace.page),
                children: [
                  for (final b in list)
                    _BookingCard(
                      booking: b,
                      actions: [
                        if (b.isOpen && hasPlan(b.occasion))
                          TextButton(
                            key: ValueKey('booking-items-${b.id}'),
                            onPressed: () => context
                                .push(RouteNames.plannerPath(b.occasion)),
                            child: Text(tr('Get the puja items')),
                          ),
                        if (b.isOpen)
                          TextButton(
                            key: ValueKey('booking-cancel-${b.id}'),
                            onPressed: () => _cancel(context, ref, b),
                            child: Text(tr('Cancel')),
                          ),
                      ],
                    ),
                ],
              ),
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  final PujaBooking booking;
  final List<Widget> actions;
  final bool forSeller;
  const _BookingCard(
      {required this.booking, this.actions = const [], this.forSeller = false});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final b = booking;
    final statusColor = switch (b.status) {
      'confirmed' || 'completed' => colors.success,
      'pending' => colors.accentStrong,
      _ => colors.muted,
    };
    return Container(
      key: ValueKey('booking-${b.id}'),
      margin: const EdgeInsets.only(bottom: AppSpace.md),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: AppCard.decoration(context: context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(b.serviceName, style: AppText.heading(16, color: colors.text)),
          Text(bookingStatusLabel(b.status),
              key: ValueKey('booking-status-${b.id}'),
              style:
                  TextStyle(color: statusColor, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(
              [
                '${b.date} ${b.time}',
                if (forSeller && b.buyerName.isNotEmpty) b.buyerName,
                if (!forSeller && b.shopName.isNotEmpty) b.shopName,
                tr('Rs.{0}', [amount(b.price)]),
              ].join(' · '),
              style: TextStyle(color: colors.muted)),
          if (forSeller) ...[
            const SizedBox(height: AppSpace.xs),
            Text('${b.address} · ${b.phone}',
                style: TextStyle(color: colors.text)),
          ],
          if (b.note.isNotEmpty)
            Text(tr('Note: {0}', [b.note]),
                style: TextStyle(color: colors.text)),
          if (b.sellerNote.isNotEmpty)
            Text(tr('From the shop: {0}', [b.sellerNote]),
                style: TextStyle(color: colors.text)),
          if (actions.isNotEmpty) Wrap(spacing: AppSpace.sm, children: actions),
        ],
      ),
    );
  }
}

// ---- Seller ---------------------------------------------------------------

/// The shop's puja services, and the bookings buyers made.
class SellerServicesPage extends ConsumerWidget {
  const SellerServicesPage({super.key});

  Future<void> _move(
      BuildContext context, WidgetRef ref, PujaBooking b, String status) async {
    String? note;
    if (status == 'declined' || status == 'cancelled') {
      final controller = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(tr('Tell the buyer why (optional)')),
          content: TextField(
              key: const ValueKey('booking-note'),
              controller: controller,
              maxLength: 500),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(tr('Back'))),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(tr('Send'))),
          ],
        ),
      );
      if (ok != true) return;
      note = controller.text.trim();
    }
    try {
      await ref.read(apiClientProvider).post(
          '/seller/bookings/${b.id}/status', {
        'status': status,
        if (note != null && note.isNotEmpty) 'note': note
      });
      ref.invalidate(sellerBookingsProvider);
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.watch(sellerServicesProvider);
    final bookings = ref.watch(sellerBookingsProvider);
    final colors = AppColors.of(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr('Puja services')),
          bottom: TabBar(tabs: [
            Tab(text: tr('Bookings')),
            Tab(text: tr('My services')),
          ]),
        ),
        floatingActionButton: FloatingActionButton.extended(
          key: const ValueKey('service-add'),
          onPressed: () => showServiceSheet(context, ref, null),
          icon: const Icon(Icons.add),
          label: Text(tr('Add service')),
        ),
        body: TabBarView(children: [
          bookings.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(
                title: tr('Could not load bookings'),
                error: e,
                onRetry: () => ref.invalidate(sellerBookingsProvider)),
            data: (list) => list.isEmpty
                ? EmptyView(
                    icon: Icons.event_available_outlined,
                    title: tr('No bookings yet'),
                    subtitle: tr(
                        'Add a service and buyers can book you for their puja.'),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpace.page, AppSpace.page, AppSpace.page, 96),
                    children: [
                      for (final b in list)
                        _BookingCard(
                          booking: b,
                          forSeller: true,
                          actions: [
                            if (b.status == 'pending') ...[
                              FilledButton(
                                key: ValueKey('booking-confirm-${b.id}'),
                                onPressed: () =>
                                    _move(context, ref, b, 'confirmed'),
                                child: Text(tr('Confirm')),
                              ),
                              TextButton(
                                key: ValueKey('booking-decline-${b.id}'),
                                onPressed: () =>
                                    _move(context, ref, b, 'declined'),
                                child: Text(tr('Decline')),
                              ),
                            ],
                            if (b.status == 'confirmed') ...[
                              FilledButton(
                                key: ValueKey('booking-complete-${b.id}'),
                                onPressed: () =>
                                    _move(context, ref, b, 'completed'),
                                child: Text(tr('Mark done')),
                              ),
                              TextButton(
                                onPressed: () =>
                                    _move(context, ref, b, 'cancelled'),
                                child: Text(tr('Cancel')),
                              ),
                            ],
                          ],
                        ),
                    ],
                  ),
          ),
          services.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(
                title: tr('Could not load services'),
                error: e,
                onRetry: () => ref.invalidate(sellerServicesProvider)),
            data: (list) => list.isEmpty
                ? EmptyView(
                    icon: Icons.self_improvement_outlined,
                    title: tr('Offer puja services'),
                    subtitle: tr(
                        'List the pujas your pandit performs, with a price. Buyers book a date and you confirm.'),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpace.page, AppSpace.page, AppSpace.page, 96),
                    children: [
                      for (final s in list)
                        Card(
                          child: ListTile(
                            key: ValueKey('my-service-${s.id}'),
                            title: Text(s.name),
                            subtitle: Text(
                                [
                                  occasionLabel(s.occasion),
                                  tr('Rs.{0}', [amount(s.price)]),
                                  if (!s.isActive) tr('Hidden'),
                                ].join(' · '),
                                style: TextStyle(color: colors.muted)),
                            trailing: const Icon(Icons.edit_outlined),
                            onTap: () => showServiceSheet(context, ref, s),
                          ),
                        ),
                    ],
                  ),
          ),
        ]),
      ),
    );
  }
}

Future<void> showServiceSheet(
    BuildContext context, WidgetRef ref, PujaServiceOffer? existing) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ServiceSheet(existing: existing),
  );
}

class _ServiceSheet extends ConsumerStatefulWidget {
  final PujaServiceOffer? existing;
  const _ServiceSheet({this.existing});

  @override
  ConsumerState<_ServiceSheet> createState() => _ServiceSheetState();
}

class _ServiceSheetState extends ConsumerState<_ServiceSheet> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _price =
      TextEditingController(text: widget.existing?.price.toStringAsFixed(0));
  late final _minutes =
      TextEditingController(text: '${widget.existing?.durationMinutes ?? 90}');
  late final _city = TextEditingController(text: widget.existing?.city);
  late final _description =
      TextEditingController(text: widget.existing?.description);
  late String _occasion = widget.existing?.occasion ?? 'satyanarayan';
  late bool _active = widget.existing?.isActive ?? true;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _price, _minutes, _city, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _ready =>
      _name.text.trim().isNotEmpty &&
      double.tryParse(_price.text.trim()) != null &&
      (int.tryParse(_minutes.text.trim()) ?? 0) >= 15;

  Future<void> _save() async {
    setState(() => _busy = true);
    final api = ref.read(apiClientProvider);
    final body = {
      'name': _name.text.trim(),
      'occasion': _occasion,
      'price': double.parse(_price.text.trim()),
      'durationMinutes': int.parse(_minutes.text.trim()),
      'city': _city.text.trim(),
      'description': _description.text.trim(),
      'isActive': _active,
    };
    try {
      final existing = widget.existing;
      if (existing == null) {
        await api.post('/seller/puja-services', body);
      } else {
        await api.put('/seller/puja-services/${existing.id}', body);
      }
      ref.invalidate(sellerServicesProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    try {
      await ref
          .read(apiClientProvider)
          .delete('/seller/puja-services/${widget.existing!.id}');
      ref.invalidate(sellerServicesProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page,
          MediaQuery.viewInsetsOf(context).bottom + AppSpace.lg),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
                widget.existing == null
                    ? tr('Add a puja service')
                    : tr('Edit service'),
                style: AppText.heading(20, color: colors.text)),
            const SizedBox(height: AppSpace.md),
            TextField(
              key: const ValueKey('service-name'),
              controller: _name,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                  labelText: tr('Name'),
                  hintText: tr('e.g. Satyanarayan puja with katha')),
            ),
            const SizedBox(height: AppSpace.sm),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _occasion,
              decoration: InputDecoration(labelText: tr('Occasion')),
              items: [
                for (final o in serviceOccasions)
                  DropdownMenuItem(value: o, child: Text(occasionLabel(o))),
              ],
              onChanged: (v) => setState(() => _occasion = v ?? _occasion),
            ),
            const SizedBox(height: AppSpace.sm),
            Row(children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('service-price'),
                  controller: _price,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: tr('Price (Rs.)')),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: TextField(
                  key: const ValueKey('service-minutes'),
                  controller: _minutes,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: tr('Minutes')),
                ),
              ),
            ]),
            const SizedBox(height: AppSpace.sm),
            TextField(
              controller: _city,
              decoration: InputDecoration(
                  labelText: tr('City (leave empty for anywhere)')),
            ),
            const SizedBox(height: AppSpace.sm),
            TextField(
              controller: _description,
              maxLines: 3,
              maxLength: 1000,
              decoration:
                  InputDecoration(labelText: tr("What's included (optional)")),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Show to buyers')),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            FilledButton(
              key: const ValueKey('service-save'),
              onPressed: _busy || !_ready ? null : _save,
              child: Text(tr('Save')),
            ),
            if (widget.existing != null)
              TextButton(
                onPressed: _busy ? null : _delete,
                style: TextButton.styleFrom(foregroundColor: colors.error),
                child: Text(tr('Delete service')),
              ),
          ],
        ),
      ),
    );
  }
}
