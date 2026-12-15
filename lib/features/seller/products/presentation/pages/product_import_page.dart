import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/errors/app_exception.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';

/// The per-row problems in a failed import reply
/// (`{data: {errors: [{row, message}]}}`); empty when there are none.
List<(int, String)> importProblems(Object? body) {
  final data = body is Map ? body['data'] : null;
  final errors = data is Map ? data['errors'] : null;
  if (errors is! List) return const [];
  return [
    for (final r in errors)
      if (r is Map) ((r['row'] as num?)?.toInt() ?? 0, '${r['message']}'),
  ];
}

/// Many products at once: a spreadsheet saved as CSV. Nothing is added if
/// any row is wrong; the problems are listed by row.
class ProductImportPage extends ConsumerStatefulWidget {
  const ProductImportPage({super.key});

  @override
  ConsumerState<ProductImportPage> createState() => _ProductImportPageState();
}

class _ProductImportPageState extends ConsumerState<ProductImportPage> {
  bool _busy = false;
  List<(int, String)> _problems = const [];
  int? _created;

  Future<void> _pickAndImport() async {
    final picked = await FilePicker.pickFiles(
        type: FileType.custom, allowedExtensions: ['csv'], withData: true);
    final bytes = picked?.files.firstOrNull?.bytes;
    if (bytes == null) return;
    setState(() {
      _busy = true;
      _problems = const [];
      _created = null;
    });
    try {
      final reply = await ref.read(apiClientProvider).post(
          '/seller/products/import',
          {'csv': utf8.decode(bytes, allowMalformed: true)}) as Map;
      final data = reply['data'] as Map;
      if (!mounted) return;
      setState(() => _created = (data['created'] as num?)?.toInt() ?? 0);
      ref.read(apiClientProvider).notifyChanged(const [ApiTopics.products]);
    } on AppFunctionException catch (e) {
      // 422: the rows that need fixing.
      final problems = importProblems(e.details);
      if (!mounted) return;
      if (problems.isNotEmpty) {
        setState(() => _problems = problems);
      } else {
        showMessage(context, friendlyErrorMessage(e));
      }
    } catch (e) {
      if (mounted) showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Import products'))),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.page),
        children: [
          Text(
              tr('Make a sheet in Excel or Google Sheets with these columns, save it as CSV, and choose it here.'),
              style: TextStyle(color: colors.muted, height: 1.4)),
          const SizedBox(height: AppSpace.md),
          Container(
            padding: const EdgeInsets.all(AppSpace.md),
            decoration:
                AppCard.decoration(context: context, color: colors.card),
            child: const SelectableText(
                'name,price,stock,category,festival,description\n'
                'Clay Diyo Set,240,80,Diyas,Tihar,Hand-made in Bhaktapur\n'
                'Sandalwood Agarbatti,180,100,Incense,,',
                style: TextStyle(
                    fontFamily: 'monospace', fontSize: AppText.small)),
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
              tr('Category must match one in the shop. Festival and description can be empty. Add photos afterwards by editing each product.'),
              style: TextStyle(fontSize: AppText.small, color: colors.muted)),
          const SizedBox(height: AppSpace.xl),
          ElevatedButton.icon(
            key: const ValueKey('import-pick'),
            onPressed: _busy ? null : _pickAndImport,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.upload_file_rounded),
            label: Text(tr('Choose CSV file')),
          ),
          if (_created != null) ...[
            const SizedBox(height: AppSpace.lg),
            Row(children: [
              Icon(Icons.check_circle_rounded, color: colors.success),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                  child: Text(tr('{0} products added.', [_created]),
                      style: const TextStyle(fontWeight: FontWeight.w600))),
            ]),
          ],
          if (_problems.isNotEmpty) ...[
            const SizedBox(height: AppSpace.lg),
            Text(tr('Nothing was added. Fix these rows and try again:'),
                style: TextStyle(
                    fontWeight: FontWeight.w600, color: colors.error)),
            const SizedBox(height: AppSpace.sm),
            for (final (row, message) in _problems)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: Text(tr('Row {0}: {1}', [row, message])),
              ),
          ],
        ],
      ),
    );
  }
}
