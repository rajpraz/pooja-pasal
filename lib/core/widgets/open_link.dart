import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a web page outside the app; replaced in tests.
final linkOpenerProvider = Provider<Future<bool> Function(Uri)>(
    (ref) => (uri) => launchUrl(uri, mode: LaunchMode.externalApplication));

/// Gets a printable page's link and opens it in the browser, where it can
/// be printed or saved as PDF. Copies the link if no browser opens.
Future<void> openPrintable(
    BuildContext context, WidgetRef ref, Future<String> Function() link) async {
  final open = ref.read(linkOpenerProvider);
  try {
    final url = await link();
    final opened = await open(Uri.parse(url)).catchError((_) => false);
    if (!opened) {
      await Clipboard.setData(ClipboardData(text: url));
      if (context.mounted) {
        showMessage(context, tr('Link copied. Open it in your browser.'));
      }
    }
  } catch (e) {
    if (context.mounted) showMessage(context, friendlyErrorMessage(e));
  }
}
