import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/upload_service.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/checkout/presentation/checkout_providers.dart';
import 'package:pooja_pasal/features/shops/domain/shop.dart';
import 'package:pooja_pasal/features/shops/presentation/shop_providers.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// The seller edits what buyers see on their storefront.
class ShopProfileEditPage extends ConsumerWidget {
  const ShopProfileEditPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shop = ref.watch(myShopProvider);
    return shop.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (e, _) =>
          Scaffold(appBar: AppBar(), body: Center(child: Text('$e'))),
      data: (s) => _ShopForm(shop: s),
    );
  }
}

class _ShopForm extends ConsumerStatefulWidget {
  final Shop shop;

  const _ShopForm({required this.shop});

  @override
  ConsumerState<_ShopForm> createState() => _ShopFormState();
}

class _ShopFormState extends ConsumerState<_ShopForm> {
  late final _tagline = TextEditingController(text: widget.shop.tagline);
  late final _about = TextEditingController(text: widget.shop.about);
  late final _city = TextEditingController(text: widget.shop.city);
  late final _address = TextEditingController(text: widget.shop.address);
  late final _phone = TextEditingController(text: widget.shop.contactPhone);
  late final _hours = TextEditingController(text: widget.shop.openingHours);
  late final _fee = TextEditingController(
      text: widget.shop.usesDefaultDelivery
          ? ''
          : widget.shop.deliveryFee.toStringAsFixed(0));
  late final _freeAbove = TextEditingController(
      text: widget.shop.usesDefaultDelivery ||
              widget.shop.freeDeliveryThreshold == 0
          ? ''
          : widget.shop.freeDeliveryThreshold.toStringAsFixed(0));
  late bool _ownFee = !widget.shop.usesDefaultDelivery;
  late bool _pickup = widget.shop.offersPickup;
  late final Set<String> _areas = {...widget.shop.deliveryAreas};
  late final _pan = TextEditingController(text: widget.shop.panNumber);
  late String _logo = widget.shop.logo;
  File? _newLogo;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [
      _tagline,
      _about,
      _city,
      _address,
      _phone,
      _hours,
      _fee,
      _freeAbove,
      _pan
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final fee = double.tryParse(_fee.text.trim());
    final freeAbove = double.tryParse(_freeAbove.text.trim()) ?? 0;
    if (_ownFee && (fee == null || fee < 0 || fee > 5000)) {
      showMessage(context, tr('Enter a delivery fee between Rs.0 and Rs.5000'));
      return;
    }
    setState(() => _saving = true);
    try {
      final file = _newLogo;
      if (file != null) {
        _logo = await ref
            .read(uploadServiceProvider)
            .uploadImage(file, folder: UploadFolders.productImages);
      }
      await ref.read(shopDataSourceProvider).updateMyShop(Shop(
            id: widget.shop.id,
            shopName: widget.shop.shopName,
            tagline: _tagline.text.trim(),
            about: _about.text.trim(),
            city: _city.text.trim(),
            address: _address.text.trim(),
            contactPhone: _phone.text.trim(),
            openingHours: _hours.text.trim(),
            logo: _logo,
            usesDefaultDelivery: !_ownFee,
            deliveryFee: fee ?? 0,
            freeDeliveryThreshold: freeAbove,
            offersPickup: _pickup,
            deliveryAreas: _areas.toList(),
            panNumber: _pan.text.trim(),
          ));
      if (mounted) showMessage(context, tr('Shop profile saved'));
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(TextEditingController c, String label,
          {String? hint,
          int maxLength = 120,
          int lines = 1,
          TextInputType? type}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: TextField(
          controller: c,
          maxLength: maxLength,
          maxLines: lines,
          keyboardType: type,
          decoration: InputDecoration(labelText: label, hintText: hint),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('My Shop Profile')),
        actions: [
          TextButton(
            onPressed: () => context.push(RouteNames.shopPath(widget.shop.id)),
            child: Text(tr('Preview')),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: GestureDetector(
              onTap: () async {
                final x =
                    await ImagePicker().pickImage(source: ImageSource.gallery);
                if (x != null) setState(() => _newLogo = File(x.path));
              },
              child: Stack(
                children: [
                  ClipOval(
                    child: SizedBox(
                      width: 88,
                      height: 88,
                      child: _newLogo != null
                          ? Image.file(_newLogo!, fit: BoxFit.cover)
                          : ProductImage(
                              url: _logo,
                              name: widget.shop.shopName,
                              borderRadius: BorderRadius.zero),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: CircleAvatar(
                        radius: 14,
                        backgroundColor: AppColors.accentStrong,
                        child: Icon(Icons.edit,
                            size: 14, color: AppColors.onAccent)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Center(
            child: Text(widget.shop.shopName,
                style: const TextStyle(
                    fontSize: AppText.title, fontWeight: FontWeight.bold)),
          ),
          Center(
            child: Text(
                tr('Shop name is set when your application is approved.'),
                style: TextStyle(
                    fontSize: AppText.caption, color: AppColors.muted)),
          ),
          const SizedBox(height: AppSpace.lg),
          _field(_tagline, tr('Tagline'),
              hint: tr('e.g. Pooja samagri since 1985'), maxLength: 160),
          _field(_about, tr('About your pasal'),
              hint: tr('Your story, specialities, delivery area'),
              maxLength: 2000,
              lines: 4),
          _field(_address, tr('Address'),
              hint: tr('e.g. Gaushala'), maxLength: 255),
          _field(_city, tr('City'), maxLength: 80),
          _field(_phone, tr('Contact phone (shown to buyers)'),
              maxLength: 32, type: TextInputType.phone),
          _field(_hours, tr('Opening hours'), hint: tr('e.g. Daily 6am – 8pm')),
          const Divider(height: 24),
          Text(tr('Delivery & pickup'),
              style: const TextStyle(
                  fontSize: AppText.subtitle, fontWeight: FontWeight.bold)),
          SwitchListTile(
            key: const ValueKey('shop-own-fee'),
            contentPadding: EdgeInsets.zero,
            title: Text(tr('Set my own delivery fee')),
            subtitle: Text(_ownFee
                ? tr('Charged once per order from your shop')
                : widget.shop.usesDefaultDelivery
                    ? tr('Using the platform fee (Rs.{0})',
                        [amount(widget.shop.deliveryFee)])
                    : tr("Using the platform's standard fee")),
            value: _ownFee,
            onChanged: (v) => setState(() => _ownFee = v),
          ),
          if (_ownFee) ...[
            _field(_fee, tr('Delivery fee (Rs.)'),
                hint: 'e.g. 60', maxLength: 6, type: TextInputType.number),
            _field(_freeAbove, tr('Free delivery above (Rs.)'),
                hint: tr('Leave empty for never'),
                maxLength: 8,
                type: TextInputType.number),
          ],
          SwitchListTile(
            key: const ValueKey('shop-offers-pickup'),
            contentPadding: EdgeInsets.zero,
            title: Text(tr('Buyers can pick up from my shop')),
            subtitle: Text(tr(
                'Free for the buyer. Uses your address above: {0}',
                [_address.text.isEmpty ? tr('add one first') : _address.text])),
            value: _pickup,
            onChanged: (v) => setState(() => _pickup = v),
          ),
          Text(tr('Where do you deliver?'),
              style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(
              _areas.isEmpty
                  ? tr('Anywhere. Choose cities to limit it.')
                  : tr('Only the cities ticked below.'),
              style:
                  TextStyle(fontSize: AppText.small, color: AppColors.muted)),
          Wrap(
            spacing: 6,
            children: [
              for (final city
                  in ref.watch(citiesProvider).value ?? const <String>[])
                FilterChip(
                  label: Text(tr(city)),
                  selected: _areas.contains(city),
                  onSelected: (on) => setState(
                      () => on ? _areas.add(city) : _areas.remove(city)),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          _field(_pan, tr('PAN number (printed on bills)'), maxLength: 20),
          const SizedBox(height: AppSpace.md),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? tr('Saving…') : tr('Save')),
            ),
          ),
        ],
      ),
    );
  }
}
