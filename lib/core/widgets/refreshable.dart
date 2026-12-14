import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';

/// Pull down to reload, the same on every list. [onRefresh] reloads the
/// data; the spinner shows until it finishes (at least briefly, so the
/// gesture always gets visible feedback).
class Refreshable extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final Widget child;

  const Refreshable({super.key, required this.onRefresh, required this.child});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppColors.of(context).accentStrong,
      onRefresh: () => Future.wait([
        onRefresh(),
        Future<void>.delayed(const Duration(milliseconds: 400)),
      ]),
      child: child,
    );
  }
}
