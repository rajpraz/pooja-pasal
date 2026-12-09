import 'package:pooja_pasal/core/l10n/ne_strings.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';

/// The language [tr] speaks. Set by the app root, which rebuilds the whole
/// tree when it changes (the same way `AppColors` switches themes).
abstract final class L10n {
  static bool nepali = false;
}

/// [english] in the current language, with `{0}`, `{1}`… replaced by [args].
/// Numbers are written in Devanagari digits in Nepali. A string without a
/// translation shows in English; `translations_test.dart` keeps that from
/// happening.
String tr(String english, [List<Object?> args = const []]) {
  var text = L10n.nepali ? (neStrings[english] ?? english) : english;
  for (var i = 0; i < args.length; i++) {
    final value = args[i];
    // Amounts often arrive already formatted (1,23,456.50); phone numbers
    // and order ids are longer or mixed and stay as typed.
    final isAmount = value is num ||
        RegExp(r'^-?(\d{1,7}|\d{1,3}(,\d{2,3})+)(\.\d{1,2})?$')
            .hasMatch('$value');
    final shown = L10n.nepali && isAmount ? toNepaliDigits('$value') : '$value';
    text = text.replaceAll('{$i}', shown);
  }
  return text;
}

/// A server code (order status, payment status or method, role) in words.
/// English keeps the code itself, as the screens always showed it.
String trCode(String code) =>
    L10n.nepali ? (neStrings['code:$code'] ?? code) : code;
