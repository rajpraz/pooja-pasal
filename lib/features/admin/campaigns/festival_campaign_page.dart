import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/network/upload_service.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/core/widgets/puja_glyph.dart';
import 'package:pooja_pasal/features/storefront/presentation/providers/storefront_providers.dart';

/// A festival push in one go: a coupon for the whole shop, the festival at
/// the front of the home banners (with a picture), and a notification to
/// every buyer who wants festival reminders.
class FestivalCampaignPage extends ConsumerStatefulWidget {
  const FestivalCampaignPage({super.key});

  @override
  ConsumerState<FestivalCampaignPage> createState() =>
      _FestivalCampaignPageState();
}

class _FestivalCampaignPageState extends ConsumerState<FestivalCampaignPage> {
  String? _festival;
  final _code = TextEditingController();
  final _message = TextEditingController();
  double _percent = 10;
  int _days = 7;
  File? _image;
  bool _sending = false;

  @override
  void dispose() {
    _code.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
    if (picked != null) setState(() => _image = File(picked.path));
  }

  Future<void> _launch() async {
    final festival = _festival;
    final code = _code.text.trim();
    if (festival == null || code.isEmpty) {
      showMessage(context, tr('Choose a festival and a coupon code'));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tr('Launch the {0} offer?', [festival])),
        content: Text(tr(
            'Buyers who get festival reminders will be notified now. This can\'t be undone.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: Text(tr('Cancel'))),
          FilledButton(
              key: const ValueKey('campaign-confirm'),
              onPressed: () => Navigator.pop(d, true),
              child: Text(tr('Launch'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _sending = true);
    try {
      final image = _image;
      final imageUrl = image == null
          ? null
          : (await ref
                  .read(uploadServiceProvider)
                  .uploadImages([image], folder: UploadFolders.bannerImages))
              .first;
      final result =
          await ref.read(apiClientProvider).post('/admin/campaigns', {
        'festival': festival,
        'couponCode': code,
        'percent': _percent.round(),
        'days': _days,
        if (_message.text.trim().isNotEmpty) 'message': _message.text.trim(),
        if (imageUrl != null) 'imageUrl': imageUrl,
      }) as Map<String, dynamic>;
      final data = result['data'] as Map<String, dynamic>;
      if (!mounted) return;
      await HapticFeedback.mediumImpact();
      if (!mounted) return;
      showMessage(
          context,
          tr('{0} is live. {1} buyers notified.',
              [data['couponCode'], data['notified']]));
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final festivals = ref.watch(allFestivalsProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: Text(tr('Festival offer'))),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.page),
        children: [
          Text(
              tr('A coupon for the whole shop, the festival first on the home banners, and a notification to buyers. All at once.'),
              style: TextStyle(color: colors.muted, height: 1.4)),
          const SizedBox(height: AppSpace.lg),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.sm,
            children: [
              for (final f in festivals)
                ChoiceChip(
                  key: ValueKey('campaign-festival-${f.name}'),
                  avatar: PujaGlyphView(PujaGlyph.forFestival(f.name),
                      size: 18,
                      color: colors.accentStrong,
                      accent: colors.accent),
                  label: Text(f.name),
                  selected: _festival == f.name,
                  showCheckmark: false,
                  onSelected: (_) => setState(() {
                    _festival = f.name;
                    if (_code.text.isEmpty) {
                      _code.text =
                          '${f.name.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '')}${_percent.round()}';
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          TextField(
            key: const ValueKey('campaign-code'),
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: tr('Coupon code')),
          ),
          const SizedBox(height: AppSpace.lg),
          Text(tr('{0}% off', [_percent.round()]),
              style: const TextStyle(fontWeight: FontWeight.w600)),
          Slider(
            value: _percent,
            min: 5,
            max: 50,
            divisions: 9,
            label: '${_percent.round()}%',
            onChanged: (v) => setState(() => _percent = v),
          ),
          Text(tr('For {0} days', [_days]),
              style: const TextStyle(fontWeight: FontWeight.w600)),
          Slider(
            value: _days.toDouble(),
            min: 1,
            max: 30,
            divisions: 29,
            label: '$_days',
            onChanged: (v) => setState(() => _days = v.round()),
          ),
          TextField(
            controller: _message,
            maxLength: 200,
            decoration:
                InputDecoration(labelText: tr('Notification text (optional)')),
          ),
          const SizedBox(height: AppSpace.sm),
          OutlinedButton.icon(
            onPressed: _pickImage,
            icon: const Icon(Icons.image_outlined),
            label: Text(_image == null
                ? tr('Add a banner picture (optional)')
                : tr('Banner picture chosen')),
          ),
          const SizedBox(height: AppSpace.xxl),
          ElevatedButton(
            key: const ValueKey('campaign-launch'),
            onPressed: _sending ? null : _launch,
            child: _sending
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text(tr('Launch offer')),
          ),
        ],
      ),
    );
  }
}
