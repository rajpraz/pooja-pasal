import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/city_dropdown.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/addresses/domain/entities/address.dart';
import 'package:pooja_pasal/features/addresses/presentation/providers/address_providers.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/skeleton.dart';

class AddressesPage extends ConsumerWidget {
  const AddressesPage({super.key});

  void _openForm(BuildContext context, WidgetRef ref, String uid,
      {Address? existing}) {
    final labelController =
        TextEditingController(text: existing?.label ?? 'Home');
    final nameController =
        TextEditingController(text: existing?.recipientName ?? '');
    final phoneController = TextEditingController(text: existing?.phone ?? '');
    final addressController =
        TextEditingController(text: existing?.fullAddress ?? '');
    bool isDefault = existing?.isDefault ?? false;
    // Guards against a second tap saving the same address twice.
    var saving = false;
    String? city = existing?.city;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Padding(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
              left: 16,
              right: 16,
              top: 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    existing == null
                        ? tr('Add new address')
                        : tr('Edit address'),
                    style: const TextStyle(
                        fontSize: AppText.subtitle,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: AppSpace.md),
                Wrap(
                  spacing: 8,
                  children: ['Home', 'Office', 'Other'].map((option) {
                    return ChoiceChip(
                      label: Text(tr(option)),
                      selected: labelController.text == option,
                      onSelected: (_) =>
                          setSheetState(() => labelController.text = option),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpace.md),
                TextField(
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  controller: nameController,
                  decoration: InputDecoration(labelText: tr('Recipient name')),
                ),
                const SizedBox(height: AppSpace.sm),
                TextField(
                  textInputAction: TextInputAction.done,
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(labelText: tr('Phone number')),
                ),
                const SizedBox(height: AppSpace.sm),
                TextField(
                  controller: addressController,
                  maxLines: 2,
                  decoration: InputDecoration(labelText: tr('Full address')),
                ),
                CityDropdown(value: city, onChanged: (v) => city = v),
                const SizedBox(height: AppSpace.sm),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(tr('Set as default address')),
                  value: isDefault,
                  onChanged: (value) =>
                      setSheetState(() => isDefault = value ?? false),
                ),
                const SizedBox(height: AppSpace.sm),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    key: const ValueKey('address-save'),
                    onPressed: saving
                        ? null
                        : () async {
                            final name = nameController.text.trim();
                            final phone = phoneController.text.trim();
                            final fullAddress = addressController.text.trim();
                            if (name.isEmpty ||
                                phone.isEmpty ||
                                fullAddress.isEmpty) {
                              ScaffoldMessenger.of(sheetContext).showSnackBar(
                                  SnackBar(
                                      content: Text(
                                          tr('Please fill in all fields.'))));
                              return;
                            }
                            if (!RegExp(r'^[0-9+ -]{7,15}$').hasMatch(phone)) {
                              ScaffoldMessenger.of(sheetContext).showSnackBar(
                                  SnackBar(
                                      content: Text(tr(
                                          'Please enter a valid phone number.'))));
                              return;
                            }
                            final address = Address(
                              id: existing?.id ?? '',
                              label: labelController.text.trim().isEmpty
                                  ? 'Home'
                                  : labelController.text.trim(),
                              recipientName: name,
                              phone: phone,
                              fullAddress: fullAddress,
                              isDefault: isDefault,
                              city: city ?? '',
                            );
                            setSheetState(() => saving = true);
                            try {
                              if (existing == null) {
                                await ref
                                    .read(addressControllerProvider.notifier)
                                    .add(uid, address);
                              } else {
                                await ref
                                    .read(addressControllerProvider.notifier)
                                    .updateAddress(uid, address);
                              }
                              if (sheetContext.mounted) {
                                Navigator.pop(sheetContext);
                              }
                            } catch (e) {
                              if (!sheetContext.mounted) return;
                              setSheetState(() => saving = false);
                              ScaffoldMessenger.of(sheetContext).showSnackBar(
                                  SnackBar(
                                      content: Text(friendlyErrorMessage(e))));
                            }
                          },
                    child: Text(existing == null
                        ? tr('Save Address')
                        : tr('Save Changes')),
                  ),
                ),
                const SizedBox(height: AppSpace.lg),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _delete(
      BuildContext context, WidgetRef ref, String uid, String addressId) async {
    try {
      await ref.read(addressControllerProvider.notifier).delete(uid, addressId);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('Address removed'))));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    }
  }

  Future<void> _setDefault(
      BuildContext context, WidgetRef ref, String uid, String addressId) async {
    try {
      await ref
          .read(addressControllerProvider.notifier)
          .setDefault(uid, addressId);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    }
  }

  IconData _iconFor(String label) {
    switch (label) {
      case 'Office':
        return Icons.business_outlined;
      case 'Home':
        return Icons.home_outlined;
      default:
        return Icons.location_on_outlined;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    if (uid == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: Text(tr('Addresses'))),
        body: EmptyView(
          icon: Icons.location_on_outlined,
          title: tr('Sign in to manage addresses'),
          subtitle:
              tr('Saved addresses sync across devices once you\'re signed in.'),
          action: ElevatedButton(
            onPressed: () => context.go('${RouteNames.login}?role=buyer'),
            child: Text(tr('Sign In')),
          ),
        ),
      );
    }

    final addressesAsync = ref.watch(addressesProvider(uid));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(tr('Addresses'))),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(context, ref, uid),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: Refreshable(
          onRefresh: () => ref.refresh(addressesProvider(uid).future),
          child: addressesAsync.when(
            loading: () => const SingleChildScrollView(
                padding: EdgeInsets.all(AppSpace.page), child: SkeletonList()),
            error: (err, st) => ErrorView(
                title: tr('Could not load addresses'),
                error: err,
                onRetry: () => ref.invalidate(addressesProvider(uid))),
            data: (addresses) {
              if (addresses.isEmpty) {
                return EmptyView(
                  icon: Icons.location_on_outlined,
                  title: tr('No saved addresses yet'),
                  subtitle: tr('Tap + to add a delivery address.'),
                );
              }
              return ListView.builder(
                // Bottom room for the "+" button over the last row.
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                itemCount: addresses.length,
                itemBuilder: (context, index) {
                  final address = addresses[index];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                          color: address.isDefault
                              ? AppColors.accent
                              : AppColors.border,
                          width: address.isDefault ? 1.4 : 1),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(_iconFor(address.label),
                                color: AppColors.accent),
                            const SizedBox(width: AppSpace.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(tr(address.label),
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold)),
                                      if (address.isDefault) ...[
                                        const SizedBox(width: AppSpace.sm),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                              color: AppColors.accent,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      AppRadius.xs)),
                                          child: Text(tr('DEFAULT'),
                                              style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: AppText.micro,
                                                  fontWeight: FontWeight.w600)),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: AppSpace.xs),
                                  Text(address.recipientName,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600)),
                                  Text(address.phone,
                                      style: TextStyle(color: AppColors.muted)),
                                  Text(address.fullAddress,
                                      style: TextStyle(color: AppColors.muted)),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'edit') {
                                  _openForm(context, ref, uid,
                                      existing: address);
                                } else if (value == 'delete') {
                                  _delete(context, ref, uid, address.id);
                                } else if (value == 'default') {
                                  _setDefault(context, ref, uid, address.id);
                                }
                              },
                              itemBuilder: (context) => [
                                if (!address.isDefault)
                                  PopupMenuItem(
                                      value: 'default',
                                      child: Text(tr('Set as default'))),
                                PopupMenuItem(
                                    value: 'edit', child: Text(tr('Edit'))),
                                PopupMenuItem(
                                    value: 'delete', child: Text(tr('Delete'))),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          )),
    );
  }
}
