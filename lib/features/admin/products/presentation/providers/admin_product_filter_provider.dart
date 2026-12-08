import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AdminProductFilter { all, active, inactive, lowStock }

/// Local UI-only filter over the already-loaded `adminAllProductsProvider`
/// list — no extra request per filter tab, matching the same pattern used
/// by the seller order status filter.
class AdminProductFilterNotifier extends Notifier<AdminProductFilter> {
  AdminProductFilterNotifier([this.initial = AdminProductFilter.all]);

  /// Where the list starts, e.g. low stock when opened from the dashboard.
  final AdminProductFilter initial;

  @override
  AdminProductFilter build() => initial;

  void set(AdminProductFilter value) => state = value;
}

final adminProductFilterProvider = NotifierProvider.autoDispose<
    AdminProductFilterNotifier,
    AdminProductFilter>(AdminProductFilterNotifier.new);
