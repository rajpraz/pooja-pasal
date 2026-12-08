import 'package:flutter/widgets.dart';
import 'package:nepali_utils/nepali_utils.dart';

/// ASCII digits as Devanagari (`2083` → `२०८३`); everything else unchanged.
String toNepaliDigits(String text) => String.fromCharCodes(
    text.codeUnits.map((c) => c >= 0x30 && c <= 0x39 ? c - 0x30 + 0x0966 : c));

/// The app's own text in the current language: `S.of(context).addToCart`.
/// Typed (not string keys), so a missing translation is a compile error.
///
/// Covers the buyer's journey (navigation, home, product, kits, cart,
/// checkout, orders, shop pages) and the language picker. Seller and admin
/// screens are still English-only.
abstract class S {
  const S();

  static S of(BuildContext context) =>
      Localizations.maybeLocaleOf(context)?.languageCode == 'ne'
          ? const _Ne()
          : const _En();

  bool get isNepali;

  // ---- Numbers, money and dates ----

  /// Digits in the current script (१२३ in Nepali).
  String digits(Object value) {
    final text = '$value';
    return isNepali ? toNepaliDigits(text) : text;
  }

  /// `Rs.1080` / `रु.१०८०`, no decimals when whole.
  String money(double amount) {
    final text = amount == amount.roundToDouble()
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
    return isNepali ? 'रु.${toNepaliDigits(text)}' : 'Rs.$text';
  }

  /// A calendar day with its Bikram Sambat date — how most Nepali families
  /// know their puja dates. English: `Tue, 8 Dec 2026 (22 Mangsir 2083)`;
  /// Nepali: `मंगल, २२ मंसिर २०८३ (8 Dec)`.
  String day(DateTime date) {
    final bs = DateTime(date.year, date.month, date.day).toNepaliDateTime();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final ad = '${date.day} ${months[date.month - 1]}';
    if (isNepali) {
      return '${bs.format('EEE, d MMMM y', Language.nepali)} ($ad)';
    }
    return '${weekdays[date.weekday - 1]}, $ad ${date.year} (${bs.format('d MMMM y', Language.english)})';
  }

  // ---- Navigation ----
  String get navHome;
  String get navCategories;
  String get navCart;
  String get navWishlist;
  String get navProfile;

  // ---- Common ----
  String get viewAll;
  String get cancel;
  String get save;
  String get retry;
  String get languageTitle;

  // ---- Home ----
  String get poojaKits;
  String get poojaKitsSubtitle;
  String get featuredProducts;
  String get festivalCollections;

  // ---- Product ----
  String get addToCart;
  String get buyNow;
  String get inStock;
  String get outOfStock;
  String get quantity;
  String get productDetails;
  String get ratingsReviews;
  String soldBy(String shop);
  String get notifyMe;
  String get notifyMeOn;
  String get notifyMeAdded;
  String get notifyMeRemoved;

  // ---- Kits ----
  String get samagriChecklist;
  String get untickHint;
  String selectedCount(int selected, int total);
  String preparedBy(String shop);
  String addItems(int count, String total);
  String get selectItemsToAdd;
  String get kitUnavailable;
  String itemsCount(int count);
  String fromPrice(String price);
  String bundleOffer(int percent, int items);
  String bundleUnlocked(int percent);
  String bundleMore(int more, int percent);
  String get viewCart;

  // ---- Cart & checkout ----
  String get checkout;
  String get proceedToCheckout;
  String get subtotal;
  String get delivery;
  String get deliveryFree;
  String get discount;
  String get kitDiscount;
  String get total;
  String get totalPayable;
  String get orderSummary;
  String get deliverTo;
  String get howToGetIt;
  String get homeDelivery;
  String get storePickup;
  String pickupFrom(String where);
  String get pickupNotOffered;
  String deliveryFromShop(String shop, String fee);
  String freeDeliveryAbove(String amount);
  String get whenIsPuja;
  String get noSpecificDate;
  String neededBy(String date);
  String get setDate;
  String get change;
  String get clearDate;
  String get pujaToday;
  String get pujaTomorrow;
  String get noteToShop;
  String get noteHint;
  String get coupon;
  String get couponHint;
  String get apply;
  String get remove;
  String get paymentMethod;
  String get itemsInOrder;
  String placeOrder(String total);
  String get orderPlaced;
  String payOnDelivery(String total);
  String payAtPickup(String total);
  String get orderBeingPrepared;
  String get continueShopping;
  String get calculatedAtCheckout;

  // ---- Orders ----
  String status(String status, {bool pickup = false});
  String pujaOn(String date);
  String get overdue;
  String get pujaTodayTag;
  String get dueSoon;

  // ---- Shop ----
  String productsCount(int count);
  String ordersDelivered(int count);
  String reviewsCount(String rating, int count);
  String get products;
  String get offersPickup;
}

class _En extends S {
  const _En();

  @override
  bool get isNepali => false;

  @override
  String get navHome => 'Home';
  @override
  String get navCategories => 'Categories';
  @override
  String get navCart => 'Cart';
  @override
  String get navWishlist => 'Wishlist';
  @override
  String get navProfile => 'Profile';

  @override
  String get viewAll => 'View All';
  @override
  String get cancel => 'Cancel';
  @override
  String get save => 'Save';
  @override
  String get retry => 'Retry';
  @override
  String get languageTitle => 'Language';

  @override
  String get poojaKits => 'Pooja Kits';
  @override
  String get poojaKitsSubtitle =>
      'Everything a ritual needs — untick what you already have.';
  @override
  String get featuredProducts => 'Featured Products';
  @override
  String get festivalCollections => 'Festival Collections';

  @override
  String get addToCart => 'Add to Cart';
  @override
  String get buyNow => 'Buy Now';
  @override
  String get inStock => 'In Stock';
  @override
  String get outOfStock => 'Out of Stock';
  @override
  String get quantity => 'Quantity';
  @override
  String get productDetails => 'Product Details';
  @override
  String get ratingsReviews => 'Ratings & Reviews';
  @override
  String soldBy(String shop) => 'Sold by $shop';
  @override
  String get notifyMe => 'Notify me when back in stock';
  @override
  String get notifyMeOn => "You'll be notified · Cancel";
  @override
  String get notifyMeAdded => "We'll notify you when it's back in stock";
  @override
  String get notifyMeRemoved => 'Restock alert removed';

  @override
  String get samagriChecklist => 'Samagri checklist';
  @override
  String get untickHint => 'Untick anything you already have at home.';
  @override
  String selectedCount(int selected, int total) => '$selected/$total selected';
  @override
  String preparedBy(String shop) => 'Prepared by $shop';
  @override
  String addItems(int count, String total) =>
      'Add $count item${count == 1 ? '' : 's'} • $total';
  @override
  String get selectItemsToAdd => 'Select items to add';
  @override
  String get kitUnavailable => 'Kit currently unavailable';
  @override
  String itemsCount(int count) => '$count items';
  @override
  String fromPrice(String price) => 'From $price';
  @override
  String bundleOffer(int percent, int items) =>
      'Save $percent% when you take $items or more items';
  @override
  String bundleUnlocked(int percent) => '$percent% kit discount applied';
  @override
  String bundleMore(int more, int percent) =>
      'Tick $more more to save $percent%';
  @override
  String get viewCart => 'View cart';

  @override
  String get checkout => 'Checkout';
  @override
  String get proceedToCheckout => 'Proceed to Checkout';
  @override
  String get subtotal => 'Subtotal';
  @override
  String get delivery => 'Delivery';
  @override
  String get deliveryFree => 'Free';
  @override
  String get discount => 'Discount';
  @override
  String get kitDiscount => 'Kit discount';
  @override
  String get total => 'Total';
  @override
  String get totalPayable => 'Total Payable';
  @override
  String get orderSummary => 'Order Summary';
  @override
  String get deliverTo => 'Deliver to';
  @override
  String get howToGetIt => 'How do you want it?';
  @override
  String get homeDelivery => 'Home delivery';
  @override
  String get storePickup => 'Pick up from the shop';
  @override
  String pickupFrom(String where) => 'Free · collect from $where';
  @override
  String get pickupNotOffered => 'Not offered by every shop in this order';
  @override
  String deliveryFromShop(String shop, String fee) => '$shop: $fee';
  @override
  String freeDeliveryAbove(String amount) => 'free above $amount';
  @override
  String get whenIsPuja => 'When is your puja?';
  @override
  String get noSpecificDate => 'No specific date';
  @override
  String neededBy(String date) => 'Needed by $date';
  @override
  String get setDate => 'Set date';
  @override
  String get change => 'Change';
  @override
  String get clearDate => 'Clear puja date';
  @override
  String get pujaToday =>
      'Your puja is today. Delivery normally takes 1–2 days — the shop will see this as urgent and may call you.';
  @override
  String get pujaTomorrow =>
      'Your puja is tomorrow. The shop will prioritise this order.';
  @override
  String get noteToShop => 'Note to the shop (optional)';
  @override
  String get noteHint => 'e.g. pack flowers separately, call before delivery';
  @override
  String get coupon => 'Coupon';
  @override
  String get couponHint => 'Enter coupon code';
  @override
  String get apply => 'Apply';
  @override
  String get remove => 'Remove';
  @override
  String get paymentMethod => 'Payment Method';
  @override
  String get itemsInOrder => 'Items in your order';
  @override
  String placeOrder(String total) => 'Place Order • $total';
  @override
  String get orderPlaced => 'Order placed successfully';
  @override
  String payOnDelivery(String total) =>
      'Your order has been placed. Pay $total on delivery.';
  @override
  String payAtPickup(String total) =>
      'Your order has been placed. Pay $total when you collect it.';
  @override
  String get orderBeingPrepared =>
      'Your puja essentials are being prepared for delivery.';
  @override
  String get continueShopping => 'Continue shopping';
  @override
  String get calculatedAtCheckout => 'Coupons are applied at checkout.';

  @override
  String status(String status, {bool pickup = false}) => switch (status) {
        'pending' => 'Pending',
        'confirmed' => 'Confirmed',
        'processing' => 'Processing',
        'shipped' => pickup ? 'Ready for pickup' : 'Shipped',
        'delivered' => pickup ? 'Collected' : 'Delivered',
        'cancelled' => 'Cancelled',
        'returned' => 'Returned',
        'refunded' => 'Refunded',
        _ => status,
      };
  @override
  String pujaOn(String date) => 'Puja on $date';
  @override
  String get overdue => 'OVERDUE';
  @override
  String get pujaTodayTag => 'PUJA TODAY';
  @override
  String get dueSoon => 'DUE SOON';

  @override
  String productsCount(int count) => '$count products';
  @override
  String ordersDelivered(int count) => '$count orders delivered';
  @override
  String reviewsCount(String rating, int count) => '$rating ($count reviews)';
  @override
  String get products => 'Products';
  @override
  String get offersPickup => 'Store pickup available';
}

class _Ne extends S {
  const _Ne();

  @override
  bool get isNepali => true;

  @override
  String get navHome => 'गृहपृष्ठ';
  @override
  String get navCategories => 'श्रेणी';
  @override
  String get navCart => 'कार्ट';
  @override
  String get navWishlist => 'मनपर्ने';
  @override
  String get navProfile => 'प्रोफाइल';

  @override
  String get viewAll => 'सबै हेर्नुहोस्';
  @override
  String get cancel => 'रद्द गर्नुहोस्';
  @override
  String get save => 'सेभ गर्नुहोस्';
  @override
  String get retry => 'फेरि प्रयास गर्नुहोस्';
  @override
  String get languageTitle => 'भाषा';

  @override
  String get poojaKits => 'पूजा किट';
  @override
  String get poojaKitsSubtitle =>
      'पूजाका लागि चाहिने सबै सामग्री — घरमा भएको कुरा हटाउनुहोस्।';
  @override
  String get featuredProducts => 'विशेष सामग्री';
  @override
  String get festivalCollections => 'चाडपर्व संग्रह';

  @override
  String get addToCart => 'कार्टमा राख्नुहोस्';
  @override
  String get buyNow => 'अहिले किन्नुहोस्';
  @override
  String get inStock => 'स्टकमा छ';
  @override
  String get outOfStock => 'स्टक सकियो';
  @override
  String get quantity => 'मात्रा';
  @override
  String get productDetails => 'सामग्री विवरण';
  @override
  String get ratingsReviews => 'मूल्याङ्कन र समीक्षा';
  @override
  String soldBy(String shop) => 'बिक्रेता: $shop';
  @override
  String get notifyMe => 'स्टक आएपछि जानकारी दिनुहोस्';
  @override
  String get notifyMeOn => 'जानकारी दिइनेछ · रद्द गर्नुहोस्';
  @override
  String get notifyMeAdded => 'स्टक आएपछि हामी तपाईंलाई जानकारी दिनेछौं';
  @override
  String get notifyMeRemoved => 'स्टक सूचना हटाइयो';

  @override
  String get samagriChecklist => 'सामग्री सूची';
  @override
  String get untickHint => 'घरमा पहिले नै भएका सामग्रीमा टिक हटाउनुहोस्।';
  @override
  String selectedCount(int selected, int total) =>
      '${toNepaliDigits('$selected')}/${toNepaliDigits('$total')} छानिएको';
  @override
  String preparedBy(String shop) => '$shop द्वारा तयार';
  @override
  String addItems(int count, String total) =>
      '${toNepaliDigits('$count')} सामग्री राख्नुहोस् • $total';
  @override
  String get selectItemsToAdd => 'राख्ने सामग्री छान्नुहोस्';
  @override
  String get kitUnavailable => 'यो किट अहिले उपलब्ध छैन';
  @override
  String itemsCount(int count) => '${toNepaliDigits('$count')} सामग्री';
  @override
  String fromPrice(String price) => '$price देखि';
  @override
  String bundleOffer(int percent, int items) =>
      '${toNepaliDigits('$items')} वा बढी सामग्री लिँदा ${toNepaliDigits('$percent')}% छुट';
  @override
  String bundleUnlocked(int percent) =>
      '${toNepaliDigits('$percent')}% किट छुट लागू भयो';
  @override
  String bundleMore(int more, int percent) =>
      'थप ${toNepaliDigits('$more')} टिक गर्दा ${toNepaliDigits('$percent')}% छुट';
  @override
  String get viewCart => 'कार्ट हेर्नुहोस्';

  @override
  String get checkout => 'चेकआउट';
  @override
  String get proceedToCheckout => 'चेकआउटमा जानुहोस्';
  @override
  String get subtotal => 'उप-जम्मा';
  @override
  String get delivery => 'डेलिभरी';
  @override
  String get deliveryFree => 'नि:शुल्क';
  @override
  String get discount => 'छुट';
  @override
  String get kitDiscount => 'किट छुट';
  @override
  String get total => 'जम्मा';
  @override
  String get totalPayable => 'तिर्नुपर्ने जम्मा';
  @override
  String get orderSummary => 'अर्डर सारांश';
  @override
  String get deliverTo => 'डेलिभरी ठेगाना';
  @override
  String get howToGetIt => 'कसरी लिनुहुन्छ?';
  @override
  String get homeDelivery => 'घरमै डेलिभरी';
  @override
  String get storePickup => 'पसलबाट आफैं लिने';
  @override
  String pickupFrom(String where) => 'नि:शुल्क · $where बाट लिनुहोस्';
  @override
  String get pickupNotOffered => 'यस अर्डरका सबै पसलले यो सुविधा दिँदैनन्';
  @override
  String deliveryFromShop(String shop, String fee) => '$shop: $fee';
  @override
  String freeDeliveryAbove(String amount) => '$amount भन्दा माथि नि:शुल्क';
  @override
  String get whenIsPuja => 'पूजा कहिले हो?';
  @override
  String get noSpecificDate => 'कुनै निश्चित मिति छैन';
  @override
  String neededBy(String date) => '$date भित्र चाहिने';
  @override
  String get setDate => 'मिति राख्नुहोस्';
  @override
  String get change => 'परिवर्तन';
  @override
  String get clearDate => 'पूजा मिति हटाउनुहोस्';
  @override
  String get pujaToday =>
      'तपाईंको पूजा आजै हो। सामान्यतया डेलिभरीमा १–२ दिन लाग्छ — पसलले यसलाई जरुरी मान्नेछ र तपाईंलाई फोन गर्न सक्छ।';
  @override
  String get pujaTomorrow =>
      'तपाईंको पूजा भोलि हो। पसलले यो अर्डरलाई प्राथमिकता दिनेछ।';
  @override
  String get noteToShop => 'पसललाई सन्देश (ऐच्छिक)';
  @override
  String get noteHint =>
      'जस्तै: फूल छुट्टै प्याक गर्नुहोस्, आउनुअघि फोन गर्नुहोस्';
  @override
  String get coupon => 'कुपन';
  @override
  String get couponHint => 'कुपन कोड लेख्नुहोस्';
  @override
  String get apply => 'लागू गर्नुहोस्';
  @override
  String get remove => 'हटाउनुहोस्';
  @override
  String get paymentMethod => 'भुक्तानी विधि';
  @override
  String get itemsInOrder => 'अर्डरका सामग्री';
  @override
  String placeOrder(String total) => 'अर्डर गर्नुहोस् • $total';
  @override
  String get orderPlaced => 'अर्डर सफल भयो';
  @override
  String payOnDelivery(String total) =>
      'तपाईंको अर्डर भयो। डेलिभरीमा $total तिर्नुहोस्।';
  @override
  String payAtPickup(String total) =>
      'तपाईंको अर्डर भयो। सामान लिँदा $total तिर्नुहोस्।';
  @override
  String get orderBeingPrepared =>
      'तपाईंका पूजा सामग्री डेलिभरीका लागि तयार हुँदैछन्।';
  @override
  String get continueShopping => 'किनमेल जारी राख्नुहोस्';
  @override
  String get calculatedAtCheckout => 'कुपन चेकआउटमा लागू हुन्छ।';

  @override
  String status(String status, {bool pickup = false}) => switch (status) {
        'pending' => 'पर्खाइमा',
        'confirmed' => 'पुष्टि भयो',
        'processing' => 'तयार हुँदै',
        'shipped' => pickup ? 'लिन तयार' : 'पठाइयो',
        'delivered' => pickup ? 'लगियो' : 'पुग्यो',
        'cancelled' => 'रद्द भयो',
        'returned' => 'फिर्ता भयो',
        'refunded' => 'रकम फिर्ता भयो',
        _ => status,
      };
  @override
  String pujaOn(String date) => 'पूजा: $date';
  @override
  String get overdue => 'ढिला भयो';
  @override
  String get pujaTodayTag => 'आज पूजा';
  @override
  String get dueSoon => 'नजिकै';

  @override
  String productsCount(int count) => '${toNepaliDigits('$count')} सामग्री';
  @override
  String ordersDelivered(int count) =>
      '${toNepaliDigits('$count')} अर्डर पुर्‍याइएको';
  @override
  String reviewsCount(String rating, int count) =>
      '${toNepaliDigits(rating)} (${toNepaliDigits('$count')} समीक्षा)';
  @override
  String get products => 'सामग्रीहरू';
  @override
  String get offersPickup => 'पसलबाट आफैं लिन मिल्छ';
}
