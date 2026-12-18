import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/network/json_reader.dart';
import 'package:pooja_pasal/features/planner/puja_occasions.dart';

/// A pandit / puja service a shop offers.
class PujaServiceOffer {
  final String id;
  final String shopName;
  final String name;
  final String occasion;
  final String description;
  final double price;
  final int durationMinutes;
  final String city;
  final bool isActive;

  const PujaServiceOffer({
    required this.id,
    required this.name,
    required this.price,
    this.shopName = '',
    this.occasion = 'other',
    this.description = '',
    this.durationMinutes = 60,
    this.city = '',
    this.isActive = true,
  });

  factory PujaServiceOffer.fromJson(Map<String, dynamic> m) => PujaServiceOffer(
        id: m.str('id'),
        shopName: m.str('shopName'),
        name: m.str('name'),
        occasion: m.str('occasion', 'other'),
        description: m.str('description'),
        price: m.dbl('price'),
        durationMinutes: m.integer('durationMinutes', 60),
        city: m.str('city'),
        isActive: m.flag('isActive', true),
      );
}

/// A booking of a [PujaServiceOffer].
class PujaBooking {
  final String id;
  final String serviceName;
  final String occasion;
  final String shopName;
  final double price;
  final String date;
  final String time;
  final String address;
  final String phone;
  final String note;
  final String status;
  final String sellerNote;
  final String buyerName;

  const PujaBooking({
    required this.id,
    required this.serviceName,
    required this.date,
    required this.time,
    required this.status,
    this.occasion = 'other',
    this.shopName = '',
    this.price = 0,
    this.address = '',
    this.phone = '',
    this.note = '',
    this.sellerNote = '',
    this.buyerName = '',
  });

  bool get isOpen => status == 'pending' || status == 'confirmed';

  factory PujaBooking.fromJson(Map<String, dynamic> m) => PujaBooking(
        id: m.str('id'),
        serviceName: m.str('serviceName'),
        occasion: m.str('occasion', 'other'),
        shopName: m.str('shopName'),
        price: m.dbl('price'),
        date: m.str('date'),
        time: m.str('time'),
        address: m.str('address'),
        phone: m.str('phone'),
        note: m.str('note'),
        status: m.str('status', 'pending'),
        sellerNote: m.str('sellerNote'),
        buyerName: m.str('buyerName'),
      );
}

/// Occasions a service can be for: the planner's, then a few it has no
/// item list for.
const serviceOccasions = [
  'satyanarayan',
  'griha-pravesh',
  'shraddha',
  'laxmi',
  'dashain',
  'shivaratri',
  'teej',
  'daily',
  'rudrabhishek',
  'bratabandha',
  'wedding',
  'naming',
  'other',
];

String occasionLabel(String id) {
  final planned = PujaOccasion.all.where((o) => o.id == id).firstOrNull;
  if (planned != null) return planned.name;
  return switch (id) {
    'rudrabhishek' => tr('Rudrabhishek'),
    'bratabandha' => tr('Bratabandha'),
    'wedding' => tr('Wedding puja'),
    'naming' => tr('Naming ceremony'),
    _ => tr('Other puja'),
  };
}

/// Whether the planner has an item list for [occasion].
bool hasPlan(String occasion) => PujaOccasion.all.any((o) => o.id == occasion);

String bookingStatusLabel(String status) => switch (status) {
      'pending' => tr('Waiting for the shop'),
      'confirmed' => tr('Confirmed'),
      'declined' => tr('Declined'),
      'completed' => tr('Completed'),
      _ => tr('Cancelled'),
    };

final pujaServicesProvider = FutureProvider.autoDispose
    .family<List<PujaServiceOffer>, String?>((ref, occasion) async {
  final payload = await ref.watch(apiClientProvider).get('/puja-services',
      query: occasion == null ? null : {'occasion': occasion});
  return asJsonList(payload).map(PujaServiceOffer.fromJson).toList();
});

final myBookingsProvider = FutureProvider.autoDispose<List<PujaBooking>>(
    (ref) async =>
        asJsonList(await ref.watch(apiClientProvider).get('/bookings'))
            .map(PujaBooking.fromJson)
            .toList());

final sellerServicesProvider =
    FutureProvider.autoDispose<List<PujaServiceOffer>>((ref) async =>
        asJsonList(
                await ref.watch(apiClientProvider).get('/seller/puja-services'))
            .map(PujaServiceOffer.fromJson)
            .toList());

final sellerBookingsProvider = FutureProvider.autoDispose<List<PujaBooking>>(
    (ref) async =>
        asJsonList(await ref.watch(apiClientProvider).get('/seller/bookings'))
            .map(PujaBooking.fromJson)
            .toList());
