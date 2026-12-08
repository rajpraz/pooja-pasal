import 'package:flutter/material.dart';
import 'package:pooja_pasal/core/constants/api_config.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the privacy policy in an in-app browser.
Future<void> openPrivacyPolicy(BuildContext context) async {
  final opened = await launchUrl(ApiConfig.privacyPolicyUrl,
          mode: LaunchMode.inAppBrowserView)
      .catchError((_) => false);
  if (!opened && context.mounted) {
    showMessage(context, "Couldn't open the privacy policy. Please try again.");
  }
}
