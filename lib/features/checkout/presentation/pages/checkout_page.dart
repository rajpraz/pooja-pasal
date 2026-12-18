import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/errors/app_exception.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/city_dropdown.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/features/addresses/domain/entities/address.dart';
import 'package:pooja_pasal/features/addresses/presentation/providers/address_providers.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/cart/domain/entities/cart_item.dart';
import 'package:pooja_pasal/features/cart/domain/pricing_service.dart';
import 'package:pooja_pasal/features/cart/presentation/providers/cart_providers.dart';
import 'package:pooja_pasal/features/checkout/domain/checkout_quote.dart';
import 'package:pooja_pasal/features/checkout/domain/checkout_totals.dart';
import 'package:pooja_pasal/features/checkout/presentation/checkout_providers.dart';
import 'package:pooja_pasal/features/checkout/presentation/widgets/address_sheets.dart';
import 'package:pooja_pasal/features/checkout/presentation/widgets/checkout_sections.dart';
import 'package:pooja_pasal/features/checkout/presentation/widgets/cod_otp_dialog.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/orders/presentation/providers/order_providers.dart';
import 'package:pooja_pasal/features/payments/domain/entities/payment_method.dart';
import 'package:pooja_pasal/features/payments/presentation/khalti_checkout.dart';
import 'package:pooja_pasal/features/payments/presentation/providers/payment_providers.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Why the current location couldn't be turned into an address.
class _LocationUnavailable implements Exception {
  final String message;
  const _LocationUnavailable(this.message);
}

/// Places an order: where to deliver, an optional coupon, how to pay. The
/// API re-prices the order from live products, so totals here are only a
/// preview; the order's own total is what is charged.
class CheckoutPage extends ConsumerStatefulWidget {
  /// Cart subtotal shown until the server-priced cart has loaded.
  final double price;

  const CheckoutPage({super.key, required this.price});

  @override
  ConsumerState<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends ConsumerState<CheckoutPage> {
  static String get _notPaidMessage => tr(
      'Payment was not completed. Your order was created and is waiting for payment — you can retry from My Orders.');

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _couponController = TextEditingController();
  final _noteController = TextEditingController();
  final _giftController = TextEditingController();
  bool _isGift = false;
  String? _deliverySlot;

  /// The buyer's puja date; the shop delivers on or before it.
  DateTime? _pujaDate;

  /// Mirrors the API's `Order::MAX_NEEDED_BY_DAYS`.
  static const _maxPujaDaysAhead = 60;

  List<CartItem> _cartItems = [];
  bool _loadingCart = true;
  bool _placingOrder = false;

  String _deliveryAddress = '';

  /// Set when the buyer picked one of their saved addresses.
  Address? _savedAddress;
  bool _locatingAddress = true;
  String? _locationError;

  /// Bumped whenever the address is chosen another way, so a location
  /// lookup still in flight can't overwrite what the buyer picked.
  int _locationRequest = 0;

  /// The applied coupon code, once the server accepted it.
  String? _couponCode;
  bool _applyingCoupon = false;

  /// 'delivery' or 'pickup'.
  String _fulfilment = 'delivery';

  /// Where it is going, for shops that only deliver to some cities.
  String? _city;

  /// Once the buyer has picked delivery or pickup, that section folds into
  /// one line (tap Change to open it again).
  bool _fulfilmentChosen = false;

  /// Shown next to the section that needs attention, instead of a message
  /// that disappears.
  String? _addressError;
  String? _paymentError;
  final _addressKey = GlobalKey();
  final _paymentKey = GlobalKey();
  final _scroll = ScrollController();

  /// The server's price for this cart, coupon and fulfilment. Null until
  /// it arrives (or if it can't be fetched): the local estimate shows then.
  CheckoutQuote? _quote;

  /// The buyer turned on "use Punya points". The server caps how many.
  bool _usePoints = false;
  int get _pointsToUse => _usePoints ? 1000000 : 0;
  int _quoteRequest = 0;

  bool get _pickup => _fulfilment == 'pickup';
  PaymentMethod? _paymentMethod;

  /// Generated once per checkout attempt (not per network call), so a retry
  /// after a timeout reuses the same key and the API's idempotency check
  /// prevents a duplicate order.
  late final String _idempotencyKey =
      '${DateTime.now().microsecondsSinceEpoch}-${identityHashCode(this)}';

  String? get _uid => ref.read(authRepositoryProvider).currentUser?.uid;

  CheckoutTotals get _totals {
    final quote = _quote;
    if (quote != null) return CheckoutTotals.fromQuote(quote);
    return CheckoutTotals.compute(
      items: _cartItems,
      fallbackSubtotal: widget.price,
      deliveryFee: _pickup ? 0 : PricingService.deliveryFee,
    );
  }

  @override
  void initState() {
    super.initState();
    unawaited(_loadCart());
    unawaited(_initAddress());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _couponController.dispose();
    _noteController.dispose();
    _giftController.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // ---- Cart ---------------------------------------------------------------

  Future<void> _loadCart() async {
    final uid = _uid;
    if (uid == null) {
      setState(() => _loadingCart = false);
      return;
    }
    try {
      final items =
          await ref.read(cartRepositoryProvider).streamCart(uid).first;
      if (!mounted) return;
      setState(() {
        _cartItems = items;
        _loadingCart = false;
      });
      unawaited(_refreshQuote());
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingCart = false);
      showMessage(
          context, tr('Could not load cart: {0}', [friendlyErrorMessage(e)]));
    }
  }

  // ---- Delivery address ---------------------------------------------------

  /// Prefers the buyer's default saved address over live geolocation, which
  /// is the fallback for buyers with no saved addresses yet.
  Future<void> _initAddress() async {
    final uid = _uid;
    if (uid != null) {
      try {
        // Read the repository directly (as the cart does): awaiting an
        // unwatched provider's future can stall while Riverpod pauses it.
        final addresses = await ref
            .read(addressRepositoryProvider)
            .streamAddresses(uid)
            .first;
        final preferred = addresses.where((a) => a.isDefault).firstOrNull ??
            addresses.firstOrNull;
        if (preferred != null && mounted) {
          _useAddress(preferred.formatted, saved: preferred);
          return;
        }
      } catch (_) {
        // Fall through to live geolocation below.
      }
    }
    if (mounted) unawaited(_detectLocation());
  }

  /// Uses [address] as the delivery address, cancelling any detection.
  void _useAddress(String address, {Address? saved}) {
    final city = saved?.city;
    final cityChanged = city != null && city.isNotEmpty && city != _city;
    setState(() {
      if (cityChanged) _city = city;
      _locationRequest++;
      _deliveryAddress = address;
      _savedAddress = saved;
      _locatingAddress = false;
      _locationError = null;
      _addressError = null;
    });
    if (cityChanged) unawaited(_refreshQuote());
  }

  void _setCity(String? city) {
    setState(() => _city = city);
    unawaited(_refreshQuote());
  }

  Future<void> _detectLocation() async {
    final request = ++_locationRequest;
    setState(() {
      _savedAddress = null;
      _locatingAddress = true;
      _locationError = null;
    });
    try {
      final address = await _addressFromLocation();
      if (!mounted || request != _locationRequest) return;
      setState(() {
        _deliveryAddress = address;
        _locatingAddress = false;
      });
    } catch (e) {
      if (!mounted || request != _locationRequest) return;
      setState(() {
        _locatingAddress = false;
        _locationError = e is _LocationUnavailable
            ? e.message
            : tr(
                'Could not detect your location. Enter your address manually.');
      });
    }
  }

  Future<String> _addressFromLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw _LocationUnavailable(tr(
          'Location services are turned off. Enable them or enter your address manually.'));
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw _LocationUnavailable(tr(
          'Location permission denied. Enter your address manually instead.'));
    }
    final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)));
    final places = await Geocoding()
        .placemarkFromCoordinates(position.latitude, position.longitude)
        .timeout(const Duration(seconds: 15));
    final place = places.first;
    final parts = [place.subLocality, place.locality, place.country]
        .whereType<String>()
        .where((part) => part.isNotEmpty);
    if (parts.isEmpty) {
      throw _LocationUnavailable(tr('Enter your address manually.'));
    }
    return parts.join(', ');
  }

  Future<void> _changeAddress() async {
    final choice = await showAddressPicker(context, uid: _uid);
    if (!mounted || choice == null) return;
    switch (choice) {
      case SavedAddressChoice(:final address):
        _useAddress(address.formatted, saved: address);
      case CurrentLocationChoice():
        unawaited(_detectLocation());
      case ManualAddressChoice():
        final typed = await showContactDetailsSheet(
          context,
          name: _nameController,
          phone: _phoneController,
          address: _addressController,
        );
        if (typed != null && mounted) _useAddress(typed);
    }
  }

  // ---- Puja date ---------------------------------------------------------

  Future<void> _pickPujaDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _pujaDate ?? today.add(const Duration(days: 2)),
      firstDate: today,
      lastDate: today.add(const Duration(days: _maxPujaDaysAhead)),
      helpText: S.of(context).whenIsPuja,
    );
    if (picked != null && mounted) setState(() => _pujaDate = picked);
  }

  // ---- Pricing ------------------------------------------------------------

  /// Asks the server what this checkout costs. Throws the API's refusal
  /// (e.g. a coupon that doesn't apply) so callers can show it.
  Future<CheckoutQuote?> _fetchQuote(
      {String? couponCode, required String fulfilment}) async {
    if (_cartItems.isEmpty) return null;
    final request = ++_quoteRequest;
    final quote = await ref.read(checkoutPricingProvider).quote(
        items: _cartItems,
        couponCode: couponCode,
        fulfilment: fulfilment,
        city: _city,
        usePoints: _pointsToUse);
    if (!mounted || request != _quoteRequest) return null;
    return quote;
  }

  /// Re-prices with the current coupon and fulfilment; keeps the estimate
  /// if the server can't be reached.
  Future<void> _refreshQuote() async {
    try {
      final quote =
          await _fetchQuote(couponCode: _couponCode, fulfilment: _fulfilment);
      if (quote != null) setState(() => _quote = quote);
    } catch (_) {
      if (mounted) setState(() => _quote = null);
    }
  }

  Future<void> _setFulfilment(String fulfilment) async {
    if (fulfilment == _fulfilment) return;
    final previous = _fulfilment;
    setState(() => _fulfilment = fulfilment);
    try {
      final quote =
          await _fetchQuote(couponCode: _couponCode, fulfilment: fulfilment);
      if (quote != null) setState(() => _quote = quote);
    } catch (e) {
      if (!mounted) return;
      setState(() => _fulfilment = previous);
      showMessage(context, friendlyErrorMessage(e));
    }
  }

  // ---- Coupon -------------------------------------------------------------

  Future<void> _applyCoupon() async {
    final code = _couponController.text.trim().toUpperCase();
    if (code.isEmpty || _applyingCoupon) return;
    setState(() => _applyingCoupon = true);
    try {
      final quote =
          await _fetchQuote(couponCode: code, fulfilment: _fulfilment);
      if (!mounted || quote == null) return;
      setState(() {
        _quote = quote;
        _couponCode = quote.couponCode ?? code;
      });
      final s = S.of(context);
      showMessage(
          context,
          tr('Coupon {0} applied: {1} off',
              [_couponCode, s.money(quote.couponDiscount)]));
    } catch (e) {
      if (!mounted) return;
      setState(() => _couponCode = null);
      showMessage(context, friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _applyingCoupon = false);
    }
  }

  void _removeCoupon() {
    _couponController.clear();
    setState(() => _couponCode = null);
    unawaited(_refreshQuote());
  }

  // ---- Placing the order --------------------------------------------------

  Future<void> _placeOrder({String? codOtp}) async {
    final method = _paymentMethod;
    final missingAddress = !_pickup && _deliveryAddress.isEmpty;
    if (missingAddress || method == null) {
      setState(() {
        _addressError = missingAddress ? tr('Choose a delivery address') : null;
        _paymentError = method == null ? tr('Choose a payment method') : null;
      });
      // Bring the first problem into view.
      final target = missingAddress ? _addressKey : _paymentKey;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = target.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(ctx,
              duration: const Duration(milliseconds: 300), alignment: 0.1);
        }
      });
      return;
    }
    if (_cartItems.isEmpty) {
      showMessage(context, tr('Your cart is empty'));
      return;
    }

    setState(() => _placingOrder = true);
    try {
      final CreateOrderResult order;
      try {
        order = await ref.read(orderControllerProvider.notifier).placeOrder(
              items: _cartItems,
              shippingAddress: _pickup ? '' : _deliveryAddress,
              paymentMethod: method.apiValue,
              idempotencyKey: _idempotencyKey,
              couponCode: _couponCode,
              fulfilment: _fulfilment,
              city: _pickup ? null : _city,
              neededBy: _pujaDate,
              buyerNote: _noteController.text,
              isGift: !_pickup && _isGift,
              giftMessage: _giftController.text,
              deliverySlot: _pickup ? null : _deliverySlot,
              codOtp: codOtp,
              usePoints: _quote?.pointsUsed ?? 0,
            );
      } on AppFunctionException catch (e) {
        if (!mounted) return;
        if (e.code != 'cod-otp-required') {
          showMessage(context, friendlyErrorMessage(e));
          return;
        }
        // A large cash-on-delivery order: confirm the phone, then try again.
        final code = await showCodOtpDialog(context, ref, reason: e.message);
        if (code == null || !mounted) return;
        setState(() => _placingOrder = false);
        return await _placeOrder(codOtp: code);
      } catch (e) {
        if (mounted) showMessage(context, friendlyErrorMessage(e));
        return;
      }
      if (!mounted) return;

      switch (method) {
        case PaymentMethod.cod:
          await _finish(
              orderId: order.orderId,
              paid: false,
              totalAmount: order.totalAmount);
        case PaymentMethod.khalti:
          await _payWithKhalti(order);
        case PaymentMethod.esewa:
          await _payWithEsewa(order);
      }
    } finally {
      if (mounted) setState(() => _placingOrder = false);
    }
  }

  /// The order exists; Khalti collects the payment and the API confirms it
  /// with Khalti before the order counts as paid.
  Future<void> _payWithKhalti(CreateOrderResult order) async {
    try {
      final paid = await payWithKhalti(context, ref, order.orderId);
      if (!mounted) return;
      if (paid) {
        await _finish(orderId: order.orderId, paid: true);
      } else {
        showMessage(context, _notPaidMessage);
      }
    } catch (e) {
      if (!mounted) return;
      showMessage(
          context,
          tr('Order placed, but payment could not be confirmed: {0} Please check My Orders or contact support.',
              [friendlyErrorMessage(e)]));
    }
  }

  /// The eSewa page only returns true after the API verified the payment.
  Future<void> _payWithEsewa(CreateOrderResult order) async {
    setState(() => _placingOrder = false);
    final paid =
        await context.push<bool>(RouteNames.esewaPaymentPath(order.orderId));
    if (!mounted) return;
    if (paid ?? false) {
      await _finish(orderId: order.orderId, paid: true);
    } else {
      showMessage(context, _notPaidMessage);
    }
  }

  /// Clears the cart and confirms. [totalAmount] is the server-computed
  /// total, so a COD buyer is told exactly what they'll pay.
  Future<void> _finish(
      {required String orderId,
      required bool paid,
      double? totalAmount}) async {
    final uid = _uid;
    if (uid != null) {
      await ref.read(cartControllerProvider.notifier).clearCart(uid);
    }
    if (!mounted) return;
    // Done: drop the busy overlay before confirming (not after the dialog
    // closes, or it would spin behind it). The items are gone too, so this
    // page can't offer "Place Order" for them again.
    setState(() {
      _placingOrder = false;
      _cartItems = [];
    });
    final s = S.of(context);
    final due = totalAmount ?? _totals.total;
    final dueText = s.isNepali ? s.money(due) : tr('Rs.{0}', [amount(due)]);
    unawaited(HapticFeedback.mediumImpact());
    // Only its buttons close it: dismissing it (back, tap outside) would
    // leave the buyer on this checkout for an order already placed.
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: AppSpace.xxl),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.xxl, AppSpace.xxxl, AppSpace.xxl, AppSpace.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _SuccessMark(),
                const SizedBox(height: AppSpace.xl),
                Text(s.orderPlaced,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontFamily: AppText.headingFamily,
                        fontFamilyFallback: AppText.headingFallback,
                        fontSize: AppText.title,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text)),
                const SizedBox(height: AppSpace.sm),
                Text(
                    paid
                        ? s.orderBeingPrepared
                        : _pickup
                            ? s.payAtPickup(dueText)
                            : s.payOnDelivery(dueText),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: AppText.body,
                        height: 1.45,
                        color: AppColors.muted)),
                const SizedBox(height: AppSpace.xs),
                Text(tr('The shop will confirm your order soon.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: AppText.bodySmall, color: AppColors.muted)),
                const SizedBox(height: AppSpace.xxl),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    key: const ValueKey('success-track'),
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                      context.go(RouteNames.orderTrackingPath(orderId));
                    },
                    child: Text(tr('Track order')),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    context.go(RouteNames.home);
                  },
                  child: Text(s.continueShopping),
                ),
              ],
            ),
          ),
        ),
      ),
    ));
  }

  // ---- UI -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final available = ref.watch(availablePaymentMethodsProvider).value ??
        [for (final method in PaymentMethod.values) method.apiValue];
    final totals = _totals;
    final s = S.of(context);
    final totalText = s.isNepali
        ? s.money(totals.total)
        : tr('Rs.{0}', [amount(totals.total)]);

    return Scaffold(
      appBar: AppBar(title: Text(s.checkout)),
      // The total and "Place Order" stay in view however long the page is.
      bottomNavigationBar: _loadingCart
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  boxShadow: [
                    BoxShadow(
                        color: AppColors.shadow,
                        blurRadius: 10,
                        offset: const Offset(0, -2))
                  ],
                ),
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _placingOrder ? null : _placeOrder,
                    child: Text(s.placeOrder(totalText),
                        style: const TextStyle(
                            fontSize: AppText.subtitle,
                            fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
            ),
      body: _loadingCart
          ? const LoadingView()
          : Stack(
              children: [
                ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.all(16),
                  children: [
                    CheckoutSection(
                      title: s.howToGetIt,
                      child: FulfilmentSelector(
                        value: _fulfilment,
                        quote: _quote,
                        collapsed: _fulfilmentChosen,
                        onExpand: () =>
                            setState(() => _fulfilmentChosen = false),
                        onChanged: (value) {
                          setState(() => _fulfilmentChosen = true);
                          _setFulfilment(value);
                        },
                      ),
                    ),
                    if (!_pickup)
                      CheckoutSection(
                        key: _addressKey,
                        title: s.deliverTo,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            DeliveryAddressCard(
                              address: _deliveryAddress,
                              label: _savedAddress?.label,
                              locating: _locatingAddress,
                              error: _locationError,
                              onChange: _changeAddress,
                              onRetry: _detectLocation,
                            ),
                            FieldError(_addressError),
                          ],
                        ),
                      ),
                    if (!_pickup) ...[
                      CityDropdown(value: _city, onChanged: _setCity),
                      DeliveryAreaNotice(quote: _quote, city: _city),
                      const SizedBox(height: AppSpace.lg),
                      CheckoutSection(
                        title: tr('When should it arrive?'),
                        child: DeliverySlotPicker(
                          value: _deliverySlot,
                          onChanged: (slot) =>
                              setState(() => _deliverySlot = slot),
                        ),
                      ),
                    ],
                    CheckoutSection(
                      title: s.whenIsPuja,
                      child: PujaDateCard(
                        date: _pujaDate,
                        today: DateTime.now(),
                        noteController: _noteController,
                        onPick: _pickPujaDate,
                        onClear: () => setState(() => _pujaDate = null),
                      ),
                    ),
                    if (!_pickup)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: GiftOption(
                          isGift: _isGift,
                          messageController: _giftController,
                          onChanged: (on) => setState(() => _isGift = on),
                        ),
                      ),
                    CheckoutSection(
                      title: s.coupon,
                      child: CouponField(
                        controller: _couponController,
                        appliedCode: _couponCode,
                        applying: _applyingCoupon,
                        onApply: _applyCoupon,
                        onRemove: _removeCoupon,
                      ),
                    ),
                    if ((_quote?.pointsBalance ?? 0) > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: PointsOption(
                          balance: _quote!.pointsBalance,
                          usable: _quote!.pointsMax,
                          using: _usePoints,
                          onChanged: (on) {
                            setState(() => _usePoints = on);
                            unawaited(_refreshQuote());
                          },
                        ),
                      ),
                    CheckoutSection(
                      key: _paymentKey,
                      title: s.paymentMethod,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final method in PaymentMethod.values)
                            PaymentMethodTile(
                              method: method,
                              selected: _paymentMethod == method,
                              enabled: available.contains(method.apiValue),
                              onSelected: (method) => setState(() {
                                _paymentMethod = method;
                                _paymentError = null;
                              }),
                            ),
                          FieldError(_paymentError),
                        ],
                      ),
                    ),
                    OrderSummaryCard(
                        totals: totals,
                        couponCode: _couponCode,
                        pickup: _pickup),
                    const SizedBox(height: AppSpace.lg),
                    CheckoutSection(
                      title: s.itemsInOrder,
                      child: _cartItems.isEmpty
                          ? Text(tr('Your cart is empty'),
                              style: TextStyle(color: AppColors.muted))
                          : Column(
                              children: [
                                for (final item in _cartItems)
                                  CheckoutItemTile(item: item),
                              ],
                            ),
                    ),
                  ],
                ),
                if (_placingOrder)
                  const ColoredBox(
                    color: Colors.black26,
                    child: Center(child: CircularProgressIndicator()),
                  ),
              ],
            ),
    );
  }
}

/// A green check that pops in: the moment the order is placed.
class _SuccessMark extends StatelessWidget {
  const _SuccessMark();

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: still ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Transform.scale(scale: t, child: child),
      child: Container(
        width: 84,
        height: 84,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.success.withValues(alpha: 0.12),
        ),
        child: Center(
          child: Container(
            width: 56,
            height: 56,
            decoration:
                BoxDecoration(shape: BoxShape.circle, color: AppColors.success),
            child:
                const Icon(Icons.check_rounded, color: Colors.white, size: 34),
          ),
        ),
      ),
    );
  }
}
