import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/upload_service.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/admin/shared/admin_ui.dart';
import 'package:pooja_pasal/features/categories/presentation/providers/category_providers.dart';
import 'package:pooja_pasal/features/storefront/domain/entities/home_banner.dart';
import 'package:pooja_pasal/features/storefront/domain/entities/support_info.dart';
import 'package:pooja_pasal/features/storefront/presentation/providers/storefront_providers.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Admin: what shoppers see on the home screen's banner strip and on the
/// Help & Support page.
class AdminStorefrontPage extends StatelessWidget {
  const AdminStorefrontPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(tr('Home & Support')),
          bottom: TabBar(tabs: [
            Tab(text: tr('Home banners')),
            Tab(text: tr('Help & Support'))
          ]),
        ),
        body: const TabBarView(children: [_BannersTab(), _SupportTab()]),
      ),
    );
  }
}

// ---------------------------------------------------------------- Banners --

class _BannersTab extends ConsumerStatefulWidget {
  const _BannersTab();

  @override
  ConsumerState<_BannersTab> createState() => _BannersTabState();
}

class _BannersTabState extends ConsumerState<_BannersTab> {
  static const _maxBanners = 10;

  /// Local edits; null until the saved list first loads.
  List<HomeBanner>? _draft;
  bool _dirty = false;
  bool _busy = false;

  Future<void> _add() async {
    final x = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (x == null) return;
    setState(() => _busy = true);
    try {
      final url = await ref
          .read(uploadServiceProvider)
          .uploadImage(File(x.path), folder: UploadFolders.bannerImages);
      setState(() {
        _draft = [...?_draft, HomeBanner(imageUrl: url)];
        _dirty = true;
      });
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _update(void Function(List<HomeBanner> list) change) {
    final list = [...?_draft];
    change(list);
    setState(() {
      _draft = list;
      _dirty = true;
    });
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(storefrontDataSourceProvider)
          .saveHomeBanners(_draft ?? const []);
      if (!mounted) return;
      setState(() => _dirty = false);
      showMessage(context, tr('Home banners saved.'));
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Where a banner can lead: nowhere, a festival or a category.
  List<DropdownMenuItem<String>> _linkOptions(String current) {
    final festivals = ref.watch(allFestivalsProvider).value ?? const [];
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final items = <DropdownMenuItem<String>>[
      DropdownMenuItem(value: '', child: Text(tr('No link'))),
      for (final f in festivals)
        DropdownMenuItem(
            value: RouteNames.festivalCollectionPath(f.name),
            child: Text(tr('Festival: {0}', [f.name]))),
      for (final c in categories)
        DropdownMenuItem(
            value: RouteNames.categoryProductsPath(c.name),
            child: Text(tr('Category: {0}', [c.name]))),
    ];
    // Keep a saved link whose target was since renamed or removed.
    if (current.isNotEmpty && !items.any((i) => i.value == current)) {
      items.add(DropdownMenuItem(
          value: current, child: Text(Uri.decodeComponent(current))));
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final savedAsync = ref.watch(homeBannersProvider);
    if (_draft == null && savedAsync.hasValue) {
      _draft = List.of(savedAsync.value!);
    }

    if (_draft == null) {
      return savedAsync.hasError
          ? ErrorView(
              title: tr('Could not load banners'),
              error: savedAsync.error!,
              onRetry: () => ref.invalidate(homeBannersProvider))
          : const LoadingView();
    }
    final banners = _draft!;

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: banners.isEmpty || banners.length >= _maxBanners
          ? null
          : FloatingActionButton.extended(
              onPressed: _busy ? null : _add,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(tr('Add banner')),
            ),
      bottomNavigationBar:
          _SaveBar(visible: _dirty, busy: _busy, onSave: _save),
      body: banners.isEmpty
          ? EmptyView(
              icon: Icons.view_carousel_outlined,
              title: tr('No home banners yet'),
              subtitle: tr(
                  'Banners slide across the top of the home screen, great for festival offers. Wide images (about 2.2 : 1) look best.'),
              action: FilledButton.icon(
                onPressed: _busy ? null : _add,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(tr('Add your first banner')),
              ),
            )
          : ListView.builder(
              padding: EdgeInsets.fromLTRB(16, 16, 16,
                  fabClearance + MediaQuery.paddingOf(context).bottom),
              itemCount: banners.length,
              itemBuilder: (context, i) {
                final b = banners[i];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AspectRatio(
                          aspectRatio: 2.2,
                          child: ProductImage(
                              url: b.imageUrl,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.sm)),
                        ),
                        const SizedBox(height: AppSpace.sm),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: b.link,
                                isExpanded: true,
                                decoration: InputDecoration(
                                    labelText: tr('Opens when tapped'),
                                    isDense: true),
                                items: _linkOptions(b.link),
                                onChanged: (v) => _update((l) => l[i] =
                                    HomeBanner(
                                        imageUrl: b.imageUrl, link: v ?? '')),
                              ),
                            ),
                            IconButton(
                              tooltip: tr('Move up'),
                              onPressed: i == 0
                                  ? null
                                  : () => _update(
                                      (l) => l.insert(i - 1, l.removeAt(i))),
                              icon: const Icon(Icons.arrow_upward),
                            ),
                            IconButton(
                              tooltip: tr('Move down'),
                              onPressed: i == banners.length - 1
                                  ? null
                                  : () => _update(
                                      (l) => l.insert(i + 1, l.removeAt(i))),
                              icon: const Icon(Icons.arrow_downward),
                            ),
                            IconButton(
                              tooltip: tr('Remove'),
                              onPressed: () => _update((l) => l.removeAt(i)),
                              icon: Icon(Icons.delete_outline,
                                  color: AppColors.error),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

// ---------------------------------------------------------------- Support --

class _SupportTab extends ConsumerStatefulWidget {
  const _SupportTab();

  @override
  ConsumerState<_SupportTab> createState() => _SupportTabState();
}

class _SupportTabState extends ConsumerState<_SupportTab> {
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _hours = TextEditingController();
  List<Faq>? _faqs;
  bool _dirty = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _phone.dispose();
    _hours.dispose();
    super.dispose();
  }

  void _load(SupportInfo info) {
    _email.text = info.email;
    _phone.text = info.phone;
    _hours.text = info.hours;
    _faqs = List.of(info.faqs);
  }

  void _changed() => setState(() => _dirty = true);

  Future<void> _editFaq({int? index}) async {
    final existing = index == null ? null : _faqs![index];
    final result = await showDialog<Faq>(
      context: context,
      builder: (_) => _FaqDialog(existing: existing),
    );
    if (result == null) return;
    setState(() {
      if (index == null) {
        _faqs!.add(result);
      } else {
        _faqs![index] = result;
      }
      _dirty = true;
    });
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await ref.read(storefrontDataSourceProvider).saveSupportInfo(SupportInfo(
            email: _email.text.trim(),
            phone: _phone.text.trim(),
            hours: _hours.text.trim(),
            faqs: _faqs ?? const [],
          ));
      if (!mounted) return;
      setState(() => _dirty = false);
      showMessage(context, tr('Help & Support saved.'));
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final savedAsync = ref.watch(supportInfoProvider);
    if (_faqs == null && savedAsync.hasValue) _load(savedAsync.value!);
    if (_faqs == null) {
      return savedAsync.hasError
          ? ErrorView(
              title: tr('Could not load support details'),
              error: savedAsync.error!,
              onRetry: () => ref.invalidate(supportInfoProvider))
          : const LoadingView();
    }
    final faqs = _faqs!;

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar:
          _SaveBar(visible: _dirty, busy: _busy, onSave: _save),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(tr('Contact'),
              style: const TextStyle(
                  fontSize: AppText.subtitle, fontWeight: FontWeight.bold)),
          const SizedBox(height: AppSpace.xs),
          Text(tr('Leave a field blank to hide it.'),
              style:
                  TextStyle(color: AppColors.muted, fontSize: AppText.small)),
          const SizedBox(height: AppSpace.md),
          TextField(
            controller: _phone,
            onChanged: (_) => _changed(),
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: tr('Support phone')),
          ),
          const SizedBox(height: AppSpace.md),
          TextField(
            controller: _email,
            onChanged: (_) => _changed(),
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(labelText: tr('Support email')),
          ),
          const SizedBox(height: AppSpace.md),
          TextField(
            controller: _hours,
            onChanged: (_) => _changed(),
            decoration: InputDecoration(
                labelText: tr('Hours'), hintText: tr('e.g. Sun–Fri, 9am–6pm')),
          ),
          const SizedBox(height: AppSpace.xxl),
          Row(
            children: [
              Expanded(
                  child: Text(tr('FAQs'),
                      style: const TextStyle(
                          fontSize: AppText.subtitle,
                          fontWeight: FontWeight.bold))),
              TextButton.icon(
                onPressed: _editFaq,
                icon: const Icon(Icons.add),
                label: Text(tr('Add')),
              ),
            ],
          ),
          if (faqs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(tr('No FAQs yet.'),
                  style: TextStyle(color: AppColors.muted)),
            ),
          for (var i = 0; i < faqs.length; i++)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(faqs[i].question,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(faqs[i].answer,
                    maxLines: 2, overflow: TextOverflow.ellipsis),
                onTap: () => _editFaq(index: i),
                trailing: PopupMenuButton<String>(
                  onSelected: (action) => setState(() {
                    switch (action) {
                      case 'up':
                        faqs.insert(i - 1, faqs.removeAt(i));
                      case 'down':
                        faqs.insert(i + 1, faqs.removeAt(i));
                      case 'delete':
                        faqs.removeAt(i);
                    }
                    _dirty = true;
                  }),
                  itemBuilder: (_) => [
                    if (i > 0)
                      PopupMenuItem(value: 'up', child: Text(tr('Move up'))),
                    if (i < faqs.length - 1)
                      PopupMenuItem(
                          value: 'down', child: Text(tr('Move down'))),
                    PopupMenuItem(value: 'delete', child: Text(tr('Delete'))),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}

class _FaqDialog extends StatefulWidget {
  final Faq? existing;

  const _FaqDialog({this.existing});

  @override
  State<_FaqDialog> createState() => _FaqDialogState();
}

class _FaqDialogState extends State<_FaqDialog> {
  late final _q = TextEditingController(text: widget.existing?.question ?? '');
  late final _a = TextEditingController(text: widget.existing?.answer ?? '');

  @override
  void dispose() {
    _q.dispose();
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'New FAQ' : 'Edit FAQ'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: _q,
                maxLength: 300,
                decoration: InputDecoration(labelText: tr('Question'))),
            TextField(
                controller: _a,
                maxLength: 3000,
                minLines: 3,
                maxLines: 8,
                decoration: InputDecoration(labelText: tr('Answer'))),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
        FilledButton(
          onPressed: () {
            final q = _q.text.trim();
            final a = _a.text.trim();
            if (q.isEmpty || a.isEmpty) return;
            Navigator.pop(context, Faq(question: q, answer: a));
          },
          child: Text(tr('Done')),
        ),
      ],
    );
  }
}

/// "Unsaved changes — Save" bar, shown once something was edited.
class _SaveBar extends StatelessWidget {
  final bool visible;
  final bool busy;
  final VoidCallback onSave;

  const _SaveBar(
      {required this.visible, required this.busy, required this.onSave});

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            Expanded(
                child: Text(tr('Unsaved changes'),
                    style: TextStyle(color: AppColors.muted))),
            ElevatedButton(
              onPressed: busy ? null : onSave,
              child: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(tr('Save')),
            ),
          ],
        ),
      ),
    );
  }
}
