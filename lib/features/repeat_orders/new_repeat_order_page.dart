import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/city_dropdown.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/features/addresses/domain/entities/address.dart';
import 'package:pooja_pasal/features/addresses/presentation/providers/address_providers.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/calendar/calendar_data.dart';
import 'package:pooja_pasal/features/cart/domain/entities/cart_item.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/repeat_orders/repeat_order.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Turns what is in the cart into a repeat order.
class NewRepeatOrderPage extends ConsumerStatefulWidget {
  /// What to repeat; the cart when not given (e.g. a product page's
  /// "Get it every week" passes just that product).
  final List<CartItem>? items;

  /// `weekly` unless a preset (the monthly box) says otherwise.
  final String initialFrequency;

  const NewRepeatOrderPage(
      {super.key, this.items, this.initialFrequency = 'weekly'});

  @override
  ConsumerState<NewRepeatOrderPage> createState() => _NewRepeatOrderPageState();
}

class _NewRepeatOrderPageState extends ConsumerState<NewRepeatOrderPage> {
  List<CartItem>? _items;
  List<Address> _addresses = const [];
  Address? _address;
  String? _city;
  late String _frequency = widget.initialFrequency;
  late DateTime _start = _tomorrow.add(const Duration(days: 1));
  bool _saving = false;

  static DateTime get _tomorrow {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + 1);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    try {
      final items = widget.items ??
          await ref.read(cartRepositoryProvider).streamCart(uid).first;
      final addresses =
          await ref.read(addressRepositoryProvider).streamAddresses(uid).first;
      if (!mounted) return;
      final preferred = addresses.where((a) => a.isDefault).firstOrNull ??
          addresses.firstOrNull;
      setState(() {
        _items = items;
        _addresses = addresses;
        _address = preferred;
        _city = preferred?.city;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _items = const []);
      showMessage(context, friendlyErrorMessage(e));
    }
  }

  Future<void> _pickStart() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: _tomorrow,
      lastDate: _tomorrow.add(const Duration(days: 59)),
    );
    if (picked != null) setState(() => _start = picked);
  }

  Future<void> _save() async {
    final address = _address;
    if (address == null) {
      showMessage(context, tr('Add a delivery address first'));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(repeatOrderDataSourceProvider).create(
            items: _items!,
            frequency: _frequency,
            startDate: _start,
            addressId: address.id,
            city: _city,
          );
      if (!mounted) return;
      showMessage(context, tr('Repeat order saved'));
      context.pushReplacement(RouteNames.repeatOrders);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(context, friendlyErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    // Offered only once an admin has put Ekadashi dates on the calendar.
    final hasEkadashi =
        ref.watch(calendarProvider).value?.any((e) => !e.isFestival) ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Order these regularly'))),
      body: items == null
          ? const LoadingView()
          : items.isEmpty
              ? EmptyView(
                  icon: Icons.shopping_cart_outlined,
                  title: tr('Your cart is empty'),
                  subtitle: tr(
                      'Add the items you buy often, then set how often to send them.'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final item in items)
                      Text('${item.qty} × ${item.name}'),
                    const SizedBox(height: AppSpace.lg),
                    Wrap(spacing: 8, children: [
                      for (final f in [
                        'daily',
                        'weekly',
                        'monthly',
                        if (hasEkadashi) 'ekadashi'
                      ])
                        ChoiceChip(
                          label: Text(frequencyLabel(f)),
                          selected: _frequency == f,
                          onSelected: (_) => setState(() => _frequency = f),
                        ),
                    ]),
                    if (_frequency != 'ekadashi')
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(tr('First delivery')),
                        subtitle: Text(S.of(context).day(_start)),
                        trailing: const Icon(Icons.calendar_today),
                        onTap: _pickStart,
                      ),
                    const SizedBox(height: AppSpace.sm),
                    if (_addresses.isEmpty)
                      OutlinedButton(
                        onPressed: () async {
                          await context.push(RouteNames.addresses);
                          await _load();
                        },
                        child: Text(tr('Add a delivery address')),
                      )
                    else
                      DropdownButtonFormField<String>(
                        initialValue: _address?.id,
                        isExpanded: true,
                        decoration:
                            InputDecoration(labelText: tr('Deliver to')),
                        items: [
                          for (final a in _addresses)
                            DropdownMenuItem(
                                value: a.id,
                                child: Text(a.formatted,
                                    overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (id) => setState(() {
                          _address = _addresses.firstWhere((a) => a.id == id);
                          _city = _address!.city;
                        }),
                      ),
                    CityDropdown(
                        value: _city,
                        onChanged: (c) => setState(() => _city = c)),
                    const SizedBox(height: AppSpace.md),
                    Text(
                        tr('Each order is placed the day before, at that day\'s prices, and paid in cash on delivery. You can pause or delete it any time.'),
                        style: TextStyle(color: AppColors.muted)),
                    const SizedBox(height: AppSpace.lg),
                    ElevatedButton(
                      onPressed: _saving ? null : _save,
                      child: Text(tr('Save repeat order')),
                    ),
                  ],
                ),
    );
  }
}
