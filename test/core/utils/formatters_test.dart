import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';

void main() {
  tearDown(() => L10n.nepali = false);

  test('groups digits the South Asian way', () {
    expect(groupDigits(0), '0');
    expect(groupDigits(999), '999');
    expect(groupDigits(1430), '1,430');
    expect(groupDigits(123456), '1,23,456');
    expect(groupDigits(12345678), '1,23,45,678');
    expect(groupDigits(-1500), '-1,500');
  });

  test('formats rupees, with paisa only when needed', () {
    expect(formatRs(1430), 'Rs.1,430');
    expect(formatRs(1430.5), 'Rs.1,430.50');
    expect(formatRs(0), 'Rs.0');
    L10n.nepali = true;
    expect(formatRs(1430), 'रु.१,४३०');
  });

  test('says how long ago, then the date', () {
    final now = DateTime(2026, 12, 8, 12);
    expect(timeAgo(null), '');
    expect(timeAgo(now.subtract(const Duration(seconds: 20)), now: now),
        'Just now');
    expect(
        timeAgo(now.subtract(const Duration(minutes: 5)), now: now), '5m ago');
    expect(timeAgo(now.subtract(const Duration(hours: 3)), now: now), '3h ago');
    expect(timeAgo(now.subtract(const Duration(days: 2)), now: now), '2d ago');
    expect(timeAgo(DateTime(2026, 11), now: now), '1 Nov');
    expect(timeAgo(DateTime(2025, 11), now: now), '1 Nov 2025');
  });

  test('shortens amounts for chart axes', () {
    expect(formatCompact(950), '950');
    expect(formatCompact(1500), '1.5K');
    expect(formatCompact(48000), '48K');
    expect(formatCompact(262170), '2.6L');
    expect(formatCompact(12000000), '1.2Cr');
  });

  test('amount groups digits and keeps paisa only when there is some', () {
    expect(amount(1500), '1,500');
    expect(amount(123456), '1,23,456');
    expect(amount(1080.5), '1,080.50');
    expect(amount(999.999), '1,000');
  });

  test('a grouped amount turns Devanagari inside tr in Nepali', () {
    L10n.nepali = true;
    expect(tr('Rs.{0}', [amount(1500)]), 'रु.१,५००');
  });

  test('order numbers use the random end of the id, upper-cased', () {
    expect(shortOrderId('01a256a1-1d3f-7c2e-9b10-4f7e2a9c81d5'), '2A9C81D5');
    expect(shortOrderId('abc'), 'ABC');
  });
}
