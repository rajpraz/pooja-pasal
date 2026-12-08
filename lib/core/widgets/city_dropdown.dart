import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/features/checkout/presentation/checkout_providers.dart';

/// Picks a delivery city. Takes no space if the list can't be loaded.
class CityDropdown extends ConsumerWidget {
  final String? value;
  final ValueChanged<String?> onChanged;

  const CityDropdown({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cities = ref.watch(citiesProvider).value ?? const <String>[];
    if (cities.isEmpty) return const SizedBox.shrink();
    return DropdownButtonFormField<String>(
      // Rebuilt when the chosen city is set from outside (a saved address).
      key: ValueKey('city-$value'),
      initialValue: cities.contains(value) ? value : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: tr('Delivery city')),
      items: [
        for (final city in cities)
          DropdownMenuItem(value: city, child: Text(tr(city))),
      ],
      onChanged: onChanged,
    );
  }
}
