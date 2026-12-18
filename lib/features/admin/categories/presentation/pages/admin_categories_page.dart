import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/upload_service.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/admin/shared/admin_ui.dart';
import 'package:pooja_pasal/features/categories/domain/entities/category.dart';
import 'package:pooja_pasal/features/categories/presentation/providers/category_providers.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Admin category management — reuses the existing `CategoryRepository`
/// (extended with admin CRUD methods, no duplicate category model). The
/// API only accepts these writes from admins.
class AdminCategoriesPage extends ConsumerWidget {
  const AdminCategoriesPage({super.key});

  Future<void> _toggleActive(
      BuildContext context, WidgetRef ref, Category category) async {
    try {
      await ref
          .read(categoryControllerProvider.notifier)
          .setActive(category.id, !category.isActive);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(category.isActive
              ? tr('{0} deactivated.', [category.name])
              : tr('{0} activated.', [category.name]))));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    }
  }

  void _openForm(BuildContext context, WidgetRef ref, {Category? existing}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CategoryFormSheet(existing: existing),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(allCategoriesProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(tr('Categories'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context, ref),
        icon: const Icon(Icons.add),
        label: Text(tr('New category')),
      ),
      body: Refreshable(
          onRefresh: () => ref.refresh(allCategoriesProvider.future),
          child: categoriesAsync.when(
            loading: () => const LoadingView(),
            error: (err, st) => ErrorView(
                title: tr('Could not load categories'),
                error: err,
                onRetry: () => ref.invalidate(allCategoriesProvider)),
            data: (categories) {
              if (categories.isEmpty) {
                return EmptyView(
                  icon: Icons.category_outlined,
                  title: tr('No categories yet'),
                  subtitle: tr('Tap "New category" to create the first one.'),
                );
              }
              return ListView.builder(
                padding: EdgeInsets.fromLTRB(16, 12, 16,
                    fabClearance + MediaQuery.paddingOf(context).bottom),
                itemCount: categories.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                      child: Text(
                          tr(
                              'Shown to buyers in this order. Tap a category to edit it; use the switch to show or hide it.'),
                          style: TextStyle(
                              color: AppColors.muted, fontSize: AppText.small)),
                    );
                  }
                  final category = categories[index - 1];
                  final count = category.productCount;
                  return AdminCard(
                    onTap: () => _openForm(context, ref, existing: category),
                    padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
                    child: Row(
                      children: [
                        Opacity(
                          opacity: category.isActive ? 1 : 0.45,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            child: SizedBox(
                              width: 52,
                              height: 52,
                              child: ProductImage(
                                  url: category.imageUrl,
                                  category: category.name,
                                  name: category.name),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(category.name,
                                  style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: category.isActive
                                          ? AppColors.text
                                          : AppColors.muted)),
                              const SizedBox(height: AppSpace.xs),
                              Text(
                                  [
                                    if (!category.isActive)
                                      tr('Hidden from buyers')
                                    else if (count == 1)
                                      tr('1 product on sale')
                                    else if (count != null)
                                      tr('{0} products on sale', [count])
                                    else
                                      tr('Visible to buyers'),
                                    tr('Position {0}', [index]),
                                  ].join(' • '),
                                  style: TextStyle(
                                      color: AppColors.muted,
                                      fontSize: AppText.small)),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: category.isActive,
                          activeTrackColor: AppColors.success,
                          onChanged: (_) =>
                              _toggleActive(context, ref, category),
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

class _CategoryFormSheet extends ConsumerStatefulWidget {
  final Category? existing;
  const _CategoryFormSheet({this.existing});

  @override
  ConsumerState<_CategoryFormSheet> createState() => _CategoryFormSheetState();
}

class _CategoryFormSheetState extends ConsumerState<_CategoryFormSheet> {
  final _nameController = TextEditingController();
  final _sortOrderController = TextEditingController(text: '0');
  bool _isActive = true;
  String _existingImageUrl = '';
  File? _pickedImage;
  bool _isSaving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _nameController.text = existing.name;
      _sortOrderController.text = '${existing.sortOrder}';
      _isActive = existing.isActive;
      _existingImageUrl = existing.imageUrl;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _sortOrderController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null) return;
    setState(() => _pickedImage = File(picked.path));
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Category name is required.'))));
      return;
    }
    final sortOrder = int.tryParse(_sortOrderController.text.trim()) ?? 0;

    setState(() => _isSaving = true);
    try {
      var imageUrl = _existingImageUrl;
      if (_pickedImage != null) {
        imageUrl = await ref
            .read(uploadServiceProvider)
            .uploadImage(_pickedImage!, folder: UploadFolders.categoryImages);
      }

      if (_isEditing) {
        await ref
            .read(categoryControllerProvider.notifier)
            .editCategory(widget.existing!.id, {
          'name': name,
          'imageUrl': imageUrl,
          'sortOrder': sortOrder,
          'isActive': _isActive,
        });
      } else {
        await ref.read(categoryControllerProvider.notifier).create(Category(
              id: '',
              name: name,
              imageUrl: imageUrl,
              sortOrder: sortOrder,
              isActive: _isActive,
            ));
      }

      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16,
          right: 16,
          top: 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_isEditing ? tr('Edit Category') : tr('New Category'),
                style: const TextStyle(
                    fontSize: AppText.subtitle, fontWeight: FontWeight.bold)),
            const SizedBox(height: AppSpace.lg),
            Center(
              child: InkWell(
                onTap: _pickImage,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: _pickedImage != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          child: Image.file(_pickedImage!, fit: BoxFit.cover))
                      : _existingImageUrl.isNotEmpty
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              child: Image.network(_existingImageUrl,
                                  fit: BoxFit.cover))
                          : Icon(Icons.add_a_photo_outlined,
                              color: AppColors.primary),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            TextField(
              textCapitalization: TextCapitalization.words,
              controller: _nameController,
              decoration: InputDecoration(labelText: tr('Category name')),
            ),
            const SizedBox(height: AppSpace.md),
            TextField(
              controller: _sortOrderController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                  labelText: tr('Position in list'),
                  helperText: tr('Lower numbers show first')),
            ),
            const SizedBox(height: AppSpace.xs),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Active')),
              value: _isActive,
              onChanged: (value) => setState(() => _isActive = value),
            ),
            const SizedBox(height: AppSpace.md),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(_isEditing
                        ? tr('Save Changes')
                        : tr('Create Category')),
              ),
            ),
            const SizedBox(height: AppSpace.lg),
          ],
        ),
      ),
    );
  }
}
