import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/upload_service.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/core/widgets/puja_glyph.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/admin/shared/admin_ui.dart';
import 'package:pooja_pasal/features/storefront/domain/entities/festival.dart';
import 'package:pooja_pasal/features/storefront/presentation/providers/storefront_providers.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Admin: festival collections (name, tagline, colour, photo, order,
/// on/off). Sellers tag products with these; the home screen lists them.
class AdminFestivalsPage extends ConsumerWidget {
  const AdminFestivalsPage({super.key});

  Future<void> _toggle(
      BuildContext context, WidgetRef ref, Festival festival) async {
    try {
      await ref
          .read(storefrontDataSourceProvider)
          .setFestivalActive(festival.id, !festival.isActive);
      if (context.mounted) {
        showMessage(
            context,
            festival.isActive
                ? tr('{0} hidden.', [festival.name])
                : tr('{0} is live.', [festival.name]));
      }
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyErrorMessage(e));
    }
  }

  void _openForm(BuildContext context, {Festival? existing, int nextSort = 0}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _FestivalFormSheet(existing: existing, nextSort: nextSort),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final festivalsAsync = ref.watch(allFestivalsProvider);
    final count = festivalsAsync.value?.length ?? 0;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(tr('Festivals'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context, nextSort: count),
        icon: const Icon(Icons.add),
        label: Text(tr('New festival')),
      ),
      body: Refreshable(
          onRefresh: () => ref.refresh(allFestivalsProvider.future),
          child: festivalsAsync.when(
            loading: () => const LoadingView(),
            error: (err, st) => ErrorView(
                title: tr('Could not load festivals'),
                error: err,
                onRetry: () => ref.invalidate(allFestivalsProvider)),
            data: (festivals) {
              if (festivals.isEmpty) {
                return EmptyView(
                  icon: Icons.temple_hindu_outlined,
                  title: tr('No festivals yet'),
                  subtitle: tr(
                      'Tap "New festival" to add a collection like Dashain or Tihar.'),
                );
              }
              return ListView.builder(
                padding: EdgeInsets.fromLTRB(16, 12, 16,
                    fabClearance + MediaQuery.paddingOf(context).bottom),
                itemCount: festivals.length + 1,
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                      child: Text(
                          tr(
                              'Festival collections on the home screen, in this order. Tap one to edit it.'),
                          style: TextStyle(
                              color: AppColors.muted, fontSize: AppText.small)),
                    );
                  }
                  final f = festivals[i - 1];
                  return AdminCard(
                    onTap: () => _openForm(context, existing: f),
                    padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
                    child: Row(
                      children: [
                        Opacity(
                          opacity: f.isActive ? 1 : 0.45,
                          child: Container(
                            width: 52,
                            height: 52,
                            clipBehavior: Clip.antiAlias,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  f.displayColor.withValues(alpha: 0.75),
                                  f.displayColor,
                                ],
                              ),
                            ),
                            child: f.imageUrl.isEmpty
                                ? PujaGlyphView.onColour(
                                    PujaGlyph.forFestival(f.name),
                                    size: 36)
                                : Image.network(f.imageUrl,
                                    width: 52,
                                    height: 52,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        PujaGlyphView.onColour(
                                            PujaGlyph.forFestival(f.name),
                                            size: 36)),
                          ),
                        ),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(f.name,
                                  style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: f.isActive
                                          ? AppColors.text
                                          : AppColors.muted)),
                              const SizedBox(height: AppSpace.xs),
                              Text(
                                [
                                  if (f.isActive && f.productCount == 1)
                                    tr('1 product on sale')
                                  else if (f.isActive)
                                    tr('{0} products on sale', [f.productCount])
                                  else
                                    tr('Hidden from buyers'),
                                  if (f.tagline.isNotEmpty) f.tagline,
                                ].join(' • '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: AppColors.muted,
                                    fontSize: AppText.small),
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: f.isActive,
                          activeTrackColor: AppColors.success,
                          onChanged: (_) => _toggle(context, ref, f),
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

class _FestivalFormSheet extends ConsumerStatefulWidget {
  final Festival? existing;
  final int nextSort;

  const _FestivalFormSheet({this.existing, this.nextSort = 0});

  @override
  ConsumerState<_FestivalFormSheet> createState() => _FestivalFormSheetState();
}

class _FestivalFormSheetState extends ConsumerState<_FestivalFormSheet> {
  /// Quick picks; any #RRGGBB can be typed instead.
  static const _swatches = [
    '#E8590C', '#7A1E1E', '#B23A6B', '#3B3B58', '#2B8A3E', '#1864AB', '#E67700',
    '#5F3DC4', //
  ];

  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _tagline =
      TextEditingController(text: widget.existing?.tagline ?? '');
  late final _color = TextEditingController(text: widget.existing?.color ?? '');
  late final _sort = TextEditingController(
      text: '${widget.existing?.sortOrder ?? widget.nextSort}');
  late bool _isActive = widget.existing?.isActive ?? true;
  late String _imageUrl = widget.existing?.imageUrl ?? '';
  File? _picked;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _tagline.dispose();
    _color.dispose();
    _sort.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final x = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (x != null) setState(() => _picked = File(x.path));
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final color = _color.text.trim();
    if (name.isEmpty) {
      return showMessage(context, tr('Festival name is required.'));
    }
    if (color.isNotEmpty && parseHexColor(color) == null) {
      return showMessage(context, tr('Colour must look like #E8590C.'));
    }
    setState(() => _saving = true);
    try {
      if (_picked != null) {
        _imageUrl = await ref
            .read(uploadServiceProvider)
            .uploadImage(_picked!, folder: UploadFolders.festivalImages);
      }
      await ref.read(storefrontDataSourceProvider).saveFestival(Festival(
            id: widget.existing?.id ?? '',
            name: name,
            tagline: _tagline.text.trim(),
            color: color.isEmpty
                ? ''
                : (color.startsWith('#') ? color : '#$color').toUpperCase(),
            imageUrl: _imageUrl,
            sortOrder: int.tryParse(_sort.text.trim()) ?? 0,
            isActive: _isActive,
          ));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = parseHexColor(_color.text) ?? AppColors.primary;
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
            Text(widget.existing == null ? 'New Festival' : 'Edit Festival',
                style: const TextStyle(
                    fontSize: AppText.subtitle, fontWeight: FontWeight.bold)),
            const SizedBox(height: AppSpace.lg),
            InkWell(
              onTap: _pick,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Container(
                height: 110,
                width: double.infinity,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                    color: preview,
                    borderRadius: BorderRadius.circular(AppRadius.md)),
                child: _picked != null
                    ? Image.file(_picked!, fit: BoxFit.cover)
                    : _imageUrl.isNotEmpty
                        ? Image.network(_imageUrl, fit: BoxFit.cover)
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.add_a_photo_outlined,
                                  color: Colors.white),
                              const SizedBox(height: AppSpace.sm),
                              Text(tr('Add a photo (optional)'),
                                  style: const TextStyle(color: Colors.white)),
                            ],
                          ),
              ),
            ),
            if (_picked != null || _imageUrl.isNotEmpty)
              TextButton.icon(
                onPressed: () => setState(() {
                  _picked = null;
                  _imageUrl = '';
                }),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: Text(tr('Remove photo')),
              ),
            const SizedBox(height: AppSpace.md),
            TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration:
                    InputDecoration(labelText: tr('Name (e.g. Tihar)'))),
            const SizedBox(height: AppSpace.md),
            TextField(
                controller: _tagline,
                maxLength: 160,
                decoration:
                    InputDecoration(labelText: tr('Tagline (optional)'))),
            const SizedBox(height: AppSpace.xs),
            Text(tr('Colour'),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: AppSpace.sm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final hex in _swatches)
                  GestureDetector(
                    onTap: () => setState(() => _color.text = hex),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: parseHexColor(hex),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: _color.text.toUpperCase() == hex
                                ? AppColors.text
                                : Colors.transparent,
                            width: 2),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            TextField(
              controller: _color,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                  labelText: tr('Hex colour (blank = automatic)'),
                  hintText: '#E8590C'),
            ),
            const SizedBox(height: AppSpace.md),
            TextField(
                controller: _sort,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                    labelText: tr('Position (lower shows first)'))),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Show on the storefront')),
              value: _isActive,
              onChanged: (v) => setState(() => _isActive = v),
            ),
            const SizedBox(height: AppSpace.sm),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(widget.existing == null
                        ? 'Create Festival'
                        : 'Save Changes'),
              ),
            ),
            const SizedBox(height: AppSpace.lg),
          ],
        ),
      ),
    );
  }
}
