import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's languages. Material widgets (date picker, dialogs) follow it
/// through `MaterialApp.locale`; our own text through `S.of(context)`.
enum AppLanguage {
  en('English'),
  ne('नेपाली');

  const AppLanguage(this.nativeName);

  final String nativeName;

  Locale get locale => Locale(name);
}

/// Chosen in Profile → Appearance and remembered on the device.
class LanguageController extends Notifier<AppLanguage> {
  static const _key = 'app_language';

  @override
  AppLanguage build() {
    _load();
    return AppLanguage.en;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved =
          AppLanguage.values.where((l) => l.name == prefs.getString(_key));
      if (saved.isNotEmpty) state = saved.first;
    } catch (_) {
      // Storage unavailable: stay in English.
    }
  }

  Future<void> set(AppLanguage language) async {
    state = language;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, language.name);
    } catch (_) {}
  }
}

final languageProvider =
    NotifierProvider<LanguageController, AppLanguage>(LanguageController.new);
