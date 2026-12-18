import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/upload_service.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/barcode_scan_page.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/categories/domain/entities/category.dart';
import 'package:pooja_pasal/features/categories/presentation/providers/category_providers.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/features/storefront/domain/entities/festival.dart';
import 'package:pooja_pasal/features/storefront/presentation/providers/storefront_providers.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';

/// Reached either as `/seller/products/new` (no ID — [productId] is null)
/// or `/seller/products/:productId/edit`. When editing, the existing
/// product is fetched by ID via `productProvider` rather than being passed
/// through the route/constructor as a whole object.
class AddProductPage extends ConsumerWidget {
  final String? productId;

  const AddProductPage({super.key, this.productId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (productId == null) {
      return const _AddProductForm(existing: null);
    }
    final productAsync = ref.watch(productProvider(productId!));
    return productAsync.when(
      loading: () => Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: Text(tr('Edit Product'))),
        body: Center(child: CircularProgressIndicator(color: AppColors.accent)),
      ),
      error: (err, st) => Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: Text(tr('Edit Product'))),
        body: ErrorView(
            title: tr('Could not load product'),
            error: err,
            onRetry: () => ref.invalidate(productProvider(productId!))),
      ),
      data: (product) {
        if (product == null) {
          return Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(title: Text(tr('Edit Product'))),
            body: Center(child: Text(tr('Product not found'))),
          );
        }
        return _AddProductForm(existing: product);
      },
    );
  }
}

class _AddProductForm extends ConsumerStatefulWidget {
  final Product? existing;

  const _AddProductForm({required this.existing});

  @override
  ConsumerState<_AddProductForm> createState() => _AddProductFormState();
}

class _AddProductFormState extends ConsumerState<_AddProductForm> {
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _stockController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _barcodeController = TextEditingController();
  String? _category;
  String _festivalTag = '';
  bool _isSaving = false;

  final List<File> _newImages = [];
  List<String> _existingImageUrls = [];

  bool get _isEditing => widget.existing != null;

  /// [options] plus [current] when it's set but no longer listed (e.g. its
  /// category was deactivated), so editing doesn't silently change it.
  static List<String> _withCurrent(List<String> options, String? current) =>
      current == null || current.isEmpty || options.contains(current)
          ? options
          : [current, ...options];

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _nameController.text = existing.name;
      _priceController.text = existing.regularPrice.toString();
      _stockController.text = existing.stock.toString();
      _descriptionController.text = existing.description;
      _barcodeController.text = existing.barcode;
      _category = existing.category.isEmpty ? null : existing.category;
      _festivalTag = existing.festivalTag;
      _existingImageUrls = List.of(existing.images);
    }
  }

  Future<void> _pickImages() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(tr('Take a photo')),
              onTap: () => Navigator.pop(sheet, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(tr('Choose from gallery')),
              onTap: () => Navigator.pop(sheet, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    // Sharp enough to zoom, small enough to load quickly on mobile data.
    const side = 1600.0;
    const quality = 85;
    final picker = ImagePicker();
    final List<XFile> picked;
    if (source == ImageSource.camera) {
      final shot = await picker.pickImage(
          source: source,
          maxWidth: side,
          maxHeight: side,
          imageQuality: quality);
      picked = [if (shot != null) shot];
    } else {
      picked = await picker.pickMultiImage(
          maxWidth: side, maxHeight: side, imageQuality: quality);
    }
    if (picked.isEmpty || !mounted) return;
    setState(() {
      _newImages.addAll(picked.map((x) => File(x.path)));
    });
  }

  void _removeNewImage(int index) {
    setState(() => _newImages.removeAt(index));
  }

  void _removeExistingImage(int index) {
    setState(() => _existingImageUrls.removeAt(index));
  }

  Future<void> _saveProduct() async {
    final name = _nameController.text.trim();
    final price = _priceController.text.trim();
    final stock = _stockController.text.trim();
    final description = _descriptionController.text.trim();

    if (name.isEmpty || price.isEmpty || stock.isEmpty) {
      showMessage(context, tr('Please fill in name, price and stock'));
      return;
    }
    final parsedPrice = double.tryParse(price);
    if (parsedPrice == null) {
      showMessage(context, tr('Price must be a number'));
      return;
    }
    if (parsedPrice < 0) {
      showMessage(context, tr('Price cannot be negative'));
      return;
    }
    final parsedStock = int.tryParse(stock);
    if (parsedStock == null) {
      showMessage(context, tr('Stock must be a whole number'));
      return;
    }
    if (parsedStock < 0) {
      showMessage(context, tr('Stock cannot be negative'));
      return;
    }
    final category = _category;
    if (category == null) {
      showMessage(context, tr('Please choose a category'));
      return;
    }
    if (_existingImageUrls.isEmpty && _newImages.isEmpty) {
      showMessage(context, tr('Please add at least one product image'));
      return;
    }

    final authRepository = ref.read(authRepositoryProvider);
    final sellerId = authRepository.currentUser?.uid;
    if (sellerId == null) {
      showMessage(context, tr('You must be signed in as a seller'));
      return;
    }

    setState(() => _isSaving = true);
    try {
      final uploadedUrls = await ref
          .read(uploadServiceProvider)
          .uploadImages(_newImages, folder: UploadFolders.productImages);
      final images = [..._existingImageUrls, ...uploadedUrls];
      final productRepository = ref.read(productRepositoryProvider);

      if (_isEditing) {
        await productRepository.updateProduct(widget.existing!.id, {
          'name': name,
          'price': parsedPrice,
          'stock': parsedStock,
          'description': description.isEmpty
              ? tr('No description provided.')
              : description,
          'category': category,
          'festivalTag': _festivalTag,
          'barcode': _barcodeController.text.trim(),
          'images': images,
        });
      } else {
        await productRepository.addProduct(Product(
          id: '',
          name: name,
          description: description.isEmpty
              ? tr('No description provided.')
              : description,
          price: parsedPrice,
          category: category,
          festivalTag: _festivalTag,
          barcode: _barcodeController.text.trim(),
          images: images,
          stock: parsedStock,
          sellerId: sellerId,
          isActive: true,
          createdAt: DateTime.now(),
        ));
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      showMessage(context,
          tr('Could not save product: {0}', [friendlyErrorMessage(e)]));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    _descriptionController.dispose();
    _barcodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final categoriesLoading = categoriesAsync.isLoading;
    final categoryNames = <String>[
      for (final c in categoriesAsync.value ?? const <Category>[]) c.name
    ];
    final festivalNames = <String>[
      for (final f in ref.watch(festivalsProvider).value ?? const <Festival>[])
        f.name
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
          title: Text(_isEditing ? tr('Edit Product') : tr('Add Product'))),
      body: _isSaving
          ? Center(child: CircularProgressIndicator(color: AppColors.accent))
          : Padding(
              padding: const EdgeInsets.all(20.0),
              child: ListView(
                children: [
                  Text(tr('Product Images'),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: AppSpace.xs),
                  Text(tr('The first photo is the cover. Daylight and a plain background sell best.'),
                      style: TextStyle(
                          fontSize: AppText.small, color: AppColors.muted)),
                  const SizedBox(height: AppSpace.lg),
                  Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      for (int i = 0; i < _existingImageUrls.length; i++)
                        _imageTile(
                          child: Image.network(_existingImageUrls[i],
                              fit: BoxFit.cover),
                          isCover: i == 0,
                          onRemove: () => _removeExistingImage(i),
                        ),
                      for (int i = 0; i < _newImages.length; i++)
                        _imageTile(
                          child: Image.file(_newImages[i], fit: BoxFit.cover),
                          isCover: i == 0 && _existingImageUrls.isEmpty,
                          onRemove: () => _removeNewImage(i),
                        ),
                      Semantics(
                        button: true,
                        label: tr('Add product image'),
                        child: InkWell(
                          onTap: _pickImages,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          child: Container(
                            width: 84,
                            height: 84,
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Icon(Icons.add_a_photo_outlined,
                                color: AppColors.primary),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.lg),
                  Text(tr('Product Name'),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: AppSpace.sm),
                  TextField(
                    textInputAction: TextInputAction.next,
                    controller: _nameController,
                    decoration:
                        InputDecoration(hintText: tr('e.g. Brass Diya Set')),
                  ),
                  const SizedBox(height: AppSpace.lg),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(tr('Price (Rs.)'),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                            const SizedBox(height: AppSpace.sm),
                            TextField(
                              textInputAction: TextInputAction.next,
                              controller: _priceController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration:
                                  const InputDecoration(hintText: 'e.g. 850'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpace.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(tr('Stock Qty'),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                            const SizedBox(height: AppSpace.sm),
                            TextField(
                              textInputAction: TextInputAction.next,
                              controller: _stockController,
                              keyboardType: TextInputType.number,
                              decoration:
                                  const InputDecoration(hintText: 'e.g. 20'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.lg),
                  Text(tr('Barcode (optional)'),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: AppSpace.sm),
                  TextField(
                    textInputAction: TextInputAction.done,
                    key: const ValueKey('product-barcode'),
                    controller: _barcodeController,
                    decoration: InputDecoration(
                      hintText: tr('Scan or type the code on the pack'),
                      suffixIcon: IconButton(
                        tooltip: tr('Scan barcode'),
                        icon: const Icon(Icons.qr_code_scanner_rounded),
                        onPressed: () async {
                          final code = await scanBarcode(context);
                          if (code != null) _barcodeController.text = code;
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpace.lg),
                  Text(tr('Category'),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: AppSpace.sm),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    hint: Text(categoriesLoading
                        ? tr('Loading categories…')
                        : tr('Choose a category')),
                    isExpanded: true,
                    items: _withCurrent(categoryNames, _category)
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (value) =>
                        setState(() => _category = value ?? _category),
                  ),
                  const SizedBox(height: AppSpace.lg),
                  Text(tr('Festival Tag (optional)'),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: AppSpace.xs),
                  Text(tr('Feature this product on a festival collection page'),
                      style: TextStyle(
                          color: AppColors.muted, fontSize: AppText.small)),
                  const SizedBox(height: AppSpace.sm),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue:
                              _festivalTag.isEmpty ? null : _festivalTag,
                          hint: Text(tr('None')),
                          items: _withCurrent(festivalNames, _festivalTag)
                              .map((f) =>
                                  DropdownMenuItem(value: f, child: Text(f)))
                              .toList(),
                          onChanged: (value) =>
                              setState(() => _festivalTag = value ?? ''),
                          isExpanded: true,
                        ),
                      ),
                      if (_festivalTag.isNotEmpty)
                        IconButton(
                          onPressed: () => setState(() => _festivalTag = ''),
                          tooltip: tr('Clear festival tag'),
                          icon: const Icon(Icons.clear, size: 18),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.lg),
                  Text(tr('Description'),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: AppSpace.sm),
                  TextField(
                    controller: _descriptionController,
                    maxLines: 3,
                    decoration: InputDecoration(
                        hintText: tr('Tell buyers about this product')),
                  ),
                  const SizedBox(height: AppSpace.xxl),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _saveProduct,
                      child: Text(
                          _isEditing ? tr('Save Changes') : tr('Save Product')),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _imageTile(
      {required Widget child,
      required VoidCallback onRemove,
      bool isCover = false}) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: SizedBox(
            width: 84,
            height: 84,
            child: Stack(
              fit: StackFit.expand,
              children: [
                child,
                if (isCover)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      key: const ValueKey('cover-label'),
                      width: double.infinity,
                      color: Colors.black54,
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(tr('Cover'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: AppText.caption,
                              fontWeight: FontWeight.w600)),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Positioned(
          top: -10,
          right: -10,
          child: SizedBox(
            width: 32,
            height: 32,
            child: IconButton(
              onPressed: onRemove,
              tooltip: tr('Remove image'),
              padding: EdgeInsets.zero,
              style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                  minimumSize: const Size(32, 32)),
              icon: const Icon(Icons.close, size: 16, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}
