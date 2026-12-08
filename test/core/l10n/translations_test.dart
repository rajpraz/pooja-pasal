import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/core/l10n/ne_strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';

/// Keeps the Nepali complete: every `tr('…')` in the app has a translation,
/// and screens don't show new hard-coded English.
void main() {
  final sources = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart') && !f.path.contains('core/l10n'))
      .toList();

  String unescape(String literal) => literal
      .substring(1, literal.length - 1)
      .replaceAll(r"\'", "'")
      .replaceAll(r'\"', '"')
      .replaceAll(r'\n', '\n')
      .replaceAll(r'\$', r'$')
      .replaceAll(r'\u{1F64F}', '\u{1F64F}');

  test('every tr() string has Nepali', () {
    final call =
        RegExp('\\btr\\(\\s*(\'(?:[^\'\\\\]|\\\\.)*\'|"(?:[^"\\\\]|\\\\.)*")');
    final missing = <String>{
      for (final file in sources)
        for (final match in call.allMatches(file.readAsStringSync()))
          if (!neStrings.containsKey(unescape(match.group(1)!)))
            '${file.path}: ${match.group(1)}'
    };
    expect(missing, isEmpty);
  });

  test('no widget shows hard-coded English', () {
    // Text('Some words') or labelText: 'Some words' without tr().
    final raw = RegExp(
        '(?:\\bText\\(|labelText:|hintText:|tooltip:|helpText:)\\s*\'([^\'\$]*[A-Za-z]{3}[^\'\$]*)\'');
    // Examples of what to type, not words to translate.
    const allowed = {'Tihar', 'yourname@domain.com', '98XXXXXXXX', 'Google'};
    final found = <String>[
      for (final file in sources)
        for (final match in raw.allMatches(file.readAsStringSync()))
          if (!allowed.contains(match.group(1)))
            '${file.path}: ${match.group(1)}'
    ];
    expect(found, isEmpty);
  });

  test('translations keep their placeholders', () {
    final slot = RegExp(r'\{\d\}');
    for (final entry in neStrings.entries) {
      final given = slot.allMatches(entry.key).map((m) => m[0]).toSet();
      final used = slot.allMatches(entry.value).map((m) => m[0]).toSet();
      // Nepali may drop an English plural suffix, never invent a value.
      expect(given.containsAll(used), isTrue, reason: entry.key);
    }
  });

  test('tr fills values and writes amounts in Devanagari', () {
    addTearDown(() => L10n.nepali = false);
    expect(tr('Only {0} left', [3]), 'Only 3 left');
    L10n.nepali = true;
    expect(tr('Only {0} left', [3]), '३ मात्र बाँकी');
    expect(tr('Rs.{0}', ['1080.00']), 'रु.१०८०.००');
    expect(tr('Phone: {0}', ['9800000000']), 'फोन: 9800000000');
    expect(trCode('delivered'), 'पुगेको');
  });
}
