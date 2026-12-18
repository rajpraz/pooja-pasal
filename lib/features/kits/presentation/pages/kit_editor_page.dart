import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/upload_service.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/kits/domain/pooja_kit.dart';
import 'package:pooja_pasal/features/kits/presentation/kit_providers.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Creates ([kitId] null) or edits a kit. Items are picked from the
/// seller's own products; the API rejects anyone else's.
class KitEditorPage extends ConsumerWidget {
  final String? kitId;

  const KitEditorPage({super.key, this.kitId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = kitId;
    if (id == null) return const _KitForm();
    final kits = ref.watch(myKitsProvider);
    return kits.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (e, _) => Scaffold(body: Center(child: Text('$e'))),
      data: (list) {
        final kit = list.where((k) => k.id == id).firstOrNull;
        return kit == null
            ? Scaffold(
                appBar: AppBar(),
                body: Center(child: Text(tr('Kit not found'))))
            : _KitForm(existing: kit);
      },
    );
  }
}

class _KitForm extends ConsumerStatefulWidget {
  final PoojaKit? existing;

  const _KitForm({this.existing});

  @override
  ConsumerState<_KitForm> createState() => _KitFormState();
}

class _EditableItem {
  final String productId;
  final String name;
  final String image;
  final double price;
  int qty;
  final TextEditingController note;

  _EditableItem(
      {required this.productId,
      required this.name,
      required this.image,
      required this.price,
      this.qty = 1,
      String note = ''})
      : note = TextEditingController(text: note);
}

class _KitFormState extends ConsumerState<_KitForm> {
  static const _festivals = ['Dashain', 'Tihar', 'Shivaratri', 'Teej'];

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _ritual = TextEditingController();
  final _description = TextEditingController();
  String _festival = '';
  String _image = '';
  File? _newImage;
  bool _active = true;
  bool _saving = false;

  /// Bundle discount: percent off (0 = none) once [_minItems] are taken
  /// (0 = the whole kit).
  int _discount = 0;
  int _minItems = 0;
  final _items = <_EditableItem>[];

  @override
  void initState() {
    super.initState();
    final kit = widget.existing;
    if (kit != null) {
      _name.text = kit.name;
      _ritual.text = kit.ritual;
      _description.text = kit.description;
      _festival = kit.festivalTag;
      _image = kit.image;
      _active = kit.isActive;
      _discount = kit.discountPercent;
      _minItems = kit.minItemsForDiscount;
      _items.addAll(kit.items.map((i) => _EditableItem(
          productId: i.productId,
          name: i.name,
          image: i.image,
          price: i.price,
          qty: i.qty,
          note: i.note)));
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _ritual, _description]) {
      c.dispose();
    }
    for (final i in _items) {
      i.note.dispose();
    }
    super.dispose();
  }

  double get _total => _items.fold(0, (s, i) => s + i.price * i.qty);

  Future<void> _pickImage() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (x != null) setState(() => _newImage = File(x.path));
  }

  Future<void> _addProducts() async {
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return;
    final already = _items.map((i) => i.productId).toSet();
    final picked = await showModalBottomSheet<List<Product>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ProductPicker(sellerId: uid, exclude: already),
    );
    if (picked == null || picked.isEmpty) return;
    setState(() => _items.addAll(picked.map((p) => _EditableItem(
        productId: p.id, name: p.name, image: p.image, price: p.price))));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_items.isEmpty) {
      showMessage(context, tr('Add at least one product to the kit'));
      return;
    }
    setState(() => _saving = true);
    try {
      var image = _image;
      final file = _newImage;
      if (file != null) {
        image = await ref
            .read(uploadServiceProvider)
            .uploadImage(file, folder: UploadFolders.productImages);
      }
      await ref.read(kitDataSourceProvider).save(PoojaKit(
            id: widget.existing?.id ?? '',
            name: _name.text.trim(),
            ritual: _ritual.text.trim(),
            description: _description.text.trim(),
            festivalTag: _festival,
            image: image,
            isActive: _active,
            discountPercent: _discount,
            minItemsForDiscount: _discount == 0 ? 0 : _minItems,
            items: [
              for (final i in _items)
                PoojaKitItem(
                    productId: i.productId,
                    name: i.name,
                    price: i.price,
                    qty: i.qty,
                    note: i.note.text.trim()),
            ],
          ));
      if (!mounted) return;
      showMessage(context, tr('Kit saved'));
      context.pop();
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Bundle discount settings: buyers who take enough of the kit get a
  /// percentage off its items (the shop pays for it).
  Widget _discountSection() {
    final itemCount = _items.length;
    final minChoices = [0, for (var n = 2; n <= itemCount; n++) n];
    if (!minChoices.contains(_minItems)) _minItems = 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpace.xs),
        Text(tr('Bundle discount'),
            style: const TextStyle(fontWeight: FontWeight.w600)),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                key: const ValueKey('kit-discount-percent'),
                initialValue: _discount,
                decoration: InputDecoration(labelText: tr('Discount')),
                items: [
                  for (final p in const [0, 5, 10, 15, 20, 25, 30])
                    DropdownMenuItem(
                        value: p,
                        child: Text(p == 0 ? tr('None') : tr('{0}% off', [p]))),
                ],
                onChanged: (v) => setState(() => _discount = v ?? 0),
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: DropdownButtonFormField<int>(
                key: const ValueKey('kit-discount-min'),
                initialValue: _minItems,
                decoration: InputDecoration(labelText: tr('When buying')),
                items: [
                  for (final n in minChoices)
                    DropdownMenuItem(
                        value: n,
                        child: Text(
                            n == 0 ? tr('Whole kit') : tr('{0}+ items', [n]))),
                ],
                onChanged: _discount == 0
                    ? null
                    : (v) => setState(() => _minItems = v ?? 0),
              ),
            ),
          ],
        ),
        if (_discount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
                tr('Buyers save {0}% on this kit\'s items. Your shop pays for the discount; commission is charged after it.',
                    [_discount]),
                style:
                    TextStyle(fontSize: AppText.small, color: AppColors.muted)),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(
              widget.existing == null ? tr('New Pooja Kit') : tr('Edit Kit'))),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            GestureDetector(
              onTap: _pickImage,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: SizedBox(
                  height: 140,
                  child: _newImage != null
                      ? Image.file(_newImage!, fit: BoxFit.cover)
                      : Stack(fit: StackFit.expand, children: [
                          ProductImage(
                              url: _image,
                              category: 'Pooja Kits',
                              borderRadius: BorderRadius.zero),
                          Align(
                            alignment: Alignment.bottomRight,
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Chip(
                                  avatar: const Icon(Icons.photo, size: 16),
                                  label: Text(_image.isEmpty
                                      ? tr('Add cover photo (optional)')
                                      : tr('Change photo'))),
                            ),
                          ),
                        ]),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.md),
            TextFormField(
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              controller: _name,
              maxLength: 160,
              decoration: InputDecoration(
                  labelText: tr('Kit name'),
                  hintText: tr('e.g. Satyanarayan Puja Samagri')),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? tr('Give the kit a name') : null,
            ),
            TextFormField(
              textInputAction: TextInputAction.next,
              controller: _ritual,
              maxLength: 120,
              decoration: InputDecoration(
                  labelText: tr('Ritual (optional)'),
                  hintText: tr('e.g. Satyanarayan Puja, Griha Pravesh')),
            ),
            DropdownButtonFormField<String>(
              initialValue: _festival.isEmpty ? null : _festival,
              decoration: InputDecoration(labelText: tr('Festival (optional)')),
              items: [
                DropdownMenuItem(value: '', child: Text(tr('None'))),
                for (final f in _festivals)
                  DropdownMenuItem(value: f, child: Text(tr(f))),
              ],
              onChanged: (v) => setState(() => _festival = v ?? ''),
            ),
            const SizedBox(height: AppSpace.sm),
            TextFormField(
              controller: _description,
              maxLines: 3,
              maxLength: 5000,
              decoration: InputDecoration(
                  labelText: tr('Description'),
                  hintText: tr('What is this kit for? Any tips for the puja?')),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Visible to buyers')),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            _discountSection(),
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: Text(tr('Items ({0})', [_items.length]),
                      style: const TextStyle(
                          fontSize: AppText.subtitle,
                          fontWeight: FontWeight.bold)),
                ),
                Text(tr('Rs.{0}', [amount(_total)]),
                    style: TextStyle(
                        color: AppColors.primary, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            for (final item in _items) _itemRow(item),
            OutlinedButton.icon(
              onPressed: _addProducts,
              icon: const Icon(Icons.add),
              label: Text(tr('Add products')),
            ),
            const SizedBox(height: AppSpace.xl),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(tr('Save kit')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _itemRow(_EditableItem item) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Column(
          children: [
            Row(
              children: [
                ProductImage(
                    url: item.image,
                    name: item.name,
                    width: 40,
                    height: 40,
                    borderRadius: BorderRadius.circular(AppRadius.sm)),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                    child: Text(item.name,
                        maxLines: 2, overflow: TextOverflow.ellipsis)),
                IconButton(
                    tooltip: tr('Less'),
                    icon: const Icon(Icons.remove, size: 18),
                    onPressed:
                        item.qty > 1 ? () => setState(() => item.qty--) : null),
                Text('${item.qty}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                IconButton(
                    tooltip: tr('More'),
                    icon: const Icon(Icons.add, size: 18),
                    onPressed: item.qty < 99
                        ? () => setState(() => item.qty++)
                        : null),
                IconButton(
                  tooltip: tr('Remove from kit'),
                  icon: Icon(Icons.delete_outline, color: AppColors.error),
                  onPressed: () => setState(() {
                    _items.remove(item);
                    item.note.dispose();
                  }),
                ),
              ],
            ),
            TextField(
              textInputAction: TextInputAction.next,
              controller: item.note,
              maxLength: 160,
              decoration: InputDecoration(
                  isDense: true,
                  counterText: '',
                  hintText:
                      tr('Note for buyers, e.g. "for the kalash" (optional)')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Multi-select of the seller's own products not yet in the kit.
class _ProductPicker extends ConsumerStatefulWidget {
  final String sellerId;
  final Set<String> exclude;

  const _ProductPicker({required this.sellerId, required this.exclude});

  @override
  ConsumerState<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends ConsumerState<_ProductPicker> {
  final _chosen = <String, Product>{};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(sellerProductsProvider(widget.sellerId));
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: tr('Search your products')),
                onChanged: (v) => setState(() => _query = v.toLowerCase()),
              ),
            ),
            Expanded(
              child: products.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(
                    title: tr('Could not load products'),
                    error: e,
                    onRetry: () =>
                        ref.invalidate(sellerProductsProvider(widget.sellerId)),
                    compact: true),
                data: (list) {
                  final options = list
                      .where((p) =>
                          p.isActive &&
                          !widget.exclude.contains(p.id) &&
                          p.name.toLowerCase().contains(_query))
                      .toList();
                  if (options.isEmpty) {
                    return Center(child: Text(tr('No more products to add.')));
                  }
                  return ListView(
                    children: [
                      for (final p in options)
                        CheckboxListTile(
                          value: _chosen.containsKey(p.id),
                          onChanged: (v) => setState(() => v == true
                              ? _chosen[p.id] = p
                              : _chosen.remove(p.id)),
                          title: Text(p.name),
                          subtitle: Text(tr('Rs.{0} · Stock {1}',
                              [amount(p.price), p.stock])),
                        ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _chosen.isEmpty
                      ? null
                      : () => Navigator.pop(context, _chosen.values.toList()),
                  child: Text(tr('Add {0} product(s)', [_chosen.length])),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
